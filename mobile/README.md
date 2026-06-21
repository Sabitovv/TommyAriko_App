# Tommy Ariko Warranty Mobile

Flutter source for the warranty-first audience app.

## Setup

This workspace contains Flutter source files and generated Android/iOS platform
folders.

If Flutter is not installed locally, run it through Docker from the repository
root or from this `mobile/` folder:

```bash
./flutterw doctor -v
./flutterw pub get
./flutterw analyze
./flutterw test
```

Plain `flutter ...` works only after installing Flutter locally and adding it to
`PATH`.

Fast browser preview from the repository root:

```bash
docker compose up --build -d
./scripts/run_mobile_web.sh
```

Then open `http://localhost:8080`.

If that port is busy, the script prints the next free URL. Stop old previews
from the repository root with:

```bash
./scripts/stop_mobile_web.sh
```

If platform folders are missing on your machine, run this after installing Flutter:

```bash
cd mobile
flutter create .
flutter pub get
```

## Run

Android emulator:

```bash
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

iOS simulator or desktop:

```bash
flutter run --dart-define=API_BASE_URL=http://localhost:8000
```

The warranty activation form sends `POST /api/v1/warranties` to the FastAPI backend.
