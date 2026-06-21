from functools import lru_cache
from pathlib import Path

from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    app_name: str = "Tommy Ariko Warranty API"
    database_url: str = Field(
        default="postgresql+asyncpg://tommy:tommy@localhost:5432/tommy_ariko",
        alias="DATABASE_URL",
    )
    cors_origins: str = Field(default="*", alias="CORS_ORIGINS")
    upload_dir: Path = Field(default=Path("storage/uploads"), alias="UPLOAD_DIR")
    admin_username: str = Field(default="admin", alias="ADMIN_USERNAME")
    admin_password: str = Field(default="tommy-admin", alias="ADMIN_PASSWORD")
    jwt_secret: str = Field(default="change-this-secret-before-production", alias="JWT_SECRET")
    access_token_expire_minutes: int = Field(default=60 * 24 * 30, alias="ACCESS_TOKEN_EXPIRE_MINUTES")
    default_warranty_months: int = Field(default=12, alias="DEFAULT_WARRANTY_MONTHS")
    smtp_host: str | None = Field(default=None, alias="SMTP_HOST")
    smtp_port: int = Field(default=587, alias="SMTP_PORT")
    smtp_username: str | None = Field(default=None, alias="SMTP_USERNAME")
    smtp_password: str | None = Field(default=None, alias="SMTP_PASSWORD")
    smtp_from_email: str | None = Field(default=None, alias="SMTP_FROM_EMAIL")
    smtp_use_tls: bool = Field(default=True, alias="SMTP_USE_TLS")
    google_client_id: str = Field(default="", alias="GOOGLE_CLIENT_ID")
    apple_bundle_id: str = Field(default="", alias="APPLE_BUNDLE_ID")

    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    @property
    def cors_origin_list(self) -> list[str]:
        if self.cors_origins.strip() == "*":
            return ["*"]
        return [origin.strip() for origin in self.cors_origins.split(",") if origin.strip()]


@lru_cache
def get_settings() -> Settings:
    return Settings()
