import 'package:flutter/services.dart';

/// Shared field checks. Each returns an error message, or null when the value is fine
/// (empty values are fine too: callers decide whether a field is mandatory).
class Validators {
  Validators._();

  static final _pan = RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]$');
  static final _email = RegExp(
    r'^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$',
  );

  static String digits(String v) => v.replaceAll(RegExp(r'[^0-9]'), '');

  /// Digits of a stored phone without the country code, e.g. "+91 (919876543210)" -> "9876543210".
  /// Handles a country code that was saved twice.
  static String localNumber(String v) {
    var d = digits(v);
    while (d.length > 10 && d.startsWith('91')) {
      d = d.substring(2);
    }
    if (d.length > 10) d = d.substring(d.length - 10);
    return d;
  }

  /// Indian numbers are exactly 10 digits (any first digit); other countries 5-15 digits.
  static String? mobile(
    String v, {
    String code = '+91',
    String label = 'Mobile number',
  }) {
    final d = digits(v);
    if (d.isEmpty) return null;
    if (code == '+91') {
      if (d.length != 10) return '$label must be exactly 10 digits.';
      return null;
    }
    if (d.length < 5 || d.length > 15) return '$label must be 5 to 15 digits.';
    return null;
  }

  static String? email(String v) {
    final t = v.trim();
    if (t.isEmpty) return null;
    return _email.hasMatch(t) ? null : 'Please enter a valid email address.';
  }

  static String? aadhar(String v) {
    final d = digits(v);
    if (d.isEmpty) return null;
    return d.length == 12 ? null : 'Aadhar number must be exactly 12 digits.';
  }

  static String? pan(String v) {
    final t = v.trim().toUpperCase();
    if (t.isEmpty) return null;
    return _pan.hasMatch(t)
        ? null
        : 'Invalid PAN No. format. It should be like ABCDE1234F.';
  }

  static final digitsOnly = FilteringTextInputFormatter.digitsOnly;
  static List<TextInputFormatter> phoneFormat([String code = '+91']) => [
    digitsOnly,
    LengthLimitingTextInputFormatter(code == '+91' ? 10 : 15),
  ];
  static List<TextInputFormatter> aadharFormat() => [
    digitsOnly,
    LengthLimitingTextInputFormatter(12),
  ];
  static List<TextInputFormatter> panFormat() => [
    FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
    LengthLimitingTextInputFormatter(10),
    TextInputFormatter.withFunction(
      (o, n) => n.copyWith(text: n.text.toUpperCase()),
    ),
  ];
}
