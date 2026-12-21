import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/units.dart';
import '../../measure/model/room_spec.dart';
import '../../measure/widgets/room_plan_view.dart';
import '../models/cabinet_look.dart';
import '../models/layout_model.dart';

// Drawing assumptions, in mm. The layout only stores horizontal positions.
const _wallUnitBottomMm = 1450; // underside of hung units above the worktop
const _worktopMm = 900;
const _worktopThicknessMm = 38;
const _toeKickMm = 100;
const _drawerMm = 150; // top drawer / false front height
// Used when a door or window has no measured height.
const _doorHeightMm = 2040;
const _windowHeightMm = 1100;

const _pad = 16.0;
const _header = 22.0;

const _wallColor = Color(0xFFF7F3EC);
const _worktopColor = Color(0xFFD9D4CC);
const _handleColor = Color(0xFF55575A);

/// Front view of one wall with its cabinets, drawn in their finish colours
/// (or as product photos with [photos]). Tap a cabinet to select it; drag
/// it along the wall when [onDragItem] is set.
class WallElevation extends StatefulWidget {
  const WallElevation({
    super.key,
    required this.room,
    required this.layout,
    required this.wallIndex,
    this.looks = const {},
    this.photos = false,
    this.selected,
    this.invalid = const {},
    this.onTapItem,
    this.onDragItem,
    this.onDragEnd,
  });

  final RoomSpec room;
  final JobLayout layout;
  final int wallIndex;

  /// By product id; unknown products use [CabinetLook.fallback].
  final Map<String, CabinetLook> looks;

  /// Paint product photos on the cabinets where loaded.
  final bool photos;

  /// Index into [JobLayout.items].
  final int? selected;

  /// Items breaking a placement rule, outlined in red.
  final Set<int> invalid;

  /// Called with the tapped item's index, or null for empty space.
  final ValueChanged<int?>? onTapItem;

  /// Called while dragging item [index] with its new left edge in mm.
  final void Function(int index, int offsetMm)? onDragItem;
  final VoidCallback? onDragEnd;

  @override
  State<WallElevation> createState() => _WallElevationState();
}

class _WallElevationState extends State<WallElevation> {
  int? _dragging;
  double _startOffsetMm = 0;
  double _dxPx = 0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(
          constraints.maxWidth,
          _heightFor(
            constraints.maxWidth,
            widget.room,
            widget.wallIndex,
            maxHeight: 300,
          ),
        );
        final painter = ElevationPainter(
          room: widget.room,
          layout: widget.layout,
          wallIndex: widget.wallIndex,
          looks: widget.looks,
          photos: widget.photos,
          selected: widget.selected,
          invalid: widget.invalid,
          units: Units.current,
        );
        final canDrag = widget.onDragItem != null;
        return GestureDetector(
          onTapUp: widget.onTapItem == null
              ? null
              : (d) => widget.onTapItem!(painter.itemAt(size, d.localPosition)),
          onHorizontalDragStart: !canDrag
              ? null
              : (d) {
                  final n = painter.itemAt(size, d.localPosition);
                  if (n == null) return;
                  widget.onTapItem?.call(n);
                  _dragging = n;
                  _startOffsetMm = widget.layout.items[n].offsetMm.toDouble();
                  _dxPx = 0;
                },
          onHorizontalDragUpdate: !canDrag
              ? null
              : (d) {
                  final n = _dragging;
                  if (n == null) return;
                  _dxPx += d.delta.dx;
                  final mm = _startOffsetMm + _dxPx * painter.mmPerPx(size);
                  // 5 mm steps keep the readout calm while dragging.
                  widget.onDragItem!(n, (mm / 5).round() * 5);
                },
          onHorizontalDragEnd: !canDrag
              ? null
              : (_) {
                  if (_dragging == null) return;
                  _dragging = null;
                  widget.onDragEnd?.call();
                },
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.border),
            ),
            child: CustomPaint(size: size, painter: painter),
          ),
        );
      },
    );
  }
}

double _heightFor(
  double width,
  RoomSpec room,
  int wallIndex, {
  required double maxHeight,
}) {
  final wall = room.walls[wallIndex];
  final scale = (width - _pad * 2) / wall.lengthMm;
  final ceiling = wall.highestCeilingMm(room.ceilingHeightMm);
  return min(ceiling * scale + _pad + _header, maxHeight);
}

/// mm → px for one wall drawn into [size]: floor at the bottom, centred.
class _Geo {
  factory _Geo(Size size, int lengthMm, int ceilingMm) {
    final scale = min(
      (size.width - _pad * 2) / lengthMm,
      (size.height - _pad - _header) / ceilingMm,
    );
    return _Geo._(
      scale,
      size.height - _pad,
      (size.width - lengthMm * scale) / 2,
    );
  }

