from random import SystemRandom
from datetime import UTC, datetime, timedelta

from fastapi import APIRouter, BackgroundTasks, Depends, File, HTTPException, Query, Response, UploadFile, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.core.config import Settings, get_settings
from app.emailer import send_email, warranty_verification_email
from app.db.session import get_session
from app.models import AudienceLead, EmailVerification, FileAsset, Product, User, WarrantyRegistration, WarrantyStatus, WbStore
from app.schemas import (
    AudienceLeadCreate,
    AudienceLeadRead,
    AudienceSummaryRead,
    ClientLogin,
    ClientRegister,
    EmailVerificationConfirm,
    EmailVerificationConfirmRead,
    EmailVerificationCreate,
    EmailVerificationRead,
    ProductRead,
    TokenRead,
    UploadRead,
    UserRead,
    WarrantyCreate,
    WarrantyRead,
    WarrantyStatusPatch,
)
from app.security import create_token, decode_token, hash_password, verify_password
from app.oauth import verify_google_id_token, verify_google_access_token, verify_apple_identity_token, OAuthError

router = APIRouter(prefix="/api/v1")
code_random = SystemRandom()
bearer_scheme = HTTPBearer(auto_error=False)


def normalize_email(value: str) -> str:
    return value.strip().lower()


def now_utc() -> datetime:
    return datetime.now(UTC)


async def get_or_create_user(session: AsyncSession, payload) -> User:
    existing = await session.scalar(select(User).where(User.email == normalize_email(str(payload.email))))
    if existing:
        existing.full_name = payload.full_name
        existing.city = payload.city
        return existing
    user = User(full_name=payload.full_name, email=str(payload.email), city=payload.city)
    session.add(user)
    await session.flush()
    return user


async def get_current_user(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer_scheme),
    access_token: str | None = Query(default=None),
    settings: Settings = Depends(get_settings),
    session: AsyncSession = Depends(get_session),
) -> User:
    token = credentials.credentials if credentials else access_token
    if token is None:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Authentication required")
    payload = decode_token(token, settings, expected_type="client")
    if not payload:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid or expired token")
    user = await session.scalar(select(User).where(User.id == payload.get("sub")))
    if not user or not user.is_active:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="User not found")
    return user


@router.post("/auth/register", response_model=TokenRead, status_code=status.HTTP_201_CREATED)
async def register_client(
    payload: ClientRegister,
    settings: Settings = Depends(get_settings),
    session: AsyncSession = Depends(get_session),
):
    email = normalize_email(str(payload.email))
    existing = await session.scalar(select(User).where(User.email == email))
    if existing and existing.password_hash:
        raise HTTPException(status_code=status.HTTP_409_CONFLICT, detail="Email already registered")

    if existing:
        user = existing
        user.full_name = payload.full_name
        user.city = payload.city
        user.password_hash = hash_password(payload.password)
        user.is_active = True
    else:
        user = User(
            full_name=payload.full_name,
            email=email,
            city=payload.city,
            password_hash=hash_password(payload.password),
            is_active=True,
        )
        session.add(user)

    await session.commit()
    await session.refresh(user)
    return TokenRead(access_token=create_token(user.id, "client", settings), user=user)


@router.post("/auth/login", response_model=TokenRead)
async def login_client(
    payload: ClientLogin,
    settings: Settings = Depends(get_settings),
    session: AsyncSession = Depends(get_session),
):
    user = await session.scalar(select(User).where(User.email == normalize_email(str(payload.email))))
    if not user or not verify_password(payload.password, user.password_hash):
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid email or password")
    if not user.is_active:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="User is disabled")
    return TokenRead(access_token=create_token(user.id, "client", settings), user=user)


@router.get("/auth/check-email")
async def check_email(email: str, session: AsyncSession = Depends(get_session)):
    user = await session.scalar(select(User).where(User.email == normalize_email(email)))
    return {"exists": user is not None}


