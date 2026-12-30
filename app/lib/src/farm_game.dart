import 'dart:math' as math;

import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/gestures.dart' show ScaleEndDetails, ScaleStartDetails, ScaleUpdateDetails;
import 'package:flutter/painting.dart';

import 'farm_scenery.dart';
import 'farm_tiles.dart';
import 'iso.dart';
import 'models.dart';
import 'palette.dart';
import 'sprites.dart';

/// The farmstead: one's own or, without [onAnimalTap], a neighbour's.
class FarmGame extends FlameGame with ScaleDetector {
  final void Function(int index) onPlotTap;
  final void Function(int slot)? onAnimalTap;

  final void Function()? onDogTap;

  /// Called when the player starts to drag or pinch.
  final void Function()? onCameraMoved;

  final Map<int, PlotComponent> _plots = {};
  final Map<int, AnimalComponent> _animals = {};
  final Map<int, DecorComponent> _wild = {};
  DogComponent? _dog; // the kennel, with or without a dog

  /// Set once the PNGs are decoded; until then tiles are still tappable but draw nothing.
  Sprites? sprites;

  FarmGame({required this.onPlotTap, this.onAnimalTap, this.onDogTap, this.onCameraMoved});

  Iterable<IsoTile> get tiles => _plots.values.cast<IsoTile>().followedBy(_animals.values).followedBy([?_dog]);

  /// Crops of a neighbour that we may not steal yet: ripe ones do not invite a tap.
  Set<String> closedCrops = const {};

  /// The tile whose time card is open, and the part of the screen the card covers.
  IsoTile? chosen;
  Rect? _card;

  void showCard({int? plot, int? pen, required Rect card}) {
    chosen = plot != null ? _plots[plot] : _animals[pen];
    _card = card;
  }

  void hideCard() => chosen = _card = null;

  /// Marks do not stick out from under the card.
  bool isUnderCard(IsoTile tile) {
    final card = _card;
    if (card == null || tile == chosen) return card != null;
    return card.overlaps(_rectToScreen(tile.bubble.shift(tile.position.toOffset())));
  }

  bool get isOwn => onAnimalTap != null;

  @override
  Color backgroundColor() => Palette.meadow;

  @override
  Future<void> onLoad() async {
    world
      ..add(GroundComponent(this))
      ..add(MarksComponent(this));
    for (final spot in decor) {
      world.add(DecorComponent(this, spot));
    }
    wildPlots.forEach((i, spot) => world.add(_wild[i] = DecorComponent(this, spot)..visible = _isWild(i)));
  }

  bool _isWild(int index) {
    final tile = _plots[index];
    return tile != null && !tile.tappable;
  }

  void celebratePlot(int index, int amount) => _celebrate(_plots[index], plotScene(index), amount);
  void celebratePen(int slot, int amount) => _celebrate(_animals[slot], penScene(slot), amount);

  /// Water on a neighbour's bed: shown at once, before the server answers.
  void celebrateWater(int index) => world.add(WaterBurst(this, plotScene(index)));

  /// The dog barks; the words appear over the plot where it caught a thief, or over the dog itself.
  void bark([int? plot]) {
    _dog?.bark();
    world.add(BarkBurst(plot == null ? dogScene + const Offset(0, -48) : plotScene(plot) + const Offset(0, -30)));
  }

  void _celebrate(IsoTile? tile, Offset at, int amount) {
    tile?.pop();
    world.add(CoinBurst(this, at, amount));
  }

  /// Applies a fresh farm state. Called on every server response and once a second.
  void setFarm(Farm farm, int serverNow) {
    // A neighbour's next plot is not for sale to us: it is meadow like the rest.
    final next = isOwn ? farm.plots.indexWhere((p) => !p.unlocked) : -1;
    for (final p in farm.plots) {
      var c = _plots[p.index];
      if (c == null) world.add(c = _plots[p.index] = PlotComponent(p, this));
      c
        ..plot = p
        ..isNext = p.index == next
        ..price = farm.plotUnlockPrice
        ..serverNow = serverNow;
      _wild[p.index]?.visible = !c.tappable;
    }
    _groupRipe();
    for (var slot = 0; slot < farm.animalSlots && slot < animalSlots; slot++) {
      var c = _animals[slot];
      if (c == null) world.add(c = _animals[slot] = AnimalComponent(slot, this));
      c
        ..animal = animalAt(farm, slot)
        ..serverNow = serverNow;
    }
    // A neighbour shows a kennel only when a dog lives there.
    if (farm.dog || (isOwn && farm.dogPrice != null)) {
      var d = _dog;
      if (d == null) world.add(d = _dog = DogComponent(this));
      if (farm.dog && !d.owned && _framed) d.pop();
      d
        ..owned = farm.dog
        ..price = farm.dogPrice ?? 0;
    }
    if (!_framed) _frame();
  }

