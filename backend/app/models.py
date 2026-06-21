from __future__ import annotations

import enum
import uuid
from datetime import date, datetime

from sqlalchemy import Boolean, Date, DateTime, Enum, ForeignKey, Integer, LargeBinary, String, Text, func
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column, relationship


class Base(DeclarativeBase):
    pass


class WarrantyStatus(str, enum.Enum):
    draft = "draft"
    submitted = "submitted"
    review = "review"
    approved = "approved"
    rejected = "rejected"


class LeadSource(str, enum.Enum):
    warranty = "warranty"
    waitlist = "waitlist"
    referral = "referral"


def uuid_str() -> str:
    return str(uuid.uuid4())


class User(Base):
    __tablename__ = "users"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=uuid_str)
    full_name: Mapped[str] = mapped_column(String(160))
    email: Mapped[str] = mapped_column(String(180), unique=True, index=True)
    city: Mapped[str | None] = mapped_column(String(120))
    password_hash: Mapped[str | None] = mapped_column(String(255))
    is_active: Mapped[bool] = mapped_column(Boolean, default=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())

    warranties: Mapped[list["WarrantyRegistration"]] = relationship(back_populates="user")
    files: Mapped[list["FileAsset"]] = relationship(back_populates="owner")


class AdminUser(Base):
    __tablename__ = "admin_users"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=uuid_str)
    username: Mapped[str] = mapped_column(String(80), unique=True, index=True)
    password_hash: Mapped[str] = mapped_column(String(255))
    is_active: Mapped[bool] = mapped_column(Boolean, default=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())

    reviewed_warranties: Mapped[list["WarrantyRegistration"]] = relationship(back_populates="reviewed_by")
    audit_events: Mapped[list["WarrantyAuditEvent"]] = relationship(back_populates="admin")


class FileAsset(Base):
    __tablename__ = "file_assets"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=uuid_str)
    owner_user_id: Mapped[str | None] = mapped_column(ForeignKey("users.id"), nullable=True, index=True)
    filename: Mapped[str] = mapped_column(String(240))
    content_type: Mapped[str] = mapped_column(String(120))
    size: Mapped[int] = mapped_column(Integer)
    data: Mapped[bytes] = mapped_column(LargeBinary)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())

    owner: Mapped[User | None] = relationship(back_populates="files")


class Product(Base):
    __tablename__ = "products"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=uuid_str)
    sku: Mapped[str] = mapped_column(String(80), unique=True, index=True)
    brand: Mapped[str] = mapped_column(String(80))
    name: Mapped[str] = mapped_column(String(180))
    category: Mapped[str] = mapped_column(String(120))
    warranty_months: Mapped[int] = mapped_column(Integer, default=12)
    image_url: Mapped[str | None] = mapped_column(Text)

    warranties: Mapped[list["WarrantyRegistration"]] = relationship(back_populates="product")


class WarrantyRegistration(Base):
    __tablename__ = "warranty_registrations"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=uuid_str)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id"), index=True)
    product_id: Mapped[str | None] = mapped_column(ForeignKey("products.id"), nullable=True)
    product_name: Mapped[str] = mapped_column(String(180))
    brand: Mapped[str | None] = mapped_column(String(80))
    serial_number: Mapped[str] = mapped_column(String(120), index=True)
    marketplace: Mapped[str] = mapped_column(String(80))
    purchase_city: Mapped[str] = mapped_column(String(120))
    purchase_date: Mapped[date] = mapped_column(Date)
    receipt_url: Mapped[str | None] = mapped_column(Text)
    review_screenshot_url: Mapped[str | None] = mapped_column(Text)
    review_file_id: Mapped[str | None] = mapped_column(ForeignKey("file_assets.id"), nullable=True)
    status: Mapped[WarrantyStatus] = mapped_column(
        Enum(WarrantyStatus, native_enum=False), default=WarrantyStatus.submitted, index=True
    )
    bonus_points: Mapped[int] = mapped_column(Integer, default=1000)
    note: Mapped[str | None] = mapped_column(Text)
    warranty_number: Mapped[str | None] = mapped_column(String(40), unique=True, index=True)
    approved_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    expires_at: Mapped[date | None] = mapped_column(Date)
    reviewed_by_admin_id: Mapped[str | None] = mapped_column(ForeignKey("admin_users.id"), nullable=True)
    rejection_reason: Mapped[str | None] = mapped_column(Text)
    certificate_file_id: Mapped[str | None] = mapped_column(ForeignKey("file_assets.id"), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())

    user: Mapped[User] = relationship(back_populates="warranties")
    product: Mapped[Product | None] = relationship(back_populates="warranties")
    review_file: Mapped[FileAsset | None] = relationship(foreign_keys=[review_file_id])
    certificate_file: Mapped[FileAsset | None] = relationship(foreign_keys=[certificate_file_id])
    reviewed_by: Mapped[AdminUser | None] = relationship(back_populates="reviewed_warranties")
    audit_events: Mapped[list["WarrantyAuditEvent"]] = relationship(back_populates="warranty")


class WarrantyAuditEvent(Base):
    __tablename__ = "warranty_audit_events"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=uuid_str)
    warranty_id: Mapped[str] = mapped_column(ForeignKey("warranty_registrations.id"), index=True)
    admin_user_id: Mapped[str | None] = mapped_column(ForeignKey("admin_users.id"), nullable=True, index=True)
    from_status: Mapped[str | None] = mapped_column(String(40))
    to_status: Mapped[str] = mapped_column(String(40))
    note: Mapped[str | None] = mapped_column(Text)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())

    warranty: Mapped[WarrantyRegistration] = relationship(back_populates="audit_events")
    admin: Mapped[AdminUser | None] = relationship(back_populates="audit_events")


class AudienceLead(Base):
    __tablename__ = "audience_leads"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=uuid_str)
    full_name: Mapped[str] = mapped_column(String(160))
    email: Mapped[str | None] = mapped_column(String(180))
    source: Mapped[LeadSource] = mapped_column(Enum(LeadSource, native_enum=False), default=LeadSource.warranty)
    interest: Mapped[str | None] = mapped_column(String(180))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class WbStore(Base):
    __tablename__ = "wb_stores"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=uuid_str)
    name: Mapped[str] = mapped_column(String(120))
    api_token: Mapped[str] = mapped_column(String(500))
    is_active: Mapped[bool] = mapped_column(Boolean, default=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class EmailVerification(Base):
    __tablename__ = "email_verifications"

    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=uuid_str)
    email: Mapped[str] = mapped_column(String(180), index=True)
    code: Mapped[str] = mapped_column(String(12))
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), index=True)
    verified_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
