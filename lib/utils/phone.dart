import 'package:flutter/services.dart';

/// Malaysian national digits without the +60 country code or leading zero.
String nationalPhoneDigits(String raw) {
  var digits = raw.replaceAll(RegExp(r'\D'), '');
  if (digits.startsWith('60')) digits = digits.substring(2);
  while (digits.startsWith('0')) {
    digits = digits.substring(1);
  }
  return digits;
}

String _groupNational(String digits) {
  if (digits.length <= 2) return digits;
  final group = digits.length > 9 ? 4 : 3;
  final split = 2 + group;
  final prefix = digits.substring(0, 2);
  final mid = digits.substring(
    2,
    digits.length < split ? digits.length : split,
  );
  final rest = digits.length > split ? ' ${digits.substring(split)}' : '';
  return '$prefix-$mid$rest';
}

String formatNationalPhone(String raw) =>
    _groupNational(nationalPhoneDigits(raw));

/// Stored form used by the API: +60 followed by national digits.
String e164Phone(String raw) {
  final digits = nationalPhoneDigits(raw);
  return digits.isEmpty ? '' : '+60$digits';
}

class PhoneMaskFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final rawDigits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final leadingZeros =
        rawDigits.length - rawDigits.replaceFirst(RegExp(r'^0+'), '').length;
    var digits = rawDigits;
    while (digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    if (digits.length > 10) digits = digits.substring(0, 10);

    final text = _groupNational(digits);

    final cursor = newValue.selection.isValid
        ? newValue.selection.end.clamp(0, newValue.text.length)
        : newValue.text.length;
    var digitsBefore =
        newValue.text
            .substring(0, cursor)
            .replaceAll(RegExp(r'\D'), '')
            .length -
        leadingZeros;
    digitsBefore = digitsBefore.clamp(0, digits.length);
    var offset = 0;
    var seen = 0;
    while (offset < text.length && seen < digitsBefore) {
      if (RegExp(r'\d').hasMatch(text[offset])) seen++;
      offset++;
    }
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}
