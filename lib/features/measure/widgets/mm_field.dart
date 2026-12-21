import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../core/common/widgets/app_text_field.dart';
import '../../../core/utils/units.dart';

/// Length input in the app's [Units]: feet + inches boxes, or millimetres.
/// The value is always mm. Reports only parsable values, and follows
/// [value] when it changes from outside (e.g. a new scan or shape).
class MmField extends StatelessWidget {
  const MmField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => LengthField(
    label: label,
    value: value,
    onChanged: (mm) {
      if (mm != null) onChanged(mm);
    },
  );
}

/// [MmField] that may be left empty (reported as null), for values that
/// fall back to something else, named in [hint].
class OptionalMmField extends StatelessWidget {
  const OptionalMmField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.hint,
  });

  final String label;
  final int? value;
  final String? hint;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) => LengthField(
    label: label,
    value: value,
    hint: hint,
    optional: true,
    onChanged: onChanged,
  );
}

class LengthField extends StatefulWidget {
  const LengthField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.hint,
    this.optional = false,
  });

  final String label;
  final int? value;
  final String? hint;
  final bool optional;
  final ValueChanged<int?> onChanged;

  @override
  State<LengthField> createState() => _LengthFieldState();
}

class _LengthFieldState extends State<LengthField> {
  final _feet = TextEditingController();
  final _inches = TextEditingController();
  final _mm = TextEditingController();
  late UnitSystem _shown;

  @override
  void initState() {
    super.initState();
    _shown = Units.current;
    _fill(widget.value);
  }

  void _fill(int? mm) {
    if (mm == null) {
      _feet.text = '';
      _inches.text = '';
      _mm.text = '';
      return;
    }
    final (ft, inch) = Units.toFeetInches(mm);
    _feet.text = '$ft';
    _inches.text = Units.inchText(inch);
    _mm.text = '$mm';
  }

  /// mm for what is typed now; null when empty or unreadable.
  int? get _typed {
    if (Units.current == UnitSystem.metric) return int.tryParse(_mm.text);
    if (_feet.text.isEmpty && _inches.text.isEmpty) return null;
    final ft = int.tryParse(_feet.text.isEmpty ? '0' : _feet.text);
    final inch = Units.parseInches(_inches.text);
    if (ft == null || inch == null) return null;
    return Units.fromFeetInches(ft, inch);
  }

  bool get _isEmpty => Units.current == UnitSystem.metric
      ? _mm.text.isEmpty
      : _feet.text.isEmpty && _inches.text.isEmpty;

  @override
  void didUpdateWidget(LengthField old) {
    super.didUpdateWidget(old);
    final typed = _typed;
    // 1/8" rounding is up to 1.6 mm, so small differences are our own echo.
    final differs = widget.value == null
        ? !_isEmpty
        // Half-typed text ("10 1/") is left alone until it reads as a number.
        : typed == null
        ? _isEmpty
        : (typed - widget.value!).abs() > 2;
    if (_shown != Units.current || differs) {
      _shown = Units.current;
      _fill(widget.value);
    }
  }

  void _report() {
    if (widget.optional && _isEmpty) return widget.onChanged(null);
    final mm = _typed;
    if (mm != null) widget.onChanged(mm);
  }

  @override
  void dispose() {
    _feet.dispose();
    _inches.dispose();
    _mm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (Units.current == UnitSystem.metric) {
      return AppTextField(
        label: '${widget.label} (mm)',
        hint: widget.hint,
        controller: _mm,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        onChanged: (_) => _report(),
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: AppTextField(
            label: '${widget.label} (ft)',
            hint: widget.hint,
            controller: _feet,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (_) => _report(),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: AppTextField(
            label: 'in',
            controller: _inches,
            hint: 'e.g. 10 1/2',
            keyboardType: TextInputType.text,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9 ./]')),
              LengthLimitingTextInputFormatter(9),
            ],
            onChanged: (_) => _report(),
          ),
        ),
      ],
    );
  }
}

/// Angle input in degrees, one decimal place.
class DegreesField extends StatefulWidget {
  const DegreesField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  State<DegreesField> createState() => _DegreesFieldState();
}

class _DegreesFieldState extends State<DegreesField> {
  late final _controller = TextEditingController(text: _text(widget.value));

  // 90.0 → "90", 92.5 → "92.5".
  static String _text(double deg) =>
      deg == deg.roundToDouble() ? '${deg.round()}' : deg.toStringAsFixed(1);

  @override
  void didUpdateWidget(DegreesField old) {
    super.didUpdateWidget(old);
    if (double.tryParse(_controller.text) != widget.value) {
      _controller.text = _text(widget.value);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppTextField(
      label: widget.label,
      controller: _controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'^\d{0,3}(\.\d?)?')),
      ],
      onChanged: (text) {
        final deg = double.tryParse(text);
        if (deg != null) widget.onChanged(deg);
      },
    );
  }
}
