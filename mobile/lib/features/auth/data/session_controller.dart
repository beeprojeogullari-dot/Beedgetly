import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import 'remembered_email.dart';
import '../../profile/data/account_api.dart';
import '../../profile/data/profile_models.dart';

enum SessionStatus { loading, firebaseMissing, signedOut, needsUsername, needsProfile, ready, error }

/// Tracks Firebase sign-in together with the backend user record and drives routing.
class SessionController extends ChangeNotifier {
  SessionController({required FirebaseAuth? auth, required AccountApi api})
      : _auth = auth,
        _api = api {
    final firebase = _auth;
    if (firebase == null) {
      _status = SessionStatus.firebaseMissing;
      return;
    }
    _sub = firebase.authStateChanges().listen(_onAuthChanged);
  }

  /// Local demo session. No Firebase account and no server.
  SessionController.ready({required AccountApi api, required Me me})
      : _auth = null,
        _api = api,
        _status = SessionStatus.ready,
        _me = me;

  final FirebaseAuth? _auth;
  final AccountApi _api;
  StreamSubscription<User?>? _sub;
  bool _signingUp = false;

  SessionStatus _status = SessionStatus.loading;
  SessionStatus get status => _status;

  Me? _me;
  Me? get me => _me;

  String? _error;
  String? get error => _error;

  /// True after a sign-in or sign-up until the welcome animation has played.
  bool _pendingWelcome = false;
  bool get pendingWelcome => _pendingWelcome;

  void finishWelcome() {
    if (!_pendingWelcome) return;
    _pendingWelcome = false;
    notifyListeners();
  }

  FirebaseAuth get _firebase => _auth!;

  void _set(SessionStatus status, {Me? me, String? error}) {
    _status = status;
    _me = me;
    _error = error;
    notifyListeners();
  }

  Future<void> _onAuthChanged(User? user) async {
    if (_signingUp) return;
    if (user == null) {
      _set(SessionStatus.signedOut);
      return;
    }
    await refresh();
  }

  /// Reloads the backend user. A missing record sends the user to pick a username.
  Future<void> refresh() async {
    if (_auth == null || _firebase.currentUser == null) {
      _set(_auth == null ? SessionStatus.firebaseMissing : SessionStatus.signedOut);
      return;
    }
    if (_status != SessionStatus.ready && _status != SessionStatus.needsProfile) {
      _set(SessionStatus.loading);
    }
    final address = _firebase.currentUser?.email;
    if (address != null && address.isNotEmpty) await RememberedEmail.save(address);
    try {
      _applyMe(await _api.me());
    } on ApiException catch (e) {
      if (e.code == 'user_not_registered') {
        _set(SessionStatus.needsUsername);
      } else {
        _set(SessionStatus.error, error: e.message);
      }
    }
  }

  void _applyMe(Me me) {
    _set(me.profileCompleted ? SessionStatus.ready : SessionStatus.needsProfile, me: me);
  }

  Future<void> signIn(String email, String password) async {
    if (_auth == null) {
      _pendingWelcome = true;
      _applyMe(await _api.me());
      await RememberedEmail.save(email.trim());
      return;
    }
    final address = email.trim();
    // Set before Firebase fires authStateChanges, which may reach ready first.
    _pendingWelcome = true;
    try {
      await _firebase.signInWithEmailAndPassword(email: address, password: password);
    } catch (_) {
      _pendingWelcome = false;
      rethrow;
    }
    await RememberedEmail.save(address);
  }

  /// Creates the Firebase account and the backend record. If the backend step fails,
  /// the Firebase account is removed so no half-registered account is left behind.
  Future<void> signUp({
    required String email,
    required String password,
    required String username,
    required bool commercialMessages,
  }) async {
    if (_auth == null) {
      _pendingWelcome = true;
      _applyMe(await _api.register(username, commercialMessages: commercialMessages));
      await RememberedEmail.save(email.trim());
      return;
    }
    _signingUp = true;
    _pendingWelcome = true;
    try {
      final cred = await _firebase.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      try {
        _applyMe(await _api.register(username, commercialMessages: commercialMessages));
        await RememberedEmail.save(email);
      } catch (_) {
        await cred.user?.delete();
        await _firebase.signOut();
        _set(SessionStatus.signedOut);
        rethrow;
      }
    } catch (_) {
      _pendingWelcome = false;
      rethrow;
    } finally {
      _signingUp = false;
    }
  }

  /// Finishes registration for a Firebase user that has no backend record yet.
  Future<void> claimUsername(String username, {required bool commercialMessages}) async {
    _applyMe(await _api.register(username, commercialMessages: commercialMessages));
  }

  Future<void> sendPasswordReset(String email) {
    if (_auth == null) {
      return Future.error(
        const ApiException(code: 'offline', message: 'Çevrimdışı denemede parola sıfırlama yok.'),
      );
    }
    return _firebase.sendPasswordResetEmail(email: email.trim());
  }

  void setCoins(int coins) {
    final current = _me;
    if (current == null || current.coins == coins) return;
    _me = Me(
      id: current.id,
      username: current.username,
      email: current.email,
      profileCompleted: current.profileCompleted,
      coins: coins,
    );
    notifyListeners();
  }

  void profileSaved() {
    final me = _me;
    if (me == null) return;
    _applyMe(Me(
      id: me.id,
      username: me.username,
      email: me.email,
      profileCompleted: true,
      coins: me.coins,
    ));
  }

  Future<void> signOut() async {
    _pendingWelcome = false;
    if (_auth == null) {
      _set(SessionStatus.signedOut);
      return;
    }
    await _firebase.signOut();
  }

  Future<void> deleteAccount() async {
    await _api.deleteMe();
    await RememberedEmail.clear();
    if (_auth == null) {
      _set(SessionStatus.signedOut);
      return;
    }
    await _firebase.signOut();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

/// Overridden in `main()` with `true` once `Firebase.initializeApp` succeeds.
final firebaseReadyProvider = Provider<bool>((ref) => false);

final sessionProvider = Provider<SessionController>((ref) {
  final controller = SessionController(
    auth: ref.watch(firebaseReadyProvider) ? FirebaseAuth.instance : null,
    api: ref.watch(accountApiProvider),
  );
  ref.onDispose(controller.dispose);
  return controller;
});
