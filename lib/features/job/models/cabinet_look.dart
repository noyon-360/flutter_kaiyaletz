import 'dart:async';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../catalog/model/catalog_model.dart';
import 'layout_model.dart';

/// How the front of a cabinet is divided.
enum FrontStyle {
  /// One or two doors.
  doors,

  /// A stack of drawers ("Drawer Base").
  drawers,

  /// A drawer over doors: the usual base cabinet.
  drawerOverDoors,

  /// A false front over two doors.
  sink,

  /// Drawer, oven, door above ("Oven Cabinet").
  oven,

  /// Open niche under a door ("Microwave").
  microwave,

  /// A thin panel ("Filler").
  filler,
}

/// What a placed cabinet looks like: its finish colour, front layout, door
/// style and optional product photo. Built from the catalog product.
class CabinetLook {
  const CabinetLook({
    required this.color,
    required this.finish,
    this.shaker = false,
    this.photo,
    this.name = '',
  });

  final Color color;
  final String finish;
  final String name;

  /// Framed (shaker) doors; otherwise flat slab doors.
  final bool shaker;

  /// The product's first photo, when loaded.
  final ui.Image? photo;

  factory CabinetLook.of(CatalogModel p, {ui.Image? photo}) => CabinetLook(
    color: finishColor(p.finish),
    finish: p.finish,
    name: p.name,
    shaker: '${p.finish} ${p.name}'.toLowerCase().contains('shaker'),
    photo: photo,
  );

  /// Neutral look for a cabinet whose product isn't loaded.
  static const fallback = CabinetLook(color: Color(0xFFE3D5C1), finish: '');

  CabinetLook withPhoto(ui.Image? photo) => CabinetLook(
    color: color,
    finish: finish,
    name: name,
    shaker: shaker,
    photo: photo,
  );

  @override
  bool operator ==(Object other) =>
      other is CabinetLook &&
      other.color == color &&
      other.shaker == shaker &&
      other.photo == photo &&
      other.name == name;

  @override
  int get hashCode => Object.hash(color, shaker, photo, name);
}

/// Front layout from the product name and tier.
FrontStyle frontStyleOf(LayoutItem item) {
  final name = '${item.name ?? ''} ${item.sku}'.toLowerCase();
  if (name.contains('filler')) return FrontStyle.filler;
  if (name.contains('microwave')) return FrontStyle.microwave;
  if (name.contains('oven')) return FrontStyle.oven;
  if (name.contains('drawer')) return FrontStyle.drawers;
  if (name.contains('sink')) return FrontStyle.sink;
  return item.tier == LayoutTier.base
      ? FrontStyle.drawerOverDoors
      : FrontStyle.doors;
}

/// Paint colour for a finish name such as "White Shaker" or "Natural Oak".
/// The first matching word wins; unknown finishes get a warm neutral.
Color finishColor(String finish) {
  final f = finish.toLowerCase();
  const table = <(List<String>, Color)>[
    (['espresso', 'walnut', 'mocha', 'chocolate'], Color(0xFF5B3A29)),
    (['cherry', 'mahogany', 'chestnut'], Color(0xFF8A4B2F)),
    (
      ['oak', 'natural', 'wood', 'maple', 'birch', 'honey', 'pine', 'hickory'],
      Color(0xFFC79A64),
    ),
    (['black', 'onyx', 'charcoal', 'ebony'], Color(0xFF2D2D2F)),
    (['navy', 'blue', 'indigo', 'midnight'], Color(0xFF2F4462)),
    (['sage', 'green', 'olive', 'forest'], Color(0xFF7E8D6C)),
    (
      ['light grey', 'light gray', 'dove', 'pearl', 'silver'],
      Color(0xFFCDD0D1),
    ),
    (
      ['grey', 'gray', 'slate', 'stone', 'pebble', 'graphite'],
      Color(0xFF8E9497),
    ),
    (
      ['cream', 'ivory', 'antique', 'linen', 'almond', 'beige'],
      Color(0xFFEDE3CC),
    ),
    (['white', 'snow', 'alabaster', 'frost'], Color(0xFFF5F3EE)),
  ];
  for (final (words, color) in table) {
    if (words.any(f.contains)) return color;
  }
  return CabinetLook.fallback.color;
}

/// Looks for every product we know about, by product id.
Map<String, CabinetLook> looksFor(Iterable<CatalogModel> products) => {
  for (final p in products) p.id: CabinetLook.of(p),
};

/// A product photo decoded for painting; null when it can't be loaded.
/// Cached for the app's lifetime (photos are small and reused).
final productPhotoProvider = FutureProvider.family<ui.Image?, String>((
  ref,
  url,
) async {
  final completer = Completer<ui.Image?>();
  final stream = NetworkImage(url).resolve(ImageConfiguration.empty);
  late final ImageStreamListener listener;
  listener = ImageStreamListener(
    (info, _) {
      if (!completer.isCompleted) completer.complete(info.image);
      stream.removeListener(listener);
    },
    onError: (_, _) {
      if (!completer.isCompleted) completer.complete(null);
      stream.removeListener(listener);
    },
  );
  stream.addListener(listener);
  return completer.future.timeout(
    const Duration(seconds: 20),
    onTimeout: () => null,
  );
});
