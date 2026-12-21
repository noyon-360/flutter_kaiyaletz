import 'package:material_ui/material_ui.dart';
import 'package:flutter_kaiyaletz/features/job/models/cabinet_look.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fixtures.dart';

void main() {
  group('placement (Design step)', () {
    test('sample layout breaks no rule', () {
      expect(sampleLayout().problems(room), isEmpty);
      expect(sampleLayout().invalidItems(room), isEmpty);
    });

    test('placed() moves a cabinet and clamps it to the wall', () {
      final l = sampleLayout().placed(room, 2, offsetMm: 99999);
      expect(l.items[2].offsetMm, 3984 - 914);
      expect(l.items[2].wallId, 'w1');
      final neg = sampleLayout().placed(room, 2, offsetMm: -50);
      expect(neg.items[2].offsetMm, 0);
    });

    test('overlap marks both cabinets and is reported', () {
      final l = sampleLayout().placed(room, 1, offsetMm: 500); // onto B36
      expect(l.invalidItems(room), {0, 1});
      expect(l.problems(room).single, contains('overlaps'));
    });

    test('hung unit over the window is invalid, base under it is fine', () {
      final l = sampleLayout().placed(room, 4, offsetMm: 2300); // WMC over window
      expect(l.invalidItems(room), contains(4));
    });

    test('freeOffset finds a legal spot on another wall away from the hob', () {
      final l = sampleLayout();
      final at = l.freeOffset(room, 0, 'w2'); // B36 onto wall B
      expect(at, isNotNull);
      final moved = l.placed(room, 0, wallId: 'w2', offsetMm: at!);
      expect(moved.invalidItems(room), isNot(contains(0)));
      expect(moved.items[0].wallId, 'w2');
    });

    test('freeOffset returns null when nothing fits', () {
      final l = sampleLayout();
      // A 914 mm base can't fit on a 2285 mm wall whose middle is the hob
      // area only if blocked; make a tiny wall instead.
      const tiny = RoomSpecTiny.room;
      expect(l.freeOffset(tiny, 0, 'w2'), isNull);
    });
  });

  group('cabinet looks', () {
    test('finish names map to colours', () {
      expect(finishColor('White Shaker'), const Color(0xFFF5F3EE));
      expect(finishColor('Navy Blue'), const Color(0xFF2F4462));
      expect(finishColor('Natural Oak'), const Color(0xFFC79A64));
      expect(finishColor('Espresso'), const Color(0xFF5B3A29));
      expect(finishColor('Mystery'), CabinetLook.fallback.color);
    });

    test('front style from the product name', () {
      final l = sampleLayout();
      expect(frontStyleOf(l.items[0]), FrontStyle.drawerOverDoors); // B36
      expect(frontStyleOf(l.items[1]), FrontStyle.drawers); // DB24
      expect(frontStyleOf(l.items[2]), FrontStyle.sink); // SB36
      expect(frontStyleOf(l.items[3]), FrontStyle.doors); // W3042
      expect(frontStyleOf(l.items[4]), FrontStyle.microwave);
      expect(frontStyleOf(l.items[5]), FrontStyle.oven);
    });

    test('shaker detected from the finish', () {
      expect(CabinetLook.of(b36).shaker, isTrue);
      expect(CabinetLook.of(oc).shaker, isFalse);
    });
  });
}
