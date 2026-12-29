import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/painting.dart';

import 'farm_game.dart';
import 'iso.dart';
import 'models.dart';
import 'palette.dart';
import 'sprites.dart';

final _paint = Paint()..filterQuality = FilterQuality.medium;

// Reused every frame: render() runs ~60 times a second for each component.
final _fill = Paint();
final _line = Paint()..style = PaintingStyle.stroke;

void drawSprite(ui.Canvas canvas, ui.Image image, Rect dst) {
  canvas.drawImageRect(image, Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()), dst, _paint);
}

const _canvasRect = Rect.fromLTWH(0, 0, spriteCanvas, spriteCanvas);
const _anchor = Offset(anchorX, anchorY);

/// Draws [image] over the tile, transformed around the tile centre: [grow] scales it, [squash]
/// changes only its height, [lean] tilts the top sideways, [lift] raises it.
void _drawAlive(ui.Canvas canvas, ui.Image image, {double grow = 1, double squash = 1, double lean = 0, double lift = 0}) {
  canvas
    ..save()
    ..translate(anchorX, anchorY - lift)
    ..skew(lean, 0)
    ..scale(grow, grow * squash)
    ..translate(-anchorX, -anchorY);
  drawSprite(canvas, image, _canvasRect);
  canvas.restore();
}

/// Base of plots and pens: a sprite canvas whose isometric diamond is the tap target.
abstract class IsoTile extends PositionComponent with TapCallbacks {
  final FarmGame owner;
  double time = 0;
  double _popAt = double.negativeInfinity;

  /// [ground] is the centre of the tile; its y is also the depth, shared with the scenery.
  IsoTile(this.owner, Offset ground)
      : super(
          size: Vector2.all(spriteCanvas),
          position: Vector2(ground.dx - anchorX, ground.dy - anchorY),
          priority: ground.dy.round(),
        );

  /// Restarts the little "pop" that marks a change: planted, grown, harvested.
  void pop() => _popAt = time;

  double get popScale {
    final t = (time - _popAt) / 0.45;
    return t >= 1 ? 1 : 0.55 + 0.45 * Curves.easeOutBack.transform(t);
  }

  @override
  void update(double dt) => time += dt;

  bool get tappable => true;
  bool get hasBubble; // one that takes taps: a neighbour's pen only shows it

  void act();

  /// Bubbles, prices and progress: drawn above every tile, so no crop in front hides them.
  void renderMarks(ui.Canvas canvas, Sprites sp);

  // On release, not on touch: a finger that goes on to drag the farm must not act.
  @override
  void onTapUp(TapUpEvent event) => act();

  /// What stands on the tile and takes taps too, in canvas units.
  Rect? get body => null;

  /// Only the diamond (slightly enlarged for fingers) is tappable, not the whole canvas.
  /// Crops overhang the neighbours above, and those neighbours must stay tappable.
  @override
  bool containsLocalPoint(Vector2 p) {
    if (!tappable) return false;
    if (hasBubble && (p.toOffset() - bubble.center).distance <= bubble.width / 2) return true;
    if (body?.contains(p.toOffset()) ?? false) return true;
    return (p.x - anchorX).abs() / (tileHalfW * tapGrow) + (p.y - anchorY).abs() / (tileHalfH * tapGrow) <= 1;
  }

  /// Where the bubble hovers, in canvas units. Tapping it is tapping this tile.
  Rect get bubble;

  static Paint _light(Color c, double inner, double outer) => Paint()
    ..shader = ui.Gradient.radial(Offset.zero, 1, [c.withValues(alpha: inner), c.withValues(alpha: outer), c.withValues(alpha: 0)], const [0, 0.55, 1]);
  static final _readyLight = _light(Palette.gold, 0.35, 0.6);
  static final _chosenLight = _light(Palette.cream, 0.6, 0.95);

  /// Light on the ground, slowly breathing: golden when ready, white under the chosen tile.
  void drawGlow(ui.Canvas canvas, double phase, {bool chosen = false}) {
    final r = (chosen ? 82 : 70) + 5 * math.sin(time * 3 + phase);
    canvas
      ..save()
      ..translate(anchorX, anchorY)
      ..scale(r, r / 2)
      ..drawCircle(Offset.zero, 1, chosen ? _chosenLight : _readyLight)
      ..restore();
  }

