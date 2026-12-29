import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import 'api.dart';
import 'farm_game.dart';
import 'friends_screen.dart';
import 'iso.dart';
import 'messages.dart';
import 'models.dart';
import 'notifications.dart';
import 'palette.dart';
import 'sprites.dart';
import 'toast.dart';
import 'widgets.dart';

class FarmScreen extends StatefulWidget {
  final ApiClient api;
  final Farm initial;
  final ReadyReminder? reminder;
  // Normally loaded here; a screen can be handed ready sprites (tests, screenshots).
  final Sprites? sprites;
  const FarmScreen({super.key, required this.api, required this.initial, this.reminder, this.sprites});

  @override
  State<FarmScreen> createState() => _FarmScreenState();
}

class _FarmScreenState extends State<FarmScreen> with WidgetsBindingObserver {
  late Farm _farm = widget.initial;
  List<Crop> _crops = const [];
  List<AnimalKind> _animalKinds = const [];
  late final FarmGame _game = FarmGame(
    onPlotTap: _onPlotTap,
    onAnimalTap: _onAnimalTap,
    onCameraMoved: () => _showInfo(null),
  );
  Timer? _ticker;
  final Set<String> _inFlight = {};
  bool _shopOpen = false;
  ({bool pen, int index})? _info; // the growing tile whose panel is shown
  Timer? _infoTimer;
  int _nextReady = 0;
  // serverTime - local time at the moment the farm was received.
  late int _clockOffset;

