# Kararlar

- Uygulama adı Beedget'ten **Beedgetly**'ye değiştirildi. Proje klasörü `D:\Beedgetly`, Dart paketi `beedgetly`, Android/iOS kimliği `com.beedgetly.app`, veritabanı/kullanıcı `beedgetly`. Firebase proje kimliği zaten `beedgetly`; yeni kimlikle Android ve iOS uygulamaları yeniden kaydedildi.
- C diski dolduğu için geliştirme araçları D'ye taşındı: Flutter `D:\dev\flutter`, Pub önbelleği `D:\dev\pub-cache` (`PUB_CACHE`), Gradle `D:\dev\.gradle` (`GRADLE_USER_HOME`), Android SDK `D:\Android\Sdk`, emülatörler `D:\Android\avd` (`ANDROID_AVD_HOME`), WSL Ubuntu `D:\WSL\Ubuntu`, Docker verisi `D:\Docker\DockerDesktopWSL`.
- Tipografi için `google_fonts` eklendi (Playfair Display + Inter); spec paket listesinde yoktu. 9.x sürümü Flutter'ın `material` paketi yerine `material_ui` kullandığı için 8.x'e sabitlendi.
- Git winget ile kuruldu; repo `main` dalıyla başlatıldı.
- Flutter SDK, winget'te resmi paket olmadığı için stable dalından klonlandı ve kullanıcı PATH'ine eklendi.
- Paketler Flutter 3.47 ile uyumlu son ana sürümlere yükseltildi (Riverpod 3, go_router 18, fl_chart 1.x, intl 0.20).
- Windows'ta `zoneinfo` için `tzdata` bağımlılığı eklendi (Europe/Istanbul hesapları).
- Streak ödülleri (günlük 5, 7./14./21. gün bonusları) `Settings` içinde, ortam değişkeniyle değiştirilebilir.
- Hata yanıtları tek formatta: `{ "code", "message" }`; FastAPI'nin `{"detail": ...}` biçimi global handler ile dönüştürülür.
- Migration'lar faz faz ekleniyor (0001, 0002, …). Spec "tek başlangıç migration'ı" diyor; yayından önce tek dosyaya birleştirilecek.
- `POST /auth/register` şimdilik yalnızca kullanıcıyı oluşturuyor; `streaks`, `user_equipped` ve varsayılan öğe sahipliği ilgili tablolar gelince (Faz 5–6) aynı akışa eklenecek.
- Kullanıcı adı sunucuda küçük harfe çevrilip saklanır; benzersizlik `citext` ile büyük/küçük harf duyarsız.
- Hesap silmede DB silme işlemi Firebase kullanıcısı silinene kadar commit edilmez; Firebase hatasında DB geri alınır.
- Kayıt sırasında backend adımı başarısız olursa Firebase kullanıcısı istemcide silinir. Firebase hesabı olup DB kaydı olmayan kullanıcı (yarım kayıt) "Kaydını tamamla" ekranında kullanıcı adı seçer.
- Dart modelleri elle yazılmış `fromJson`/`toJson` kullanıyor; şu an `build_runner` adımı gerekmiyor. Model sayısı artınca `json_serializable`'a geçilebilir.
- Firebase, Android ve iOS için birlikte `flutterfire configure` ile yapılandırılıyor; `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)`. Yapılandırma yapılana kadar yer tutucu `firebase_options.dart` hata fırlatır, uygulama kurulum ekranı gösterir. Android ve iOS paket kimliği: `com.beedgetly.app`.
- Firebase CLI, Windows tek dosyalık sürümü etkileşimsiz terminalde çalışmadığı için Node.js LTS + `npm install -g firebase-tools` ile kuruldu.
- 81 il listesi backend (`app/core/cities.py`) ve mobilde (`core/constants/cities.dart`) ayrı tutuluyor; backend doğrulama yapıyor.
