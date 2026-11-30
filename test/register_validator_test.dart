import 'package:flutter_test/flutter_test.dart';
import 'package:syncleaf/services/register_validator.dart';

void main() {
  group('full name validation', () {
    test('rejects empty and whitespace-only names', () {
      expect(RegisterValidator.fullName(null), 'Enter your full name.');
      expect(RegisterValidator.fullName(''), 'Enter your full name.');
      expect(RegisterValidator.fullName('   '), 'Enter your full name.');
    });

    test('accepts a name', () {
      expect(RegisterValidator.fullName('Amina K.'), isNull);
    });
  });

  group('email validation', () {
    test('rejects empty email', () {
      expect(RegisterValidator.email(''), 'Enter your email address.');
    });

    test('rejects malformed email', () {
      for (final email in ['amina', 'amina@', '@clinic.org', 'a b@c.org']) {
        expect(
          RegisterValidator.email(email),
          'Enter a valid email address.',
          reason: email,
        );
      }
    });

    test('accepts a valid email, ignoring surrounding spaces', () {
      expect(RegisterValidator.email('amina@clinic.org'), isNull);
      expect(RegisterValidator.email(' amina@clinic.org '), isNull);
    });
  });

  group('password validation', () {
    test('rejects empty password', () {
      expect(RegisterValidator.password(''), 'Enter a password.');
    });

    test('rejects a password shorter than 8 characters', () {
      expect(
        RegisterValidator.password('1234567'),
        'Password must be at least 8 characters.',
      );
    });

    test('accepts a password of 8 or more characters', () {
      expect(RegisterValidator.password('12345678'), isNull);
      expect(RegisterValidator.password('a longer password'), isNull);
    });
  });

  group('confirm password validation', () {
    test('rejects an empty confirmation', () {
      expect(
        RegisterValidator.confirmPassword('password1', ''),
        'Confirm your password.',
      );
    });

    test('rejects a different confirmation', () {
      expect(
        RegisterValidator.confirmPassword('password1', 'password2'),
        'Passwords do not match.',
      );
    });

    test('accepts a matching confirmation', () {
      expect(
        RegisterValidator.confirmPassword('password1', 'password1'),
        isNull,
      );
    });
  });
}
