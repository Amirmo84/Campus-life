/// Number input helpers that accept what a Persian keyboard types.
library;

const _persian = '۰۱۲۳۴۵۶۷۸۹';
const _arabic = '٠١٢٣٤٥٦٧٨٩';

/// Converts Persian/Arabic digits to ASCII and the Persian decimal
/// separator (٫) or a comma to a dot: "۱۸٫۴۵" → "18.45".
String normalizeDigits(String input) {
  final out = StringBuffer();
  for (final ch in input.trim().split('')) {
    final p = _persian.indexOf(ch);
    final a = _arabic.indexOf(ch);
    if (p >= 0) {
      out.write(p);
    } else if (a >= 0) {
      out.write(a);
    } else if (ch == '٫' || ch == ',' || ch == '،') {
      out.write('.');
    } else {
      out.write(ch);
    }
  }
  return out.toString();
}

/// Result of reading an optional GPA field (Iranian scale, 0–20).
sealed class GpaInput {
  const GpaInput();
}

/// The field was left empty.
class GpaEmpty extends GpaInput {
  const GpaEmpty();
}

class GpaValue extends GpaInput {
  const GpaValue(this.value);
  final double value;
}

/// Not a number, or outside 0–20.
class GpaInvalid extends GpaInput {
  const GpaInvalid();
}

GpaInput parseGpa(String text) {
  final t = normalizeDigits(text);
  if (t.isEmpty) return const GpaEmpty();
  final v = double.tryParse(t);
  if (v == null || v < 0 || v > 20) return const GpaInvalid();
  return GpaValue(v);
}