  const _Geo._(this.scale, this.floorY, this.left);

  final double scale;
  final double floorY;
  final double left;

  double x(num mm) => left + mm * scale;
  double y(num mm) => floorY - mm * scale;

  /// [x0]/[w] along the wall, [y0]/[h] up from the floor.
  Rect rect(num x0, num w, num y0, num h) =>
      Rect.fromLTRB(x(x0), y(y0 + h), x(x0 + w), y(y0));
}

class ElevationPainter extends CustomPainter {
  ElevationPainter({
    required this.room,
    required this.layout,
    required this.wallIndex,
    this.looks = const {},
    this.photos = false,
    this.selected,
    this.invalid = const {},
    UnitSystem? units,
  }) : units = units ?? Units.current;

  final RoomSpec room;
  final JobLayout layout;
  final int wallIndex;
  final Map<String, CabinetLook> looks;
  final bool photos;
  final int? selected;
  final Set<int> invalid;
  final UnitSystem units;

  RoomWall get _wall => room.walls[wallIndex];

  /// Ceiling at the wall's left and right ends.
  int get _ceilingStartMm => _wall.heightMm ?? room.ceilingHeightMm;
  int get _ceilingEndMm => _wall.heightEndMm ?? _ceilingStartMm;

  /// Taller end of the wall; the drawing is scaled to fit it.
  int get _drawHeightMm => max(_ceilingStartMm, _ceilingEndMm);

  /// Bottom and height of an item, in mm from the floor.
  (int, int) _band(LayoutItem i) {
    final ceiling = room.lowestCeilingMm(wallIndex);
    return switch (i.tier) {
      .wall => (min(_wallUnitBottomMm, ceiling - i.heightMm), i.heightMm),
      _ => (0, min(i.heightMm, ceiling)),
    };
  }

  Iterable<int> get _indexes sync* {
    for (var n = 0; n < layout.items.length; n++) {
      if (layout.items[n].wallId == _wall.id) yield n;
    }
  }

  /// Wall millimetres per screen pixel, for dragging.
  double mmPerPx(Size size) =>
      1 / _Geo(size, _wall.lengthMm, _drawHeightMm).scale;

  /// Index of the item under [point], hung units checked first.
  int? itemAt(Size size, Offset point) {
    final geo = _Geo(size, _wall.lengthMm, _drawHeightMm);
    final ordered = _indexes.toList()
      ..sort(
        (a, b) => (layout.items[a].tier == .wall ? 0 : 1).compareTo(
          layout.items[b].tier == .wall ? 0 : 1,
        ),
      );
    for (final n in ordered) {
      final item = layout.items[n];
      final (bottom, height) = _band(item);
      if (geo
          .rect(item.offsetMm, item.widthMm, bottom, height)
          .contains(point)) {
        return n;
      }
    }
    return null;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final geo = _Geo(size, _wall.lengthMm, _drawHeightMm);
    final line = Paint()
      ..color = AppColors.textDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    _text(
      canvas,
      Offset(_pad, 4),
      '${wallName(wallIndex)} · ${Units.length(_wall.lengthMm, units: units)}',
      AppTextStyles.caption,
    );

    // Room outline: floor, wall ends, ceiling (sloped if measured so).
    final outline = Path()
      ..moveTo(geo.x(0), geo.y(0))
      ..lineTo(geo.x(0), geo.y(_ceilingStartMm))
      ..lineTo(geo.x(_wall.lengthMm), geo.y(_ceilingEndMm))
      ..lineTo(geo.x(_wall.lengthMm), geo.y(0))
      ..close();
    canvas.drawPath(outline, Paint()..color = _wallColor);
    canvas.drawPath(outline, line..color = AppColors.borderCard);

    _paintOpenings(canvas, geo);

    for (final f in layout.fillers.where((f) => f.wallId == _wall.id)) {
      final (bottom, height) = f.tier == .wall
          ? (_wallUnitBottomMm, 720)
          : (0, _worktopMm - _worktopThicknessMm);
      canvas.drawRect(
        geo.rect(f.offsetMm, f.widthMm, bottom, height),
        Paint()..color = AppColors.progressEmpty,
      );
    }

    final mine = _indexes.toList();

    // Worktop over each base cabinet, under the hung units.
    for (final n in mine) {
      final item = layout.items[n];
      if (item.tier != .base) continue;
      final (_, height) = _band(item);
      final top = geo.rect(
        item.offsetMm - 10,
        item.widthMm + 20,
        height,
        _worktopThicknessMm,
      );
      canvas.drawRect(top, Paint()..color = _worktopColor);
      canvas.drawLine(
        top.bottomLeft,
        top.bottomRight,
        Paint()
          ..color = const Color(0xFFA9A39A)
          ..strokeWidth = 1,
      );
    }

    for (final n in mine) {
      final item = layout.items[n];
      final (bottom, height) = _band(item);
      final r = geo.rect(item.offsetMm, item.widthMm, bottom, height);
      final look = looks[item.productId] ?? CabinetLook.fallback;
      _paintCabinet(canvas, geo, item, r, look);

      if (invalid.contains(n)) {
        canvas.drawRect(
          r.inflate(1),
          Paint()
            ..color = AppColors.error
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5,
        );
      }
      if (n == selected) {
        canvas.drawRect(
          r,
          Paint()..color = AppColors.primary.withValues(alpha: 0.18),
        );
        canvas.drawRect(
          r.inflate(1.5),
          Paint()
            ..color = AppColors.primaryDark
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5,
        );
      }
      _label(canvas, r, item.sku, look.color);
    }

    // Floor line on top of everything.
    canvas.drawLine(
      Offset(geo.x(0), geo.y(0)),
      Offset(geo.x(_wall.lengthMm), geo.y(0)),
      Paint()
        ..color = AppColors.textDark
        ..strokeWidth = 2,
    );
  }