  /// A bubble that jumps like a ball: squashed when it lands.
  void drawBubble(ui.Canvas canvas, ui.Image image, double phase) {
    final h = math.sin(time * 2.6 + phase).abs();
    final squash = 1 - 0.10 * (1 - math.min(1, h * 3));
    drawSprite(
      canvas,
      image,
      Rect.fromCenter(center: bubble.center.translate(0, 2 - 5 * h), width: bubble.width * (2 - squash), height: bubble.height * squash),
    );
  }
}

class PlotComponent extends IsoTile {
  Plot plot;
  int serverNow = 0;
  // The first locked plot: the one the next purchase unlocks, so it alone carries the sign.
  bool isNext = false;
  int price = 0;
  String? _cropSprite;
  TextPainter? _priceText;

  PlotComponent(this.plot, FarmGame owner) : super(owner, plotScene(plot.index));

  /// Meadow that is not for sale yet does nothing.
  @override
  bool get tappable => plot.unlocked || isNext;

  /// The sign with the lock, down to the price.
  @override
  Rect? get body => isNext ? const Rect.fromLTRB(34, 36, 106, 130) : null;

  bool get isRipe => stageOf(plot, serverNow) == PlotStage.ripe;

  /// Neighbouring beds with the same ripe crop share one bubble; [FarmGame] picks the bed.
  bool leadsGroup = false;

  @override
  bool get hasBubble => isRipe && leadsGroup;

  /// Small, on the top leaves of its own crop, so that it hides nothing of the bed behind.
  @override
  Rect get bubble => Rect.fromCenter(center: const Offset(anchorX, 41), width: 35, height: 35);

  @override
  void act() => owner.onPlotTap(plot.index);

  @override
  void render(ui.Canvas canvas) {
    final sp = owner.sprites;
    if (sp == null) return;
    final stage = stageOf(plot, serverNow);
    if (owner.chosen == this) drawGlow(canvas, 0, chosen: true);
    drawSprite(
      canvas,
      sp[switch (stage) {
        PlotStage.locked => isNext ? 'soil_next' : const ['soil_locked', 'soil_locked_b', 'soil_locked_c'][plot.index * 7 % 5 % 3],
        PlotStage.empty => 'soil_dry',
        _ => 'soil_wet',
      }],
      // The plot for sale stands a little apart, so that its sign clears the crop next to it.
      isNext ? const Rect.fromLTWH(14, 17, spriteCanvas * 0.88, spriteCanvas * 0.88) : _canvasRect,
    );
    if (stage == PlotStage.empty && owner.isOwn) {
      final s = 27 + 1.5 * math.sin(time * 2.4 + plot.index);
      drawSprite(canvas, sp['icon_plus'], Rect.fromCenter(center: _anchor.translate(0, -3), width: s, height: s));
    }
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
    if (stage == PlotStage.ripe) drawGlow(canvas, plot.index.toDouble());
    // A light breeze that travels across the field.
    _drawAlive(canvas, sp[name], grow: 0.92 * popScale, lean: 0.03 * math.sin(time * 1.6 + plot.index * 0.7));
    if (stage == PlotStage.ripe) {
      final s = 26 * (0.75 + 0.25 * math.sin(time * 4 + plot.index));
      drawSprite(canvas, sp['fx_sparkle'], Rect.fromCenter(center: const Offset(40, 56), width: s, height: s));
    }
  }

  @override
  void renderMarks(ui.Canvas canvas, Sprites sp) {
    if (isNext) _drawPrice(canvas, sp['icon_coin']);
    if (hasBubble && Sprites.cropIds.contains(plot.cropId)) drawBubble(canvas, sp['bubble_${plot.cropId}'], plot.index.toDouble());
  }

  /// Price tag on the front rope of the plot for sale.
  void _drawPrice(ui.Canvas canvas, ui.Image coin) {
    var text = _priceText;
    if (text == null || text.plainText != '$price') {
      text?.dispose();
      text = _priceText = TextPainter(
        text: TextSpan(text: '$price', style: const TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w900, fontSize: 16, color: Palette.ink)),
        textDirection: TextDirection.ltr,
      )..layout();
    }
    final box = Rect.fromCenter(center: _anchor.translate(6, 28), width: text.width + 36, height: 24);
    final pill = RRect.fromRectAndRadius(box, const Radius.circular(12));
    canvas
      ..drawRRect(pill.shift(const Offset(0, 2)), _fill..color = Palette.ink)
      ..drawRRect(pill, _fill..color = Palette.cream)
      ..drawRRect(pill, _line
        ..color = Palette.ink
        ..strokeWidth = 2);
    drawSprite(canvas, coin, Rect.fromLTWH(box.left + 5, box.top + 2, 20, 20));
    text.paint(canvas, Offset(box.left + 28, box.center.dy - text.height / 2));
  }

  @override
  void onRemove() {
    _priceText?.dispose();
    super.onRemove();
  }
}

