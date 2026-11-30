abstract final class RegisterValidator {
  static final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static const int minimumPasswordLength = 8;

  static String? fullName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter your full name.';
    }
    return null;
  }

  static String? email(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return 'Enter your email address.';
    if (!_emailPattern.hasMatch(email)) return 'Enter a valid email address.';
    return null;
  }

  static String? password(String? value) {
    final password = value ?? '';
    if (password.isEmpty) return 'Enter a password.';
    if (password.length < minimumPasswordLength) {
      return 'Password must be at least $minimumPasswordLength characters.';
    }
    return null;
  }

  static String? confirmPassword(String? password, String? confirmation) {
    final value = confirmation ?? '';
    if (value.isEmpty) return 'Confirm your password.';
    if (value != (password ?? '')) return 'Passwords do not match.';
    return null;
  }
}
