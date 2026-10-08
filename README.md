# Beedget — Kişisel Ekonomi Asistanı

Arayüz Türkçe. Para birimi TRY (₺). Varsayılan tema karanlık altın.

## Gereksinimler

- Python 3.12
- Flutter stable (bu makinede `C:\Users\bertu\dev\flutter`, PATH'e ekli)
- Docker Desktop + WSL 2 (Postgres 16 için)
- Android SDK (Android Studio → SDK Manager → *Android SDK Command-line Tools* kurulu olmalı, ardından `flutter doctor --android-licenses`)
- Firebase projesi (e-posta/şifre kimliği)

## Firebase kurulumu

Android ve iOS birlikte FlutterFire CLI ile yapılandırılır. Gereken araçlar: Node.js, `npm install -g firebase-tools`, `dart pub global activate flutterfire_cli`.

1. [Firebase Console](https://console.firebase.google.com/) içinde bir proje oluştur.
2. **Authentication → Sign-in method → E-posta/Şifre**'yi etkinleştir.
3. Terminalde bir kez giriş yap: `firebase login`
4. Uygulamaları oluştur ve yapılandırma dosyalarını üret:

   ```powershell
   cd mobile
   flutterfire configure --project=<firebase-proje-id> --platforms=android,ios --android-package-name=com.beedget.app --ios-bundle-id=com.beedget.app
   ```

   Bu komut `lib/firebase_options.dart`, `android/app/google-services.json` ve `ios/Runner/GoogleService-Info.plist` dosyalarını yazar. Android ve iOS paket kimliği ikisi de `com.beedget.app`.
5. **Project settings → Service accounts → Generate new private key**. İnen dosyayı `backend/firebase-service-account.json` olarak kaydet.

`lib/firebase_options.dart` repo'ya girer (içindeki anahtarlar gizli değildir, uygulamayı tanımlar). Servis hesabı anahtarı gizlidir ve `.gitignore` içindedir. `flutterfire configure` çalışmadan önce uygulama derlenir ve açılışta "Firebase yapılandırılmadı" ekranı gösterir.

iOS derlemesi için macOS ve Xcode gerekir; Podfile'da en az `platform :ios, '13.0'` olmalıdır.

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
