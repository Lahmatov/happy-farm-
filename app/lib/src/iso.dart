import 'dart:math' as math;
import 'dart:ui';

/// Isometric scene geometry, in "sprite pixels" (scale 1 = the 128x128 sprite canvases).
///
/// Every plot/pen sprite is a 128x128 canvas whose 2:1 tile diamond is centred at
/// ([anchorX], [anchorY]); layers (soil, crop, pen, animal) are drawn at the same rect.
const spriteCanvas = 128.0;
const anchorX = 64.0;
const anchorY = 88.0;
const tileHalfW = 62.0;
const tileHalfH = 31.0;

const plotCount = 24;
const animalSlots = 4;

/// Isometric cell to the centre of its tile diamond.
Offset cellCenter(double col, double row) => Offset((col - row) * tileHalfW, (col + row) * tileHalfH);

/// Two fields of twelve plots (3x4 and 4x3) above and below the row of pens. A single 4x6 field
/// is a wide diamond that leaves most of a portrait phone empty; this shape is taller, so tiles
/// come out a quarter bigger.
({int col, int row}) plotCell(int index) =>
    index < 12 ? (col: index % 3, row: index ~/ 3) : (col: 5 + (index - 12) % 4, row: 5 + (index - 12) ~/ 4);

/// Pens stand in one horizontal row between the fields. Cells with the same col+row share a
/// screen y, and neighbours are a full tile width apart, so no animal or bubble hides another.
({int col, int row}) penCell(int slot) => (col: 2 + slot, row: 5 - slot);

class DecorSpot {
  final String sprite;
  // Where the sprite touches the ground, in scene units.
  final double x;
  final double y;
  final double width;
  final double height;
  // That ground point inside the sprite's own width x height.
  final double baseX;
  final double baseY;
  const DecorSpot(this.sprite, this.x, this.y, this.width, this.height, this.baseX, this.baseY);

  Rect get rect => Rect.fromLTWH(x - baseX, y - baseY, width, height);
}

// Width, height and the ground point of each sprite: the canvas and anchor in tools/sprites/models.py.
const _decorSizes = {
  'decor_tree': (224.0, 164.0, 70.0, 144.0),
  'decor_pine': (188.0, 176.0, 48.0, 150.0),
  'decor_bush': (116.0, 76.0, 46.0, 54.0),
  'decor_flowers': (92.0, 60.0, 34.0, 44.0),
  'decor_tuft': (52.0, 28.0, 18.0, 20.0),
  'decor_barn': (224.0, 164.0, 90.0, 120.0),
  'decor_hay': (136.0, 88.0, 46.0, 64.0),
  'decor_pond': (188.0, 112.0, 86.0, 66.0),
  'decor_windmill': (184.0, 164.0, 52.0, 140.0),
  'decor_sunflowers': (128.0, 96.0, 36.0, 82.0),
  'decor_stones': (72.0, 44.0, 28.0, 30.0),
};

DecorSpot _spot(String sprite, double x, double y) {
  final s = _decorSizes[sprite]!;
  return DecorSpot(sprite, x, y, s.$1, s.$2, s.$3, s.$4);
}

/// Hand-placed scenery in the corners the two fields leave free.
final _landmarks = <DecorSpot>[
  _spot('decor_barn', -158, -38),
  _spot('decor_windmill', 172, -14),
  _spot('decor_pine', 28, -78),
  _spot('decor_pine', 76, -62),
  _spot('decor_tree', -40, -104),
  _spot('decor_bush', -222, 168),
  _spot('decor_sunflowers', 216, 158),
  _spot('decor_stones', -164, 292),
  _spot('decor_flowers', -214, 312),
  _spot('decor_bush', 196, 316),
  _spot('decor_flowers', 128, 298),
  _spot('decor_pond', -158, 494),
  _spot('decor_hay', 196, 524),
];

final List<Offset> tileCenters = [
  for (var i = 0; i < plotCount; i++) cellCenter(plotCell(i).col.toDouble(), plotCell(i).row.toDouble()),
  for (var s = 0; s < animalSlots; s++) cellCenter(penCell(s).col.toDouble(), penCell(s).row.toDouble()),
];

