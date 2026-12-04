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
  bool _registering = false;
  String? _error;
  String? _displayName;
  String? _displayNameUid;

  User? get user => _user;
  String? get email => _user?.email;
  String? get name {
    final user = _user;
    if (user == null) return null;
    final displayName = user.displayName?.trim();
    if (displayName != null && displayName.isNotEmpty) return displayName;
    if (_displayNameUid == user.uid) return _displayName;
    return null;
  }

  String? get authorName {
    final user = _user;
    if (user == null) return null;
    return _authorNameFor(user);
  }

  bool get isInitializing => _initializing;
  bool get signingIn => _signingIn;
  bool get registering => _registering;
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

  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    if (_registering) return false;
    _registering = true;
    _error = null;
    notifyListeners();
    try {
      final user = await _authService.createAccount(
        fullName: fullName,
        email: email,
        password: password,
      );
      _displayName = fullName.trim();
      _displayNameUid = user.uid;
      await _applyUser(user);
      return true;
    } on FirebaseAuthException catch (error) {
      _error = _registerErrorMessage(error);
      notifyListeners();
      return false;
    } catch (error) {
      _error =
          'Could not create your account. Check your connection and try again.';
      notifyListeners();
      return false;
    } finally {
      _registering = false;
      notifyListeners();
    }
  }

  void clearError() {
    if (_error == null) return;
    _error = null;
    notifyListeners();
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
      _displayName = null;
      _displayNameUid = null;
    } else {
      await _database.activateUser(user.uid, displayName: _authorNameFor(user));
      if (_displayNameUid != null && _displayNameUid != user.uid) {
        _displayName = null;
        _displayNameUid = null;
      }
    }
    _user = user;
    _error = null;
    if (notify) notifyListeners();
  }

  String? _authorNameFor(User user) {
    final displayName = user.displayName?.trim();
    if (displayName != null && displayName.isNotEmpty) return displayName;
    if (_displayNameUid == user.uid) return _displayName;
    final email = user.email?.trim();
    if (email == null || email.isEmpty) return null;
    final at = email.indexOf('@');
    return at > 0 ? email.substring(0, at) : email;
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

  String _registerErrorMessage(FirebaseAuthException error) {
    return switch (error.code) {
      'email-already-in-use' =>
        'An account already exists with this email. Sign in instead.',
      'invalid-email' => 'Enter a valid email address.',
      'weak-password' => 'Choose a password with at least 8 characters.',
      'network-request-failed' =>
        'Connect to the internet to create your account.',
      'operation-not-allowed' =>
        'Email and password registration is not enabled for this app.',
      'admin-restricted-operation' =>
        'This app does not allow new account registration.',
      _ => error.message ?? 'Could not create your account. Check your connection and try again.',
    };
  }

  @override
  void dispose() {
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
