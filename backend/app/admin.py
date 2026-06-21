from __future__ import annotations

from datetime import UTC, date, datetime

from fastapi import APIRouter, BackgroundTasks, Depends, Form, HTTPException, Query, Request, Response, status
from fastapi.responses import HTMLResponse, RedirectResponse
from fastapi.templating import Jinja2Templates
from sqlalchemy import func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.core.config import Settings, get_settings
from app.emailer import send_email, warranty_decision_email
from app.db.session import get_session
from app.models import AdminUser, FileAsset, User, WarrantyAuditEvent, WarrantyRegistration, WarrantyStatus, WbStore
from app.pdf import generate_warranty_pdf
from app.security import create_token, decode_token, hash_password, verify_password

router = APIRouter(prefix="/admin", tags=["admin"])
templates = Jinja2Templates(directory="app/templates")
ADMIN_COOKIE = "admin_session"


async def bootstrap_admin_user(session: AsyncSession, settings: Settings) -> None:
    existing = await session.scalar(select(AdminUser).where(AdminUser.username == settings.admin_username))
    if existing:
        return
    session.add(
        AdminUser(
            username=settings.admin_username,
            password_hash=hash_password(settings.admin_password),
            is_active=True,
        )
    )
    await session.commit()


async def get_current_admin(
    request: Request,
    settings: Settings = Depends(get_settings),
    session: AsyncSession = Depends(get_session),
) -> AdminUser:
    token = request.cookies.get(ADMIN_COOKIE)
    if not token:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Admin login required")
    payload = decode_token(token, settings, expected_type="admin")
    if not payload:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Invalid admin session")
    admin = await session.scalar(select(AdminUser).where(AdminUser.id == payload.get("sub")))
    if not admin or not admin.is_active:
        raise HTTPException(status_code=status.HTTP_401_UNAUTHORIZED, detail="Admin not found")
    return admin


async def get_warranty_or_404(session: AsyncSession, warranty_id: str) -> WarrantyRegistration:
    warranty = await session.scalar(
        select(WarrantyRegistration)
        .where(WarrantyRegistration.id == warranty_id)
        .options(
            selectinload(WarrantyRegistration.user),
            selectinload(WarrantyRegistration.product),
            selectinload(WarrantyRegistration.review_file),
            selectinload(WarrantyRegistration.certificate_file),
            selectinload(WarrantyRegistration.audit_events).selectinload(WarrantyAuditEvent.admin),
        )
    )
    if not warranty:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Warranty not found")
    return warranty


def add_months(value: date, months: int) -> date:
    month = value.month - 1 + months
    year = value.year + month // 12
    month = month % 12 + 1
    day = min(value.day, [31, 29 if year % 4 == 0 and (year % 100 != 0 or year % 400 == 0) else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][month - 1])
    return date(year, month, day)


def warranty_number_for(warranty: WarrantyRegistration) -> str:
    return f"TA-{datetime.now(UTC).year}-{warranty.id[:8].upper()}"


@router.get("/login")
async def admin_login_page(request: Request):
    return templates.TemplateResponse("admin_login.html", {"request": request, "error": None})


@router.post("/login")
async def admin_login(
    request: Request,
    username: str = Form(...),
    password: str = Form(...),
    settings: Settings = Depends(get_settings),
    session: AsyncSession = Depends(get_session),
):
    admin = await session.scalar(select(AdminUser).where(AdminUser.username == username.strip()))
    if not admin or not admin.is_active or not verify_password(password, admin.password_hash):
        return templates.TemplateResponse(
            "admin_login.html",
            {"request": request, "error": "Неверный логин или пароль"},
            status_code=status.HTTP_401_UNAUTHORIZED,
        )

    response = RedirectResponse(url="/admin", status_code=status.HTTP_303_SEE_OTHER)
    response.set_cookie(
        ADMIN_COOKIE,
        create_token(admin.id, "admin", settings),
        httponly=True,
        samesite="lax",
        max_age=settings.access_token_expire_minutes * 60,
    )
    return response


@router.get("/logout")
async def admin_logout():
    response = RedirectResponse(url="/admin/login", status_code=status.HTTP_303_SEE_OTHER)
    response.delete_cookie(ADMIN_COOKIE)
    return response