/// True if scenery would stand on a tile, or stand in front of one and hide its middle.
bool hidesTile(DecorSpot d) {
  // The right side of the canvas holds only the shadow.
  final solid = Rect.fromLTRB(d.x - d.baseX, d.y - d.baseY, d.x + d.baseX, d.y + 4);
  return tileCenters.any((c) =>
      (d.x - c.dx).abs() / tileHalfW + (d.y - c.dy).abs() / tileHalfH < 1.05 ||
      (d.y > c.dy && solid.overlaps(Rect.fromCenter(center: c, width: tileHalfW, height: tileHalfH))));
}

/// Scenery, generated once and deterministically (same on every launch).
/// Only what is on screen is ever drawn, so over-generating around the field is cheap.
List<DecorSpot> _buildDecor() {
  final spots = [..._landmarks];
  final rnd = math.Random(11);
  const stepX = 92.0, stepY = 74.0;
  for (var gy = -760.0; gy < 1100; gy += stepY) {
    for (var gx = -620.0; gx < 620; gx += stepX) {
      if (rnd.nextDouble() < 0.12) continue; // leave gaps so it does not look like a grid
      final r = rnd.nextDouble();
      final kind = r < 0.20
          ? 'decor_tree'
          : r < 0.36
              ? 'decor_pine'
              : r < 0.54
                  ? 'decor_bush'
                  : r < 0.74
                      ? 'decor_flowers'
                      : r < 0.84
                          ? 'decor_stones'
                          : 'decor_tuft';
      final spot = _spot(kind, gx + (rnd.nextDouble() - 0.5) * 50, gy + (rnd.nextDouble() - 0.5) * 36);
      if (hidesTile(spot) || _landmarks.any((l) => l.rect.overlaps(spot.rect))) continue;
      spots.add(spot);
    }
  }
  return spots;
}

/// Maps scene units to the screen: uniform scale plus an offset, fitted and centred.
class IsoLayout {
  final double scale;
  final Offset origin; // screen position of scene (0, 0)

  const IsoLayout._(this.scale, this.origin);

  /// Plots and pens only. The scale is fitted to this, so scenery never shrinks the field.
  static final Rect fieldBounds = _computeBounds();

  static Rect _computeBounds() {
    Rect? r;
    void add(Rect x) => r = r == null ? x : r!.expandToInclude(x);
    for (var i = 0; i < plotCount; i++) {
      final c = plotCell(i);
      add(_spriteRect(cellCenter(c.col.toDouble(), c.row.toDouble())));
    }
    for (var s = 0; s < animalSlots; s++) {
      final c = penCell(s);
      add(_spriteRect(cellCenter(c.col.toDouble(), c.row.toDouble())));
    }
    return r!;
  }

  static Rect _spriteRect(Offset center) =>
      Rect.fromLTWH(center.dx - anchorX, center.dy - anchorY, spriteCanvas, spriteCanvas);

  /// Fits the field into [width] x [height], centred between the panels that cover [top] and
  /// [bottom] of the screen. Never zero or negative.
  factory IsoLayout.fit(double width, double height, {double top = 0, double bottom = 0}) {
    final b = fieldBounds;
    final free = height - top - bottom;
    final scale = math.max(0.01, math.min(width / b.width, free / b.height));
    final origin = Offset(
      (width - b.width * scale) / 2 - b.left * scale,
      top + (free - b.height * scale) / 2 - b.top * scale,
    );
    return IsoLayout._(scale, origin);
  }

  Offset toScreen(Offset scene) => origin + scene * scale;

  Offset plotCenter(int index) {
    final c = plotCell(index);
    return toScreen(cellCenter(c.col.toDouble(), c.row.toDouble()));
  }

  Offset penCenter(int slot) {
    final c = penCell(slot);
    return toScreen(cellCenter(c.col.toDouble(), c.row.toDouble()));
  }
}

final List<DecorSpot> decor = _buildDecor();
