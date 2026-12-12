import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' as fb;

import 'auth_service.dart';

/// Firebase Auth. Guests are signed in anonymously (needed later for photo
/// uploads); owners and moderators use email and password. The role comes
/// from the ID token's custom claims, set by the backend:
///   { "role": "owner" } or { "role": "moderator" }
///   (also accepted: "roles": ["owner", ...] or "owner": true / "moderator": true)
class FirebaseAuthService extends AuthService {
  FirebaseAuthService([fb.FirebaseAuth? auth])
      : _auth = auth ?? fb.FirebaseAuth.instance;

  final fb.FirebaseAuth _auth;
  AppUser? _user;
  StreamSubscription<fb.User?>? _sub;

  @override
  AppUser? get user => _user;

  @override
  bool get isDemo => false;

  @override
  Future<void> start() async {
    _sub = _auth.idTokenChanges().listen(_onUser);
    if (_auth.currentUser == null) {
      try {
        await _auth.signInAnonymously();
      } catch (_) {
        // Guests can still search: findMatches allows unauthenticated calls.
        _user = const AppUser(uid: 'guest', isGuest: true);
        notifyListeners();
      }
    }
  }

  Future<void> _onUser(fb.User? u) async {
    if (u == null) {
      _user = null;
    } else {
      _user = AppUser(
          uid: u.uid,
          email: u.email,
          isGuest: u.isAnonymous,
          roles: await _roles(u));
    }
    notifyListeners();
  }

  static Future<Set<AppRole>> _roles(fb.User u) async {
    if (u.isAnonymous) return const {};
    final claims = (await u.getIdTokenResult()).claims ?? const {};
    final names = <String>{
      if (claims['role'] is String) claims['role'] as String,
      if (claims['roles'] is List)
        ...(claims['roles'] as List).whereType<String>(),
      if (claims['owner'] == true) 'owner',
      if (claims['moderator'] == true) 'moderator',
    };
    return {
      if (names.contains('owner')) AppRole.owner,
      if (names.contains('moderator')) AppRole.moderator,
    };
  }

  @override
  Future<void> signIn(String email, String password, AppRole wanted) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
          email: email.trim(), password: password);
      final u = cred.user!;
      // Fresh token so claims set recently by the backend are included.
      await u.getIdToken(true);
      final roles = await _roles(u);
      _user = AppUser(uid: u.uid, email: u.email, roles: roles);
      notifyListeners();
      if (!roles.contains(wanted)) throw const AuthFailure('no-role');
    } on fb.FirebaseAuthException catch (e) {
      throw AuthFailure(switch (e.code) {
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' ||
        'invalid-email' ||
        'user-disabled' =>
          'wrong-credentials',
        'too-many-requests' => 'too-many-requests',
        'network-request-failed' => 'network',
        _ => 'unknown',
      });
    }
  }

  @override
  Future<void> signInDemo(AppRole role) async =>
      throw const AuthFailure('unknown');

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    try {
      await _auth.signInAnonymously();
    } catch (_) {}
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
