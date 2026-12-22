import 'package:flutter/material.dart';

import 'models.dart';

const ink = Color(0xFF5B3A17);
const cream = Color(0xFFFFF8E3);
const wood = Color(0xFFB9783C);
const leafGreen = Color(0xFF6CC83C);

/// One look for every screen: rounded font, cream surfaces, wooden bars.
ThemeData farmTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF4CA52A), surface: cream, onSurface: ink);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Nunito',
    scaffoldBackgroundColor: const Color(0xFFF6E9C6),
    textTheme: ThemeData(fontFamily: 'Nunito', fontFamilyFallback: const ['.AppleSystemUIFont']).textTheme.apply(bodyColor: ink, displayColor: ink),
    appBarTheme: const AppBarTheme(
      backgroundColor: wood,
      foregroundColor: Colors.white,
      titleTextStyle: TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w900, fontSize: 21, color: Colors.white),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFF4CA52A),
        foregroundColor: Colors.white,
        minimumSize: const Size(44, 44),
        textStyle: const TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w900, fontSize: 16),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: cream,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: wood, width: 4),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: cream,
      titleTextStyle: const TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w900, fontSize: 22, color: ink),
      contentTextStyle: const TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w700, fontSize: 16, color: ink),
      shape: RoundedRectangleBorder(side: const BorderSide(color: wood, width: 4), borderRadius: BorderRadius.circular(24)),
    ),
  );
}

/// A floating cream panel with a wooden rim.
BoxDecoration panel({double radius = 20}) => BoxDecoration(
      gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFFCF0), Color(0xFFFFEFC4)]),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: wood, width: 3),
      boxShadow: const [BoxShadow(color: Color(0x553A2208), blurRadius: 8, offset: Offset(0, 4))],
    );

/// A sprite PNG shown as a list icon or HUD glyph.
class SpriteThumb extends StatelessWidget {
  final String name;
  final double size;
  const SpriteThumb(this.name, {super.key, this.size = 52});

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/sprites/$name.png',
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        // A missing asset must not crash the screen.
        errorBuilder: (_, _, _) => SizedBox(width: size, height: size),
      );
}

class CoinPrice extends StatelessWidget {
  final int amount;
  const CoinPrice(this.amount, {super.key});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$amount', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
          const SizedBox(width: 4),
          const SpriteThumb('icon_coin', size: 24),
        ],
      );
}

/// Floating top panels: level star, name and XP bar on the left, coins on the right.
class Hud extends StatelessWidget {
  static const height = 62.0;
  final Farm farm;
  const Hud({super.key, required this.farm});

  @override
  Widget build(BuildContext context) {
    // The panel has a fixed height, so very large system text is capped here.
    return MediaQuery.withClampedTextScaling(maxScaleFactor: 1.2, child: _row());
  }

  Widget _row() {
    return SizedBox(
      height: height,
      child: Row(
        children: [
          Expanded(
            child: Stack(
              alignment: Alignment.centerLeft,
              children: [
                Container(
                  height: 48,
                  margin: const EdgeInsets.only(left: 22),
                  padding: const EdgeInsets.fromLTRB(40, 3, 12, 6),
                  decoration: panel(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(child: Text(farm.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: ink, fontWeight: FontWeight.w900, fontSize: 15, height: 1.2))),
                      _XpBar(levelProgress(farm.xp, farm.level)),
                    ],
                  ),
                ),
                Stack(
                  alignment: const Alignment(0, 0.12),
                  children: [
                    const SpriteThumb('icon_star', size: 62),
                    Text('${farm.level}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 21, shadows: [Shadow(color: Color(0xFF2B6B14), blurRadius: 3), Shadow(color: Color(0xFF2B6B14), offset: Offset(0, 1.5))])),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            height: 48,
            padding: const EdgeInsets.fromLTRB(6, 0, 14, 0),
            decoration: panel(radius: 24),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const SpriteThumb('icon_coin', size: 34),
              const SizedBox(width: 6),
              Text('${farm.coins}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 19, color: ink)),
            ]),
          ),
        ],
      ),
    );
  }
}

class _XpBar extends StatelessWidget {
  final double value;
  const _XpBar(this.value);

  @override
  Widget build(BuildContext context) => Container(
        height: 12,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(color: const Color(0xFFD9BE8C), borderRadius: BorderRadius.circular(6)),
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: value,
          heightFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFB6EC62), Color(0xFF55B52B)]),
            ),
          ),
        ),
      );
}

/// Chunky green button that sinks when pressed.
class GameButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool busy;
  const GameButton({super.key, required this.label, this.icon, required this.onPressed, this.busy = false});

  @override
  State<GameButton> createState() => _GameButtonState();
}

class _GameButtonState extends State<GameButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final on = widget.onPressed != null;
    final sunk = _down && on;
    return MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: _button(on, sunk));
  }

  Widget _button(bool on, bool sunk) {
    return Semantics(
      button: true,
      enabled: on,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onPressed,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        child: Container(
          height: 54,
          margin: EdgeInsets.only(top: sunk ? 4 : 0, bottom: sunk ? 0 : 4),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(27),
            border: Border.all(color: Colors.white, width: 3),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: on ? const [Color(0xFF9BE25A), Color(0xFF4FAF2A)] : const [Color(0xFFC9CDBB), Color(0xFFA5AA96)],
            ),
            boxShadow: [
              BoxShadow(color: on ? const Color(0xFF357F1B) : const Color(0xFF7F846F), offset: Offset(0, sunk ? 0 : 5)),
              const BoxShadow(color: Color(0x443A2208), blurRadius: 10, offset: Offset(0, 8)),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.busy)
                const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
              else ...[
                if (widget.icon != null) ...[Icon(widget.icon, color: Colors.white, size: 26), const SizedBox(width: 8)],
                Text(widget.label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 19, shadows: [Shadow(color: Color(0xFF2B6B14), offset: Offset(0, 1.5))])),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A shop row: picture, name, details and price. Greyed out when it cannot be bought.
class ShopTile extends StatelessWidget {
  final String sprite;
  final String title;
  final String details;
  final int price;
  final bool enabled;
  final VoidCallback onTap;
  const ShopTile({super.key, required this.sprite, required this.title, required this.details, required this.price, required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        child: Opacity(
          opacity: enabled ? 1 : 0.5,
          child: Material(
            color: Colors.white,
            shape: RoundedRectangleBorder(side: const BorderSide(color: Color(0xFFE9D3A0), width: 2), borderRadius: BorderRadius.circular(18)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: enabled ? onTap : null,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 14, 6),
                child: Row(
                  children: [
                    SpriteThumb(sprite, size: 60),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: ink)),
                          Text(details, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: Color(0xFF8A6A3E))),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    CoinPrice(price),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

/// Bottom sheet with a title and a list of [ShopTile]s.
Future<T?> showShop<T>(BuildContext context, String title, List<Widget> Function(BuildContext) tiles) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * 0.75),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                child: Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 23, color: ink)),
              ),
              Flexible(child: ListView(shrinkWrap: true, padding: EdgeInsets.zero, children: tiles(c))),
            ],
          ),
        ),
      ),
    );
