import 'package:flutter/material.dart';

import 'api.dart';
import 'friend_farm_screen.dart';
import 'messages.dart';
import 'models.dart';
import 'palette.dart';
import 'phrases.dart';
import 'sprites.dart';
import 'toast.dart';
import 'widgets.dart';

/// The journal: what neighbours did on our farm.
class EventsScreen extends StatefulWidget {
  final ApiClient api;
  final List<Crop> crops; // for their names

  /// The clock of the server, which also stamps the events.
  final int Function() serverNow;

  /// The server has marked the events as read. The player may have left the screen by then.
  final VoidCallback? onRead;
  const EventsScreen({super.key, required this.api, required this.crops, required this.serverNow, this.onRead});

  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> {
  static const _kinds = {'steal', 'caught', 'water', 'phrase', 'friend'};
  List<List<FarmEvent>>? _groups;
  Map<String, String> _phrases = const {};
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final events = await widget.api.events();
      if (events.any((e) => e.kind == 'phrase')) {
        try {
          _phrases = {for (final p in await widget.api.phrases()) p.id: p.text};
        } on ApiException {
          // The journal is still worth showing without the words.
        }
      }
      if (!mounted) return;
      setState(() {
        _groups = groupEvents([for (final e in events) if (_kinds.contains(e.kind)) e]); // a newer server may send more
        _error = null;
      });
      if (events.any((e) => e.unread)) await _markRead(events);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (_groups == null) {
        setState(() => _error = localize(e.message));
      } else {
        showToast(context, localize(e.message));
      }
    }
  }

  Future<void> _markRead(List<FarmEvent> events) async {
    try {
      await widget.api.readEvents(events.map((e) => e.id).reduce((a, b) => a > b ? a : b));
      widget.onRead?.call();
    } on ApiException {
      // They stay unread and are marked the next time.
    }
  }

  Friend _actor(FarmEvent e) => Friend(id: e.actorId, name: e.actorName, level: 0); // an event does not tell the level

  Future<void> _visit(FarmEvent e) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => FriendFarmScreen(api: widget.api, friend: _actor(e))));
    if (mounted) _load();
  }

  Future<void> _reply(FarmEvent e) async {
    try {
      await sayTo(context, widget.api, _actor(e));
    } on ApiException catch (e) {
      if (mounted) showToast(context, localize(e.message));
    }
  }

  ({Widget picture, String text}) _describe(List<FarmEvent> group) {
    final e = group.first;
    final times = group.length > 1 ? ' ×${group.length}' : '';
    final crop = (widget.crops.where((c) => c.id == e.cropId).firstOrNull?.name ?? 'урожай').toLowerCase();
    final phrase = _phrases[e.phraseId];
    return switch (e.kind) {
      'steal' => (picture: SpriteThumb(Sprites.cropIds.contains(e.cropId) ? 'item_${e.cropId}' : 'icon_basket', size: 50), text: 'Кража: $crop$times'),
      'caught' => (picture: const TileThumb('dog', size: 56), text: 'Собака поймала вора$times'),
      'water' => (picture: const SpriteThumb('icon_water', size: 50), text: 'Полив: $crop$times'),
      'friend' => (picture: const SpriteThumb('icon_friends', size: 50), text: 'Теперь вы соседи'),
      _ => (picture: const SpriteThumb('icon_talk', size: 50), text: phrase == null ? 'Передаёт привет$times' : '«$phrase»$times'),
    };
  }

  @override
  Widget build(BuildContext context) {
    final groups = _groups;
    return Scaffold(
      body: Meadow(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              const Padding(padding: EdgeInsets.fromLTRB(10, 6, 10, 8), child: ScreenTitle('Журнал')),
              Expanded(
                child: _error != null
                    ? RetryPanel(
                        text: _error!,
                        onRetry: () {
                          setState(() => _error = null);
                          _load();
                        },
                      )
                    : groups == null
                        ? const Center(child: CircularProgressIndicator())
                        : RefreshIndicator(
                            onRefresh: _load,
                            child: ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: EdgeInsets.fromLTRB(12, 6, 12, 12 + MediaQuery.paddingOf(context).bottom),
                              children: [
                                if (groups.isEmpty) const _Quiet(),
                                for (final g in groups) _row(g),
                              ],
                            ),
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(List<FarmEvent> group) {
    final e = group.first;
    final what = _describe(group);
    final coins = group.fold(0, (sum, e) => sum + e.coins);
    return _EventCard(
      picture: what.picture,
      name: e.actorName,
      text: what.text,
      coins: e.kind == 'steal' ? -coins : coins,
      when: formatAgo(widget.serverNow() - e.at),
      unread: group.any((e) => e.unread),
      onOpen: () => _visit(e),
      onReply: () => _reply(e),
    );
  }
}

class _EventCard extends StatelessWidget {
  final Widget picture;
  final String name;
  final String text;
  final int coins;
  final String when;
  final bool unread;
  final VoidCallback onOpen;
  final VoidCallback onReply;
  const _EventCard({
    required this.picture,
    required this.name,
    required this.text,
    required this.coins,
    required this.when,
    required this.unread,
    required this.onOpen,
    required this.onReply,
  });

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onOpen,
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.fromLTRB(10, 8, 8, 4),
            decoration: panel(color: unread ? Color.lerp(Palette.cream, Palette.gold, 0.45)! : Palette.cream),
            child: Column(
              children: [
                Row(
                  children: [
                    SizedBox(width: 56, child: Center(child: picture)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 19, height: 1.25)),
                          Text(text, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, height: 1.25)),
                        ],
                      ),
                    ),
                    if (coins != 0) ...[const SizedBox(width: 6), _Coins(coins)],
                  ],
                ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.only(left: 66),
                  child: OverflowBar(
                    alignment: MainAxisAlignment.spaceBetween,
                    overflowAlignment: OverflowBarAlignment.end,
                    children: [
                      Text(when, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Palette.inkSoft)),
                      MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.5,
                        child: TextButton(onPressed: onReply, style: TextButton.styleFrom(foregroundColor: Palette.leafShade), child: const Text('Ответить')),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

/// What the event brought or cost.
class _Coins extends StatelessWidget {
  final int coins;
  const _Coins(this.coins);

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: Row(
          children: [
            const SpriteThumb('icon_coin', size: 24),
            const SizedBox(width: 3),
            Text(
              '${coins < 0 ? '−' : '+'}${coins.abs()}',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 19, color: coins < 0 ? Palette.redShade : Palette.leafShade),
            ),
          ],
        ),
      );
}

class _Quiet extends StatelessWidget {
  const _Quiet();

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(12, 60, 12, 12),
        padding: const EdgeInsets.all(20),
        decoration: panel(radius: 24),
        child: const Column(
          children: [
            SpriteThumb('icon_journal', size: 96),
            SizedBox(height: 10),
            Text('Пока тихо. Здесь будет видно, кто заходил, помогал или воровал.', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
          ],
        ),
      );
}
