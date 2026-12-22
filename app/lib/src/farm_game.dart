import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/painting.dart';

import 'iso.dart';
import 'models.dart';
import 'sprites.dart';

final _paint = Paint()..filterQuality = FilterQuality.medium;

// Reused every frame: render() runs ~60 times a second for each component.
final _fill = Paint();
final _line = Paint()..style = PaintingStyle.stroke;

void _drawSprite(ui.Canvas canvas, ui.Image image, Rect dst) {
  canvas.drawImageRect(image, Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()), dst, _paint);
}

/// Draws [image] over the tile, transformed around the tile centre: [grow] scales it, [squash]
/// changes only its height, [lean] tilts the top sideways.
void _drawAlive(ui.Canvas canvas, ui.Image image, Rect dst, {double grow = 1, double squash = 1, double lean = 0}) {
  final base = Offset(dst.width * anchorX / spriteCanvas, dst.height * anchorY / spriteCanvas);
  canvas
    ..save()
    ..translate(base.dx, base.dy)
    ..skew(lean, 0)
    ..scale(grow, grow * squash)
    ..translate(-base.dx, -base.dy);
  _drawSprite(canvas, image, dst);
  canvas.restore();
}

/// Base of plots and pens: a sprite canvas whose isometric diamond is the tap target.
abstract class _IsoTile extends PositionComponent with TapCallbacks {
  final FarmGame owner;
  double time = 0;
  double _popAt = double.negativeInfinity;

  _IsoTile(this.owner);

  /// Restarts the little "pop" that marks a change: planted, grown, harvested.
  void pop() => _popAt = time;

  double get popScale {
    final t = (time - _popAt) / 0.45;
    return t >= 1 ? 1 : 0.55 + 0.45 * Curves.easeOutBack.transform(t);
  }

  /// Scale of this tile relative to the 128 px sprite canvas.
  double get unit => size.x / spriteCanvas;

  @override
  void update(double dt) => time += dt;

  /// Only the diamond (slightly enlarged for fingers) is tappable, not the whole canvas.
  /// Crops overhang the neighbours above, and those neighbours must stay tappable.
  @override
  bool containsLocalPoint(Vector2 p) {
    final u = unit;
    if (hasBubble && (p.toOffset() - _bubble.center * u).distance <= _bubble.width / 2 * u) return true;
    final dx = (p.x - anchorX * u).abs() / (tileHalfW * u * 1.08);
    final dy = (p.y - anchorY * u).abs() / (tileHalfH * u * 1.08);
    return dx + dy <= 1;
  }

  Rect get canvasRect => Rect.fromLTWH(0, 0, size.x, size.y);

  /// Where the harvest bubble hovers, in sprite units. Tapping it is tapping this tile, although
  /// it covers a part of the tile behind.
  static const _bubble = Rect.fromLTWH(76, 12, 42, 42);
  bool get hasBubble; // one that takes taps: a neighbour's pen only shows it

  /// A bubble hovering at the upper right of the canvas, bobbing gently.
  void drawBubble(ui.Canvas canvas, ui.Image image, {double phase = 0}) {
    final u = unit;
    final bob = math.sin(time * 3 + phase) * 3 * u;
    _drawSprite(canvas, image, Rect.fromLTWH(_bubble.left * u, _bubble.top * u + bob, _bubble.width * u, _bubble.height * u));
  }
}

class PlotComponent extends _IsoTile {
  final void Function(int index) onTap;
  Plot plot;
  int serverNow = 0;
  // The first locked plot: the one the next purchase unlocks, so it alone carries the sign.
  bool isNext = false;
  String? _cropSprite;

  PlotComponent(this.plot, this.onTap, FarmGame owner) : super(owner);

  @override
  bool get hasBubble => stageOf(plot, serverNow) == PlotStage.ripe;

  @override
  void onTapDown(TapDownEvent event) => onTap(plot.index);

