import 'package:material_ui/material_ui.dart';
import 'package:flutter_kaiyaletz/core/utils/units.dart';
import 'package:flutter_kaiyaletz/features/measure/widgets/mm_field.dart';
import 'package:flutter_test/flutter_test.dart';

/// The ft + in boxes as a parent uses them: every change is fed back in.
class _Host extends StatefulWidget {
  const _Host();
  @override
  State<_Host> createState() => HostState();
}

class HostState extends State<_Host> {
  int value = 3048; // 10' 0"
  void set(int mm) => setState(() => value = mm);

  @override
  Widget build(BuildContext context) => MmField(
    label: 'Length',
    value: value,
    onChanged: (mm) => setState(() => value = mm),
  );
}

Widget _app() => const MaterialApp(home: Scaffold(body: _Host()));

void main() {
  setUp(() => Units.system.value = UnitSystem.imperial);

  testWidgets('typing a fraction in inches is kept and read', (tester) async {
    await tester.pumpWidget(_app());
    final state = tester.state<HostState>(find.byType(_Host));
    final inches = find.byType(TextField).at(1);

    await tester.enterText(inches, '10 1/');
    await tester.pump();
    expect(find.text('10 1/'), findsOneWidget, reason: 'half-typed text is not overwritten');
    expect(state.value, 3048);

    await tester.enterText(inches, '10 1/2');
    await tester.pump();
    expect(find.text('10 1/2'), findsOneWidget);
    expect(state.value, Units.fromFeetInches(10, 10.5));
  });

  testWidgets('existing values show as fractions', (tester) async {
    await tester.pumpWidget(_app());
    final state = tester.state<HostState>(find.byType(_Host));
    state.set(Units.fromFeetInches(9, 10.125));
    await tester.pump();
    expect(find.text('10 1/8'), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
  });
}
