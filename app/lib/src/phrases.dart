import 'package:flutter/material.dart';

import 'api.dart';
import 'messages.dart';
import 'models.dart';
import 'palette.dart';
import 'toast.dart';
import 'widgets.dart';

/// Lets the player choose one of the ready phrases and sends it to a neighbour.
/// Errors of the sending itself go to the caller.
Future<void> sayTo(BuildContext context, ApiClient api, Friend friend) async {
  final phrase = await showModalBottomSheet<Phrase>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _PhraseSheet(api: api, name: friend.name),
  );
  if (phrase == null) return;
  await api.sendPhrase(friend.id, phrase.id);
  if (context.mounted) showToast(context, 'Передали: «${phrase.text}»');
}

class _PhraseSheet extends StatefulWidget {
  final ApiClient api;
  final String name;
  const _PhraseSheet({required this.api, required this.name});

  @override
  State<_PhraseSheet> createState() => _PhraseSheetState();
}

class _PhraseSheetState extends State<_PhraseSheet> {
  List<Phrase>? _phrases;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final phrases = await widget.api.phrases();
      if (mounted) setState(() => _phrases = phrases);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = localize(e.message));
    }
  }

  @override
  Widget build(BuildContext context) {
    final phrases = _phrases;
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.72),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Что сказать?', style: Theme.of(context).dialogTheme.titleTextStyle),
              Text(widget.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: Palette.inkSoft)),
              const SizedBox(height: 14),
              if (_error != null)
                RetryPanel(
                  text: _error!,
                  onRetry: () {
                    setState(() => _error = null);
                    _load();
                  },
                )
              else if (phrases == null)
                const Center(heightFactor: 3, child: CircularProgressIndicator())
              else
                Wrap(spacing: 9, runSpacing: 12, children: [for (final p in phrases) _PhraseChip(p)]),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhraseChip extends StatelessWidget {
  final Phrase phrase;
  const _PhraseChip(this.phrase);

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.pop(context, phrase),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 11),
            decoration: panel(color: Palette.white),
            child: Text(phrase.text, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17, height: 1.3)),
          ),
        ),
      );
}