  @override
  void render(ui.Canvas canvas) {
    final sp = owner.sprites;
    if (sp == null) return;
    final stage = stageOf(plot, serverNow);
    _drawSprite(
      canvas,
      sp[switch (stage) {
        PlotStage.locked => isNext ? 'soil_next' : const ['soil_locked', 'soil_locked_b', 'soil_locked_c'][plot.index * 7 % 5 % 3],
        PlotStage.empty => 'soil_dry',
        _ => 'soil_wet',
      }],
      canvasRect,
    );
    final cropId = plot.cropId;
    if (cropId == null || stage == PlotStage.locked || !Sprites.cropIds.contains(cropId)) {
      _cropSprite = null;
      return;
    }
    final name = 'crop_${cropId}_${Sprites.cropStage(stage, growthProgress(plot, serverNow))}';
    if (name != _cropSprite) {
      _cropSprite = name;
      pop();
    }
    // A light breeze that travels across the field.
    _drawAlive(canvas, sp[name], canvasRect, grow: popScale, lean: 0.03 * math.sin(time * 1.6 + plot.index * 0.7));
    if (stage == PlotStage.ripe) {
      final u = unit;
      final pulse = 0.75 + 0.25 * math.sin(time * 4 + plot.index);
      final s = 16 * u * pulse;
      _drawSprite(canvas, sp['fx_sparkle'], Rect.fromCenter(center: Offset(40 * u, 56 * u), width: s * 1.6, height: s * 1.6));
      drawBubble(canvas, sp['bubble_$cropId'], phase: plot.index.toDouble());
    }
  }
}

class AnimalComponent extends _IsoTile {
  final void Function(int slot)? onTap;
  final int slot;
  Animal? animal;
  String? _kind;
  int serverNow = 0;

  AnimalComponent(this.slot, this.onTap, FarmGame owner) : super(owner);

  @override
  bool get hasBubble => onTap != null && animalStageOf(animal, serverNow) == AnimalStage.ready;

  @override
  void onTapDown(TapDownEvent event) => onTap?.call(slot);

  @override
  void render(ui.Canvas canvas) {
    final sp = owner.sprites;
    if (sp == null) return;
    _drawSprite(canvas, sp['pen'], canvasRect);
    final a = animal;
    final u = unit;
    if (a == null) {
      if (onTap == null) return; // a neighbour's empty pen: nothing to buy here
      // An empty pen invites a purchase.
      final c = Offset(anchorX * u, (anchorY - 6 + math.sin(time * 2.4 + slot) * 1.5) * u);
      canvas.drawCircle(c.translate(0, 2.5 * u), 15 * u, _fill..color = const Color(0xFF3F8F22));
      canvas.drawCircle(c, 15 * u, _fill..color = const Color(0xFF6CC83C));
      canvas.drawCircle(c, 13.2 * u, _line
        ..color = const Color(0xFFFFFFFF)
        ..strokeWidth = 2 * u);
      _fill.color = const Color(0xFFFFFFFF);
      for (final (w, h) in const [(15.0, 4.2), (4.2, 15.0)]) {
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: w * u, height: h * u), Radius.circular(2 * u)), _fill);
      }
      return;
    }
    if (Sprites.animalIds.contains(a.kind)) {
      if (a.kind != _kind) {
        _kind = a.kind;
        pop();
      }
      // Slow breathing, out of step between neighbours.
      final breath = math.sin(time * 2.2 + slot * 1.9);
      _drawAlive(canvas, sp['animal_${a.kind}'], canvasRect, grow: popScale, squash: 1 + 0.018 * breath, lean: 0.012 * math.sin(time * 1.1 + slot));
    }
    if (animalStageOf(a, serverNow) == AnimalStage.ready) {
      drawBubble(canvas, sp[Sprites.productBubble(a.kind)], phase: slot.toDouble());
    } else {
      // Thin progress pill on the front edge of the pen.
      final w = 46 * u, h = 7 * u;
      final r = Rect.fromCenter(center: Offset(anchorX * u, (anchorY + tileHalfH - 5) * u), width: w, height: h);
      final rr = RRect.fromRectAndRadius(r, Radius.circular(h));
      canvas.drawRRect(rr, _fill..color = const Color(0xFFFFF8E3));
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(r.left + 1.2 * u, r.top + 1.2 * u, (w - 2.4 * u) * animalProgress(a, serverNow), h - 2.4 * u), Radius.circular(h)),
        _fill..color = const Color(0xFF55B52B),
      );
    }
  }
}

class _DecorComponent extends PositionComponent {
  final FarmGame owner;
  final DecorSpot spot;
  double _time = 0;
  bool visible = true; // set on layout: most scenery lies outside a phone screen

  @override
  void update(double dt) => _time += dt;

  _DecorComponent(this.owner, this.spot) : super(priority: spot.y.round());

