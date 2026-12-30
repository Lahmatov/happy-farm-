import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// Geometry of the farmstead in scene units (1 unit = 1 sprite pixel = 1 pt at zoom 1).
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

/// Beds and pens stand apart, so that a tall crop or an animal does not cover its neighbour.
const plotPitch = 1.1;
const penPitch = 1.45;

/// Two fields of 4 x 3 beds with the pens between them. Each field is filled column by column
/// towards the viewer, so the plot for sale never has a crop in front of its sign.
Offset plotScene(int index) {
  final i = index % 12, lower = index >= 12;
  final col = i < 6 ? i % 2 : 2 + (i - 6) ~/ 3, row = i < 6 ? i ~/ 2 : (i - 6) % 3;
  return cellCenter(col * plotPitch + (lower ? 6.6 : 0), row * plotPitch + (lower ? 6.6 : 0));
}

/// Two beds that share an edge.
bool areNeighbours(Offset a, Offset b) => ((a.dx - b.dx).abs() - tileHalfW * plotPitch).abs() < 1 && ((a.dy - b.dy).abs() - tileHalfH * plotPitch).abs() < 1;

/// Pens stand in a row along the lane between the two fields.
Offset penScene(int slot) => cellCenter(2.225 + slot * penPitch, 4.4);

/// The kennel stands between the lane of the pens and the pond; the dog sits to the left of it.
const kennelScene = Offset(-46, 354);
const dogScene = Offset(-102, 366);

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
  final double scale; // already applied to the sizes above
  const DecorSpot(this.sprite, this.x, this.y, this.width, this.height, this.baseX, this.baseY, this.scale);

  Rect get rect => Rect.fromLTWH(x - baseX, y - baseY, width, height);
}

// Width, height and the ground point of each sprite: the canvas and anchor in tools/sprites.
const _decorSizes = {
  'decor_tree': (224.0, 164.0, 70.0, 144.0),
  'decor_pine': (188.0, 176.0, 48.0, 150.0),
  'decor_bush': (116.0, 76.0, 46.0, 54.0),
  'decor_flowers': (92.0, 60.0, 34.0, 44.0),
  'decor_tuft': (52.0, 28.0, 18.0, 20.0),
  'decor_barn': (224.0, 164.0, 90.0, 120.0),
  'decor_house': (224.0, 176.0, 90.0, 130.0),
  'decor_hay': (136.0, 88.0, 46.0, 64.0),
  'decor_pond': (188.0, 112.0, 86.0, 66.0),
  'decor_windmill': (184.0, 164.0, 52.0, 140.0),
  'decor_sunflowers': (128.0, 96.0, 36.0, 82.0),
  'decor_stones': (72.0, 44.0, 28.0, 30.0),
  'decor_fence': (96.0, 72.0, 40.0, 52.0),
  'decor_crate': (92.0, 64.0, 36.0, 44.0),
};

DecorSpot _spot(String sprite, double x, double y, [double k = 1]) {
  final s = _decorSizes[sprite]!;
  return DecorSpot(sprite, x, y, s.$1 * k, s.$2 * k, s.$3 * k, s.$4 * k, k);
}

/// Buildings and props that frame the field and the pens.
final _farmstead = <DecorSpot>[
  _spot('decor_barn', -128, -24),
  _spot('decor_windmill', -4, -60, 0.85),
  _spot('decor_house', 122, -30),
  _spot('decor_tree', -196, -128, 0.9),
  _spot('decor_pine', 66, -152, 0.85),
  _spot('decor_sunflowers', 366, 24, 0.9),
  _spot('decor_bush', -262, 60, 0.9),
  // A fence sprite is one tile edge long and runs along a column of cells.
  for (final row in const [-0.85, 0.15]) _spot('decor_fence', cellCenter(4.5, row).dx, cellCenter(4.5, row).dy),
  _spot('decor_pond', -206, 356),
  _spot('decor_hay', 382, 252),
  _spot('decor_stones', -250, 300),
];

/// Groves on the outskirts: centre, main kind of tree and how many. Open meadow stays between them.
const _groves = [
  (-120.0, -262.0, 'decor_tree', 4),
  (120.0, -262.0, 'decor_pine', 4),
  (-330.0, -150.0, 'decor_pine', 5),
  (330.0, -170.0, 'decor_tree', 5),
  (0.0, -400.0, 'decor_pine', 6),
  (-380.0, -380.0, 'decor_tree', 6),
  (350.0, -400.0, 'decor_pine', 6),
  (-370.0, 120.0, 'decor_tree', 5),
  (390.0, 90.0, 'decor_pine', 5),
  (-370.0, 430.0, 'decor_pine', 6),
  (425.0, 400.0, 'decor_tree', 5),
  (330.0, 740.0, 'decor_tree', 6),
  (-280.0, 690.0, 'decor_tree', 6),
  (30.0, 790.0, 'decor_pine', 6),
  (-380.0, 930.0, 'decor_pine', 6),
  (320.0, 970.0, 'decor_pine', 6),
  (-100.0, 990.0, 'decor_tree', 5),
];

/// What grows on a plot nobody has bought yet. It is cleared away when the plot is next for sale.
/// Only low plants: these plots lie in the middle of the opening view and behind its buttons.
final Map<int, DecorSpot> wildPlots = {
  for (final (i, sprite, k) in const [
    (8, 'decor_crate', 0.85),
    (9, 'decor_tuft', 1.0),
    (11, 'decor_flowers', 0.8),
    (12, 'decor_tuft', 1.0),
    (15, 'decor_tuft', 1.2),
    (16, 'decor_tuft', 1.0),
    (18, 'decor_tuft', 1.1),
    (20, 'decor_tuft', 1.2),
    (22, 'decor_bush', 0.8),
  ])
    i: _spot(sprite, plotScene(i).dx, plotScene(i).dy + 6, k),
  10: _spot('decor_bush', 142, 158, 0.9), // clear of the price of plot 6
};

