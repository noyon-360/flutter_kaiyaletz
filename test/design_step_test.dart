import 'dart:math';

import 'package:dartz/dartz.dart';
import 'package:flutter_kaiyaletz/core/common/models/network_failure.dart';
import 'package:flutter_kaiyaletz/core/common/models/network_result.dart';
import 'package:flutter_kaiyaletz/core/common/models/network_success.dart';
import 'package:flutter_kaiyaletz/core/utils/app_snackbar.dart';
import 'package:flutter_kaiyaletz/core/utils/units.dart';
import 'package:flutter_kaiyaletz/features/catalog/controller/catalog_cotroller.dart';
import 'package:flutter_kaiyaletz/features/job/controller/job_controller.dart';
import 'package:flutter_kaiyaletz/features/job/models/layout_model.dart';
import 'package:flutter_kaiyaletz/features/job/models/single_job_reponse_model.dart';
import 'package:flutter_kaiyaletz/features/job/repos/job_repo.dart';
import 'package:flutter_kaiyaletz/features/job/screens/job_steps_screen.dart';
import 'package:flutter_kaiyaletz/features/job/widgets/elevation_view.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fixtures.dart';

final catalog = [b36, db24, sb36, w3042, wmc, oc];

class FakeJobController extends JobController {
  FakeJobController(this.initial);
  final JobState initial;

  @override
  JobState build() => initial;
}

class FakeCatalogController extends CatalogController {
  @override
  CatalogState build() => CatalogState(catalogs: catalog, page: 1, totalPages: 1);
}

/// Records calls; answers replace like the backend does.
class FakeJobRepo implements JobRepo {
  final calls = <String>[];

  @override
  NetworkResult<Map<String, dynamic>> replaceDesignItem({
    required String jobId,
    required int index,
    required String productId,
    required JobLayout layout,
  }) async {
    calls.add('replace:$index:$productId');
    final p = catalog.firstWhere((c) => c.id == productId);
    final old = layout.items[index];
    // Like the server: swap the cabinet, then sort by wall and position.
    final fresh = itemOf(p, old.wallId, old.offsetMm);
    final items = [
      for (var n = 0; n < layout.items.length; n++)
        n == index ? fresh : layout.items[n],
    ]..sort((a, b) => a.wallId == b.wallId
        ? a.offsetMm.compareTo(b.offsetMm)
        : a.wallId.compareTo(b.wallId));
    return Right(
      NetworkSuccess(
        statusCode: 200,
        message: 'Replaced with ${p.sku}',
        data: {
          'layout': JobLayout(engine: layout.engine, items: items).toJson(),
          'index': items.indexOf(fresh),
          'selectedProducts': [
            for (final i in items) {'productId': {'_id': i.productId}, 'quantity': 1},
          ],
        },
      ),
    );
  }

