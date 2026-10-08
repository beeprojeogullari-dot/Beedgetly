import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Faz 0: oturum yokmuş gibi kabuk. Faz 1'de Firebase `authStateChanges` bağlanır.
class AuthGate extends ChangeNotifier {
  bool signedIn = true;
  bool profileCompleted = true;
}

final authGateProvider = ChangeNotifierProvider<AuthGate>((ref) => AuthGate());