final List<Offset> tileCenters = [
  for (var i = 0; i < plotCount; i++) plotScene(i),
  for (var s = 0; s < animalSlots; s++) penScene(s),
  kennelScene,
  dogScene,
];

/// True if scenery would stand on a tile, or stand in front of one and hide its middle.
bool hidesTile(DecorSpot d) {
  // The right side of the canvas holds only the shadow.
  final solid = Rect.fromLTRB(d.x - d.baseX * 0.8, d.y - d.baseY * 0.9, d.x + d.baseX * 0.8, d.y + 4);
  return tileCenters.any((c) =>
      (d.x - c.dx).abs() / tileHalfW + (d.y - c.dy).abs() / tileHalfH < 1.05 ||
      (d.y > c.dy && solid.overlaps(Rect.fromCenter(center: c, width: tileHalfW, height: tileHalfH))));
}

/// All scenery, the same on every launch.
final List<DecorSpot> decor = _buildDecor();

List<DecorSpot> _buildDecor() {
  final spots = [..._farmstead];
  final rnd = math.Random(5);
  for (final (x, y, kind, count) in _groves) {
    for (var i = 0; i < count + 2; i++) {
      // A sunflower spiral packs the trees evenly; two low plants close the front of the grove.
      final low = i >= count;
      final a = i * 2.4 + rnd.nextDouble() * 0.5, r = 44 * math.sqrt(i + 0.3);
      final spot = low
          ? _spot(i == count ? 'decor_bush' : 'decor_flowers', x + (i == count ? -56 : 40), y + 52 + rnd.nextDouble() * 14)
          // Sizes differ and a stray tree of the other kind breaks the row.
          : _spot(i == 2 ? 'decor_tree' : kind, x + math.cos(a) * r * 1.3, y + math.sin(a) * r * 0.66, 0.74 + 0.4 * rnd.nextDouble());
      if (!hidesTile(spot) && !_farmstead.any((f) => f.rect.deflate(18).overlaps(spot.rect.deflate(18)))) spots.add(spot);
    }
  }
  return spots;
}

/// Trodden lanes as (col, row) polylines with a width in cells.
const lanes = <(double, List<(double, double)>)>[
  (0.68, [(-1.3, 0.7), (-1.3, 3.35), (4.95, 3.35), (4.95, -1.1), (2.2, -1.1)]),
  (0.68, [(4.95, 3.35), (8.2, 3.35), (8.2, 5.5), (0.8, 5.5), (0.8, 3.35)]),
  (0.68, [(8.2, 5.5), (12, 5.5)]),
];

/// Yards in front of the buildings: centre in scene units and radius across.
const yards = [
  (Offset(-130, -4), 72.0),
  (Offset(124, -14), 78.0),
  (Offset(-4, -56), 44.0),
];

/// The part of the world the camera may show.
const worldBounds = Rect.fromLTRB(-460, -480, 460, 1060);

const maxZoom = 1.9;

/// Smallest target Apple allows is 44 pt; a tile diamond is a little larger than its picture.
/// With the gap between beds this makes neighbours meet exactly.
const tapGrow = plotPitch;
const _minStartZoom = 44 / (2 * tileHalfH * tapGrow);

/// Zoomed out as far as the world still covers the whole [screen].
double minZoom(Size screen) => math.max(0.55, math.max(screen.width / worldBounds.width, screen.height / worldBounds.height));

double clampZoom(double zoom, Size screen) => zoom.clamp(minZoom(screen), math.max(maxZoom, minZoom(screen)));

/// Keeps the edge of the world outside the screen. [center] is the scene point in mid-screen.
Offset clampCenter(Offset center, double zoom, Size screen) {
  final halfW = math.min(worldBounds.width, screen.width / zoom) / 2, halfH = math.min(worldBounds.height, screen.height / zoom) / 2;
  return Offset(
    center.dx.clamp(worldBounds.left + halfW, worldBounds.right - halfW),
    center.dy.clamp(worldBounds.top + halfH, worldBounds.bottom - halfH),
  );
}

/// Bounds of the given plots and pens, with room for crops and bubbles above them.
Rect tilesRect(Iterable<int> plots, int pens) {
  final centers = [...plots.map(plotScene), for (var s = 0; s < pens; s++) penScene(s)];
  if (centers.isEmpty) return Rect.fromCenter(center: penScene(1), width: 400, height: 400);
  Rect tile(Offset c) => Rect.fromLTRB(c.dx - tileHalfW, c.dy - 78, c.dx + tileHalfW, c.dy + tileHalfH);
  return centers.map(tile).reduce((a, b) => a.expandToInclude(b));
}

/// The barn, the house, the pens and the kennel: the opening view never shows less than this.
const homestead = Rect.fromLTRB(-200, -164, 200, 384);

/// The opening view: [owned] and the [homestead] fill the part of the [screen] that the panels ([insets]) leave free.
({double zoom, Offset center}) startView(Rect owned, Size screen, EdgeInsets insets) {
  owned = owned.expandToInclude(homestead);
  final free = insets.deflateRect(Offset.zero & screen);
  final fit = math.min(screen.width / owned.width, free.height / owned.height);
  final zoom = clampZoom(math.max(_minStartZoom, fit), screen);
  final center = owned.center - (free.center - (Offset.zero & screen).center) / zoom;
  return (zoom: zoom, center: clampCenter(center, zoom, screen));
}