@router.get("")
async def admin_index(
    request: Request,
    status_filter: str = Query(default="pending", alias="status"),
    q: str = Query(default=""),
    admin: AdminUser = Depends(get_current_admin),
    session: AsyncSession = Depends(get_session),
):
    filters = {
        "pending": [WarrantyStatus.submitted, WarrantyStatus.review],
        "approved": [WarrantyStatus.approved],
        "rejected": [WarrantyStatus.rejected],
        "all": [],
    }
    active_filter = status_filter if status_filter in filters else "pending"
    search = q.strip()

    query = (
        select(WarrantyRegistration)
        .options(selectinload(WarrantyRegistration.user), selectinload(WarrantyRegistration.product))
        .join(WarrantyRegistration.user)
        .order_by(WarrantyRegistration.created_at.desc())
    )
    if filters[active_filter]:
        query = query.where(WarrantyRegistration.status.in_(filters[active_filter]))
    if search:
        pattern = f"%{search}%"
        query = query.where(
            or_(
                User.full_name.ilike(pattern),
                User.email.ilike(pattern),
                WarrantyRegistration.product_name.ilike(pattern),
                WarrantyRegistration.serial_number.ilike(pattern),
                WarrantyRegistration.marketplace.ilike(pattern),
                WarrantyRegistration.warranty_number.ilike(pattern),
                WarrantyRegistration.purchase_city.ilike(pattern),
            )
        )

    warranties = list(await session.scalars(query))
    counts = {
        "pending": await session.scalar(
            select(func.count())
            .select_from(WarrantyRegistration)
            .where(WarrantyRegistration.status.in_([WarrantyStatus.submitted, WarrantyStatus.review]))
        )
        or 0,
        "approved": await session.scalar(
            select(func.count()).select_from(WarrantyRegistration).where(WarrantyRegistration.status == WarrantyStatus.approved)
        )
        or 0,
        "rejected": await session.scalar(
            select(func.count()).select_from(WarrantyRegistration).where(WarrantyRegistration.status == WarrantyStatus.rejected)
        )
        or 0,
        "all": await session.scalar(select(func.count()).select_from(WarrantyRegistration)) or 0,
    }
    return templates.TemplateResponse(
        "admin_index.html",
        {
            "request": request,
            "admin": admin,
            "warranties": warranties,
            "active_filter": active_filter,
            "search": search,
            "counts": counts,
            "filters": [
                ("pending", "Новые"),
                ("approved", "Одобрены"),
                ("rejected", "Отказаны"),
                ("all", "Все"),
            ],
        },
    )


@router.get("/warranties/{warranty_id}")
async def admin_warranty_detail(
    request: Request,
    warranty_id: str,
    admin: AdminUser = Depends(get_current_admin),
    session: AsyncSession = Depends(get_session),
):
    warranty = await get_warranty_or_404(session, warranty_id)
    return templates.TemplateResponse("admin_detail.html", {"request": request, "admin": admin, "warranty": warranty})


@router.get("/files/{file_id}")
async def admin_download_file(
    file_id: str,
    _: AdminUser = Depends(get_current_admin),
    session: AsyncSession = Depends(get_session),
):
    asset = await session.scalar(select(FileAsset).where(FileAsset.id == file_id))
    if not asset:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="File not found")
    return Response(
        content=asset.data,
        media_type=asset.content_type,
        headers={"Content-Disposition": f'inline; filename="{asset.filename}"'},
    )