  int get _serverNow => DateTime.now().millisecondsSinceEpoch ~/ 1000 + _clockOffset;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _apply(_farm);
    _initSprites();
    // Preload; if this fails, the picker loads the catalog again when it is opened.
    _loadCrops().then((_) {}, onError: _showError);
    _loadAnimalKinds().then((_) {}, onError: _showError);
    // Re-evaluate crop stages once a second, not every frame.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      _game.setFarm(_farm, _serverNow);
      if (mounted) setState(() {});
    });
  }

  Future<void> _loadCrops() async {
    if (_crops.isEmpty) _crops = await widget.api.catalog();
  }

  Future<void> _loadAnimalKinds() async {
    if (_animalKinds.isEmpty) _animalKinds = await widget.api.animalCatalog();
  }

  /// Runs [action] unless the same tile is still being handled: a double tap must not send
  /// the request twice. Other tiles stay responsive.
  Future<void> _once(String tile, Future<void> Function() action) async {
    if (!_inFlight.add(tile)) return;
    try {
      await action();
    } on ApiException catch (e) {
      _showError(e);
      // Status 0: the request may have reached the server even though the reply was lost,
      // so the screen could be stale. Re-read the truth from the server.
      if (e.status == 0) await _refresh(quiet: true);
    } finally {
      _inFlight.remove(tile);
    }
  }

  /// A second tile tapped while a shop is loading or open must not stack another one.
  Future<T?> _oneShop<T>(Future<T?> Function() open) async {
    if (_shopOpen) return null;
    _shopOpen = true;
    try {
      return await open();
    } finally {
      _shopOpen = false;
    }
  }

  void _initSprites() {
    final ready = widget.sprites;
    if (ready != null) {
      _game.sprites = ready;
      return;
    }
    Sprites.load().then((s) {
      _game.sprites = s;
      if (mounted) setState(() {});
    }).catchError(_showError);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _infoTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  void _apply(Farm farm) {
    _farm = farm;
    _clockOffset = farm.serverTime - DateTime.now().millisecondsSinceEpoch ~/ 1000;
    _game.setFarm(farm, farm.serverTime);
    widget.reminder?.update(farm, farm.serverTime);
    if (mounted) setState(() {});
  }

  Future<void> _refresh({bool quiet = false}) async {
    try {
      _apply(await widget.api.farm());
    } on ApiException catch (e) {
      if (!quiet) _showError(e);
    }
  }

  void _showError(Object e) {
    if (!mounted) return;
    showToast(context, e is ApiException ? localize(e.message) : e.toString());
  }

  void _toast(String text) {
    if (mounted) showToast(context, text);
  }

  Future<void> _onPlotTap(int index) => _once('plot $index', () async {
        _showInfo(null);
        final plot = _farm.plots[index];
        switch (stageOf(plot, _serverNow)) {
          case PlotStage.locked:
            await _offerUnlock();
          case PlotStage.empty:
            final crop = await _pickSeed();
            if (crop != null) _apply(await widget.api.plant(index, crop.id));
          case PlotStage.growing:
            _showInfo((pen: false, index: index));
          case PlotStage.ripe:
            final r = await widget.api.harvest(index);
            _apply(r.farm);
            _game.celebratePlot(index, r.earned);
            _toast('+${r.earned} монет, +${r.xp} опыта${r.levelUp ? ' — новый уровень!' : ''}');
        }
      });

  Future<void> _openFriends() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => FriendsScreen(api: widget.api)));
    _refresh(); // stealing from a neighbour changed our coins and XP
  }

  Future<void> _onAnimalTap(int slot) => _once('pen $slot', () async {
        _showInfo(null);
        final animal = animalAt(_farm, slot);
        switch (animalStageOf(animal, _serverNow)) {
          case AnimalStage.empty:
            final kind = await _pickAnimal();
            if (kind != null) _apply(await widget.api.buyAnimal(slot, kind.id));
          case AnimalStage.producing:
            _showInfo((pen: true, index: slot));
          case AnimalStage.ready:
            final r = await widget.api.collectAnimal(slot);
            _apply(r.farm);
            _game.celebratePen(slot, r.earned);
            _toast('+${r.earned} монет, +${r.xp} опыта${r.levelUp ? ' — новый уровень!' : ''}');
        }
      });

  /// Shows the panel of a growing tile for a few seconds; null hides it.
  void _showInfo(({bool pen, int index})? tile) {
    _infoTimer?.cancel();
    if (tile == null && _info == null) return;
    setState(() => _info = tile);
    if (tile == null) return;
    _game.stopCamera(); // the card stays put, so its tile must too
    _infoTimer = Timer(const Duration(seconds: 4), () => _showInfo(null));
  }

  /// Centres of everything that can be collected right now.
  List<Offset> get _ready => [
        for (final p in _farm.plots)
          if (stageOf(p, _serverNow) == PlotStage.ripe) plotScene(p.index),
        for (final a in _farm.animals)
          if (animalStageOf(a, _serverNow) == AnimalStage.ready) penScene(a.slot),
      ];

  void _flyToReady() {
    final ready = _ready;
    if (ready.isEmpty) return _toast('Пока ничего не созрело');
    _showInfo(null);
    _game.flyTo(ready[_nextReady++ % ready.length]);
  }

  Future<AnimalKind?> _pickAnimal() => _oneShop(() async {
        await _loadAnimalKinds();
        if (!mounted) return null;
        return showShop<AnimalKind>(context, 'Кого поселим?', _farm.coins, (c) => [
              for (final k in _animalKinds)
                ShopTile(
                  sprite: 'animal_${k.id}',
                  title: k.name,
                  seconds: k.produceSeconds,
                  income: k.value,
                  xp: k.xp,
                  price: k.price,
                  unlockLevel: k.unlockLevel,
                  level: _farm.level,
                  coins: _farm.coins,
                  onTap: () => Navigator.pop(c, k),
                ),
            ]);
      });

  Future<Crop?> _pickSeed() => _oneShop(() async {
        await _loadCrops();
        if (!mounted) return null;
        return showShop<Crop>(context, 'Что посадим?', _farm.coins, (c) => [
              for (final crop in _crops)
                ShopTile(
                  sprite: 'item_${crop.id}',
                  title: crop.name,
                  seconds: crop.growSeconds,
                  income: crop.yieldCount * crop.sellPrice,
                  xp: crop.xp,
                  price: crop.seedPrice,
                  unlockLevel: crop.unlockLevel,
                  level: _farm.level,
                  coins: _farm.coins,
                  onTap: () => Navigator.pop(c, crop),
                ),
            ]);
      });

  Future<void> _offerUnlock() async {
    final price = _farm.plotUnlockPrice, enough = _farm.coins >= price;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true, // large system text on a small phone
        title: const Text('Купить грядку?', textAlign: TextAlign.center),
        content: Column(
          children: [
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: Palette.meadow, borderRadius: BorderRadius.circular(18), border: Border.all(color: Palette.ink, width: 2.5)),
              child: const Align(alignment: Alignment.bottomCenter, heightFactor: 0.62, widthFactor: 1, child: SpriteThumb('soil_dry', size: 176)),
            ),
            Text(enough ? 'Новая грядка стоит $price монет.' : 'Новая грядка стоит $price монет. Не хватает ${price - _farm.coins}.', textAlign: TextAlign.center),
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Нет')),
          FilledButton(onPressed: enough ? () => Navigator.pop(c, true) : null, child: const Text('Купить')),
        ],
      ),
    );
    if (ok == true) _apply(await widget.api.unlockPlot());
  }

  /// The card of the tapped tile, right above it or, near the top of the screen, below it.
  Widget? _infoCard(Size screen, double top) {
    final info = _info;
    final card = info == null ? null : _infoText(info);
    if (info == null || card == null) {
      _game.hideCard();
      return null;
    }
    final at = info.pen ? _game.penCenter(info.index) : _game.plotCenter(info.index);
    final above = at.dy - (info.pen ? 58 : 44) * _game.zoom, below = at.dy + 26 * _game.zoom;
    final up = above - TileInfo.height > top;
    final left = (at.dx - TileInfo.width / 2).clamp(8.0, screen.width - TileInfo.width - 8);
    _game.showCard(
      plot: info.pen ? null : info.index,
      pen: info.pen ? info.index : null,
      card: Rect.fromLTWH(left, up ? above - TileInfo.height : below, TileInfo.width, TileInfo.height),
    );
    return Positioned(
      left: left,
      top: up ? null : below,
      bottom: up ? screen.height - above : null,
      child: TileInfo(sprite: card.sprite, title: card.title, text: card.text, progress: card.progress, tail: at.dx - left, below: !up),
    );
  }

  /// What the card says; null once the tile is no longer growing.
  ({String sprite, String title, String text, double progress})? _infoText(({bool pen, int index}) info) {
    if (info.pen) {
      final a = animalAt(_farm, info.index);
      if (a == null || animalStageOf(a, _serverNow) != AnimalStage.producing) return null;
      return (
        sprite: Sprites.productItem(a.kind),
        title: _animalKinds.where((k) => k.id == a.kind).firstOrNull?.name ?? 'Загон',
        text: 'Будет готово через ${formatDuration(a.readyAt - _serverNow)}',
        progress: animalProgress(a, _serverNow),
      );
    }
    final p = _farm.plots[info.index];
    if (stageOf(p, _serverNow) != PlotStage.growing) return null;
    return (
      sprite: 'item_${p.cropId}',
      title: _crops.where((c) => c.id == p.cropId).firstOrNull?.name ?? 'Грядка',
      text: p.readyAt == null ? 'Растёт' : 'Созреет через ${formatDuration(p.readyAt! - _serverNow)}',
      progress: growthProgress(p, _serverNow),
    );
  }

  @override
  Widget build(BuildContext context) {
    // The farm fills the whole screen; panels float over it.
    final safe = MediaQuery.paddingOf(context), screen = MediaQuery.sizeOf(context);
    final top = safe.top + 4 + Hud.height;
    _game.insets = EdgeInsets.only(top: top + 6, bottom: safe.bottom + 82);
    final ready = _ready.length;
    return Scaffold(
      backgroundColor: Palette.meadow,
      resizeToAvoidBottomInset: false,
      body: Stack(
        fit: StackFit.expand,
        children: [
          GameWidget(game: _game),
          ?_infoCard(screen, top),
          Positioned(left: 10, right: 10, top: safe.top + 4, child: Hud(farm: _farm)),
          Positioned(
            left: 14,
            right: 14,
            bottom: safe.bottom + 10,
            child: Row(
              children: [
                Expanded(
                  child: GameButton(label: 'Готово', sprite: 'icon_basket', tone: ready > 0 ? ButtonTone.gold : ButtonTone.grey, badge: ready, onPressed: _flyToReady),
                ),
                const SizedBox(width: 14),
                Expanded(child: GameButton(label: 'Соседи', sprite: 'icon_friends', onPressed: _openFriends)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