  @override
  void render(ui.Canvas canvas) {
    final sp = owner.sprites;
    if (sp == null || !visible) return;
    _drawSprite(canvas, sp[spot.sprite], Rect.fromLTWH(0, 0, size.x, size.y));
    if (spot.sprite == 'decor_windmill') {
      // The sails turn in the vertical plane, which the raised camera flattens a little.
      final u = size.x / spot.width;
      canvas
        ..save()
        ..translate(spot.baseX * u, (spot.baseY - 61.5) * u)
        ..scale(1, 0.866)
        ..rotate(_time * 0.7 + 0.45);
      _drawSprite(canvas, sp['decor_sails'], Rect.fromCenter(center: Offset.zero, width: 128 * u, height: 128 * u));
      canvas.restore();
    }
  }
}

class _Background extends PositionComponent {
  final FarmGame owner;
  _Background(this.owner) : super(priority: -1000);

  double _time = 0;
  final Paint _grass = Paint()..filterQuality = FilterQuality.medium;
  final Paint _light = Paint();
  final Paint _cloud = Paint()
    ..shader = ui.Gradient.radial(Offset.zero, 1, const [Color(0x2E17400C), Color(0x2017400C), Color(0x0017400C)], const [0, 0.55, 1]);
  IsoLayout? _for;

  @override
  void update(double dt) => _time += dt;

  @override
  void render(ui.Canvas canvas) {
    final size = Size(owner.size.x, owner.size.y);
    final rect = Offset.zero & size;
    final sp = owner.sprites;
    final layout = owner.layout;
    if (sp == null || layout == null) return;
    if (_for != layout) {
      _for = layout;
      final grass = sp['ground_grass'];
      final k = 256 * layout.scale / grass.width; // the texture covers 256 x 256 scene units
      final m = Float64List.fromList([k, 0, 0, 0, 0, k, 0, 0, 0, 0, 1, 0, layout.origin.dx, layout.origin.dy, 0, 1]);
      _grass.shader = ui.ImageShader(grass, TileMode.repeated, TileMode.repeated, m, filterQuality: FilterQuality.medium);
      // Sunlight from the upper left, cooler shade towards the lower right corner.
      _light.shader = ui.Gradient.linear(rect.topLeft, rect.bottomRight, const [Color(0x40FFF3A0), Color(0x00FFF3A0), Color(0x38185A20)], const [0, 0.45, 1]);
    }
    canvas
      ..drawRect(rect, _grass)
      ..drawRect(rect, _light);
    // Cloud shadows drifting across the meadow.
    for (var i = 0; i < 3; i++) {
      final rx = (150.0 + 40 * i) * layout.scale, ry = rx * 0.45;
      final span = size.width + 4 * rx;
      final x = (_time * (9 + 2 * i) + i * span * 0.37) % span - 2 * rx;
      canvas
        ..save()
        ..translate(x, size.height * (0.12 + 0.33 * i))
        ..scale(rx, ry)
        ..drawCircle(Offset.zero, 1, _cloud)
        ..restore();
    }
  }
}

/// Coins that jump out of a tile together with the amount earned.
class _CoinBurst extends PositionComponent {
  static const _life = 1.2;
  final FarmGame owner;
  final double unit;
  final TextPainter _text;
  double _t = 0;

