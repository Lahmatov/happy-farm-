import 'package:flutter/material.dart';

import 'api.dart';
import 'friend_farm_screen.dart';
import 'messages.dart';
import 'models.dart';
import 'palette.dart';
import 'toast.dart';
import 'widgets.dart';

class FriendsScreen extends StatefulWidget {
  final ApiClient api;
  const FriendsScreen({super.key, required this.api});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  final _name = TextEditingController();
  List<Friend>? _friends;
  List<Friend> _requests = [];
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final friends = await widget.api.friends();
      final requests = await widget.api.friendRequests();
      if (!mounted) return;
      setState(() {
        _friends = friends;
        _requests = requests;
        _error = null;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = localize(e.message));
    }
  }

  @override
  Widget build(BuildContext context) {
    final friends = _friends;
    final field = TextField(
      controller: _name,
      maxLength: 20,
      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: Palette.ink),
      decoration: InputDecoration(labelText: 'Имя соседа', errorText: _error, counterText: ''),
      onSubmitted: (_) => _add(),
    );
    final button = FilledButton(onPressed: _busy ? null : _add, child: const Text('Добавить'));
    return Scaffold(
      body: Meadow(
        child: SafeArea(
          child: Column(
            children: [
              const Padding(padding: EdgeInsets.fromLTRB(10, 6, 10, 12), child: ScreenTitle('Соседи')),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 12),
                padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
                decoration: panel(),
                // One row has no room for the name when the system text is large.
                child: MediaQuery.textScalerOf(context).scale(10) > 13
                    ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [field, const SizedBox(height: 8), button])
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: field),
                          const SizedBox(width: 8),
                          Padding(padding: const EdgeInsets.only(top: 4), child: button),
                        ],
                      ),
              ),
              Expanded(
                child: friends == null
                    ? _error == null
                        ? const Center(child: CircularProgressIndicator())
                        : Center(
                            child: FilledButton(
                              onPressed: () {
                                setState(() => _error = null);
                                _load();
                              },
                              child: const Text('Повторить'),
                            ),
                          )
                    : friends.isEmpty && _requests.isEmpty
                        ? const _NoFriends()
                        : ListView(
                            padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
                            children: [
                              for (final r in _requests)
                                _RequestCard(
                                  from: r,
                                  onAccept: _busy ? null : () => _answer(r, accept: true),
                                  onDecline: _busy ? null : () => _answer(r, accept: false),
                                ),
                              for (final f in friends)
                                _FriendCard(
                                  friend: f,
                                  onOpen: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(builder: (_) => FriendFarmScreen(api: widget.api, friend: f)),
                                  ),
                                  onRemove: _busy ? null : () => _remove(f),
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

  Future<void> _add() async {
    final name = _name.text.trim();
    if (name.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      final result = await widget.api.requestFriend(name);
      if (!mounted) return;
      setState(() {
        _friends = result.friends;
        _requests = _withoutFriends(_requests, result.friends);
        _error = null;
      });
      _name.clear();
      showToast(context, result.accepted ? 'Теперь вы соседи' : 'Заявка отправлена');
    } on ApiException catch (e) {
      // Keep the text on failure so the player can fix a typo instead of retyping.
      if (mounted) setState(() => _error = localize(e.message));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _answer(Friend from, {required bool accept}) async {
    setState(() => _busy = true);
    try {
      if (accept) {
        final friends = await widget.api.acceptFriend(from.id);
        if (!mounted) return;
        setState(() {
          _friends = friends;
          _requests = _withoutFriends(_requests, friends);
        });
      } else {
        final requests = await widget.api.declineFriend(from.id);
        if (mounted) setState(() => _requests = requests);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      // 404: the request is gone (answered on another device), so just show the current lists.
      if (e.status == 404) {
        await _load();
      } else {
        showToast(context, localize(e.message));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(Friend friend) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true, // large system text on a small phone
        title: const Text('Удалить соседа?'),
        content: Text('${friend.name} больше не сможет заходить на вашу ферму и брать урожай, а вы не сможете '
            'заходить в гости. Чтобы снова стать соседями, понадобится новая заявка.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Удалить')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final friends = await widget.api.removeFriend(friend.id);
      if (mounted) setState(() => _friends = friends);
    } on ApiException catch (e) {
      if (mounted) showToast(context, localize(e.message));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static List<Friend> _withoutFriends(List<Friend> requests, List<Friend> friends) {
    final ids = {for (final f in friends) f.id};
    return [for (final r in requests) if (!ids.contains(r.id)) r];
  }
}

class _NoFriends extends StatelessWidget {
  const _NoFriends();

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          child: Container(
            margin: const EdgeInsets.all(24),
            padding: const EdgeInsets.all(20),
            decoration: panel(radius: 24),
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SpriteThumb('icon_friends', size: 96),
                SizedBox(height: 10),
                Text('Пока нет соседей. Отправьте заявку по имени.', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
              ],
            ),
          ),
        ),
      );
}

/// Portrait, name and a line below it: the same in a request and in the list.
class _Person extends StatelessWidget {
  final Friend friend;
  final String details;
  const _Person(this.friend, this.details);

  static const _shirts = [Palette.red, Palette.leaf, Palette.goldShade, Palette.wood, Palette.sky];

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: _shirts[friend.id % _shirts.length], shape: BoxShape.circle, border: Border.all(color: Palette.ink, width: 2.5)),
            child: ExcludeSemantics(
              child: Text(
                friend.name.characters.first.toUpperCase(),
                textScaler: TextScaler.noScaling,
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 25, height: 1.1, color: Palette.white, shadows: outline(Palette.ink)),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(friend.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 19, height: 1.2)),
                Text(details, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: Palette.inkSoft)),
              ],
            ),
          ),
        ],
      );
}

class _FriendCard extends StatelessWidget {
  final Friend friend;
  final VoidCallback onOpen;
  final VoidCallback? onRemove;
  const _FriendCard({required this.friend, required this.onOpen, required this.onRemove});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onOpen,
          child: Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.fromLTRB(10, 10, 4, 10),
            decoration: panel(),
            child: Row(
              children: [
                Expanded(child: _Person(friend, 'Уровень ${friend.level}')),
                IconButton(
                  icon: const SpriteThumb('icon_unfriend', size: 32),
                  tooltip: 'Удалить соседа',
                  onPressed: onRemove,
                ),
                const Icon(Icons.chevron_right_rounded, size: 34, color: Palette.ink),
              ],
            ),
          ),
        ),
      );
}

class _RequestCard extends StatelessWidget {
  final Friend from;
  final VoidCallback? onAccept;
  final VoidCallback? onDecline;
  const _RequestCard({required this.from, required this.onAccept, required this.onDecline});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(10),
      decoration: panel(color: Palette.gold),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Person(from, 'Хочет стать соседом. Уровень ${from.level}'),
          const SizedBox(height: 6),
          const Text('Соседи помогают поливать, но могут и унести часть урожая.', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 6),
          OverflowBar(
            alignment: MainAxisAlignment.end,
            overflowAlignment: OverflowBarAlignment.end,
            spacing: 8,
            children: [
              TextButton(onPressed: onDecline, style: TextButton.styleFrom(foregroundColor: Palette.ink), child: const Text('Отклонить')),
              FilledButton(onPressed: onAccept, child: const Text('Принять')),
            ],
          ),
        ],
      ),
    );
  }
}
