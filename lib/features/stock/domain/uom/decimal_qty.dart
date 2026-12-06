/// Exact decimal quantity / conversion factor represented as a normalized
/// decimal **string** (no binary floating point storage).
///
/// Scale limit: up to [maxScale] fractional digits (default 9).
/// Comparisons and arithmetic use scaled [BigInt] integers.
class DecimalQty implements Comparable<DecimalQty> {
  static const int maxScale = 9;

  /// Normalized string without scientific notation, e.g. "24", "0.25", "1000".
  final String value;

  const DecimalQty._(this.value);

  static final RegExp _valid = RegExp(r'^-?(?:\d+\.?\d*|\.\d+)$');

  factory DecimalQty.parse(String raw) {
    var cleaned = raw.trim().replaceAll(',', '');
    if (cleaned.isEmpty) {
      throw FormatException('Empty decimal');
    }
    // Allow ".12" / "-.5" from decimal pads that omit the leading zero.
    if (cleaned.startsWith('.')) {
      cleaned = '0$cleaned';
    } else if (cleaned.startsWith('-.')) {
      cleaned = '-0${cleaned.substring(1)}';
    }
    if (!_valid.hasMatch(cleaned)) {
      throw FormatException('Invalid decimal: $raw');
    }
    return DecimalQty._(_normalize(cleaned));
  }

  static DecimalQty? tryParse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      return DecimalQty.parse(raw);
    } catch (_) {
      return null;
    }
  }

  factory DecimalQty.fromInt(int n) => DecimalQty._(n.toString());

  static String _normalize(String s) {
    var neg = false;
    var t = s;
    if (t.startsWith('-')) {
      neg = true;
      t = t.substring(1);
    }
    if (t.contains('.')) {
      final parts = t.split('.');
      var whole = parts[0].replaceFirst(RegExp(r'^0+(?=\d)'), '');
      if (whole.isEmpty) whole = '0';
      var frac = parts[1].replaceFirst(RegExp(r'0+$'), '');
      if (frac.length > maxScale) {
        throw FormatException('Too many decimal places (max $maxScale)');
      }
      final out = frac.isEmpty ? whole : '$whole.$frac';
      if (out == '0') return '0';
      return neg ? '-$out' : out;
    }
    final whole = t.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    final out = whole.isEmpty ? '0' : whole;
    if (out == '0') return '0';
    return neg ? '-$out' : out;
  }

  bool get isZero => value == '0' || value == '-0';

  bool get isPositive {
    if (isZero) return false;
    return !value.startsWith('-');
  }

  bool get isNegative => value.startsWith('-') && !isZero;

  bool get isWhole {
    return !value.contains('.');
  }

  /// Returns integer value only when whole and non-negative; else null.
  int? toNonNegativeIntOrNull() {
    if (!isWhole || isNegative) return null;
    return int.tryParse(value);
  }

  int get scale {
    final i = value.indexOf('.');
    if (i < 0) return 0;
    return value.length - i - 1;
  }

  /// Scaled integer at a fixed [targetScale] (pads/truncates not allowed — must fit).
  BigInt toScaled(int targetScale) {
    if (targetScale < 0 || targetScale > maxScale) {
      throw ArgumentError('targetScale out of range');
    }
    final neg = isNegative;
    final abs = neg ? value.substring(1) : value;
    final parts = abs.split('.');
    final whole = parts[0];
    final frac = parts.length > 1 ? parts[1] : '';
    if (frac.length > targetScale) {
      throw FormatException('Scale $targetScale too small for $value');
    }
    final padded = frac.padRight(targetScale, '0');
    final digits = '$whole$padded';
    final bi = BigInt.parse(digits);
    return neg ? -bi : bi;
  }

  static int _commonScale(DecimalQty a, DecimalQty b) {
    final s = a.scale > b.scale ? a.scale : b.scale;
    return s;
  }

  @override
  int compareTo(DecimalQty other) {
    final s = _commonScale(this, other);
    return toScaled(s).compareTo(other.toScaled(s));
  }

  bool operator >(DecimalQty o) => compareTo(o) > 0;
  bool operator <(DecimalQty o) => compareTo(o) < 0;
  bool operator >=(DecimalQty o) => compareTo(o) >= 0;
  bool operator <=(DecimalQty o) => compareTo(o) <= 0;

  DecimalQty operator +(DecimalQty o) {
    final s = _commonScale(this, o);
    return DecimalQty.fromScaled(toScaled(s) + o.toScaled(s), s);
  }

  DecimalQty operator -(DecimalQty o) {
    final s = _commonScale(this, o);
    return DecimalQty.fromScaled(toScaled(s) - o.toScaled(s), s);
  }

  /// Multiply two decimals exactly (result scale = sum of scales, trimmed).
  DecimalQty operator *(DecimalQty o) {
    final s = scale + o.scale;
    final product = toScaled(scale) * o.toScaled(o.scale);
    return DecimalQty.fromScaled(product, s);
  }

  factory DecimalQty.fromScaled(BigInt scaled, int scale) {
    if (scale < 0) throw ArgumentError('scale');
    final neg = scaled.isNegative;
    var digits = scaled.abs().toString();
    if (scale == 0) {
      return DecimalQty._(neg ? '-$digits' : digits);
    }
    if (digits.length <= scale) {
      digits = digits.padLeft(scale + 1, '0');
    }
    final cut = digits.length - scale;
    final whole = digits.substring(0, cut);
    final frac = digits.substring(cut);
    return DecimalQty.parse('${neg ? '-' : ''}$whole.$frac');
  }

  /// Money preview only — converts via minor units (scale 2) for display math.
  /// Not used as authoritative conversion storage.
  static int moneyMinorFromDecimalString(String raw) {
    final d = DecimalQty.parse(raw);
    // Treat as currency with 2 dp; reject >2 fractional without rounding up storage
    if (d.scale > 2) {
      throw FormatException('Money supports at most 2 decimal places');
    }
    return d.toScaled(2).toInt();
  }

  static String moneyDecimalFromMinor(int minor) {
    return DecimalQty.fromScaled(BigInt.from(minor), 2).value;
  }

  /// Suggest factor for same-dimension metric pairs (editable hint only).
  static DecimalQty? suggestMetricFactor({
    required String fromCode,
    required String toCode,
  }) {
    // Only kg↔g and L↔ml editable hints — packaging never auto-fills.
    final a = fromCode.toUpperCase();
    final b = toCode.toUpperCase();
    if ((a == 'KG' && b == 'G') || (a == 'G' && b == 'KG')) {
      return DecimalQty.parse('1000');
    }
    if ((a == 'L' && b == 'ML') || (a == 'ML' && b == 'L') || (a == 'LTR' && b == 'ML')) {
      return DecimalQty.parse('1000');
    }
    return null;
  }

  @override
  String toString() => value;

  @override
  bool operator ==(Object other) => other is DecimalQty && other.value == value;

  @override
  int get hashCode => value.hashCode;
}
