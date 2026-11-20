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

/// The reverse, for display: ASCII 0-9 → Persian ۰-۹. Everything else
/// (letters, `:`, spaces) is kept as is. Data sent to the server stays ASCII.
String toPersianDigits(Object input) {
  final out = StringBuffer();
  for (final rune in input.toString().runes) {
    if (rune >= 0x30 && rune <= 0x39) {
      out.writeCharCode(0x06F0 + rune - 0x30);
    } else {
      out.writeCharCode(rune);
    }
  }
  return out.toString();
}

/// Track length for display, in Persian digits: `۳:۵۸`, or `۱:۰۲:۰۵` from
/// one hour up. Negative values are treated as zero.
String formatDuration(Duration d) {
  final total = d.isNegative ? 0 : d.inSeconds;
  final h = total ~/ 3600;
  final m = (total % 3600) ~/ 60;
  final s = (total % 60).toString().padLeft(2, '0');
  final text = h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
  return toPersianDigits(text);
}
