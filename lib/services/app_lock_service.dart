import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppLockStatus { success, cancelled, unavailable, error }

class AppLockResult {
  const AppLockResult(this.status, [this.message]);

  const AppLockResult.success() : this(AppLockStatus.success);
  const AppLockResult.cancelled() : this(AppLockStatus.cancelled);
  const AppLockResult.unavailable([String? message])
    : this(AppLockStatus.unavailable, message);
  const AppLockResult.error(String message)
    : this(AppLockStatus.error, message);

  final AppLockStatus status;
  final String? message;
}

/// Reads and writes the app lock preference and asks the platform to
/// authenticate with the device screen lock or biometrics.
class AppLockService {
  factory AppLockService({
    LocalAuthentication? localAuthentication,
    SharedPreferences? preferences,
  }) {
    return AppLockService._(
      localAuthentication ?? LocalAuthentication(),
      preferences,
    );
  }

  AppLockService._(this._localAuthentication, this._preferences);

  static const _enabledKey = 'app_lock_enabled';

  final LocalAuthentication _localAuthentication;
  SharedPreferences? _preferences;

  Future<SharedPreferences> get _prefs async {
    return _preferences ??= await SharedPreferences.getInstance();
  }

  Future<bool> isEnabled() async {
    final preferences = await _prefs;
    return preferences.getBool(_enabledKey) ?? false;
  }

  Future<void> setEnabled(bool enabled) async {
    final preferences = await _prefs;
    await preferences.setBool(_enabledKey, enabled);
  }

  Future<bool> isDeviceSupported() async {
    try {
      return await _localAuthentication.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  Future<AppLockResult> authenticate() async {
    if (!await isDeviceSupported()) {
      return const AppLockResult.unavailable(
        'This device has no screen lock. Set a PIN, pattern, password, or '
        'biometric in system settings to use app lock.',
      );
    }

    try {
      final authenticated = await _localAuthentication.authenticate(
        localizedReason: 'Unlock SyncLeaf to access your forms and records.',
        persistAcrossBackgrounding: true,
      );
      return authenticated
          ? const AppLockResult.success()
          : const AppLockResult.cancelled();
    } on LocalAuthException catch (error) {
      return switch (error.code) {
        LocalAuthExceptionCode.userCanceled ||
        LocalAuthExceptionCode.systemCanceled ||
        LocalAuthExceptionCode.timeout => const AppLockResult.cancelled(),
        LocalAuthExceptionCode.noCredentialsSet =>
          const AppLockResult.unavailable(
            'This device has no screen lock. Set a PIN, pattern, password, or '
            'biometric in system settings to use app lock.',
          ),
        LocalAuthExceptionCode.temporaryLockout ||
        LocalAuthExceptionCode.biometricLockout => const AppLockResult.error(
          'Too many attempts. Unlock your device, then try again.',
        ),
        _ => AppLockResult.error(
          error.description ?? 'Could not unlock. Try again.',
        ),
      };
    } catch (_) {
      return const AppLockResult.error('Could not unlock. Try again.');
    }
  }
}
