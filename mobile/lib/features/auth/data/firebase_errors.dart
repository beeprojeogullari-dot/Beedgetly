import 'package:firebase_auth/firebase_auth.dart';

bool isCredentialMismatch(Object error) {
  if (error is! FirebaseAuthException) return false;
  return error.code == 'wrong-password' ||
      error.code == 'invalid-credential' ||
      error.code == 'user-not-found';
}

String firebaseErrorMessage(Object error) {
  if (error is! FirebaseAuthException) {
    return 'Beklenmeyen bir hata oluştu. Lütfen tekrar dene.';
  }
  return switch (error.code) {
    'invalid-email' => 'E-posta adresi geçersiz.',
    'user-disabled' => 'Bu hesap devre dışı bırakılmış.',
    'user-not-found' || 'wrong-password' || 'invalid-credential' =>
      'E-posta veya şifre hatalı.',
    'email-already-in-use' => 'Bu e-posta adresiyle zaten bir hesap var.',
    'weak-password' => 'Şifre çok zayıf. En az 8 karakter kullan.',
    'too-many-requests' => 'Çok fazla deneme yapıldı. Biraz bekleyip tekrar dene.',
    'network-request-failed' => 'İnternet bağlantısı yok gibi görünüyor.',
    'operation-not-allowed' => 'E-posta ile giriş şu anda kapalı.',
    'requires-recent-login' => 'Güvenlik için tekrar giriş yapman gerekiyor.',
    'missing-email' => 'E-posta adresini gir.',
    _ => 'Giriş işlemi tamamlanamadı. Lütfen tekrar dene.',
  };
}
