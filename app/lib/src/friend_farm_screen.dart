import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import 'api.dart';
import 'farm_game.dart';
import 'messages.dart';
import 'models.dart';
import 'palette.dart';
import 'phrases.dart';
import 'sprites.dart';
import 'toast.dart';
import 'widgets.dart';

/// A neighbour's farm: tap a ripe plot to steal from it, a growing one to water it.
class FriendFarmScreen extends StatefulWidget {
  final ApiClient api;
  final Friend friend; // level 0 when it is not known yet
  const FriendFarmScreen({super.key, required this.api, required this.friend});

  @override
  State<FriendFarmScreen> createState() => _FriendFarmScreenState();
}

class _FriendFarmScreenState extends State<FriendFarmScreen> {
  Farm? _farm;
  String? _error;
  late final FarmGame _game = FarmGame(onPlotTap: _onPlotTap);
  List<Crop> _crops = const [];
  Timer? _ticker;
  final Set<int> _busy = {}; // plots with a request on its way
  int _sent = 0, _shown = 0; // requests are numbered so that a late reply does not undo a newer one
  int _clockOffset = 0;

  int get _serverNow => DateTime.now().millisecondsSinceEpoch ~/ 1000 + _clockOffset;

  @override
  void initState() {
    super.initState();
    _loadSprites();
    _load();
    _loadMe();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      final farm = _farm;
      if (farm != null) _game.setFarm(farm, _serverNow);
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _loadSprites() async {
    try {
      _game.sprites = await Sprites.load();
    } catch (_) {
      // The scene just stays blank; plots are still tappable.
    }
  }

  /// Our level and the catalog say which crops we may steal.
  Future<void> _loadMe() async {
    try {
      final me = await widget.api.farm();
      if (_crops.isEmpty) _crops = await widget.api.catalog();
      _setLevel(me.level);
    } on ApiException {
      // Every ripe bed looks open then, and the server refuses the wrong ones.
    }
  }

  void _setLevel(int level) {
    _game.closedCrops = {for (final c in _crops) if (c.unlockLevel > level) c.id};
    final farm = _farm;
    if (farm != null) _game.setFarm(farm, _serverNow);
  }

  /// Without [quiet] a failure is told to the player.
  Future<void> _load({bool quiet = false}) async {
    final number = ++_sent;
    try {
      _apply(await widget.api.friendFarm(widget.friend.id), number);
    } on ApiException catch (e) {
      if (!quiet || _isOver(e)) _fail(e);
    }
  }

  void _apply(Farm farm, int number) {
    if (number < _shown || !mounted) return;
    _shown = number;
    _clockOffset = farm.serverTime - DateTime.now().millisecondsSinceEpoch ~/ 1000;
    _game.setFarm(farm, farm.serverTime);
    setState(() {
      _farm = farm;
      _error = null;
    });
  }

  static bool _isOver(ApiException e) => e.message == 'not friends';

  /// Without a farm to show, or when it is no longer ours to visit, the message takes the screen.
  void _fail(ApiException e) {
    if (!mounted) return;
    if (_farm == null || _isOver(e)) {
      setState(() => _error = localize(e.message));
    } else {
      showToast(context, localize(e.message));
    }
  }

  void _toast(String text) {
    if (mounted) showToast(context, text);
  }

  Future<void> _onPlotTap(int index) async {
    final farm = _farm;
    if (farm == null || !_busy.add(index)) return; // a double tap acts once
    try {
      final plot = farm.plots[index];
      switch (stageOf(plot, _serverNow)) {
        case PlotStage.ripe:
          await _steal(plot);
        case PlotStage.growing when plot.wateredByMe != null: // null: a server without watering
          await _water(plot);
        default:
          _toast('Здесь ещё не созрело');
      }
    } on ApiException catch (e) {
      _fail(e);
      // The request may have been carried out, or the farm has changed since we loaded it.
      if (!_isOver(e)) await _load(quiet: true);
    } finally {
      _busy.remove(index);
    }
  }

  Future<void> _steal(Plot plot) async {
    if (plot.stolenByMe) return _toast(localize('already stolen from this plot'));
    if (_game.closedCrops.contains(plot.cropId)) {
      final crop = _crops.firstWhere((c) => c.id == plot.cropId);
      return _toast('${crop.name}: откроется на уровне ${crop.unlockLevel}');
    }
    final r = await widget.api.steal(widget.friend.id, plot.index);
    _setLevel(r.farm.level);
    if (r.caught) {
      _game.bark(plot.index);
      _toast(r.fine > 0 ? 'Попались! Штраф ${r.fine} монет' : 'Попались! Урожай не ваш');
    } else {
      _toast('Украдено ${r.amount} шт.: +${r.earned} монет, +${r.xp} опыта');
    }
    await _load(quiet: true); // the owner's plot now shows less crop
  }

  Future<void> _water(Plot plot) async {
    if (plot.wateredByMe!) return _toast('Вы уже полили эту грядку');
    if (!plot.canWater) return _toast('Этой грядке воды уже хватит');
    _game.celebrateWater(plot.index);
    final number = ++_sent;
    final r = await widget.api.water(widget.friend.id, plot.index);
    _apply(r.farm, number);
    if (r.xp > 0) _loadMe(); // perhaps a new level
    _toast(r.xp > 0 ? 'Полито! +${r.xp} опыта' : 'Полито! Опыт за полив на сегодня собран');
  }

  Future<void> _talk() async {
    try {
      await sayTo(context, widget.api, widget.friend);
    } on ApiException catch (e) {
      _fail(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    final farm = _farm, level = farm?.level ?? widget.friend.level;
    _game.insets = EdgeInsets.only(top: safe.top + 70, bottom: safe.bottom + 82);
    return Scaffold(
      backgroundColor: Palette.meadow,
      body: Stack(
        fit: StackFit.expand,
        children: [
          if (_error != null)
            RetryPanel(text: _error!, onRetry: _load)
          else if (farm == null)
            const Center(child: CircularProgressIndicator())
          else
            GameWidget(game: _game),
          Positioned(
            left: 10,
            right: 10,
            top: safe.top + 6,
            child: ScreenTitle('Ферма: ${widget.friend.name}', trailing: level > 0 ? LevelStar(level, size: 44) : null),
          ),
          if (farm != null && _error == null)
            Positioned(
              left: 0,
              right: 0,
              bottom: safe.bottom + 10,
              child: Center(child: SizedBox(width: 220, child: GameButton(label: 'Сказать', sprite: 'icon_talk', onPressed: _talk))),
            ),
        ],
      ),
    );
  }
}
