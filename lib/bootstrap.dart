import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'app.dart';
import 'firebase_options.dart';
import 'providers/auth_provider.dart';
import 'screens/splash_screen.dart';
import 'services/app_lock_service.dart';

/// Shows the splash immediately, runs startup work behind it, then hands over
/// to the normal app. The splash is part of this widget rather than a route, so
/// it never appears again when the app resumes and Back cannot return to it.
class SyncLeafBootstrap extends StatefulWidget {
  const SyncLeafBootstrap({super.key});

  @override
  State<SyncLeafBootstrap> createState() => _SyncLeafBootstrapState();
}

class _SyncLeafBootstrapState extends State<SyncLeafBootstrap> {
  static const _minimumSplashDuration = Duration(milliseconds: 1200);

  final Stopwatch _splashClock = Stopwatch()..start();
  late final AuthProvider _authProvider = AuthProvider();
  late final AppLockService _appLockService = AppLockService();

  bool _firebaseReady = false;
  bool _authReady = false;
  bool _starting = false;
  bool _ready = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    if (_starting) return;
    _starting = true;
    if (mounted && _error != null) setState(() => _error = null);

    var failed = false;
    try {
      await _runStartup();
    } catch (_) {
      failed = true;
    }

    // Never add a delay on top of startup: only wait for the unused part of the
    // minimum splash duration.
    final remaining = _minimumSplashDuration - _splashClock.elapsed;
    if (remaining > Duration.zero) {
      await Future<void>.delayed(remaining);
    }

    if (!mounted) return;
    setState(() {
      _starting = false;
      if (failed) {
        _error =
            'SyncLeaf could not finish starting. Check your connection and '
            'try again.';
      } else {
        _ready = true;
      }
    });
  }

  Future<void> _runStartup() async {
    // Each step is tracked so Retry resumes from the failed step. In
    // particular, AuthProvider.initialize (which activates the local database)
    // is not repeated once it has completed.
    if (!_firebaseReady) {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
      }
      FirebaseFirestore.instance.settings = const Settings(
        persistenceEnabled: false,
      );
      _firebaseReady = true;
    }

    if (!_authReady) {
      await _authProvider.initialize();
      _authReady = true;
    }
  }

  void _retry() {
    if (_starting) return;
    unawaited(_start());
  }

  @override
  void dispose() {
    _authProvider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_ready) {
      return SyncLeafApp(
        authProvider: _authProvider,
        appLockService: _appLockService,
      );
    }

    return MaterialApp(
      title: 'SyncLeaf',
      debugShowCheckedModeBanner: false,
      home: SplashScreen(
        error: _error,
        onRetry: _error == null ? null : _retry,
      ),
    );
  }
}
