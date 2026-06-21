# Tommy Ariko Warranty MVP

This repository starts Tommy Ariko as a warranty activation mobile app before it grows into a full tools and construction marketplace.

The design direction follows the provided ARIKO marketplace screens with a Burgundy premium palette, white cards, soft shadows, large CTA buttons, rounded inputs, and bottom navigation.

## Product Scope

The first product is not ecommerce checkout. It is an audience-building warranty app:

- activate warranty for tools and equipment
- collect customer contact data
- collect purchase channel, city, verified email, review screenshot, category/article
- show digital warranty status
- reward users with bonuses
- prepare users for the future marketplace catalog

The reference site `strana-instrumentov.ru` uses a warranty form with fields for name, email, phone, marketplace, city, review screenshot, and consent. This app turns that flow into a richer mobile experience with email verification.

## Stack

- Backend: FastAPI
- Database: PostgreSQL
- Mobile: Flutter

## Backend

```bash
./scripts/run_backend.sh
```

If Docker DNS fails on Fedora with `auth.docker.io ... server misbehaving`, do
not use `docker compose up --build -d`. Use the script above, or run:

```bash
docker compose build --pull=false api
docker compose up -d --no-build
```

Then open:

- API health: `http://localhost:8000/health`
- Swagger: `http://localhost:8000/docs`
- Admin panel: `http://localhost:8000/admin`
- PostgreSQL host port: `55432` mapped to container `5432`

Default local admin credentials are configured in `backend/.env.example` and
are bootstrapped into the database on startup:

- username: `admin`
- password: `tommy-admin`

Main endpoints:

- `POST /api/v1/auth/register`
- `POST /api/v1/auth/login`
- `GET /api/v1/auth/me`
- `POST /api/v1/warranties`
- `GET /api/v1/warranties/{warranty_id}/certificate`
- `GET /api/v1/me/warranties`
- `GET /api/v1/files/{file_id}`
- `POST /api/v1/email-verifications`
- `POST /api/v1/email-verifications/confirm`
- `GET /api/v1/products`
- `GET /api/v1/products/lookup/{sku}`
- `POST /api/v1/uploads`
- `POST /api/v1/audience/leads`
- `GET /api/v1/audience/summary`

Admin pages:

- `GET /admin/login`
- `GET /admin/logout`
- `GET /admin`
- `GET /admin/warranties/{warranty_id}`
- `POST /admin/warranties/{warranty_id}/approve`
- `POST /admin/warranties/{warranty_id}/reject`

Docker runs Alembic migrations before the API starts. New uploads are stored in
PostgreSQL as `file_assets`; approved warranties receive a generated PDF
certificate stored in the same table.

## Mobile

Flutter SDK is required on the machine for native Android/iOS development. On Fedora,
`apt-get` is not available; use `dnf` if you install Flutter locally.

Fast preview without local Flutter:

```bash
./scripts/run_backend.sh
./scripts/run_mobile_web.sh
```

Then open `http://localhost:8080`.

If `8080` is busy, the script automatically uses the next free port and prints
the exact URL. To stop old Flutter web previews:

```bash
./scripts/stop_mobile_web.sh
```

Run Flutter commands through Docker:

```bash
./flutterw doctor -v
./flutterw pub get
./flutterw analyze
./flutterw test
```

If you are inside `mobile/`, use `./flutterw ...` from that folder. Do not run
plain `flutter ...` until Flutter is installed locally and added to `PATH`.

Local Flutter on Fedora:

```bash
sudo dnf install -y curl git unzip xz zip mesa-libGLU
```

Then install Flutter SDK and Android Studio, add Flutter's `bin` directory to
`PATH`, and run `flutter doctor`.

```bash
cd mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

The current Flutter app includes:

- splash and onboarding
- client registration/login by phone and password
- warranty-first home screen
- warranty activation form
- warranty status/success screen
- current-user warranty list with admin notes and PDF action
- bonus/waitlist screen
- profile/support entry points

For iOS simulator or desktop use `--dart-define=API_BASE_URL=http://localhost:8000`.

## Smoke Test

With Docker services running:

```bash
bash scripts/smoke_backend.sh
```

## Design Assets

The PNG files in the repository root are treated as visual reference for the future marketplace:

- `Splash & Onboarding.png`
- `Authentication Screens.png`
- `Home Screen.png`
- `Catalog & Search Screens.png`
# TommyAriko_App
