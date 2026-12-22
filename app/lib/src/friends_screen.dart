import 'package:flutter/material.dart';

import 'api.dart';
import 'friend_farm_screen.dart';
import 'messages.dart';
import 'models.dart';
import 'toast.dart';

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
    return Scaffold(
      appBar: AppBar(title: const Text('Соседи')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _name,
                      maxLength: 20,
                      decoration: InputDecoration(labelText: 'Имя соседа', errorText: _error, counterText: ''),
                      onSubmitted: (_) => _add(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(onPressed: _busy ? null : _add, child: const Text('Добавить')),
                ],
              ),
            ),
            Expanded(
              child: friends == null
                  ? Center(
                      child: _error == null
                          ? const CircularProgressIndicator()
                          : FilledButton(
                              onPressed: () {
                                setState(() => _error = null);
                                _load();
                              },
                              child: const Text('Повторить'),
                            ),
                    )
                  : friends.isEmpty && _requests.isEmpty
                      ? const Center(child: Text('Пока нет соседей. Отправьте заявку по имени.'))
                      : ListView(
                          children: [
                            for (final r in _requests)
                              _RequestCard(
                                from: r,
                                onAccept: _busy ? null : () => _answer(r, accept: true),
                                onDecline: _busy ? null : () => _answer(r, accept: false),
                              ),
                            for (final f in friends)
                              ListTile(
                                leading: const Text('🧑‍🌾', style: TextStyle(fontSize: 28)),
                                title: Text(f.name),
                                subtitle: Text('Уровень ${f.level}'),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: const Icon(Icons.person_remove_outlined),
                                      tooltip: 'Удалить соседа',
                                      onPressed: _busy ? null : () => _remove(f),
                                    ),
                                    const Icon(Icons.chevron_right),
                                  ],
                                ),
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(builder: (_) => FriendFarmScreen(api: widget.api, friend: f)),
                                ),
                              ),
                          ],
                        ),
            ),
          ],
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

class _RequestCard extends StatelessWidget {
  final Friend from;
  final VoidCallback? onAccept;
  final VoidCallback? onDecline;
  const _RequestCard({required this.from, required this.onAccept, required this.onDecline});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8, right: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ListTile(
              leading: const Text('🧑‍🌾', style: TextStyle(fontSize: 28)),
              title: Text(from.name),
              subtitle: Text('Хочет стать соседом. Уровень ${from.level}'),
            ),
            OverflowBar(
              alignment: MainAxisAlignment.end,
              overflowAlignment: OverflowBarAlignment.end,
              spacing: 8,
              children: [
                TextButton(onPressed: onDecline, child: const Text('Отклонить')),
                FilledButton(onPressed: onAccept, child: const Text('Принять')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