  void _paintOpenings(Canvas canvas, _Geo geo) {
    for (final o in _wall.openings) {
      final color = openingColors[o.type]!;
      final paint = Paint()..color = color.withValues(alpha: 0.18);
      final outline = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      switch (o.type) {
        case .window:
          final sill = o.sillMm ?? _worktopMm;
          final h =
              o.heightMm ??
              min(
                _windowHeightMm,
                room.lowestCeilingMm(wallIndex) - sill - 100,
              );
          final r = geo.rect(o.offsetMm, o.widthMm, sill, max(h, 100));
          canvas.drawRect(r, paint);
          canvas.drawRect(r, outline);
          // Glazing bars, so it reads as a window.
          canvas.drawLine(
            r.topCenter,
            r.bottomCenter,
            outline..strokeWidth = 1,
          );
        case .door:
          final r = geo.rect(
            o.offsetMm,
            o.widthMm,
            0,
            o.heightMm ??
                min(_doorHeightMm, room.lowestCeilingMm(wallIndex) - 50),
          );
          // Outline plus a swing mark, so it doesn't read as a cabinet.
          canvas.drawRect(r, outline);
          canvas.drawPath(
            Path()
              ..moveTo(r.left, r.top)
              ..lineTo(r.right, r.center.dy)
              ..lineTo(r.left, r.bottom),
            outline..strokeWidth = 1,
          );
        case .sink || .hob:
          // A bar on the worktop line marks the service point.
          canvas.drawRect(
            geo.rect(o.offsetMm, o.widthMm, _worktopMm, 40),
            Paint()..color = color,
          );
      }
    }
  }

