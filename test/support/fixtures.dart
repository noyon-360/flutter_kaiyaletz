import 'package:flutter_kaiyaletz/features/catalog/model/catalog_model.dart';
import 'package:flutter_kaiyaletz/features/job/models/layout_model.dart';
import 'package:flutter_kaiyaletz/features/measure/model/room_spec.dart';

/// The client's L kitchen from the TestFlight screenshots: Wall A 3984 mm
/// with a window, Wall B 2285 mm with the hob.
const room = RoomSpec(
  shape: RoomShape.l,
  ceilingHeightMm: 2438,
  source: CaptureSource.manual,
  walls: [
    RoomWall(
      id: 'w1',
      lengthMm: 3984,
      openings: [
        RoomOpening(type: OpeningType.window, offsetMm: 2200, widthMm: 900, sillMm: 1000),
      ],
    ),
    RoomWall(
      id: 'w2',
      lengthMm: 2285,
      openings: [RoomOpening(type: OpeningType.hob, offsetMm: 1000, widthMm: 760)],
    ),
  ],
);

CatalogModel product(
  String id,
  String sku,
  String name,
  ProductCategory category,
  double w,
  double h,
  double d, {
  String finish = 'White Shaker',
  double price = 200,
}) => CatalogModel(
  id: id,
  sku: sku,
  name: name,
  category: category,
  finish: finish,
  price: price,
  isActive: true,
  width: w,
  height: h,
  depth: d,
);

// Sizes in mm, as the backend now always sends them (30" = 762 mm).
final b36 = product('p-b36', 'B36', 'Base Cabinet 36', ProductCategory.base, 914, 876, 610);
final db24 = product('p-db24', 'DB24', 'Drawer Base Cabinet 24', ProductCategory.base, 610, 876, 610);
final sb36 = product('p-sb36', 'SB36', 'Sink Base Cabinet 36', ProductCategory.base, 914, 876, 610, finish: 'Navy Blue');
final w3042 = product('p-w3042', 'W3042', 'Wall Cabinet 30x42', ProductCategory.wall, 762, 1067, 305);
final wmc = product('p-wmc', 'WMC3015', 'Wall Microwave Cabinet 30x15', ProductCategory.wall, 762, 381, 610);
final oc = product('p-oc', 'OC3084', 'Oven Cabinet 30x84', ProductCategory.tall, 762, 2134, 610, finish: 'Natural Oak');

LayoutItem itemOf(CatalogModel p, String wallId, int offsetMm) => LayoutItem(
  productId: p.id,
  sku: p.sku,
  name: p.name,
  tier: switch (p.category) {
    ProductCategory.wall => LayoutTier.wall,
    ProductCategory.tall => LayoutTier.tall,
    _ => LayoutTier.base,
  },
  wallId: wallId,
  offsetMm: offsetMm,
  widthMm: p.width.round(),
  heightMm: p.height.round(),
  depthMm: p.depth.round(),
);

/// A valid arrangement of the products above.
JobLayout sampleLayout() => JobLayout(
  engine: 'rules-v1',
  items: [
    itemOf(b36, 'w1', 0),
    itemOf(db24, 'w1', 914),
    itemOf(sb36, 'w1', 2193),
    itemOf(w3042, 'w1', 0),
    itemOf(wmc, 'w1', 762),
    itemOf(oc, 'w1', 3150),
  ],
);

/// Wall B only 500 mm long: no base cabinet fits.
class RoomSpecTiny {
  static const room = RoomSpec(
    shape: RoomShape.l,
    ceilingHeightMm: 2438,
    source: CaptureSource.manual,
    walls: [
      RoomWall(id: 'w1', lengthMm: 3984),
      RoomWall(id: 'w2', lengthMm: 500),
    ],
  );
}
