import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../data/local/app_database.dart';
import '../services/auth_service.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider({AuthService? authService, AppDatabase? database})
    : _authService = authService ?? AuthService(),
      _database = database ?? AppDatabase.instance;

  final AuthService _authService;
  final AppDatabase _database;

  StreamSubscription<User?>? _subscription;
  User? _user;
  bool _initializing = true;
  bool _signingIn = false;
  String? _error;

  User? get user => _user;
  String? get email => _user?.email;
  bool get isInitializing => _initializing;
  bool get signingIn => _signingIn;
  String? get error => _error;
  bool get signedIn => _user != null;

  Future<void> initialize() async {
    try {
      await _applyUser(_authService.currentUser, notify: false);
    } catch (error) {
      _error = 'Could not open this account’s local data. $error';
      _user = null;
      await _database.clearActiveUser();
    } finally {
      _initializing = false;
      _subscription = _authService.authStateChanges.listen(
        (user) => unawaited(_applyUser(user)),
        onError: (Object error) {
          _error = 'Could not read the sign-in state. $error';
          notifyListeners();
        },
      );
      notifyListeners();
    }
  }

  Future<bool> signIn({required String email, required String password}) async {
    if (_signingIn) return false;
    _signingIn = true;
    _error = null;
    notifyListeners();
    try {
      final user = await _authService.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      await _applyUser(user);
      return true;
    } on FirebaseAuthException catch (error) {
      _error = _authErrorMessage(error);
      notifyListeners();
      return false;
    } catch (error) {
      _error = 'Sign in failed. Check your connection and try again. $error';
      notifyListeners();
      return false;
    } finally {
      _signingIn = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    _error = null;
    try {
      await _authService.signOut();
      await _database.clearActiveUser();
      _user = null;
      notifyListeners();
    } catch (error) {
      _error = 'Could not sign out. $error';
      notifyListeners();
      rethrow;
    }
  }

  Future<void> _applyUser(User? user, {bool notify = true}) async {
    if (user == null) {
      await _database.clearActiveUser();
    } else {
      await _database.activateUser(user.uid);
    }
    _user = user;
    _error = null;
    if (notify) notifyListeners();
  }

  String _authErrorMessage(FirebaseAuthException error) {
    return switch (error.code) {
      'invalid-email' => 'Enter a valid email address.',
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' => 'The email or password is incorrect.',
      'network-request-failed' =>
        'Connect to the internet to sign in for the first time.',
      'too-many-requests' => 'Too many attempts. Try again later.',
      _ =>
        error.message ?? 'Sign in failed. Check your connection and try again.',
    };
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