  /// One cabinet: body, toe kick, fronts with handles, or its photo.
  void _paintCabinet(
    Canvas canvas,
    _Geo geo,
    LayoutItem item,
    Rect r,
    CabinetLook look,
  ) {
    final edge = _shade(look.color, -0.35);
    final photo = look.photo;
    if (photos && photo != null) {
      canvas.save();
      canvas.clipRect(r);
      paintImage(
        canvas: canvas,
        rect: r,
        image: photo,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
      );
      canvas.restore();
      canvas.drawRect(
        r,
        Paint()
          ..color = edge
          ..style = PaintingStyle.stroke,
      );
      return;
    }

    canvas.drawRect(r, Paint()..color = look.color);

    // Recessed plinth under floor-standing cabinets.
    var face = r;
    if (item.tier != .wall && item.heightMm > _toeKickMm * 3) {
      final kickH = _toeKickMm * geo.scale;
      canvas.drawRect(
        Rect.fromLTRB(r.left + 1, r.bottom - kickH, r.right - 1, r.bottom),
        Paint()..color = _shade(look.color, -0.45),
      );
      face = Rect.fromLTRB(r.left, r.top, r.right, r.bottom - kickH);
    }

    final fronts = _fronts(item, face, geo.scale);
    final gap = max(1.0, 3 * geo.scale);
    for (final f in fronts) {
      final rect = f.rect.deflate(gap / 2);
      if (rect.width < 2 || rect.height < 2) continue;
      if (f.kind == _FrontKind.niche) {
        canvas.drawRect(rect, Paint()..color = const Color(0xFF3A3A3C));
        continue;
      }
      if (f.kind == _FrontKind.oven) {
        canvas.drawRect(rect, Paint()..color = const Color(0xFF2B2D30));
        final glass = rect.deflate(min(rect.width, rect.height) * 0.12);
        canvas.drawRect(glass, Paint()..color = const Color(0xFF4A5560));
        _handle(canvas, rect, horizontal: true, atTop: true, scale: geo.scale);
        continue;
      }
      canvas.drawRect(rect, Paint()..color = _shade(look.color, 0.04));
      canvas.drawRect(
        rect,
        Paint()
          ..color = edge.withValues(alpha: 0.6)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8,
      );
      if (look.shaker && rect.shortestSide > 10) {
        final inset = rect.deflate(
          min(rect.shortestSide * 0.16, 60 * geo.scale),
        );
        canvas.drawRect(
          inset,
          Paint()
            ..color = edge.withValues(alpha: 0.45)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8,
        );
      }
      switch (f.kind) {
        case _FrontKind.drawer:
          _handle(canvas, rect, horizontal: true, scale: geo.scale);
        case _FrontKind.doorLeft:
          _handle(
            canvas,
            rect,
            atRight: true,
            atTop: item.tier != .wall,
            scale: geo.scale,
          );
        case _FrontKind.doorRight:
          _handle(canvas, rect, atTop: item.tier != .wall, scale: geo.scale);
        case _FrontKind.plain || _FrontKind.niche || _FrontKind.oven:
          break;
      }
    }

    canvas.drawRect(
      r,
      Paint()
        ..color = edge
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  /// Splits the cabinet face into doors and drawers by its [FrontStyle].
  List<_Front> _fronts(LayoutItem item, Rect face, double scale) {
    final drawerPx = _drawerMm * scale;
    // Two doors from 24" (≈600 mm) wide.
    List<_Front> doors(Rect r) => item.widthMm >= 600
        ? [
            _Front(
              Rect.fromLTRB(r.left, r.top, r.center.dx, r.bottom),
              _FrontKind.doorLeft,
            ),
            _Front(
              Rect.fromLTRB(r.center.dx, r.top, r.right, r.bottom),
              _FrontKind.doorRight,
            ),
          ]
        : [_Front(r, _FrontKind.doorLeft)];

    switch (frontStyleOf(item)) {
      case FrontStyle.filler:
        return [_Front(face, _FrontKind.plain)];
      case FrontStyle.drawers:
        final count = face.height > drawerPx * 4.5 ? 4 : 3;
        final h = face.height / count;
        return [
          for (var i = 0; i < count; i++)
            _Front(
              Rect.fromLTWH(face.left, face.top + h * i, face.width, h),
              _FrontKind.drawer,
            ),
        ];
      case FrontStyle.drawerOverDoors || FrontStyle.sink:
        if (face.height < drawerPx * 2.5) return doors(face);
        final top = Rect.fromLTRB(
          face.left,
          face.top,
          face.right,
          face.top + drawerPx,
        );
        final sink = frontStyleOf(item) == FrontStyle.sink;
        return [
          _Front(top, sink ? _FrontKind.plain : _FrontKind.drawer),
          ...doors(
            Rect.fromLTRB(face.left, top.bottom, face.right, face.bottom),
          ),
        ];
      case FrontStyle.oven:
        final ovenH = min(600 * scale, face.height * 0.45);
        final drawerH = min(250 * scale, face.height * 0.2);
        final drawer = Rect.fromLTRB(
          face.left,
          face.bottom - drawerH,
          face.right,
          face.bottom,
        );
        final oven = Rect.fromLTRB(
          face.left,
          drawer.top - ovenH,
          face.right,
          drawer.top,
        );
        return [
          ...doors(Rect.fromLTRB(face.left, face.top, face.right, oven.top)),
          _Front(oven, _FrontKind.oven),
          _Front(drawer, _FrontKind.drawer),
        ];
      case FrontStyle.microwave:
        final niche = Rect.fromLTRB(
          face.left,
          face.top + face.height * 0.45,
          face.right,
          face.bottom,
        );
        return [
          ...doors(Rect.fromLTRB(face.left, face.top, face.right, niche.top)),
          _Front(niche, _FrontKind.niche),
        ];
      case FrontStyle.doors:
        // Tall units: a lower and an upper pair.
        if (item.tier == .tall && face.height > 1500 * scale) {
          final split = face.bottom - face.height * 0.6;
          return [
            ...doors(Rect.fromLTRB(face.left, face.top, face.right, split)),
            ...doors(Rect.fromLTRB(face.left, split, face.right, face.bottom)),
          ];
        }
        return doors(face);
    }
  }

  /// Bar handle: horizontal centred on drawers, vertical near a door's
  /// opening edge (top for floor units, bottom for hung ones).
  void _handle(
    Canvas canvas,
    Rect r, {
    bool horizontal = false,
    bool atRight = false,
    bool atTop = true,
    required double scale,
  }) {
    final paint = Paint()
      ..color = _handleColor
      ..strokeWidth = max(1.2, 12 * scale)
      ..strokeCap = StrokeCap.round;
    final len = max(4.0, 128 * scale);
    final margin = max(2.0, 40 * scale);
    if (horizontal) {
      final y = r.top + min(r.height / 2, max(margin, 60 * scale));
      final l = min(len, r.width * 0.5);
      canvas.drawLine(
        Offset(r.center.dx - l / 2, y),
        Offset(r.center.dx + l / 2, y),
        paint,
      );
      return;
    }
    final x = atRight ? r.right - margin : r.left + margin;
    final l = min(len, r.height * 0.35);
    final y0 = atTop ? r.top + margin : r.bottom - margin - l;
    canvas.drawLine(Offset(x, y0), Offset(x, y0 + l), paint);
  }

  void _text(Canvas canvas, Offset at, String text, TextStyle style) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, at);
  }