  @override
  NetworkResult<Map<String, dynamic>> saveDesign({
    required String jobId,
    required JobLayout layout,
    dynamic layoutPng,
  }) async {
    calls.add('saveDesign');
    return const Left(NetworkFailure(message: 'not used', statusCode: 500));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

late FakeJobRepo repo;
late ProviderContainer container;

Future<void> pumpDesign(WidgetTester tester, {JobLayout? layout}) async {
  tester.view.physicalSize = const Size(430 * 3, 2400 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);

  repo = FakeJobRepo();
  container = ProviderContainer(
    overrides: [
      jobRepo.overrideWithValue(repo),
      catalogProvider.overrideWith(FakeCatalogController.new),
      jobProvider.overrideWith(
        () => FakeJobController(
          JobState(
            singleJob: SingleJobResponseModel(
              id: 'job-1',
              jobRef: 'J-1',
              date: DateTime(2026),
              customerName: 'Test',
              propertyAddress: '1 Test St',
              phoneNumber: '000',
              emailAddress: 'test@example.com',
              status: 'in_progress',
              currentStep: 6,
              createdAt: DateTime(2026),
            ),
            currentStep: 6,
            roomDraft: room,
            layout: layout ?? sampleLayout(),
          ),
        ),
      ),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        scaffoldMessengerKey: AppSnackbar.key,
        home: const Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: DesignStep(),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

JobLayout layoutNow() => container.read(jobProvider).layout!;

/// Screen point at the middle of item [n], using the painter's geometry.
Offset centreOf(WidgetTester tester, int n) {
  final item = layoutNow().items[n];
  final w = room.walls.indexWhere((x) => x.id == item.wallId);
  final box = find.byType(WallElevation).at(w);
  final rect = tester.getRect(box);
  // Mirrors _Geo in elevation_view.dart (pad 16, header 22; border 1px).
  final size = Size(rect.width - 2, rect.height - 2);
  final wall = room.walls[w];
  final scale = min(
    (size.width - 32) / wall.lengthMm,
    (size.height - 16 - 22) / room.ceilingHeightMm,
  );
  final left = (size.width - wall.lengthMm * scale) / 2;
  final floorY = size.height - 16;
  final bottom = item.tier == LayoutTier.wall ? 1450 : 0;
  return rect.topLeft +
      const Offset(1, 1) +
      Offset(
        left + (item.offsetMm + item.widthMm / 2) * scale,
        floorY - (bottom + item.heightMm / 2) * scale,
      );
}

void main() {
  setUp(() => Units.system.value = UnitSystem.imperial);

  testWidgets('draws every wall and no problems for a valid layout', (tester) async {
    await pumpDesign(tester);
    expect(find.byType(WallElevation), findsNWidgets(2));
    expect(find.byKey(const ValueKey('design-problems')), findsNothing);
    expect(find.text('Colors & style'), findsOneWidget);
    expect(find.text('Photos'), findsOneWidget);
  });

  testWidgets('tap selects a cabinet and shows its size in inches and finish', (tester) async {
    await pumpDesign(tester);
    await tester.tapAt(centreOf(tester, 0));
    await tester.pump();
    expect(find.byKey(const ValueKey('design-selected')), findsOneWidget);
    expect(find.text('Base Cabinet 36'), findsOneWidget);
    expect(find.textContaining('36 × 34 1/2 × 24 in'), findsOneWidget);
    expect(find.textContaining('White Shaker'), findsOneWidget);
  });

  testWidgets('dragging a cabinet onto another marks it red and blocks saving', (tester) async {
    await pumpDesign(tester);
    final from = centreOf(tester, 2); // SB36 at 2193 mm
    await tester.dragFrom(from, const Offset(-120, 0)); // onto DB24
    await tester.pump();
    expect(layoutNow().items[2].offsetMm, lessThan(2193));
    expect(find.byKey(const ValueKey('design-problems')), findsOneWidget);
    expect(find.textContaining('overlaps'), findsWidgets);

    await container.read(jobProvider.notifier).continueStep();
    await tester.pump();
    expect(container.read(jobProvider).currentStep, 6); // stayed on Design
    expect(repo.calls, isNot(contains('saveDesign')));
  });

  testWidgets('position slider moves the selected cabinet along its wall', (tester) async {
    await pumpDesign(tester);
    await tester.tapAt(centreOf(tester, 2));
    await tester.pump();
    final slider = find.byKey(const ValueKey('design-position'));
    await tester.ensureVisible(slider);
    await tester.drag(slider, const Offset(200, 0));
    await tester.pump();
    expect(layoutNow().items[2].offsetMm, greaterThan(2193));
    expect(layoutNow().items[2].wallId, 'w1');
  });

  testWidgets('wall chip moves the cabinet to a free spot on that wall', (tester) async {
    await pumpDesign(tester);
    await tester.tapAt(centreOf(tester, 0)); // B36 on wall A
    await tester.pump();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Wall B'));
    await tester.pump();
    final moved = layoutNow();
    expect(moved.items[0].wallId, 'w2');
    expect(moved.invalidItems(room), isEmpty);
    expect(find.byKey(const ValueKey('design-problems')), findsNothing);
  });

  testWidgets('replace opens the catalog with search and swaps the cabinet', (tester) async {
    await pumpDesign(tester);
    await tester.tapAt(centreOf(tester, 0)); // B36
    await tester.pump();
    final replace = find.byKey(const ValueKey('design-replace'));
    await tester.ensureVisible(replace);
    await tester.tap(replace);
    await tester.pumpAndSettle();

    // Only base cabinets are offered; the current one is marked.
    expect(find.text('Replace with a base cabinet'), findsOneWidget);
    expect(find.text('Current cabinet'), findsOneWidget);
    expect(find.text('Wall Cabinet 30x42'), findsNothing);

    await tester.enterText(find.byType(TextField).last, 'drawer');
    await tester.pump();
    expect(find.text('Sink Base Cabinet 36'), findsNothing);
    await tester.tap(find.text('Drawer Base Cabinet 24').last);
    await tester.pumpAndSettle();

    expect(repo.calls, contains('replace:0:p-db24'));
    expect(layoutNow().items[0].sku, 'DB24');
    expect(container.read(jobProvider).selectedQty['p-db24'], 1);
  }, skip: false);

  testWidgets('replace after moving a cabinet swaps the selected one', (tester) async {
    await pumpDesign(tester);
    // DB24 to the corner, B36 after it: the list is now out of order.
    final job = container.read(jobProvider.notifier);
    job.placeItem(1, offsetMm: 0);
    job.placeItem(0, offsetMm: 610);
    await tester.pump();
    expect(layoutNow().items[0].sku, 'B36');
    expect(layoutNow().items[0].offsetMm, 610);
    expect(layoutNow().invalidItems(room), isEmpty);
    await tester.tapAt(centreOf(tester, 0));
    await tester.pump();
    expect(find.text('Base Cabinet 36'), findsWidgets);

    final replace = find.byKey(const ValueKey('design-replace'));
    await tester.ensureVisible(replace);
    await tester.tap(replace);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sink Base Cabinet 36').last);
    await tester.pumpAndSettle();

    // B36 is gone, DB24 is untouched, the new cabinet stays selected.
    final skus = layoutNow().items.map((i) => i.sku).toList();
    expect(skus, isNot(contains('B36')));
    expect(skus.where((s) => s == 'DB24').length, 1);
    expect(skus.where((s) => s == 'SB36').length, 2);
    final panel = find.byKey(const ValueKey('design-selected'));
    expect(find.descendant(of: panel, matching: find.text('Sink Base Cabinet 36')), findsOneWidget);
  });

  testWidgets('switching to metric shows millimetres', (tester) async {
    await pumpDesign(tester);
    await tester.tapAt(centreOf(tester, 0));
    await tester.pump();
    await Units.set(UnitSystem.metric);
    await tester.pump();
    expect(find.textContaining('914 × 876 × 610 mm'), findsOneWidget);
    expect(find.textContaining('From the left: 0.00 m'), findsOneWidget);
  });
}
