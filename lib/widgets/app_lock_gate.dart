import 'dart:async';

import 'package:flutter/material.dart';

import '../services/app_lock_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import 'app_buttons.dart';
import 'brand_logo.dart';

/// Keeps the app behind the device screen lock when app lock is enabled.
class AppLockGate extends StatefulWidget {
  const AppLockGate({
    super.key,
    required this.appLockService,
    required this.child,
  });

  final AppLockService appLockService;
  final Widget child;

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> {
  bool _loading = true;
  bool _locked = false;
  bool _authenticating = false;
  bool _authAvailable = true;
  String? _message;

  @override
  void initState() {
    super.initState();
    unawaited(_prepare());
  }

  Future<void> _prepare() async {
    try {
      final enabled = await widget.appLockService.isEnabled();
      if (!mounted) return;
      if (!enabled) {
        setState(() => _loading = false);
        return;
      }

      final supported = await widget.appLockService.isDeviceSupported();
      if (!mounted) return;
      setState(() {
        _loading = false;
        _locked = true;
        _authAvailable = supported;
        if (!supported) {
          _message =
              'This device has no screen lock. Set a PIN, pattern, password, '
              'or biometric in system settings to use app lock.';
        }
      });

      if (supported) {
        _promptAuthentication();
      }
    } catch (_) {
      if (!mounted) return;
      // Default to locked when the preference cannot be read.
      setState(() {
        _loading = false;
        _locked = true;
        _authAvailable = true;
        _message = 'Could not read the app lock setting. Unlock to continue.';
      });
      _promptAuthentication();
    }
  }

  void _promptAuthentication() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_authenticate());
    });
  }

  Future<void> _authenticate() async {
    if (_authenticating) return;
    setState(() {
      _authenticating = true;
      _message = null;
    });

    final result = await widget.appLockService.authenticate();
    if (!mounted) return;

    switch (result.status) {
      case AppLockStatus.success:
        setState(() {
          _authenticating = false;
          _locked = false;
        });
      case AppLockStatus.cancelled:
        setState(() {
          _authenticating = false;
          _message = 'Unlock to continue to your forms and records.';
        });
      case AppLockStatus.unavailable:
        setState(() {
          _authenticating = false;
          _authAvailable = false;
          _message = result.message;
        });
      case AppLockStatus.error:
        setState(() {
          _authenticating = false;
          _message = result.message ?? 'Could not unlock. Try again.';
        });
    }
  }

  Future<void> _continueWithoutLock() async {
    try {
      await widget.appLockService.setEnabled(false);
      if (!mounted) return;
      setState(() {
        _locked = false;
        _message = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _message = 'Could not turn off app lock. Try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: const Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }

    if (_locked) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        home: _LockScreen(
          authenticating: _authenticating,
          authAvailable: _authAvailable,
          message: _message,
          onUnlock: () => unawaited(_authenticate()),
          onContinueWithoutLock: () => unawaited(_continueWithoutLock()),
        ),
      );
    }

    return widget.child;
  }
}

class _LockScreen extends StatelessWidget {
  const _LockScreen({
    required this.authenticating,
    required this.authAvailable,
    required this.message,
    required this.onUnlock,
    required this.onContinueWithoutLock,
  });

  final bool authenticating;
  final bool authAvailable;
  final String? message;
  final VoidCallback onUnlock;
  final VoidCallback onContinueWithoutLock;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: BrandLogo(),
                  ),
                  const SizedBox(height: 28),
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: AppColors.tealSoft,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.lock_outline,
                      size: 28,
                      color: AppColors.tealDark,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'SyncLeaf is locked',
                    style: textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.6,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    authAvailable
                        ? 'Unlock with your device screen lock to continue.'
                        : 'App lock is on, but this device has no screen lock '
                              'set up yet.',
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.muted,
                      height: 1.5,
                    ),
                  ),
                  if (message != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.warningBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        message!,
                        style: textTheme.bodySmall?.copyWith(
                          color: AppColors.warningInk,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  AppPrimaryButton(
                    label: authenticating
                        ? 'Unlocking...'
                        : authAvailable
                        ? 'Unlock'
                        : 'Try again',
                    icon: authAvailable
                        ? Icons.lock_open_outlined
                        : Icons.refresh,
                    onPressed: authenticating ? null : onUnlock,
                  ),
                  if (!authAvailable) ...[
                    const SizedBox(height: 10),
                    AppSecondaryButton(
                      label: 'Continue without app lock',
                      onPressed: authenticating ? null : onContinueWithoutLock,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
