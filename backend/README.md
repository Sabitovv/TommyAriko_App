# Tommy Ariko Warranty Backend

FastAPI + PostgreSQL API for the first audience-building product: warranty activation for tools and equipment.

## Run with Docker

```bash
./scripts/run_backend.sh
```

If Docker DNS cannot resolve `auth.docker.io`, avoid `docker compose up --build`
and run:

```bash
docker compose build --pull=false api
docker compose up -d --no-build
```

API:

- `GET http://localhost:8000/health`
- `GET http://localhost:8000/docs`

## Main Endpoints

- `POST /api/v1/auth/register` - client registration by phone and password
- `POST /api/v1/auth/login` - client login, returns JWT bearer token
- `GET /api/v1/auth/me` - current client account
- `POST /api/v1/warranties` - register a warranty for the current client
- `GET /api/v1/warranties/{warranty_id}/certificate` - protected PDF certificate download
- `GET /api/v1/me/warranties` - current client warranty list
- `GET /api/v1/files/{file_id}` - protected file/PDF download
- `GET /admin/login` - admin login page
- `GET /admin` - protected warranty review panel with session cookie
- `GET /api/v1/products/lookup/{sku}` - category/article lookup by SKU-like code
- `POST /api/v1/uploads` - upload review screenshot into PostgreSQL `file_assets`
- `POST /api/v1/audience/leads` - collect pre-marketplace audience interest

Docker runs `alembic upgrade head` before starting API. The app no longer relies
on `Base.metadata.create_all` as the production schema mechanism. The first
admin is bootstrapped from `ADMIN_USERNAME` / `ADMIN_PASSWORD` into the database.

The data model keeps warranty users, admin review history, binary files, PDF
certificates, and leads separate from future marketplace commerce, so the
project can grow into orders, seller stores, and catalog later.
