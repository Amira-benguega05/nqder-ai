import 'package:flutter/foundation.dart';

import '../data/repository.dart';

/// Roles are decided by the server (custom claims), never by the app.
enum AppRole { owner, moderator }

class AppUser {
  const AppUser(
      {required this.uid,
      this.email,
      this.isGuest = false,
      this.roles = const {}});
  final String uid;
  final String? email;

  /// Citizens use the app as guests (no account), as the spec requires.
  final bool isGuest;
  final Set<AppRole> roles;
}

class AuthFailure implements Exception {
  const AuthFailure(this.code);

  /// wrong-credentials | no-role | too-many-requests | network | unknown
  final String code;
}

/// Sign-in for owners and moderators. Citizens never need an account.
abstract class AuthService extends ChangeNotifier {
  AppUser? get user;

  /// True when no Firebase project is configured: the app runs on local
  /// demo data and offers the demo accounts instead of a real sign-in.
  bool get isDemo;

  bool has(AppRole role) => user?.roles.contains(role) ?? false;

  /// The id the repository should use for this role. Owner and moderator
  /// data still come from the local demo data until the backend (BE-04)
  /// stores them, so this maps to the demo account ids for now.
  String actorId(AppRole role) =>
      role == AppRole.owner ? DemoAccounts.owner : DemoAccounts.moderator;

  Future<void> start();
  Future<void> signIn(String email, String password, AppRole wanted);
  Future<void> signInDemo(AppRole role);
  Future<void> signOut();
}

/// Offline demo: no server, two demo accounts, clearly labelled.
class DemoAuthService extends AuthService {
  AppUser? _user = const AppUser(uid: 'guest', isGuest: true);

  @override
  AppUser? get user => _user;

  @override
  bool get isDemo => true;

  @override
  Future<void> start() async {}

  @override
  Future<void> signIn(String email, String password, AppRole wanted) async {
    throw const AuthFailure('demo-mode');
  }

  @override
  Future<void> signInDemo(AppRole role) async {
    _user = AppUser(
      uid: role == AppRole.owner ? DemoAccounts.owner : DemoAccounts.moderator,
      roles: {role},
    );
    notifyListeners();
  }

  @override
  Future<void> signOut() async {
    _user = const AppUser(uid: 'guest', isGuest: true);
    notifyListeners();
  }
}
