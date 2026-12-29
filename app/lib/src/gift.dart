import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'models.dart';
import 'palette.dart';
import 'widgets.dart';

const _heavy = TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w900, color: Palette.ink);

/// Seven days of gifts. Returns true if the player takes the one that is waiting.
Future<bool?> showGift(BuildContext context, Daily daily) => showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true, // large system text on a small phone
        insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
        contentPadding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
        title: const Text('Подарок дня', textAlign: TextAlign.center),
        content: Column(
          children: [
            for (final row in const [[1, 2, 3], [4, 5, 6], [7]])
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Row(
                  spacing: 8,
                  children: [for (final day in row) Expanded(child: _Day(day, coins: day == daily.day ? daily.coins : Daily.rewards[day - 1], today: daily.day))],
                ),
              ),
            const Text('Заходите каждый день: подарки растут.', textAlign: TextAlign.center),
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Позже')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Забрать')),
        ],
      ),
    );

class _Day extends StatelessWidget {
  final int day;
  final int coins;
  final int today;
  const _Day(this.day, {required this.coins, required this.today});

  @override
  Widget build(BuildContext context) {
    final now = day == today, taken = day < today;
    return Semantics(
      label: 'День $day: $coins монет${taken ? ', получено' : now ? ', сегодня' : ''}',
      excludeSemantics: true,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: Container(
          height: 88,
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 5),
          decoration: now
              ? panel(radius: 16, color: Palette.gold)
              : BoxDecoration(color: taken ? Palette.creamShade : Palette.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Palette.ink, width: 2)),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(now ? 'Сегодня' : 'День $day', maxLines: 1, style: _heavy.copyWith(fontSize: 14, height: 1.2, color: now ? Palette.ink : Palette.inkSoft)),
              if (taken)
                const Icon(Icons.check_rounded, size: 28, color: Palette.leafShade)
              else
                SpriteThumb(day == 7 ? 'icon_gift' : 'icon_coin', size: 28),
              Text('$coins', maxLines: 1, style: _heavy.copyWith(fontSize: 18, height: 1.2, color: taken ? Palette.inkSoft : Palette.ink)),
            ],
          ),
        ),
      ),
    );
  }
}

/// The gift that waits on the farm screen, rocking now and then.
class GiftButton extends StatefulWidget {
  final VoidCallback onPressed;
  const GiftButton({super.key, required this.onPressed});

  @override
  State<GiftButton> createState() => _GiftButtonState();
}

class _GiftButtonState extends State<GiftButton> with SingleTickerProviderStateMixin {
  late final _rock = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();

  @override
  void dispose() {
    _rock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Tooltip(
        message: 'Подарок дня',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onPressed,
          child: Semantics(
            button: true,
            child: Container(
              width: 58,
              height: 58,
              alignment: Alignment.center,
              decoration: panel(radius: 29, color: Palette.gold),
              child: AnimatedBuilder(
                animation: _rock,
                builder: (_, child) => Transform.rotate(angle: 0.2 * math.sin(_rock.value * 8 * math.pi) * math.max(0, 1 - _rock.value * 2), child: child),
                child: const SpriteThumb('icon_gift', size: 42),
              ),
            ),
          ),
        ),
      );
}