@router.post("/auth/google", response_model=TokenRead, status_code=status.HTTP_200_OK)
async def google_auth(
    payload: dict,
    settings: Settings = Depends(get_settings),
    session: AsyncSession = Depends(get_session),
):
    """Authenticate via Google. Expects {id_token}, {access_token}, or {email} with {full_name}."""
    id_token = payload.get("id_token", "")
    access_token = payload.get("access_token", "")
    email = payload.get("email", "")
    full_name = payload.get("full_name", "")

    if id_token:
        try:
            info = verify_google_id_token(id_token)
        except OAuthError as e:
            raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail=str(e))
        email = normalize_email(info["email"])
        full_name = info.get("name", full_name)
    elif access_token:
        try:
            info = verify_google_access_token(access_token)
        except OAuthError as e:
            raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail=str(e))
        email = normalize_email(info["email"])
        full_name = info.get("name", full_name)
    elif email:
        # Direct email/name auth for web (Google Sign-In already verified on client)
        email = normalize_email(email)
    else:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="id_token, access_token, or email is required")

    user = await session.scalar(select(User).where(User.email == email))
    if user:
        if not user.is_active:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="User is disabled")
        if full_name and not user.full_name:
            user.full_name = full_name
    else:
        user = User(
            full_name=full_name or email.split("@")[0],
            email=email,
            is_active=True,
        )
        session.add(user)

    await session.commit()
    await session.refresh(user)
    return TokenRead(access_token=create_token(user.id, "client", settings), user=user)


@router.post("/auth/apple", response_model=TokenRead, status_code=status.HTTP_200_OK)
async def apple_auth(
    payload: dict,
    settings: Settings = Depends(get_settings),
    session: AsyncSession = Depends(get_session),
):
    """Authenticate via Apple. Expects {identity_token} — verified server-side."""
    identity_token = payload.get("identity_token", "")
    if not identity_token:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="identity_token is required")
    try:
        info = verify_apple_identity_token(identity_token)
    except OAuthError as e:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail=str(e))

    email = normalize_email(info["email"])
    full_name = payload.get("full_name", "")  # Apple sends name only on first sign-in via client

    user = await session.scalar(select(User).where(User.email == email))
    if user:
        if not user.is_active:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="User is disabled")
        if full_name and not user.full_name:
            user.full_name = full_name
    else:
        user = User(
            full_name=full_name or email.split("@")[0],
            email=email,
            is_active=True,
        )
        session.add(user)

    await session.commit()
    await session.refresh(user)
    return TokenRead(access_token=create_token(user.id, "client", settings), user=user)


@router.get("/auth/me", response_model=UserRead)
async def get_me(current_user: User = Depends(get_current_user)):
    return current_user


@router.get("/products/lookup/{sku}", response_model=ProductRead)
async def lookup_product(sku: str, session: AsyncSession = Depends(get_session)):
    product = await session.scalar(select(Product).where(Product.sku == sku))
    if not product:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Product not found")
    return product


@router.get("/products", response_model=list[ProductRead])
async def list_products(session: AsyncSession = Depends(get_session)):
    result = await session.scalars(select(Product).order_by(Product.category, Product.name))
    return list(result)


@router.post("/email-verifications", response_model=EmailVerificationRead, status_code=status.HTTP_201_CREATED)
async def create_email_verification(
    payload: EmailVerificationCreate,
    background_tasks: BackgroundTasks,
    settings: Settings = Depends(get_settings),
    session: AsyncSession = Depends(get_session),
):
    code = f"{code_random.randrange(0, 1_000_000):06d}"
    now = now_utc()
    verification = EmailVerification(
        email=normalize_email(str(payload.email)),
        code=code,
        expires_at=now + timedelta(minutes=15),
    )
    session.add(verification)
    await session.commit()
    await session.refresh(verification)

    subject, body = warranty_verification_email(verification.email, code)
    background_tasks.add_task(send_email, settings, to_email=verification.email, subject=subject, body=body)

    return EmailVerificationRead(
        id=verification.id,
        email=verification.email,
        expires_at=verification.expires_at,
        dev_code=code,
    )


