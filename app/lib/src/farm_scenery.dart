import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/painting.dart';

import 'farm_game.dart';
import 'farm_tiles.dart';
import 'iso.dart';
import 'palette.dart';
import 'sprites.dart';

class DecorComponent extends PositionComponent {
  final FarmGame owner;
  final DecorSpot spot;
  double _time = 0;
  bool visible = true;

  DecorComponent(this.owner, this.spot)
      : super(
          position: Vector2(spot.x - spot.baseX, spot.y - spot.baseY),
          size: Vector2(spot.width, spot.height),
          priority: spot.y.round(),
        );

  late final Rect _rect = Rect.fromLTWH(0, 0, spot.width, spot.height);

  @override
  void update(double dt) => _time += dt;

  @override
  void render(ui.Canvas canvas) {
    final sp = owner.sprites;
    if (sp == null || !visible || !owner.sceneOnScreen.overlaps(spot.rect)) return;
    drawSprite(canvas, sp[spot.sprite], _rect);
    if (spot.sprite == 'decor_windmill') {
      // The sails turn in the vertical plane, which the raised camera flattens a little.
      canvas
        ..save()
        ..translate(spot.baseX, spot.baseY - 61.5 * spot.scale)
        ..scale(spot.scale, 0.866 * spot.scale)
        ..rotate(_time * 0.7 + 0.45);
      drawSprite(canvas, sp['decor_sails'], Rect.fromCenter(center: Offset.zero, width: 128, height: 128));
      canvas.restore();
    }
  }
}

/// Everything flat: meadow, lanes, yards, light and the shadows of clouds.
class GroundComponent extends PositionComponent {
  final FarmGame owner;
  GroundComponent(this.owner) : super(priority: -100000);

  double _time = 0;
  Sprites? _for;
  final Paint _grass = Paint()..filterQuality = FilterQuality.medium;
  final Paint _light = Paint()
    ..shader = ui.Gradient.linear(worldBounds.topLeft, worldBounds.bottomRight, const [Color(0x30FFF3A0), Color(0x00FFF3A0), Color(0x28185A20)], const [0, 0.45, 1]);
  final Paint _cloud = Paint()
    ..shader = ui.Gradient.radial(Offset.zero, 1, const [Color(0x2217400C), Color(0x1817400C), Color(0x0017400C)], const [0, 0.55, 1]);
  late final ui.Picture _lanes = _paintLanes();

  @override
  void update(double dt) => _time += dt;

  @override
  void onRemove() {
    _lanes.dispose();
    super.onRemove();
  }

  @override
  void render(ui.Canvas canvas) {
    final sp = owner.sprites;
    if (sp == null) return;
    if (_for != sp) {
      _for = sp;
      final grass = sp['ground_grass'];
      final k = 256 / grass.width; // the texture covers 256 x 256 scene units
      _grass.shader = ui.ImageShader(grass, TileMode.repeated, TileMode.repeated, Float64List.fromList([k, 0, 0, 0, 0, k, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]), filterQuality: FilterQuality.medium);
    }
    canvas
      ..drawRect(worldBounds, _grass)
      ..drawPicture(_lanes)
      ..drawRect(worldBounds, _light);
    // Cloud shadows drifting across the meadow.
    for (var i = 0; i < 4; i++) {
      final rx = 170.0 + 40 * (i % 3);
      final span = worldBounds.width + 2 * rx;
      canvas
        ..save()
        ..translate(worldBounds.left - rx + (_time * (9 + 2 * i) + i * span * 0.37) % span, worldBounds.top + worldBounds.height * (0.14 + 0.24 * i))
        ..scale(rx, rx * 0.45)
        ..drawCircle(Offset.zero, 1, _cloud)
        ..restore();
    }
  }

  static ui.Picture _paintLanes() {
    final recorder = ui.PictureRecorder();
    // Seen from 30 degrees above, the ground is half as high as it is deep. Painting it at full
    // depth and squeezing the canvas keeps every lane equally wide in all directions.
    final canvas = ui.Canvas(recorder)..scale(1, 0.5);
    Offset flat(Offset o) => Offset(o.dx, o.dy * 2);
    final paths = [
      for (final (width, cells) in lanes)
        (
          width * tileHalfW * math.sqrt2,
          _rounded([for (final (c, r) in cells) flat(cellCenter(c, r))]),
        ),
    ];
    void coat(Color color, double grow, Offset shift) {
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color;
      canvas
        ..save()
        ..translate(shift.dx, shift.dy);
      for (final (width, path) in paths) {
        canvas.drawPath(path, stroke..strokeWidth = width + grow);
      }
      final fill = Paint()..color = color;
      for (final (center, r) in yards) {
        canvas.drawPath(_blob(flat(center), r + grow / 2), fill);
      }
      canvas.restore();
    }

    coat(Palette.meadowShade, 16, Offset.zero); // trodden grass at the edge
    coat(Palette.pathShade, 0, Offset.zero);
    coat(Palette.path, -13, const Offset(-2, -5)); // lit from the upper left
    // A few flat pebbles and dents.
    final rnd = math.Random(3);
    for (final (width, path) in paths) {
      for (final m in path.computeMetrics()) {
        for (var d = 20.0; d < m.length - 20; d += 34 + rnd.nextDouble() * 40) {
          final t = m.getTangentForOffset(d)!;
          final at = t.position + Offset(-t.vector.dy, t.vector.dx) * ((rnd.nextDouble() - 0.5) * width * 0.6);
          canvas.drawOval(Rect.fromCenter(center: at, width: 7 + rnd.nextDouble() * 7, height: 7 + rnd.nextDouble() * 4), Paint()..color = Palette.pathShade);
        }
      }
    }
    return recorder.endRecording();
  }

