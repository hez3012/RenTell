class Validators {
  Validators._();

  static final RegExp _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  static bool isValidEmail(String value) => _emailRegex.hasMatch(value.trim());

  static String? requiredText(
    String? value, {
    String message = 'This field is required.',
  }) {
    if (value == null || value.trim().isEmpty) return message;
    return null;
  }

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email address is required.';
    }
    if (!isValidEmail(value)) return 'Enter a valid email address.';
    return null;
  }

  static String? contactNumber(String? value) {
    final String digits = (value ?? '').replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return 'Contact number is required.';
    if (digits.length < 10 || digits.length > 13) {
      return 'Enter a valid contact number (10–13 digits).';
    }
    return null;
  }
}

/// Password policy (D-077): 8+ chars, uppercase, lowercase, number, symbol,
/// and not equal to the email address.
class PasswordRules {
  const PasswordRules({
    required this.lengthOk,
    required this.uppercase,
    required this.lowercase,
    required this.number,
    required this.symbol,
    required this.notEmail,
  });

  factory PasswordRules.evaluate(String password, String email) {
    return PasswordRules(
      lengthOk: password.length >= 8,
      uppercase: password.contains(RegExp(r'[A-Z]')),
      lowercase: password.contains(RegExp(r'[a-z]')),
      number: password.contains(RegExp(r'[0-9]')),
      symbol: password.contains(RegExp(r'[^A-Za-z0-9]')),
      notEmail:
          password.isNotEmpty &&
          password.toLowerCase() != email.trim().toLowerCase(),
    );
  }

  final bool lengthOk;
  final bool uppercase;
  final bool lowercase;
  final bool number;
  final bool symbol;
  final bool notEmail;

  bool get isValid =>
      lengthOk && uppercase && lowercase && number && symbol && notEmail;
}
