// Replaced by `flutterfire configure` (see README). Until then Firebase is reported as not configured.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    throw UnsupportedError('Firebase is not configured. Run `flutterfire configure`.');
  }
}
