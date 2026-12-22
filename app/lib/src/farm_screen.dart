import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import 'api.dart';
import 'farm_game.dart';
import 'friends_screen.dart';
import 'messages.dart';
import 'models.dart';
import 'notifications.dart';
import 'sprites.dart';
import 'widgets.dart';
import 'toast.dart';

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
  late final FarmGame _game = FarmGame(onPlotTap: _onPlotTap, onAnimalTap: _onAnimalTap);
  Timer? _ticker;
  final Set<String> _inFlight = {};
  bool _shopOpen = false;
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
        final plot = _farm.plots[index];
        switch (stageOf(plot, _serverNow)) {
          case PlotStage.locked:
            await _offerUnlock();
          case PlotStage.empty:
            final crop = await _pickSeed();
            if (crop != null) _apply(await widget.api.plant(index, crop.id));
          case PlotStage.growing:
            _toast('Созреет через ${_format(plot.readyAt! - _serverNow)}');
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
        final animal = animalAt(_farm, slot);
        switch (animalStageOf(animal, _serverNow)) {
          case AnimalStage.empty:
            final kind = await _pickAnimal();
            if (kind != null) _apply(await widget.api.buyAnimal(slot, kind.id));
          case AnimalStage.producing:
            _toast('Будет готово через ${_format(animal!.readyAt - _serverNow)}');
          case AnimalStage.ready:
            final r = await widget.api.collectAnimal(slot);
            _apply(r.farm);
            _game.celebratePen(slot, r.earned);
            _toast('+${r.earned} монет, +${r.xp} опыта${r.levelUp ? ' — новый уровень!' : ''}');
        }
      });

  Future<AnimalKind?> _pickAnimal() => _oneShop(() async {
    await _loadAnimalKinds();
    if (!mounted) return null;
    return showShop<AnimalKind>(context, 'Кого поселим?', (c) => [
          for (final k in _animalKinds)
            ShopTile(
              sprite: 'animal_${k.id}',
              title: k.name,
              details: k.unlockLevel > _farm.level
                  ? 'Откроется на уровне ${k.unlockLevel}'
                  : '${k.product} раз в ${_format(k.produceSeconds)} · +${k.value} монет',
              price: k.price,
              enabled: k.unlockLevel <= _farm.level && k.price <= _farm.coins,
              onTap: () => Navigator.pop(c, k),
            ),
        ]);
  });

  Future<void> _offerUnlock() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Купить грядку?'),
        content: Text('Новая грядка стоит ${_farm.plotUnlockPrice} монет.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Нет')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Купить')),
        ],
      ),
    );
    if (ok == true) _apply(await widget.api.unlockPlot());
  }

  Future<Crop?> _pickSeed() => _oneShop(() async {
    await _loadCrops();
    if (!mounted) return null;
    return showShop<Crop>(context, 'Что посадим?', (c) => [
          for (final crop in _crops)
            ShopTile(
              sprite: 'bubble_${crop.id}',
              title: crop.name,
              details: crop.unlockLevel > _farm.level
                  ? 'Откроется на уровне ${crop.unlockLevel}'
                  : 'Растёт ${_format(crop.growSeconds)} · урожай ${crop.yieldCount} × ${crop.sellPrice}',
              price: crop.seedPrice,
              enabled: crop.unlockLevel <= _farm.level && crop.seedPrice <= _farm.coins,
              onTap: () => Navigator.pop(c, crop),
            ),
        ]);
  });

  static String _format(int seconds) {
    if (seconds < 60) return '$seconds с';
    if (seconds < 3600) return '${seconds ~/ 60} мин';
    return '${seconds ~/ 3600} ч ${(seconds % 3600) ~/ 60} мин';
  }

  @override
  Widget build(BuildContext context) {
    // The meadow fills the whole screen; panels float over it, and the field fits between them.
    final safe = MediaQuery.paddingOf(context);
    _game.insets = EdgeInsets.only(top: safe.top + Hud.height + 12, bottom: safe.bottom + 74);
    return Scaffold(
      backgroundColor: const Color(0xFF86C945),
      body: Stack(
        fit: StackFit.expand,
        children: [
          GameWidget(game: _game),
          Positioned(left: 10, right: 10, top: safe.top + 4, child: Hud(farm: _farm)),
          Positioned(
            left: 0,
            right: 0,
            bottom: safe.bottom + 8,
            child: Center(child: GameButton(label: 'Соседи', icon: Icons.group, onPressed: _openFriends)),
          ),
        ],
      ),
    );
  }
}
