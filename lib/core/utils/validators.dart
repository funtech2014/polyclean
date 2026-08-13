/// Centralized input string validators.
class Validators {
  /// Validates email address format.
  static bool isValidEmail(String? email) {
    if (email == null || email.trim().isEmpty) return false;
    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    return emailRegex.hasMatch(email.trim());
  }

  /// Validates phone number format (supports local Nigerian numbers and standard lengths).
  static bool isValidPhone(String? phone) {
    if (phone == null || phone.trim().isEmpty) return false;
    // Basic verification for 11 digits ( Nigerian style e.g., 08012345678) or international with plus
    final phoneRegex = RegExp(r'^\+?[0-9]{11,14}$');
    return phoneRegex.hasMatch(phone.trim().replaceAll(' ', ''));
  }

  /// Validates matric or staff ID (must not be empty and should have minimum length).
  static bool isValidId(String? id) {
    if (id == null || id.trim().isEmpty) return false;
    return id.trim().length >= 4;
  }

  /// Validates password strength (minimum 6 characters).
  static bool isValidPassword(String? password) {
    if (password == null) return false;
    return password.length >= 6;
  }
}