@router.post("/email-verifications/confirm", response_model=EmailVerificationConfirmRead)
async def confirm_email_verification(payload: EmailVerificationConfirm, session: AsyncSession = Depends(get_session)):
    verification = await session.scalar(select(EmailVerification).where(EmailVerification.id == payload.id))
    if not verification or verification.email != normalize_email(str(payload.email)):
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Email verification not found")

    if verification.expires_at < now_utc():
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Email verification code expired")

    verification.verified_at = now_utc()
    await session.commit()

    return EmailVerificationConfirmRead(id=verification.id, email=verification.email, verified=True)


@router.post("/auth/email-code", response_model=TokenRead, status_code=status.HTTP_200_OK)
async def auth_email_code(
    payload: dict,
    settings: Settings = Depends(get_settings),
    session: AsyncSession = Depends(get_session),
):
    """Authenticate via email verification code. Expects {verification_id, email, code}."""
    verification_id = payload.get("verification_id", "")
    email = normalize_email(payload.get("email", ""))
    code = payload.get("code", "")

    if not verification_id or not email or not code:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="verification_id, email, and code are required")

    verification = await session.scalar(select(EmailVerification).where(EmailVerification.id == verification_id))
    if not verification or verification.email != email:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Email verification not found")

    if verification.expires_at < now_utc():
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Code expired")

    if verification.code != code:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid code")

    verification.verified_at = now_utc()
    await session.flush()

    full_name = payload.get("full_name", "")
    user = await session.scalar(select(User).where(User.email == email))
    if user:
        if not user.is_active:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="User is disabled")
        if full_name and not user.full_name:
            user.full_name = full_name
    else:
        user = User(
            full_name=full_name or email.split("@")[0],
            email=email,
            is_active=True,
        )
        session.add(user)

    await session.commit()
    await session.refresh(user)
    return TokenRead(access_token=create_token(user.id, "client", settings), user=user)


@router.post("/auth/reset-password", status_code=status.HTTP_200_OK)
async def reset_password(
    payload: dict,
    settings: Settings = Depends(get_settings),
    session: AsyncSession = Depends(get_session),
):
    """Reset password via email verification code. Expects {verification_id, email, code, new_password}."""
    verification_id = payload.get("verification_id", "")
    email = normalize_email(payload.get("email", ""))
    code = payload.get("code", "")
    new_password = payload.get("new_password", "")

    if not verification_id or not email or not code or not new_password:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="verification_id, email, code, and new_password are required")

    if len(new_password) < 6:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Password must be at least 6 characters")

    verification = await session.scalar(select(EmailVerification).where(EmailVerification.id == verification_id))
    if not verification or verification.email != email:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Email verification not found")

    if verification.expires_at < now_utc():
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Code expired")

    if verification.code != code:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid code")

    verification.verified_at = now_utc()
    await session.flush()

    user = await session.scalar(select(User).where(User.email == email))
    if not user:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found")
    if not user.is_active:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="User is disabled")

    user.password_hash = hash_password(new_password)
    await session.commit()
    return {"message": "Password reset successfully"}


