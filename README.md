# Beedgetly — Kişisel Ekonomi Asistanı

Arayüz Türkçe. Para birimi TRY (₺). Varsayılan tema karanlık altın.

## Gereksinimler

- Python 3.12+ (bu makinede 3.13)
- Flutter stable (`C:\Users\enoyd\dev\flutter`, kullanıcı PATH'ine eklendi)
- PostgreSQL 16. Bu makinede 5432 portu kurulu PostgreSQL 18 tarafından kullanıldığı için Beedgetly kümesi **5433** portunda çalışır. Başka bir makinede Docker varsa `docker compose up -d db` yeterlidir (5432).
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
   flutterfire configure --project=<firebase-proje-id> --platforms=android,ios --android-package-name=com.beedgetly.app --ios-bundle-id=com.beedgetly.app
   ```

   Bu komut `lib/firebase_options.dart`, `android/app/google-services.json` ve `ios/Runner/GoogleService-Info.plist` dosyalarını yazar. Android ve iOS paket kimliği ikisi de `com.beedgetly.app`.
5. **Project settings → Service accounts → Generate new private key**. İnen dosyayı `backend/firebase-service-account.json` olarak kaydet.

`lib/firebase_options.dart` repo'ya girer (içindeki anahtarlar gizli değildir, uygulamayı tanımlar). Servis hesabı anahtarı gizlidir ve `.gitignore` içindedir. `flutterfire configure` çalışmadan önce uygulama derlenir ve açılışta "Firebase yapılandırılmadı" ekranı gösterir.

iOS derlemesi için macOS ve Xcode gerekir; Podfile'da en az `platform :ios, '13.0'` olmalıdır.

## Backend

Bu makinede veritabanı, 5432'yi kullanan PostgreSQL 18'in yanında taşınabilir bir PostgreSQL 16 kümesidir. Oturum açtıktan sonra bir kez başlat:

```powershell
& "C:\Users\enoyd\dev\pgsql-extract\pgsql\bin\pg_ctl.exe" -D "C:\Users\enoyd\dev\pgdata" -l "C:\Users\enoyd\dev\pgdata\server.log" -o "-p 5433" start
```

`backend/.env` adresi `127.0.0.1:5433` kullanır. Kullanıcı, şifre ve veritabanı adı `beedgetly`.

```powershell
cd backend
.\.venv\Scripts\Activate.ps1
alembic upgrade head
python -m app.seed
uvicorn app.main:app --reload --host 0.0.0.0 --port 8001
```

Docker kullanan bir makinede `copy .env.example .env` ve `docker compose up -d db` yeterlidir; örnek dosya 5432 portuna bakar.

- Sağlık kontrolü: `GET http://127.0.0.1:8001/health`
- API dokümanı: `http://127.0.0.1:8001/docs`
- Seed: `python -m app.seed`
- Test: `pytest` (Postgres açık olmalı; testler `.env` içindeki sunucuda `beedgetly_test` veritabanını oluşturur ve migration'ları uygular)

## Mobil

```powershell
cd mobile
flutter pub get
flutter analyze
flutter test
flutter run
```

API tabanı `API_BASE_URL` ile değiştirilir. Varsayılan `http://10.0.2.2:8001/api/v1` (Android emülatöründen bilgisayardaki backend). Bu makinede 8000 başka bir uygulama tarafından kullanıldığı için 8001 seçildi. Gerçek cihazda bilgisayarın yerel IP'sini ver:

```powershell
flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8001/api/v1
```

## Faz durumu

- **Faz 0 (tamam):** iskelet, Postgres, `/health`, Alembic, Flutter kabuğu, 5 tema token'ı, `go_router`, Dio + token interceptor.
- **Faz 1 (kod tamam, Firebase dosyaları bekleniyor):** kayıt (kullanıcı adı müsaitlik kontrolü), giriş, şifre sıfırlama, `POST /auth/register`, zorunlu profil tamamlama, router guard'ları, profil düzenleme, iki adımlı hesap silme.
- **Faz 2 (tamam):** sistem ve özel kategoriler, gelir/gider ekleme-düzenleme-silme, tarih aralıklı geçmiş, ana sayfa özet kartları ve son 7 gün grafiği.
- **Faz 3 (tamam):** `GET /reports/summary`, haftalık/aylık/yıllık gelir-gider çubuğu, kategori halkası, kümülatif net çizgisi, tasarruf oranı.
- **Faz 4 (tamam):** sabit giderler (bu ay toplamı, gelire oran, gecikti/yaklaşıyor, dönem başına tek ödeme), alışkanlık türleri ve kayıtları, günlük/haftalık/aylık maliyet ve miktar grafikleri.
- **Faz 5 (tamam):** günlük check-in, 21 günlük seri döngüsü, takvim, coin defteri. Aynı gün ikinci çağrı bakiyeyi değiştirmez.
- **Faz 6 (tamam):** pazar kataloğu, satın alma, kuşanma, temanin anında uygulanması, profilde çerçeve, avatar, rozet ve seri simgesi.
- **Faz 7 (tamam):** başarımlar, sırayla açılan milestone'lar, kişisel tavsiye metinleri ve kilitli önizleme.
- **Faz 8 (tamam):** boş, yüklenme ve hata durumları, kısa sayfa geçişi, ekran okuyucu etiketleri, çalıştırma notları.

## Telefona kurulum (v0.1)

Sürüme hazır paket `dist/Beedgetly-v0.1.apk` dosyasıdır. Sürüm adı `0.1.0`. Paket, derleme anındaki yerel API adresini içerir; telefon ile bilgisayar aynı Wi-Fi ağında olmalıdır. Backend `0.0.0.0:8001` üzerinde açıkken telefonda bilinmeyen kaynaklardan kuruluma izin verip APK'yı açmak yeterlidir.

Yeniden derlemek için:

```powershell
cd mobile
flutter build apk --release --dart-define=API_BASE_URL=http://BILGISAYAR_IP:8001/api/v1
```

Çıktı `mobile/build/app/outputs/flutter-apk/app-release.apk` olur. v0.1 yan yükleme paketi hata ayıklama anahtarıyla imzalıdır; mağaza yayını için ayrı bir imza anahtarı gerekir.
