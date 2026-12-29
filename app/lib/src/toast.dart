import 'dart:async';

import 'package:flutter/material.dart';

import 'palette.dart';
import 'widgets.dart';

OverlayEntry? _current;

/// A short message that does not take part in hit testing. A SnackBar would sit on top of
/// part of the game grid and swallow taps for its whole duration; this one lets taps through.
void showToast(BuildContext context, String text) {
  if (_current?.mounted ?? false) _current!.remove();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Toast(text: text, onDone: () {
      if (entry.mounted) entry.remove();
    }),
  );
  _current = entry;
  Overlay.of(context).insert(entry);
}

class _Toast extends StatefulWidget {
  final String text;
  final VoidCallback onDone;
  const _Toast({required this.text, required this.onDone});

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> {
  late final Timer _timer = Timer(const Duration(seconds: 2), widget.onDone);

  @override
  void initState() {
    super.initState();
    _timer; // start the timer; it is cancelled in dispose so no timer outlives the tree
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 76, left: 12, right: 12),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.8, end: 1),
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
              child: Material(
                type: MaterialType.transparency,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 9, 16, 10),
                  decoration: panel(),
                  child: _Balanced(widget.text),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Text that breaks into lines of similar length instead of leaving one word alone.
class _Balanced extends StatelessWidget {
  final String text;
  const _Balanced(this.text);

  static const _style = TextStyle(fontFamily: 'Nunito', color: Palette.ink, fontWeight: FontWeight.w900, fontSize: 17);

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final style = DefaultTextStyle.of(context).style.merge(_style); // what Text will really use
        final painter = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr, textScaler: MediaQuery.textScalerOf(context))
          ..layout(maxWidth: box.maxWidth);
        final lines = painter.computeLineMetrics().length;
        // The narrowest width that needs no extra line.
        var width = painter.width;
        while (lines > 1 && width > 80) {
          painter.layout(maxWidth: width - 8);
          if (painter.computeLineMetrics().length > lines) break;
          width -= 8;
        }
        painter.dispose();
        return ConstrainedBox(constraints: BoxConstraints(maxWidth: width.ceilToDouble()), child: Text(text, textAlign: TextAlign.center, style: _style));
      });
}
