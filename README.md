# Beedget — Kişisel Ekonomi Asistanı

Arayüz Türkçe. Para birimi TRY (₺). Varsayılan tema karanlık altın.

## Gereksinimler

- Python 3.12
- Flutter (stable, Dart 3)
- Docker Desktop (Postgres 16)
- Firebase projesi (e-posta/şifre kimliği) — Faz 1’de zorunlu

## Firebase kurulum adımları

1. [Firebase Console](https://console.firebase.google.com/) içinde bir proje oluştur.
2. Authentication → Sign-in method → E-posta/Şifre’yi aç.
3. Android uygulaması ekle (`applicationId`: `com.beedget.app`) ve `google-services.json` dosyasını `mobile/android/app/` altına koy.
4. iOS için `GoogleService-Info.plist` → `mobile/ios/Runner/`.
5. Project settings → Service accounts → yeni özel anahtar indir; `backend/firebase-service-account.json` olarak kaydet (git’e eklenmez).
6. Flutter’da `flutterfire configure` ile `lib/firebase_options.dart` üret (şimdilik iskelet dosya var).

## Backend

```powershell
cd backend
copy .env.example .env
python -m venv .venv
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
docker compose up -d db
alembic upgrade head
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

Sağlık kontrolü: `GET http://127.0.0.1:8000/health`

Seed (Faz 1+): `python -m app.seed`

Test: `pytest`

## Mobil

```powershell
cd mobile
flutter pub get
flutter analyze
flutter run
```

API tabanı: `API_BASE_URL` (varsayılan `http://10.0.2.2:8000/api/v1` emülatör için).

## Faz 0 kapsamı

Repo iskeleti, Postgres, FastAPI `/health`, Alembic, Flutter kabuğu, 5 tema token’ı, `go_router`, Dio + token interceptor.