  /// Polyline with generously rounded corners.
  static Path _rounded(List<Offset> p) {
    final path = Path()..moveTo(p.first.dx, p.first.dy);
    for (var i = 1; i < p.length - 1; i++) {
      Offset near(Offset to) => p[i] + (to - p[i]) / (to - p[i]).distance * math.min(60, (to - p[i]).distance / 2);
      final a = near(p[i - 1]), b = near(p[i + 1]);
      path
        ..lineTo(a.dx, a.dy)
        ..quadraticBezierTo(p[i].dx, p[i].dy, b.dx, b.dy);
    }
    return path..lineTo(p.last.dx, p.last.dy);
  }

  /// A circle that is not quite round.
  static Path _blob(Offset c, double r) => Path()
    ..addPolygon([
      for (var i = 0; i < 48; i++)
        c + Offset.fromDirection(i * math.pi / 24, r * (1 + 0.07 * math.sin(i * math.pi / 8 + c.dx) + 0.04 * math.sin(i * math.pi / 24 * 5))),
    ], true);
}

/// Coins that jump out of a tile together with the amount earned.
class CoinBurst extends PositionComponent {
  static const _life = 1.2;
  final FarmGame owner;
  final TextPainter _text;
  double _t = 0;

  CoinBurst(this.owner, Offset at, int amount)
      : _text = TextPainter(
          text: TextSpan(
            text: '+$amount',
            style: TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w900, fontSize: 30, color: Palette.gold, shadows: outline(Palette.ink, 2)),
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
      final s = 20 * (1 - k * k);
      drawSprite(canvas, sp['icon_coin'], Rect.fromCenter(center: Offset(vx * k, -20 - vy * k * (1.9 - 1.9 * k)), width: s, height: s));
    }
    _text.paint(canvas, Offset(-_text.width / 2, -60 - 46 * Curves.easeOutCubic.transform(k)));
  }
}

/// A watering can that tips over a bed, with drops falling out of it.
class WaterBurst extends PositionComponent {
  static const _life = 1.3;
  final FarmGame owner;
  double _t = 0;

  WaterBurst(this.owner, Offset at) : super(position: Vector2(at.dx + 18, at.dy), priority: 100000); // the spout is over the bed

  @override
  void update(double dt) {
    _t += dt;
    if (_t >= _life) removeFromParent();
  }

  @override
  void render(ui.Canvas canvas) {
    final sp = owner.sprites;
    if (sp == null) return;
    final k = math.min(1.0, _t / _life);
    final fade = k < 0.8 ? 1.0 : 1 - (k - 0.8) / 0.2;
    final drop = Paint()..color = Palette.sky.withValues(alpha: fade);
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = Palette.ink.withValues(alpha: fade);
    for (var i = 0; i < 12; i++) {
      final fall = (k * 2.4 - 0.25 - (i % 4) * 0.22) % 1.0;
      if (k * 2.4 < 0.25 + (i % 4) * 0.22) continue; // the can has not tipped yet
      final path = dropPath(Offset(-34 + (i * 5) % 48 + 4.0 * (i % 3), -42 + 46 * fall * fall), 4.2);
      canvas
        ..drawPath(path, drop)
        ..drawPath(path, edge);
    }
    final size = 58 * fade * Curves.easeOutBack.transform(math.min(1, k * 5));
    canvas
      ..save()
      ..translate(18, -66)
      ..rotate(-0.45 * Curves.easeInOut.transform(math.min(1, k * 4)));
    drawSprite(canvas, sp['icon_water'], Rect.fromCenter(center: Offset.zero, width: size, height: size));
    canvas.restore();
  }
}

/// «Гав!» in a speech bubble.
class BarkBurst extends PositionComponent {
  static const _life = 1.8;
  final TextPainter _text = TextPainter(
    text: const TextSpan(text: 'Гав!', style: TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w900, fontSize: 25, color: Palette.redShade)),
    textDirection: TextDirection.ltr,
  )..layout();
  double _t = 0;

  /// [at] is where the tail of the bubble points.
  BarkBurst(Offset at) : super(position: Vector2(at.dx, at.dy), priority: 100001);

  @override
  void update(double dt) {
    _t += dt;
    if (_t >= _life) removeFromParent();
  }

  @override
  void onRemove() {
    _text.dispose();
    super.onRemove();
  }

  @override
  void render(ui.Canvas canvas) {
    if (_t >= _life) return; // Flame may draw once more after the removal
    final grow = Curves.easeOutBack.transform(math.min(1, _t * 5)) * math.min(1, (_life - _t) * 6);
    final box = Rect.fromCenter(center: const Offset(0, -32), width: _text.width + 30, height: 40);
    final bubble = Path.combine(
      PathOperation.union,
      Path()..addRRect(RRect.fromRectAndRadius(box, const Radius.circular(20))),
      Path()..addPolygon([Offset(-9, box.bottom - 3), Offset.zero, Offset(9, box.bottom - 3)], true),
    );
    canvas
      ..save()
      ..scale(grow)
      ..rotate(0.06 * math.sin(_t * 18) * math.max(0, 1 - _t))
      ..drawPath(bubble, Paint()..color = Palette.cream)
      ..drawPath(
        bubble,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round
          ..color = Palette.ink,
      );
    _text.paint(canvas, Offset(-_text.width / 2, box.center.dy - _text.height / 2));
    canvas.restore();
  }
}
