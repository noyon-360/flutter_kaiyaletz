import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_kaiyaletz/features/job/models/cabinet_look.dart';
import 'package:flutter_kaiyaletz/features/job/widgets/elevation_view.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fixtures.dart';

/// Renders the client's room to a PNG and checks the cabinets are really
/// drawn with their finish colours (the old bug drew them ~30 mm wide).
void main() {
  testWidgets('elevation PNG shows cabinets in their colours', (tester) async {
    final layout = sampleLayout();
    final looks = {
      for (final p in [b36, db24, sb36, w3042, wmc, oc]) p.id: CabinetLook.of(p),
    };
    final png = await tester.runAsync(
      () => renderElevationPng(room, layout, looks: looks),
    );
    expect(png, isNotNull);
    expect(png!.length, greaterThan(5000));
    Directory('build/proof').createSync(recursive: true);
    File('build/proof/elevation.png').writeAsBytesSync(png);

    final image = (await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(png);
      return (await codec.getNextFrame()).image;
    }))!;
    final bytes = (await tester.runAsync(
      () => image.toByteData(format: ui.ImageByteFormat.rawRgba),
    ))!;
    bool has(int argb) {
      final r = (argb >> 16) & 0xFF, g = (argb >> 8) & 0xFF, b = argb & 0xFF;
      for (var i = 0; i < bytes.lengthInBytes; i += 4) {
        if ((bytes.getUint8(i) - r).abs() < 6 &&
            (bytes.getUint8(i + 1) - g).abs() < 6 &&
            (bytes.getUint8(i + 2) - b).abs() < 6) {
          return true;
        }
      }
      return false;
    }

    expect(has(finishColor('Navy Blue').toARGB32()), isTrue, reason: 'sink base navy');
    expect(has(finishColor('Natural Oak').toARGB32()), isTrue, reason: 'oven oak');
  });
}
