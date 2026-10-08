# Beedget — Kişisel Ekonomi Asistanı

Arayüz Türkçe. Para birimi TRY (₺). Varsayılan tema karanlık altın.

## Gereksinimler

- Python 3.12
- Flutter stable (bu makinede `C:\Users\bertu\dev\flutter`, PATH'e ekli)
- Docker Desktop + WSL 2 (Postgres 16 için)
- Android SDK (Android Studio → SDK Manager → *Android SDK Command-line Tools* kurulu olmalı, ardından `flutter doctor --android-licenses`)
- Firebase projesi (e-posta/şifre kimliği)

## Firebase kurulumu

1. [Firebase Console](https://console.firebase.google.com/) içinde bir proje oluştur.
2. **Authentication → Sign-in method → E-posta/Şifre**'yi etkinleştir.
3. Android uygulaması ekle. Paket adı: `com.beedget.app`. İndirdiğin `google-services.json` dosyasını `mobile/android/app/` altına koy.
4. iOS için `GoogleService-Info.plist` → `mobile/ios/Runner/` (iOS bundle id'sini Xcode'da `com.beedget.app` yap).
5. **Project settings → Service accounts → Generate new private key**. İnen dosyayı `backend/firebase-service-account.json` olarak kaydet.

Bu dosyalar `.gitignore` içinde. Repo'ya girmez. `google-services.json` yoksa uygulama yine derlenir, açılışta "Firebase yapılandırılmadı" ekranı gösterir.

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

- Sağlık kontrolü: `GET http://127.0.0.1:8000/health`
- API dokümanı: `http://127.0.0.1:8000/docs`
- Seed: `python -m app.seed`
- Test: `pytest` (Postgres açık olmalı; testler `beedget_test` veritabanını kendisi oluşturur ve migration'ları uygular)

## Mobil

```powershell
cd mobile
flutter pub get
flutter analyze
flutter test
flutter run
```

API tabanı `API_BASE_URL` ile değiştirilir. Varsayılan `http://10.0.2.2:8000/api/v1` (Android emülatöründen bilgisayardaki backend). Gerçek cihazda bilgisayarın yerel IP'sini ver:

```powershell
flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8000/api/v1
```

## Faz durumu

- **Faz 0 (tamam):** iskelet, Postgres, `/health`, Alembic, Flutter kabuğu, 5 tema token'ı, `go_router`, Dio + token interceptor.
- **Faz 1 (kod tamam, Firebase dosyaları bekleniyor):** kayıt (kullanıcı adı müsaitlik kontrolü), giriş, şifre sıfırlama, `POST /auth/register`, zorunlu profil tamamlama, router guard'ları, profil düzenleme, iki adımlı hesap silme.
