import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import 'about.dart';
import 'api.dart';
import 'events_screen.dart';
import 'farm_game.dart';
import 'friends_screen.dart';
import 'gift.dart';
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
    onDogTap: _onDogTap,
    onCameraMoved: () => _showInfo(null),
  );
  Timer? _ticker;
  final Set<String> _inFlight = {};
  bool _shopOpen = false;
  ({bool pen, int index})? _info; // the growing tile whose panel is shown
  Timer? _infoTimer;
  int _nextReady = 0;
  bool _giftOffered = false; // the window opens by itself once per gift
  static const _pollSeconds = 60;
  int _sinceFetch = 0;
  int _actions = 0; // answered so far
  int _asked = 0, _shown = 0; // refreshes, numbered in the order they were sent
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
      if (!mounted) return;
      setState(() {});
      _sinceFetch++;
      // Only while the player looks at the farm: other screens and the background stay quiet.
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
      if (!_giftOffered && _giftReady) _openGift();
      final app = WidgetsBinding.instance.lifecycleState;
      if (_sinceFetch >= _pollSeconds && (app == null || app == AppLifecycleState.resumed)) _refresh(quiet: true);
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
      // so the screen could be stale. 409: it was stale already, say after buying on another
      // device. Re-read the truth from the server.
      if (e.status == 0 || e.status == 409) await _refresh(quiet: true);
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

  /// The farm after something the player did.
  void _apply(Farm farm) {
    _actions++;
    _show(farm);
  }

  void _show(Farm farm) {
    _farm = farm;
    _sinceFetch = 0;
    _clockOffset = farm.serverTime - DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (!_giftReady) _giftOffered = false; // taken, however we learnt it: the next one may open again
    _game.setFarm(farm, farm.serverTime);
    widget.reminder?.update(farm, farm.serverTime);
    if (mounted) setState(() {});
  }

  Future<void> _refresh({bool quiet = false}) async {
    _sinceFetch = 0; // a failed attempt waits for its turn too
    final before = _actions, number = ++_asked;
    try {
      final farm = await widget.api.farm();
      // An action or a later refresh answered meanwhile: that farm is newer than this one.
      if (_actions != before || number < _shown) return;
      _shown = number;
      _show(farm);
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
            await _offerUnlock(index);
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

  bool get _giftReady => _farm.daily?.isReady(_serverNow) ?? false;

  Future<void> _openGift() => _once('gift', () async {
        final daily = _farm.daily;
        if (daily == null || _shopOpen) return;
        _giftOffered = true;
        _showInfo(null);
        if (await _oneShop(() => showGift(context, daily)) != true) return;
        final r = await widget.api.claimDaily();
        _apply(r.farm);
        _toast('Подарок дня: +${r.coins} монет');
      });

  Future<void> _onDogTap() => _once('dog', () async {
        _showInfo(null);
        if (_farm.dog) return _game.bark();
        final price = _farm.dogPrice;
        if (price == null) return;
        if (await _oneShop(() => _offerDog(price)) != true) return;
        _apply(await widget.api.buyDog());
        _game.bark();
        _toast('Теперь ферму сторожит собака');
      });

  Future<bool?> _offerDog(int price) {
    final locked = _farm.level < _farm.dogUnlockLevel, missing = price - _farm.coins;
    return showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true, // large system text on a small phone
        title: const Text('Завести собаку?', textAlign: TextAlign.center),
        content: Column(
          children: [
            _meadowPicture('dog', 0.8, align: -0.2),
            const Text('Она ловит примерно каждого четвёртого вора. Пойманный ничего не уносит и платит вам штраф.', textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              locked
                  ? 'Откроется на уровне ${_farm.dogUnlockLevel}.'
                  : missing > 0
                      ? 'Цена: $price монет. Не хватает $missing.'
                      : 'Цена: $price монет.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Нет')),
          FilledButton(onPressed: locked || missing > 0 ? null : () => Navigator.pop(c, true), child: const Text('Купить')),
        ],
      ),
    );
  }

  /// A tile picture on a strip of grass, for the buy dialogs.
  static Widget _meadowPicture(String sprite, double heightFactor, {double align = 1}) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: Palette.meadow, borderRadius: BorderRadius.circular(18), border: Border.all(color: Palette.ink, width: 2.5)),
        child: Align(alignment: Alignment(0, align), heightFactor: heightFactor, widthFactor: 1, child: SpriteThumb(sprite, size: 176)),
      );

  Future<void> _openEvents() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => EventsScreen(api: widget.api, crops: _crops, serverNow: () => _serverNow, onRead: () => _refresh(quiet: true))),
    );
    _refresh(); // a visit from the journal may have changed our coins and XP
  }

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

  Future<void> _offerUnlock(int index) async {
    final price = _farm.plotUnlockPrice, enough = _farm.coins >= price;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true, // large system text on a small phone
        title: const Text('Купить грядку?', textAlign: TextAlign.center),
        content: Column(
          children: [
            _meadowPicture('soil_dry', 0.62),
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
    if (ok == true) _apply(await widget.api.unlockPlot(index));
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
    _game.insets = EdgeInsets.only(top: top + 6, bottom: safe.bottom + 84);
    final ready = _ready.length;
    return Scaffold(
      backgroundColor: Palette.meadow,
      resizeToAvoidBottomInset: false,
      body: Stack(
        fit: StackFit.expand,
        children: [
          GameWidget(game: _game),
          ?_infoCard(screen, top),
          Positioned(left: 10, right: 10, top: safe.top + 4, child: Hud(farm: _farm, onAbout: () => showAbout(context))),
          if (_giftReady) Positioned(left: 10, top: top + 6, child: GiftButton(onPressed: _openGift)),
          Positioned(
            left: 12,
            right: 12,
            bottom: safe.bottom + 10,
            child: Row(
              spacing: 10,
              children: [
                Expanded(
                  child: GameButton(label: 'Готово', stacked: true, sprite: 'icon_basket', tone: ready > 0 ? ButtonTone.gold : ButtonTone.grey, badge: ready, onPressed: _flyToReady),
                ),
                Expanded(child: GameButton(label: 'Соседи', stacked: true, sprite: 'icon_friends', badge: _farm.friendRequests, onPressed: _openFriends)),
                Expanded(child: GameButton(label: 'Журнал', stacked: true, sprite: 'icon_journal', badge: _farm.unreadEvents, onPressed: _openEvents)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
