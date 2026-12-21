import 'package:material_ui/material_ui.dart';

import '../../theme/app_text_styles.dart';
import '../../utils/units.dart';

/// "Measurement units" over [ft / in | Metric]. Changing it redraws every screen.
class UnitToggle extends StatelessWidget {
  const UnitToggle({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UnitSystem>(
      valueListenable: Units.system,
      builder: (context, system, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Measurement units', style: AppTextStyles.inputLabel),
          const SizedBox(height: 8),
          SegmentedButton<UnitSystem>(
            showSelectedIcon: false,
            segments: [
              for (final s in UnitSystem.values)
                ButtonSegment(value: s, label: Text(s.label)),
            ],
            selected: {system},
            onSelectionChanged: (s) => Units.set(s.single),
          ),
        ],
      ),
    );
  }
}