@router.post("/warranties/{warranty_id}/approve")
async def approve_warranty(
    warranty_id: str,
    background_tasks: BackgroundTasks,
    note: str = Form(default=""),
    admin: AdminUser = Depends(get_current_admin),
    settings: Settings = Depends(get_settings),
    session: AsyncSession = Depends(get_session),
):
    warranty = await get_warranty_or_404(session, warranty_id)
    previous_status = warranty.status.value
    warranty.status = WarrantyStatus.approved
    warranty.note = note.strip() or "Гарантия одобрена администратором."
    warranty.rejection_reason = None
    warranty.reviewed_by_admin_id = admin.id
    warranty.approved_at = datetime.now(UTC)
    warranty.warranty_number = warranty.warranty_number or warranty_number_for(warranty)
    months = warranty.product.warranty_months if warranty.product else settings.default_warranty_months
    warranty.expires_at = add_months(warranty.approved_at.date(), months)

    pdf = generate_warranty_pdf(
        warranty_number=warranty.warranty_number,
        customer_name=warranty.user.full_name,
        email=warranty.user.email,
        product_name=warranty.product_name,
        serial_number=warranty.serial_number,
        marketplace=warranty.marketplace,
        purchase_date=warranty.purchase_date,
        approved_date=warranty.approved_at.date(),
        expires_at=warranty.expires_at,
    )
    certificate = FileAsset(
        owner_user_id=warranty.user_id,
        filename=f"{warranty.warranty_number}.pdf",
        content_type="application/pdf",
        size=len(pdf),
        data=pdf,
    )
    session.add(certificate)
    await session.flush()
    warranty.certificate_file_id = certificate.id
    session.add(
        WarrantyAuditEvent(
            warranty_id=warranty.id,
            admin_user_id=admin.id,
            from_status=previous_status,
            to_status=WarrantyStatus.approved.value,
            note=warranty.note,
        )
    )
    await session.commit()
    if warranty.user.email:
        subject, body = warranty_decision_email(
            to_email=warranty.user.email,
            approved=True,
            warranty_number=warranty.warranty_number,
            note=warranty.note,
        )
        background_tasks.add_task(send_email, settings, to_email=warranty.user.email, subject=subject, body=body)
    return RedirectResponse(url=f"/admin/warranties/{warranty_id}", status_code=status.HTTP_303_SEE_OTHER)


@router.post("/warranties/{warranty_id}/reject")
async def reject_warranty(
    warranty_id: str,
    background_tasks: BackgroundTasks,
    note: str = Form(default=""),
    admin: AdminUser = Depends(get_current_admin),
    settings: Settings = Depends(get_settings),
    session: AsyncSession = Depends(get_session),
):
    warranty = await get_warranty_or_404(session, warranty_id)
    previous_status = warranty.status.value
    reason = note.strip() or "Заявка отклонена администратором."
    warranty.status = WarrantyStatus.rejected
    warranty.note = reason
    warranty.rejection_reason = reason
    warranty.reviewed_by_admin_id = admin.id
    session.add(
        WarrantyAuditEvent(
            warranty_id=warranty.id,
            admin_user_id=admin.id,
            from_status=previous_status,
            to_status=WarrantyStatus.rejected.value,
            note=reason,
        )
    )
    await session.commit()
    if warranty.user.email:
        subject, body = warranty_decision_email(
            to_email=warranty.user.email,
            approved=False,
            warranty_number=warranty.warranty_number,
            note=reason,
        )
        background_tasks.add_task(send_email, settings, to_email=warranty.user.email, subject=subject, body=body)
    return RedirectResponse(url=f"/admin/warranties/{warranty_id}", status_code=status.HTTP_303_SEE_OTHER)


@router.get("/stores", response_class=HTMLResponse)
async def admin_stores_list(
    request: Request,
    admin: AdminUser = Depends(get_current_admin),
    session: AsyncSession = Depends(get_session),
):
    stores = (await session.scalars(select(WbStore).order_by(WbStore.created_at.desc()))).all()
    return templates.TemplateResponse("admin_stores.html", {"request": request, "admin": admin, "stores": stores})


@router.post("/stores/add", response_class=RedirectResponse)
async def admin_stores_add(
    request: Request,
    name: str = Form(...),
    api_token: str = Form(...),
    admin: AdminUser = Depends(get_current_admin),
    session: AsyncSession = Depends(get_session),
):
    store = WbStore(name=name.strip(), api_token=api_token.strip(), is_active=True)
    session.add(store)
    await session.commit()
    return RedirectResponse(url="/admin/stores", status_code=status.HTTP_303_SEE_OTHER)


@router.post("/stores/{store_id}/delete", response_class=RedirectResponse)
async def admin_stores_delete(
    store_id: str,
    admin: AdminUser = Depends(get_current_admin),
    session: AsyncSession = Depends(get_session),
):
    store = await session.scalar(select(WbStore).where(WbStore.id == store_id))
    if store:
        await session.delete(store)
        await session.commit()
    return RedirectResponse(url="/admin/stores", status_code=status.HTTP_303_SEE_OTHER)