  /// One bubble per group of touching beds with the same ripe crop, on its first bed.
  void _groupRipe() {
    final open = {for (final p in _plots.values) if (p.isRipe) p};
    for (final p in _plots.values) {
      p.leadsGroup = open.contains(p);
      if (!open.remove(p)) continue;
      final group = [p];
      while (group.isNotEmpty) {
        final at = plotScene(group.removeLast().plot.index);
        final next = open.where((q) => q.plot.cropId == p.plot.cropId && areNeighbours(at, plotScene(q.plot.index))).toList();
        open.removeAll(next);
        group.addAll(next);
      }
    }
  }

  // --- Camera -----------------------------------------------------------------------------------

  bool _framed = false; // the opening view is set; from then on the camera belongs to the player
  bool _touched = false;
  Offset _center = Offset.zero;
  Offset _grabbed = Offset.zero;
  double _grabbedZoom = 1;
  Offset _speed = Offset.zero; // of the glide after a drag, scene units per second
  Offset? _target; // where the camera is flying to
  Rect sceneOnScreen = Rect.zero;

  double get zoom => camera.viewfinder.zoom;
  Size get _screen => Size(size.x, size.y);

  /// Parts of the screen covered by panels; the opening view fits between them.
  EdgeInsets get insets => _insets;
  EdgeInsets _insets = EdgeInsets.zero;
  set insets(EdgeInsets v) {
    if (v == _insets) return;
    _insets = v;
    if (!_touched) _frame();
  }

  /// Position on the screen (game-local) of a point of the scene.
  Offset toScreen(Offset scene) => (scene - _center) * zoom + _screen.center(Offset.zero);
  Offset _toScene(Offset local) => (local - _screen.center(Offset.zero)) / zoom + _center;

  Rect _rectToScreen(Rect scene) => toScreen(scene.topLeft) & scene.size * zoom;

  Offset plotCenter(int index) => toScreen(plotScene(index));
  Offset penCenter(int slot) => toScreen(penScene(slot));

  /// Shows everything the player owns and the plot that is next for sale.
  void _frame() {
    if (!hasLayout || _plots.isEmpty || size.x <= 0 || size.y <= 0) return;
    final v = startView(tilesRect([for (final p in _plots.values) if (p.tappable) p.plot.index], _animals.length), _screen, _insets);
    _framed = true;
    _look(v.center, v.zoom);
  }

  void _look(Offset center, double zoom) {
    final z = clampZoom(zoom, _screen);
    _center = clampCenter(center, z, _screen);
    camera.viewfinder
      ..zoom = z
      ..position = Vector2(_center.dx, _center.dy);
    sceneOnScreen = Rect.fromCenter(center: _center, width: size.x / z, height: size.y / z);
  }

  /// Glides to a tile that may be off the screen.
  void flyTo(Offset scene) {
    _touched = true;
    _speed = Offset.zero;
    _target = clampCenter(scene, zoom, _screen);
  }

  /// Ends a flight or glide where the camera is now.
  void stopCamera() {
    _target = null;
    _speed = Offset.zero;
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _touched ? _look(_center, zoom) : _frame();
  }

  @override
  void update(double dt) {
    super.update(dt);
    final target = _target;
    if (target != null) {
      final near = (target - _center).distance < 0.5;
      _look(near ? target : Offset.lerp(_center, target, 1 - math.exp(-7 * dt))!, zoom);
      if (near) _target = null;
    } else if (_speed != Offset.zero) {
      _look(_center + _speed * dt, zoom);
      _speed *= math.exp(-5 * dt);
      if (_speed.distance < 4) _speed = Offset.zero;
    }
  }

  @override
  void handleScaleStart(ScaleStartDetails details) {
    _touched = true;
    stopCamera();
    _grabbed = _toScene(details.localFocalPoint);
    _grabbedZoom = zoom;
    onCameraMoved?.call();
  }

  /// The point of the farm under the fingers stays under them.
  @override
  void handleScaleUpdate(ScaleUpdateDetails details) {
    final z = clampZoom(_grabbedZoom * details.scale, _screen);
    _look(_grabbed - (details.localFocalPoint - _screen.center(Offset.zero)) / z, z);
  }

  @override
  void handleScaleEnd(ScaleEndDetails details) {
    if (details.pointerCount == 0) _speed = -details.velocity.pixelsPerSecond / zoom;
  }
}