  _CoinBurst(this.owner, Offset at, this.unit, int amount)
      : _text = TextPainter(
          text: TextSpan(
            text: '+$amount',
            style: const TextStyle(
              fontFamily: 'Nunito',
              fontWeight: FontWeight.w900,
              fontSize: 24,
              color: Color(0xFFFFE04A),
              shadows: [Shadow(color: Color(0xFF6B3F12), blurRadius: 2, offset: Offset(0, 2)), Shadow(color: Color(0xFF6B3F12), blurRadius: 3)],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(),
        super(position: Vector2(at.dx, at.dy), priority: 100000);

  @override
  void update(double dt) {
    _t += dt;
    if (_t >= _life) removeFromParent();
  }

  @override
  void onRemove() => _text.dispose();

  @override
  void render(ui.Canvas canvas) {
    final sp = owner.sprites;
    if (sp == null) return;
    final k = math.min(1.0, _t / _life); // Flame may draw once more after the removal
    for (var i = 0; i < 7; i++) {
      final vx = (i - 3) * 17.0, vy = 118.0 + 22 * (i % 3);
      final s = 17 * unit * (1 - k * k);
      final c = Offset(vx * k, -20 - vy * k * (1.9 - 1.9 * k)) * unit;
      _drawSprite(canvas, sp['icon_coin'], Rect.fromCenter(center: c, width: s, height: s));
    }
    final rise = Curves.easeOutCubic.transform(k);
    _text.paint(canvas, Offset(-_text.width / 2, -60 * unit - 46 * unit * rise));
  }
}

class FarmGame extends FlameGame {
  final void Function(int index) onPlotTap;
  final void Function(int slot)? onAnimalTap;
  final Map<int, PlotComponent> _plots = {};
  final Map<int, AnimalComponent> _animals = {};
  final List<_DecorComponent> _decor = [];

  /// Set once the PNGs are decoded; until then tiles are still tappable but draw nothing.
  Sprites? sprites;
  IsoLayout? layout;

  FarmGame({required this.onPlotTap, this.onAnimalTap});

  @override
  Color backgroundColor() => const Color(0xFF86C945);

  @override
  Future<void> onLoad() async {
    add(_Background(this));
    for (final spot in decor) {
      final c = _DecorComponent(this, spot);
      _decor.add(c);
      add(c);
    }
  }

  /// Screen position (game-local) of a plot's centre. Used for hit testing in tests.
  Offset plotCenter(int index) => layout!.plotCenter(index);
  Offset penCenter(int slot) => layout!.penCenter(slot);

  /// Parts of the screen covered by panels; the field is fitted between them.
  EdgeInsets get insets => _insets;
  EdgeInsets _insets = EdgeInsets.zero;
  set insets(EdgeInsets v) {
    if (v == _insets) return;
    _insets = v;
    if (hasLayout) _layOut();
  }

  void celebratePlot(int index, int amount) => _celebrate(_plots[index], plotCenter(index), amount);
  void celebratePen(int slot, int amount) => _celebrate(_animals[slot], penCenter(slot), amount);

  void _celebrate(_IsoTile? tile, Offset at, int amount) {
    tile?.pop();
    add(_CoinBurst(this, at, layout!.scale, amount));
  }

  /// Applies a fresh farm state. Called on every server response and once a second.
  void setFarm(Farm farm, int serverNow) {
    final nextLocked = farm.plots.indexWhere((p) => !p.unlocked);
    for (final p in farm.plots) {
      var c = _plots[p.index];
      if (c == null) {
        c = PlotComponent(p, onPlotTap, this)..priority = _plotPriority(p.index);
        _plots[p.index] = c;
        add(c);
        // Before the first layout there is no size; onGameResize lays out later.
        if (hasLayout) _place(c, layout!.plotCenter(p.index));
      }
      c
        ..plot = p
        ..isNext = p.index == nextLocked
        ..serverNow = serverNow;
    }
    for (var slot = 0; slot < farm.animalSlots && slot < animalSlots; slot++) {
      var c = _animals[slot];
      if (c == null) {
        c = AnimalComponent(slot, onAnimalTap, this)..priority = _penPriority(slot);
        _animals[slot] = c;
        add(c);
        if (hasLayout) _place(c, layout!.penCenter(slot));
      }
      c
        ..animal = animalAt(farm, slot)
        ..serverNow = serverNow;
    }
  }

  // Depth order is the ground y of the tile's front corner, shared with the scenery.
  static int _plotPriority(int index) {
    final c = plotCell(index);
    return cellCenter(c.col.toDouble(), c.row.toDouble()).dy.round() + tileHalfH.round();
  }

  static int _penPriority(int slot) {
    final c = penCell(slot);
    return cellCenter(c.col.toDouble(), c.row.toDouble()).dy.round() + tileHalfH.round();
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _layOut();
  }

  void _layOut() {
    final l = layout = IsoLayout.fit(size.x, size.y, top: _insets.top, bottom: _insets.bottom);
    _plots.forEach((i, c) => _place(c, l.plotCenter(i)));
    _animals.forEach((s, c) => _place(c, l.penCenter(s)));
    for (final d in _decor) {
      final o = l.toScreen(Offset(d.spot.x, d.spot.y));
      d
        ..size = Vector2(d.spot.width, d.spot.height) * l.scale
        ..position = Vector2(o.dx - d.spot.baseX * l.scale, o.dy - d.spot.baseY * l.scale)
        ..visible = d.toRect().overlaps(Rect.fromLTWH(0, 0, size.x, size.y));
    }
  }

  void _place(PositionComponent c, Offset center) {
    final l = layout!;
    c
      ..size = Vector2.all(spriteCanvas * l.scale)
      ..position = Vector2(center.dx - anchorX * l.scale, center.dy - anchorY * l.scale);
  }
}
