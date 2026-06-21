from datetime import date, datetime

from pydantic import BaseModel, EmailStr, Field

from app.models import LeadSource, WarrantyStatus


class UserCreate(BaseModel):
    full_name: str = Field(min_length=2, max_length=160)
    email: EmailStr
    city: str | None = Field(default=None, max_length=120)


class UserRead(UserCreate):
    id: str
    is_active: bool = True
    created_at: datetime

    model_config = {"from_attributes": True}


class ClientRegister(BaseModel):
    full_name: str = Field(min_length=2, max_length=160)
    email: EmailStr
    city: str | None = Field(default=None, max_length=120)
    password: str = Field(min_length=8, max_length=120)


class ClientLogin(BaseModel):
    email: EmailStr
    password: str = Field(min_length=1, max_length=120)


class TokenRead(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user: UserRead


class ProductRead(BaseModel):
    id: str
    sku: str
    brand: str
    name: str
    category: str
    warranty_months: int
    image_url: str | None

    model_config = {"from_attributes": True}


class WarrantyCreate(BaseModel):
    email_verification_id: str = Field(min_length=10, max_length=80)
    product_sku: str | None = Field(default=None, max_length=80)
    product_name: str = Field(min_length=2, max_length=180)
    brand: str | None = Field(default=None, max_length=80)
    serial_number: str = Field(min_length=2, max_length=120)
    marketplace: str = Field(min_length=2, max_length=80)
    purchase_city: str | None = Field(default=None, max_length=120)
    purchase_date: date
    review_file_id: str | None = Field(default=None, max_length=80)
    review_screenshot_url: str | None = None


class WarrantyRead(BaseModel):
    id: str
    user: UserRead
    product: ProductRead | None
    product_name: str
    brand: str | None
    serial_number: str
    marketplace: str
    purchase_city: str
    purchase_date: date
    review_file_id: str | None
    review_screenshot_url: str | None
    status: WarrantyStatus
    bonus_points: int
    note: str | None
    warranty_number: str | None
    approved_at: datetime | None
    expires_at: date | None
    rejection_reason: str | None
    certificate_file_id: str | None
    created_at: datetime

    model_config = {"from_attributes": True}


class WarrantyStatusPatch(BaseModel):
    status: WarrantyStatus
    note: str | None = None


class AudienceLeadCreate(BaseModel):
    full_name: str = Field(min_length=2, max_length=160)
    email: EmailStr | None = None
    source: LeadSource = LeadSource.waitlist
    interest: str | None = Field(default=None, max_length=180)


class AudienceLeadRead(AudienceLeadCreate):
    id: str
    created_at: datetime

    model_config = {"from_attributes": True}


class UploadRead(BaseModel):
    file_id: str
    filename: str
    content_type: str
    size: int
    download_url: str


class AudienceSummaryRead(BaseModel):
    users: int
    warranties: int
    audience_leads: int
    approved_warranties: int
    pending_warranties: int
    interests: dict[str, int]


class EmailVerificationCreate(BaseModel):
    email: EmailStr


class EmailVerificationRead(BaseModel):
    id: str
    email: EmailStr
    expires_at: datetime
    dev_code: str | None = None


class EmailVerificationConfirm(BaseModel):
    id: str = Field(min_length=10, max_length=80)
    email: EmailStr
    code: str = Field(min_length=4, max_length=12)


class EmailVerificationConfirmRead(BaseModel):
    id: str
    email: EmailStr
    verified: bool
