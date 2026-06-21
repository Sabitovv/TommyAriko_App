from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.staticfiles import StaticFiles

from app.admin import bootstrap_admin_user, router as admin_router
from app.api import router
from app.core.config import get_settings
from app.db.session import AsyncSessionLocal

settings = get_settings()

app = FastAPI(title=settings.app_name, version="0.1.0")
app.add_middleware(
    CORSMiddleware,
    allow_origins=settings.cors_origin_list,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

settings.upload_dir.mkdir(parents=True, exist_ok=True)
app.mount("/static/uploads", StaticFiles(directory=settings.upload_dir), name="uploads")
app.include_router(admin_router)
app.include_router(router)


@app.on_event("startup")
async def on_startup() -> None:
    async with AsyncSessionLocal() as session:
        await bootstrap_admin_user(session, settings)


@app.get("/health")
async def health() -> dict[str, str]:
    return {"status": "ok", "service": "tommy-ariko-warranty"}