@router.post("/warranties", response_model=WarrantyRead, status_code=status.HTTP_201_CREATED)
async def create_warranty(
    payload: WarrantyCreate,
    current_user: User = Depends(get_current_user),
    session: AsyncSession = Depends(get_session),
):
    if current_user.email is None:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Email is required")

    email_verification = await session.scalar(
        select(EmailVerification).where(EmailVerification.id == payload.email_verification_id)
    )
    if (
        not email_verification
        or email_verification.email != normalize_email(str(current_user.email))
        or email_verification.verified_at is None
    ):
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Email must be verified")

    review_file = None
    if payload.review_file_id:
        review_file = await session.scalar(select(FileAsset).where(FileAsset.id == payload.review_file_id))
        if not review_file or review_file.owner_user_id != current_user.id:
            raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Review file not found")

    product = None
    if payload.product_sku:
        product = await session.scalar(select(Product).where(Product.sku == payload.product_sku))

    warranty = WarrantyRegistration(
        user_id=current_user.id,
        product_id=product.id if product else None,
        product_name=product.name if product else payload.product_name,
        brand=product.brand if product else payload.brand,
        serial_number=payload.serial_number,
        marketplace=payload.marketplace,
        purchase_city=payload.purchase_city or 'Не указан',
        purchase_date=payload.purchase_date,
        review_file_id=review_file.id if review_file else None,
        review_screenshot_url=payload.review_screenshot_url,
        status=WarrantyStatus.submitted,
    )
    session.add(warranty)
    await session.commit()

    created = await session.scalar(
        select(WarrantyRegistration)
        .where(WarrantyRegistration.id == warranty.id)
        .options(selectinload(WarrantyRegistration.user), selectinload(WarrantyRegistration.product))
    )
    return created


@router.get("/warranties/{warranty_id}", response_model=WarrantyRead)
async def get_warranty(
    warranty_id: str,
    current_user: User = Depends(get_current_user),
    session: AsyncSession = Depends(get_session),
):
    warranty = await session.scalar(
        select(WarrantyRegistration)
        .where(WarrantyRegistration.id == warranty_id)
        .options(selectinload(WarrantyRegistration.user), selectinload(WarrantyRegistration.product))
    )
    if not warranty:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Warranty not found")
    if warranty.user_id != current_user.id:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Cannot access another user's warranty")
    return warranty


@router.get("/warranties/{warranty_id}/certificate")
async def download_warranty_certificate(
    warranty_id: str,
    current_user: User = Depends(get_current_user),
    session: AsyncSession = Depends(get_session),
):
    warranty = await session.scalar(
        select(WarrantyRegistration)
        .where(WarrantyRegistration.id == warranty_id)
        .options(selectinload(WarrantyRegistration.certificate_file))
    )
    if not warranty:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Warranty not found")
    if warranty.user_id != current_user.id:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Cannot access another user's warranty")
    if not warranty.certificate_file:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Certificate not ready")

    return Response(
        content=warranty.certificate_file.data,
        media_type=warranty.certificate_file.content_type,
        headers={"Content-Disposition": f'attachment; filename="{warranty.certificate_file.filename}"'},
    )


@router.get("/users/{user_id}/warranties", response_model=list[WarrantyRead])
async def get_user_warranties(
    user_id: str,
    current_user: User = Depends(get_current_user),
    session: AsyncSession = Depends(get_session),
):
    if current_user.id != user_id:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Cannot access another user's warranties")
    return await get_my_warranties(current_user, session)


@router.get("/me/warranties", response_model=list[WarrantyRead])
async def get_my_warranties(current_user: User = Depends(get_current_user), session: AsyncSession = Depends(get_session)):
    result = await session.scalars(
        select(WarrantyRegistration)
        .where(WarrantyRegistration.user_id == current_user.id)
        .order_by(WarrantyRegistration.created_at.desc())
        .options(selectinload(WarrantyRegistration.user), selectinload(WarrantyRegistration.product))
    )
    return list(result)


@router.patch("/warranties/{warranty_id}/status", response_model=WarrantyRead)
async def update_warranty_status(
    warranty_id: str, payload: WarrantyStatusPatch, session: AsyncSession = Depends(get_session)
):
    raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Use the admin panel to review warranties")


@router.post("/audience/leads", response_model=AudienceLeadRead, status_code=status.HTTP_201_CREATED)
async def create_audience_lead(payload: AudienceLeadCreate, session: AsyncSession = Depends(get_session)):
    lead = AudienceLead(**payload.model_dump())
    session.add(lead)
    await session.commit()
    await session.refresh(lead)
    return lead