class AnimalComponent extends IsoTile {
  final int slot;
  Animal? animal;
  String? _kind;
  int serverNow = 0;

  AnimalComponent(this.slot, FarmGame owner) : super(owner, penScene(slot));

  @override
  bool get tappable => owner.isOwn;

  /// The animal is taller than its pen: a tap on its head is a tap on it.
  @override
  Rect? get body => animal == null ? null : const Rect.fromLTRB(26, 26, 100, 92);

  /// Beside the raised tail of the hen, above the others.
  @override
  Rect get bubble => Rect.fromCenter(center: animal?.kind == 'chicken' ? const Offset(124, 30) : const Offset(100, 18), width: 43, height: 43);

  @override
  bool get hasBubble => animalStageOf(animal, serverNow) == AnimalStage.ready;

  @override
  void act() => owner.onAnimalTap?.call(slot);

  @override
  void render(ui.Canvas canvas) {
    final sp = owner.sprites;
    if (sp == null) return;
    if (owner.chosen == this) drawGlow(canvas, 0, chosen: true);
    drawSprite(canvas, sp['pen'], _canvasRect);
    final a = animal;
    if (a == null) {
      if (!owner.isOwn) return; // a neighbour's empty pen: nothing to buy here
      final s = 38 + 2 * math.sin(time * 2.4 + slot);
      drawSprite(canvas, sp['icon_plus'], Rect.fromCenter(center: _anchor.translate(0, -4), width: s, height: s));
      return;
    }
    final ready = hasBubble;
    if (ready) drawGlow(canvas, slot.toDouble());
    if (Sprites.animalIds.contains(a.kind)) {
      if (a.kind != _kind) {
        _kind = a.kind;
        pop();
      }
      // Slow breathing, out of step between neighbours; one with a product hops impatiently.
      _drawAlive(
        canvas,
        sp['animal_${a.kind}'],
        grow: popScale,
        squash: 1 + 0.018 * math.sin(time * 2.2 + slot * 1.9),
        lean: 0.012 * math.sin(time * 1.1 + slot),
        lift: ready ? 4 * math.max(0, math.sin(time * 5.2 + slot * 2)) : 0,
      );
    }
  }

  @override
  void renderMarks(ui.Canvas canvas, Sprites sp) {
    final a = animal;
    if (a == null) return;
    if (hasBubble) {
      drawBubble(canvas, sp[Sprites.productBubble(a.kind)], slot + 0.5);
    } else {
      _drawProgress(canvas, animalProgress(a, serverNow));
    }
  }

  /// Progress pill on the front edge of the pen.
  void _drawProgress(ui.Canvas canvas, double value) {
    const w = 50.0, h = 9.0;
    final r = Rect.fromCenter(center: _anchor.translate(0, tileHalfH - 6), width: w, height: h);
    const round = Radius.circular(h / 2);
    canvas
      ..drawRRect(RRect.fromRectAndRadius(r.inflate(2), const Radius.circular(h)), _fill..color = Palette.ink)
      ..drawRRect(RRect.fromRectAndRadius(r, round), _fill..color = Palette.creamShade)
      ..drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(r.left, r.top, math.max(h, w * value), h), round), _fill..color = Palette.leaf);
  }
}

/// Draws the marks of all tiles in one layer above the scene.
class MarksComponent extends Component {
  final FarmGame owner;
  MarksComponent(this.owner) : super(priority: 50000);

  @override
  void render(ui.Canvas canvas) {
    final sp = owner.sprites;
    if (sp == null) return;
    for (final tile in owner.tiles) {
      if (owner.isUnderCard(tile)) continue;
      canvas
        ..save()
        ..translate(tile.position.x, tile.position.y);
      tile.renderMarks(canvas, sp);
      canvas.restore();
    }
  }
}
