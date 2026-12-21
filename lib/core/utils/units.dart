import 'package:flutter/widgets.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Feet/inches or metric. Everything is stored and sent in mm; this only
/// changes what the user sees and types.
enum UnitSystem { imperial, metric }

extension UnitSystemX on UnitSystem {
  String get label => switch (this) {
    UnitSystem.imperial => 'ft / in',
    UnitSystem.metric => 'Metric',
  };
}

/// App-wide measurement units, plus formatting and parsing of lengths.
///
/// [system] is a [ValueNotifier] so the app root rebuilds when it changes
/// (see main.dart); painters read [current] directly.
class Units {
  Units._();

  static const mmPerInch = 25.4;
  static const _box = 'settings';
  static const _key = 'unitSystem';

  /// Imperial by default: the app is sold in the US.
  static final ValueNotifier<UnitSystem> system = ValueNotifier(
    UnitSystem.imperial,
  );

  static UnitSystem get current => system.value;

  /// Reads the saved choice. Call after Hive.initFlutter().
  static Future<void> load() async {
    final box = await Hive.openBox(_box);
    final saved = box.get(_key);
    system.value = UnitSystem.values.firstWhere(
      (s) => s.name == saved,
      orElse: () => UnitSystem.imperial,
    );
  }

  static Future<void> set(UnitSystem value) async {
    if (system.value == value) return;
    system.value = value;
    _rebuildAll();
    if (Hive.isBoxOpen(_box)) await Hive.box(_box).put(_key, value.name);
  }

  /// Every screen formats lengths at build time, so mark the whole tree
  /// dirty. Routes and their state stay as they are.
  static void _rebuildAll() {
    void mark(Element e) {
      e.markNeedsBuild();
      e.visitChildren(mark);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(mark);
  }

  // ── Formatting ──────────────────────────────────────────────────────────

  /// Room-scale length: `13' 0 7/8"` or `3.98 m`.
  static String length(num mm, {UnitSystem? units}) {
    if ((units ?? current) == UnitSystem.metric) {
      return '${(mm / 1000).toStringAsFixed(2)} m';
    }
    final eighths = (mm / mmPerInch * 8).round();
    final feet = eighths ~/ 96;
    final inches = _inches(eighths % 96);
    if (feet == 0) return '$inches"';
    // 13' 0 7/8" rather than 13' 7/8", which is easy to misread.
    final padded = eighths % 96 < 8 && eighths % 8 != 0 ? '0 $inches' : inches;
    return "$feet' $padded\"";
  }

  /// Cabinet-scale size: `30"` / `34 1/2"` or `762 mm`.
  static String size(num mm, {UnitSystem? units}) {
    if ((units ?? current) == UnitSystem.metric) return '${mm.round()} mm';
    return '${_inches((mm / mmPerInch * 8).round())}"';
  }

  /// `30 × 34 1/2 × 24 in` or `762 × 876 × 610 mm` (width × height × depth).
  static String sizes(num w, num h, num d, {UnitSystem? units}) {
    final u = units ?? current;
    if (u == UnitSystem.metric) {
      return '${w.round()} × ${h.round()} × ${d.round()} mm';
    }
    String i(num mm) => _inches((mm / mmPerInch * 8).round());
    return '${i(w)} × ${i(h)} × ${i(d)} in';
  }

  /// "34 1/2" for 276 eighths; "0" for 0.
  static String _inches(int eighths) {
    final whole = eighths ~/ 8;
    final rest = eighths % 8;
    if (rest == 0) return '$whole';
    final g = rest.gcd(8);
    final fraction = '${rest ~/ g}/${8 ~/ g}';
    return whole == 0 ? fraction : '$whole $fraction';
  }

  // ── Input ───────────────────────────────────────────────────────────────

  /// Splits [mm] into the (feet, inches) shown in the two imperial inputs.
  /// Inches keep up to 3 decimals (1/8" steps).
  static (int, double) toFeetInches(num mm) {
    final eighths = (mm / mmPerInch * 8).round();
    return (eighths ~/ 96, (eighths % 96) / 8);
  }

  /// Inches for the inch box: "10 1/8", "0", "7 1/2" (nearest 1/8").
  static String inchText(double inches) => _inches((inches * 8).round());

  /// Reads the inch box: "10", "10.125", "10 1/8", "1/2"; null if unreadable.
  static double? parseInches(String text) {
    final t = text.trim();
    return t.isEmpty ? 0 : _parseInches(t.replaceAll(RegExp(r'\s+'), ' '));
  }

  static int fromFeetInches(num feet, num inches) =>
      ((feet * 12 + inches) * mmPerInch).round();

  /// Parses free text in either system into mm, or null.
  ///
  /// Imperial: `13' 4"`, `13ft 4 1/2in`, `160` (inches), `7 7/8`, `34.5`.
  /// Metric: `3984` (mm), `3984 mm`, `398.4 cm`, `3.98 m`.
  static int? parse(String text, {UnitSystem? units}) {
    final t = text.trim().toLowerCase();
    if (t.isEmpty) return null;
    return (units ?? current) == UnitSystem.metric
        ? _parseMetric(t)
        : _parseImperial(t);
  }

  static int? _parseMetric(String t) {
    final m = RegExp(r'^(\d+(?:\.\d+)?)\s*(mm|cm|m)?$').firstMatch(t);
    if (m == null) return null;
    final v = double.parse(m.group(1)!);
    final factor = switch (m.group(2)) {
      'm' => 1000,
      'cm' => 10,
      _ => 1,
    };
    return (v * factor).round();
  }

  static int? _parseImperial(String t) {
    final s = t
        .replaceAll(RegExp(r'feet|foot|ft'), "'")
        .replaceAll(RegExp(r'inches|inch|in'), '"')
        .replaceAll('’', "'")
        .replaceAll('”', '"');
    var feet = 0.0;
    var rest = s;
    final q = s.indexOf("'");
    if (q >= 0) {
      final f = double.tryParse(s.substring(0, q).trim());
      if (f == null) return null;
      feet = f;
      rest = s.substring(q + 1);
    }
    rest = rest.replaceAll('"', '').replaceAll('-', ' ').trim();
    final inches = rest.isEmpty ? 0.0 : _parseInches(rest);
    if (inches == null) return null;
    return ((feet * 12 + inches) * mmPerInch).round();
  }

  static double? _parseInches(String s) {
    final dec = RegExp(r'^\d+(?:\.\d+)?$');
    if (dec.hasMatch(s)) return double.parse(s);
    final mixed = RegExp(r'^(\d+)\s+(\d+)/(\d+)$').firstMatch(s);
    final frac = RegExp(r'^(\d+)/(\d+)$').firstMatch(s);
    if (mixed != null) {
      final den = int.parse(mixed.group(3)!);
      if (den == 0) return null;
      return int.parse(mixed.group(1)!) + int.parse(mixed.group(2)!) / den;
    }
    if (frac != null) {
      final den = int.parse(frac.group(2)!);
      if (den == 0) return null;
      return int.parse(frac.group(1)!) / den;
    }
    return null;
  }

  /// Rounds trailing zeros away: 7.5 → "7.5", 7.0 → "7".
  static String trim(double v) {
    final s = v.toStringAsFixed(3);
    return s.contains('.')
        ? s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '')
        : s;
  }
}
