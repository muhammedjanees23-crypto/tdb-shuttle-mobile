import '../errors/shuttle_exception.dart';

abstract final class BookingValidator {
  static final _letter = RegExp(r'\p{L}', unicode: true);
  static final _controls = RegExp(
    r'[\p{Cc}\p{Zl}\p{Zp}\u202A-\u202E\u2066-\u2069]',
    unicode: true,
  );
  static final _separators = RegExp(r'[ ()-]');
  static final _indianMobile = RegExp(r'^[6-9][0-9]{9}$');
  static final _international = RegExp(r'^\+[1-9][0-9]{5,14}$');

  static String name(String input) {
    if (!_letter.hasMatch(input) || _controls.hasMatch(input)) {
      throw ShuttleException.invalidName;
    }
    return input.trim();
  }

  /// Format normalization only. A phone number is not proof of identity.
  static String phone(String input) {
    final trimmed = input.trim();
    if (trimmed.startsWith('-') || _controls.hasMatch(input)) {
      throw ShuttleException.invalidPhone;
    }
    final value = trimmed.replaceAll(_separators, '');
    if (_indianMobile.hasMatch(value)) return '+91$value';
    if (!_international.hasMatch(value) ||
        (value.startsWith('+91') &&
            !_indianMobile.hasMatch(value.substring(3)))) {
      throw ShuttleException.invalidPhone;
    }
    return value;
  }

  static void seats(int requested, int available) {
    if (requested <= 0) throw ShuttleException.invalidSeats;
    if (requested > available) throw ShuttleException.insufficientSeats;
  }
}