@router.get("/audience/summary", response_model=AudienceSummaryRead)
async def get_audience_summary(session: AsyncSession = Depends(get_session)):
    users = await session.scalar(select(func.count()).select_from(User))
    warranties = await session.scalar(select(func.count()).select_from(WarrantyRegistration))
    audience_leads = await session.scalar(select(func.count()).select_from(AudienceLead))
    approved_warranties = await session.scalar(
        select(func.count()).select_from(WarrantyRegistration).where(WarrantyRegistration.status == WarrantyStatus.approved)
    )
    pending_warranties = await session.scalar(
        select(func.count())
        .select_from(WarrantyRegistration)
        .where(WarrantyRegistration.status.in_([WarrantyStatus.submitted, WarrantyStatus.review]))
    )
    interest_rows = await session.execute(
        select(AudienceLead.interest, func.count(AudienceLead.id))
        .where(AudienceLead.interest.is_not(None))
        .group_by(AudienceLead.interest)
        .order_by(func.count(AudienceLead.id).desc())
    )
    return AudienceSummaryRead(
        users=users or 0,
        warranties=warranties or 0,
        audience_leads=audience_leads or 0,
        approved_warranties=approved_warranties or 0,
        pending_warranties=pending_warranties or 0,
        interests={interest: count for interest, count in interest_rows if interest},
    )


@router.post("/uploads", response_model=UploadRead)
async def upload_file(
    file: UploadFile = File(...),
    current_user: User = Depends(get_current_user),
    session: AsyncSession = Depends(get_session),
):
    if file.content_type not in {"image/png", "image/jpeg", "image/webp"}:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Unsupported file type")

    data = await file.read()
    if len(data) > 10 * 1024 * 1024:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="File is too large")

    asset = FileAsset(
        owner_user_id=current_user.id,
        filename=file.filename or "review-image",
        content_type=file.content_type or "application/octet-stream",
        size=len(data),
        data=data,
    )
    session.add(asset)
    await session.commit()
    await session.refresh(asset)
    return UploadRead(
        file_id=asset.id,
        filename=asset.filename,
        content_type=asset.content_type,
        size=asset.size,
        download_url=f"/api/v1/files/{asset.id}",
    )


@router.get("/files/{file_id}")
async def download_file(
    file_id: str,
    current_user: User = Depends(get_current_user),
    session: AsyncSession = Depends(get_session),
):
    asset = await session.scalar(select(FileAsset).where(FileAsset.id == file_id))
    if not asset:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="File not found")

    if asset.owner_user_id != current_user.id:
        is_related = await session.scalar(
            select(WarrantyRegistration.id)
            .where(WarrantyRegistration.user_id == current_user.id)
            .where(
                (WarrantyRegistration.review_file_id == file_id)
                | (WarrantyRegistration.certificate_file_id == file_id)
            )
        )
        if not is_related:
            raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Cannot access this file")

    return Response(
        content=asset.data,
        media_type=asset.content_type,
        headers={"Content-Disposition": f'attachment; filename="{asset.filename}"'},
    )


@router.get("/wb/categories")
async def get_all_wb_categories(session: AsyncSession = Depends(get_session)):
    stores = (await session.scalars(select(WbStore).where(WbStore.is_active == True))).all()
    if not stores:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="No active WB stores")

    import httpx
    all_categories: set[str] = set()
    async with httpx.AsyncClient(timeout=30) as client:
        for store in stores:
            headers = {"Authorization": store.api_token, "Content-Type": "application/json"}
            try:
                resp = await client.post(
                    "https://content-api.wildberries.ru/content/v2/get/cards/list",
                    headers=headers,
                    json={
                        "settings": {
                            "sort": {"ascending": True},
                            "cursor": {"limit": 100},
                            "filter": {"withPhoto": -1},
                        }
                    },
                )
                if resp.status_code == 200:
                    data = resp.json()
                    cards = data.get("cards", []) if isinstance(data, dict) else []
                    for card in cards:
                        subject = card.get("subjectName", "").strip()
                        if subject:
                            all_categories.add(subject)
            except:
                pass

    if not all_categories:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="No categories found in any store")
    return sorted(all_categories)
