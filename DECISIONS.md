# Kararlar

- Proje klasör adı: Beedget (`C:\Users\bertu\Beedget`).
- Tipografi için `google_fonts` eklendi (Playfair Display + Inter); spec paket listesinde yoktu.
- Git winget ile kuruldu; repo `main` dalıyla başlatıldı.
- Flutter SDK, winget'te resmi paket olmadığı için `C:\Users\bertu\dev\flutter` altına stable dalından klonlandı ve kullanıcı PATH'ine eklendi.
- Windows'ta `zoneinfo` için `tzdata` bağımlılığı eklendi (Europe/Istanbul hesapları).
- Streak ödülleri (günlük 5, 7./14./21. gün bonusları) `Settings` içinde, ortam değişkeniyle değiştirilebilir.
- Hata yanıtları tek formatta: `{ "code", "message" }`; FastAPI'nin `{"detail": ...}` biçimi global handler ile dönüştürülür.