  /// SKU chip at the cabinet's bottom, skipped when it doesn't fit.
  void _label(Canvas canvas, Rect r, String text, Color body) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: AppTextStyles.caption.copyWith(
          fontSize: 7.5,
          height: 1.1,
          color: AppColors.textDark,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    if (tp.width > r.width - 4 || tp.height > r.height / 3) return;
    final chip = Rect.fromCenter(
      center: Offset(r.center.dx, r.bottom - tp.height / 2 - 3),
      width: tp.width + 4,
      height: tp.height + 1,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(chip, const Radius.circular(2)),
      Paint()..color = Colors.white.withValues(alpha: 0.85),
    );
    tp.paint(canvas, chip.topLeft + const Offset(2, 0.5));
  }

  static Color _shade(Color c, double amount) {
    final hsl = HSLColor.fromColor(c);
    return hsl
        .withLightness((hsl.lightness + amount).clamp(0.0, 1.0))
        .toColor();
  }

  @override
  bool shouldRepaint(ElevationPainter old) =>
      old.layout != layout ||
      old.room != room ||
      old.selected != selected ||
      old.wallIndex != wallIndex ||
      old.photos != photos ||
      old.units != units ||
      !_sameLooks(old.looks, looks) ||
      !_sameSet(old.invalid, invalid);

  static bool _sameLooks(
    Map<String, CabinetLook> a,
    Map<String, CabinetLook> b,
  ) => a.length == b.length && a.entries.every((e) => b[e.key] == e.value);

  static bool _sameSet(Set<int> a, Set<int> b) =>
      a.length == b.length && a.containsAll(b);
}

enum _FrontKind { doorLeft, doorRight, drawer, plain, niche, oven }

class _Front {
  const _Front(this.rect, this.kind);
  final Rect rect;
  final _FrontKind kind;
}

/// Every wall's elevation stacked into one PNG, for the proposal.
/// Drawn off-screen, so it needs no widget on screen.
Future<Uint8List> renderElevationPng(
  RoomSpec room,
  JobLayout layout, {
  Map<String, CabinetLook> looks = const {},
  double width = 1200,
}) async {
  // Text and lines are sized for phone screens; scale them up together.
  const pixelRatio = 2.0;
  final logicalWidth = width / pixelRatio;
  final heights = [
    for (var w = 0; w < room.walls.length; w++)
      _heightFor(logicalWidth, room, w, maxHeight: 360),
  ];
  final totalHeight = heights.fold(0.0, (a, b) => a + b);

  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(pixelRatio);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, logicalWidth, totalHeight),
    Paint()..color = Colors.white,
  );

  var top = 0.0;
  for (var w = 0; w < room.walls.length; w++) {
    canvas.save();
    canvas.translate(0, top);
    ElevationPainter(
      room: room,
      layout: layout,
      wallIndex: w,
      looks: looks,
    ).paint(canvas, Size(logicalWidth, heights[w]));
    canvas.restore();
    top += heights[w];
  }

  final image = await recorder.endRecording().toImage(
    width.round(),
    (totalHeight * pixelRatio).round(),
  );
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return bytes!.buffer.asUint8List();
}
