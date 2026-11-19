/// Converts Persian (۰-۹) and Arabic-Indic (٠-٩) digits to ASCII 0-9.
///
/// Users on a Persian keyboard type verification codes as "۱۲۳۴۵۶"; the
/// server expects "123456".
String normalizeDigits(String input) {
  final out = StringBuffer();
  for (final rune in input.runes) {
    if (rune >= 0x06F0 && rune <= 0x06F9) {
      out.writeCharCode(0x30 + rune - 0x06F0); // Persian
    } else if (rune >= 0x0660 && rune <= 0x0669) {
      out.writeCharCode(0x30 + rune - 0x0660); // Arabic-Indic
    } else {
      out.writeCharCode(rune);
    }
  }
  return out.toString();
}
