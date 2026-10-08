import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Faz 0: oturum açık ve profil tamam varsayılır. Faz 1'de Firebase `authStateChanges` bağlanır.
class AuthGate extends ChangeNotifier {
  bool signedIn = true;
  bool profileCompleted = true;
}

final authGateProvider = Provider<AuthGate>((ref) {
  final gate = AuthGate();
  ref.onDispose(gate.dispose);
  return gate;
});
