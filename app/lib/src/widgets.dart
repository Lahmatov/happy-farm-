import 'package:flutter/material.dart';

import 'messages.dart';
import 'models.dart';
import 'palette.dart';

const _heavy = TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w900, color: Palette.ink);

/// One look for every screen: rounded font, cream surfaces, brown contours.
ThemeData farmTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: Palette.leafShade, surface: Palette.cream, onSurface: Palette.ink, error: Palette.redShade);
  OutlineInputBorder field(Color c, double w) => OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: c, width: w));
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Nunito',
    scaffoldBackgroundColor: Palette.meadow,
    textTheme: ThemeData(fontFamily: 'Nunito', fontFamilyFallback: const ['.AppleSystemUIFont']).textTheme.apply(bodyColor: Palette.ink, displayColor: Palette.ink),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: Palette.leafShade),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Palette.white,
      labelStyle: const TextStyle(fontWeight: FontWeight.w700, color: Palette.inkSoft),
      enabledBorder: field(Palette.ink, 2),
      focusedBorder: field(Palette.leafShade, 3),
      errorBorder: field(Palette.redShade, 2),
      focusedErrorBorder: field(Palette.redShade, 3),
      errorStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Palette.redShade),
      errorMaxLines: 3,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.leafShade,
        foregroundColor: Palette.white,
        disabledBackgroundColor: Palette.grey,
        side: const BorderSide(color: Palette.ink, width: 2.5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w900, fontSize: 17),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: Palette.inkSoft,
        minimumSize: const Size(48, 48),
        textStyle: const TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w900, fontSize: 17),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Palette.cream,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: Palette.ink, width: 3),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Palette.cream,
      titleTextStyle: _heavy.copyWith(fontSize: 24),
      contentTextStyle: _heavy.copyWith(fontWeight: FontWeight.w700, fontSize: 17),
      shape: RoundedRectangleBorder(side: const BorderSide(color: Palette.ink, width: 3), borderRadius: BorderRadius.circular(26)),
    ),
  );
}

/// A cream panel with a brown contour and a solid lower lip, like a cut-out board.
BoxDecoration panel({double radius = 18, Color color = Palette.cream}) => BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: Palette.ink, width: 2.5),
      boxShadow: const [BoxShadow(color: Palette.ink, offset: Offset(0, 3))],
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

/// Pictures drawn for a tile fill only the middle of their canvas; this shows that part.
class TileThumb extends StatelessWidget {
  final String name;
  final double size;
  const TileThumb(this.name, {super.key, required this.size});

  @override
  Widget build(BuildContext context) => ClipRect(
        child: SizedBox.square(
          dimension: size,
          child: OverflowBox(
            maxWidth: double.infinity,
            maxHeight: double.infinity,
            alignment: const Alignment(0, -0.1),
            child: SpriteThumb(name, size: size * 1.16),
          ),
        ),
      );
}

/// The meadow as a calm backdrop for screens without a farm.
class Meadow extends StatelessWidget {
  final Widget child;
  const Meadow({super.key, required this.child});

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          color: Palette.meadow,
          image: DecorationImage(image: AssetImage('assets/sprites/ground_grass.png'), repeat: ImageRepeat.repeat, scale: 2),
        ),
        child: child,
      );
}

/// A sum of coins that counts up or down to its new value.
class RollingCoins extends StatelessWidget {
  final int value;
  final TextStyle style;
  const RollingCoins(this.value, {super.key, required this.style});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(end: value.toDouble()),
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOut,
        builder: (_, v, _) => Text(formatCoins(v.round()), semanticsLabel: '$value', style: style, maxLines: 1),
      );
}

class ProgressPill extends StatelessWidget {
  final double value;
  final double height;
  final Widget? child;
  const ProgressPill(this.value, {super.key, this.height = 14, this.child});

  @override
  Widget build(BuildContext context) => Container(
        height: height,
        decoration: BoxDecoration(color: Palette.creamShade, borderRadius: BorderRadius.circular(height), border: Border.all(color: Palette.ink, width: 2)),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(end: value),
              duration: const Duration(milliseconds: 500),
              curve: Curves.easeOut,
              builder: (_, v, _) => FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: v,
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0.5, 0.5], colors: [Palette.leaf, Palette.leafShade]),
                  ),
                ),
              ),
            ),
            if (child != null) Center(child: child),
          ],
        ),
      );
}

class LevelStar extends StatelessWidget {
  final int level;
  final double size;
  const LevelStar(this.level, {super.key, this.size = 62});

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: Stack(
          alignment: const Alignment(0, 0.14),
          children: [
            SpriteThumb('icon_star', size: size),
            Text('$level', textScaler: TextScaler.noScaling, style: _heavy.copyWith(color: Palette.white, fontSize: size * 0.36, height: 1.1, shadows: outline(Palette.ink))),
          ],
        ),
      );
}

/// Floating top panels: level star, name and XP bar on the left, coins on the right.
class Hud extends StatelessWidget {
  static const height = 60.0;
  final Farm farm;

  /// A tap on the panel with the name.
  final VoidCallback? onAbout;
  const Hud({super.key, required this.farm, this.onAbout});

  @override
  Widget build(BuildContext context) {
    // The panel has a fixed height, so very large system text is capped here.
    return MediaQuery.withClampedTextScaling(maxScaleFactor: 1.15, child: _row());
  }

  Widget _row() {
    final xp = levelXp(farm.xp, farm.level);
    return SizedBox(
      height: height,
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onAbout,
              child: Semantics(
                button: true,
                hint: 'Об игре',
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    Container(
                      height: 52,
                      margin: const EdgeInsets.only(left: 22),
                      padding: const EdgeInsets.fromLTRB(42, 2, 10, 5),
                      decoration: panel(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(child: Text(farm.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: _heavy.copyWith(fontSize: 16, height: 1.25))),
                          Semantics(
                            label: 'Опыт: ${xp.have} из ${xp.need}',
                            excludeSemantics: true,
                            child: ProgressPill(
                              key: ValueKey(farm.level), // a new level starts a new bar instead of running backwards
                              levelProgress(farm.xp, farm.level),
                              height: 19,
                              child: FittedBox(child: Text('${xp.have} / ${xp.need}', style: _heavy.copyWith(fontSize: 12.5, height: 1.1, color: Palette.white, shadows: outline(Palette.ink, 1.1)))),
                            ),
                          ),
                        ],
                      ),
                    ),
                    LevelStar(farm.level),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            height: 52,
            padding: const EdgeInsets.fromLTRB(6, 0, 12, 0),
            decoration: panel(radius: 26),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const SpriteThumb('icon_coin', size: 38),
              const SizedBox(width: 5),
              RollingCoins(farm.coins, style: _heavy.copyWith(fontSize: 22)),
            ]),
          ),
        ],
      ),
    );
  }
}

enum ButtonTone {
  green(Palette.leaf, Palette.leafShade),
  gold(Palette.gold, Palette.goldShade),
  grey(Palette.grey, Palette.greyShade);

  final Color light, shade;
  const ButtonTone(this.light, this.shade);
}

/// Chunky button that sinks when pressed.
class GameButton extends StatefulWidget {
  final String label;
  final String? sprite;
  final VoidCallback? onPressed;
  final bool busy;
  final ButtonTone tone;

  /// Number on a red disc in the corner; hidden when zero.
  final int badge;

  /// Picture above the label, for a narrow button in the bottom bar.
  final bool stacked;
  const GameButton({super.key, required this.label, this.sprite, required this.onPressed, this.busy = false, this.tone = ButtonTone.green, this.badge = 0, this.stacked = false});

  @override
  State<GameButton> createState() => _GameButtonState();
}

class _GameButtonState extends State<GameButton> {
  static const _lip = 6.0;
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final on = widget.onPressed != null;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.25,
      child: Semantics(
        button: true,
        enabled: on,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onPressed,
          onTapDown: (_) => setState(() => _down = true),
          onTapUp: (_) => setState(() => _down = false),
          onTapCancel: () => setState(() => _down = false),
          child: _face(on ? widget.tone : ButtonTone.grey, on && _down),
        ),
      ),
    );
  }

  Widget _face(ButtonTone tone, bool sunk) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          height: widget.stacked ? 65 : 62,
          padding: EdgeInsets.only(top: sunk ? _lip : 0, bottom: sunk ? 0 : _lip),
          decoration: BoxDecoration(color: sunk ? null : tone.shade, borderRadius: BorderRadius.circular(22), border: Border.all(color: Palette.ink, width: 2.5)),
          child: Container(
            width: widget.stacked ? double.infinity : null, // a column alone would shrink to its label
            padding: EdgeInsets.symmetric(horizontal: widget.stacked ? 5 : 14),
            decoration: BoxDecoration(color: tone.light, borderRadius: BorderRadius.circular(19)),
            child: Flex(
              direction: widget.stacked ? Axis.vertical : Axis.horizontal,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.busy)
                  const SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 4, color: Palette.white))
                else ...[
                  if (widget.sprite != null) ...[SpriteThumb(widget.sprite!, size: widget.stacked ? 34 : 42), if (!widget.stacked) const SizedBox(width: 6)],
                  Flexible(
                    child: FittedBox(
                      child: Text(widget.label, maxLines: 1, style: _heavy.copyWith(color: Palette.white, fontSize: widget.stacked ? 17 : 21, height: widget.stacked ? 1.2 : null, shadows: outline(Palette.ink))),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (widget.badge > 0)
          Positioned(
            right: -4,
            top: -9,
            child: Container(
              constraints: const BoxConstraints(minWidth: 30),
              height: 30,
              padding: const EdgeInsets.symmetric(horizontal: 7),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: Palette.red, borderRadius: BorderRadius.circular(15), border: Border.all(color: Palette.ink, width: 2.5)),
              child: Text(widget.badge > 99 ? '99+' : '${widget.badge}', textScaler: TextScaler.noScaling, style: _heavy.copyWith(fontSize: 16, height: 1.1, color: Palette.white)),
            ),
          ),
      ],
    );
  }
}

/// Round button with a glyph, 48 pt.
class RoundButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  const RoundButton({super.key, required this.icon, required this.tooltip, required this.onPressed});

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onPressed,
          child: Semantics(
            button: true,
            child: Container(width: 48, height: 48, decoration: panel(radius: 24), child: Icon(icon, color: Palette.ink, size: 28)),
          ),
        ),
      );
}

/// Title row of a full screen: back button and a panel with the name of the place.
class ScreenTitle extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const ScreenTitle(this.title, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: Row(
          children: [
            RoundButton(icon: Icons.arrow_back_rounded, tooltip: 'Назад', onPressed: () => Navigator.maybePop(context)),
            const SizedBox(width: 8),
            Expanded(
              child: Container(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: panel(),
                child: Row(
                  children: [
                    Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: _heavy.copyWith(fontSize: 21))),
                    ?trailing,
                  ],
                ),
              ),
            ),
          ],
        ),
      );
}

/// Something went wrong: say what, offer to try again.
class RetryPanel extends StatelessWidget {
  final String text;
  final VoidCallback onRetry;
  const RetryPanel({super.key, required this.text, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          margin: const EdgeInsets.all(24),
          padding: const EdgeInsets.all(20),
          decoration: panel(radius: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(text, textAlign: TextAlign.center, style: _heavy.copyWith(fontSize: 18)),
              const SizedBox(height: 14),
              FilledButton(onPressed: onRetry, child: const Text('Повторить')),
            ],
          ),
        ),
      );
}

/// Speech card that points at a tile: what is there, how long it still takes.
class TileInfo extends StatelessWidget {
  static const width = 226.0;
  static const height = 92.0; // at the usual text size, tail included
  static const _tailHeight = 13.0;
  final String sprite;
  final String title;
  final String text;
  final double progress;

  /// Where the tail is, from the left edge.
  final double tail;

  /// The card hangs below its tile and the tail points up.
  final bool below;
  const TileInfo({super.key, required this.sprite, required this.title, required this.text, required this.progress, required this.tail, this.below = false});

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: CustomPaint(
            foregroundPainter: _Tail(tail, below),
            child: Container(
              width: width,
              margin: EdgeInsets.only(top: below ? _tailHeight : 0, bottom: below ? 3 : _tailHeight),
              padding: const EdgeInsets.fromLTRB(8, 7, 12, 10),
              decoration: panel(),
              child: Row(
                children: [
                  SpriteThumb(sprite, size: 44),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: _heavy.copyWith(fontSize: 17, height: 1.2)),
                        FittedBox(child: Text(text, style: _heavy.copyWith(fontWeight: FontWeight.w700, fontSize: 15, height: 1.2))),
                        const SizedBox(height: 4),
                        ProgressPill(progress),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}

class _Tail extends CustomPainter {
  final double x;
  final bool below;
  const _Tail(this.x, this.below);

  @override
  void paint(Canvas canvas, Size size) {
    const h = TileInfo._tailHeight;
    final at = x.clamp(28.0, size.width - 28);
    // From the inner side of the panel's contour to the tip.
    final (base, tip) = below ? (h + 2.5, 1.0) : (size.height - h - 2.5, size.height - 1);
    final tail = Path()
      ..moveTo(at - 12, base)
      ..lineTo(at, tip)
      ..lineTo(at + 12, base);
    canvas
      ..drawPath(tail, Paint()..color = Palette.cream)
      ..drawPath(
        tail,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round
          ..color = Palette.ink,
      );
  }

  @override
  bool shouldRepaint(_Tail old) => old.x != x || old.below != below;
}

/// A shop card: picture, name, what it brings, and the price on a button.
class ShopTile extends StatelessWidget {
  final String sprite;
  final String title;
  final int seconds;
  final int income;
  final int xp;
  final int price;
  final int unlockLevel;
  final int level;
  final int coins;
  final VoidCallback onTap;
  const ShopTile({
    super.key,
    required this.sprite,
    required this.title,
    required this.seconds,
    required this.income,
    required this.xp,
    required this.price,
    required this.unlockLevel,
    required this.level,
    required this.coins,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final locked = unlockLevel > level;
    final enabled = !locked && price <= coins;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.4, // beside the picture and the price there is no room for more
      child: Semantics(
        button: true,
        enabled: enabled,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? onTap : null,
          child: Container(
            margin: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            padding: const EdgeInsets.fromLTRB(8, 8, 9, 8),
            decoration: panel(color: locked ? Palette.creamShade : Palette.white),
            child: Row(
              children: [
                Container(
                  width: 66,
                  height: 66,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: locked ? Palette.grey : Palette.meadow, borderRadius: BorderRadius.circular(14)),
                  child: Opacity(opacity: locked ? 0.45 : 1, child: sprite.startsWith('animal_') ? TileThumb(sprite, size: 66) : SpriteThumb(sprite, size: 56)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: _heavy.copyWith(fontSize: 20, height: 1.2)),
                      const SizedBox(height: 3),
                      if (locked)
                        Text('Откроется на уровне $unlockLevel', style: _heavy.copyWith(fontWeight: FontWeight.w700, fontSize: 15, color: Palette.inkSoft))
                      else
                        _facts(context),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                if (locked) const SpriteThumb('icon_lock', size: 40) else _PriceTag(price, enabled: enabled),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// One line; only enlarged system text may take more.
  Widget _facts(BuildContext context) {
    final facts = [
      _fact(const Icon(Icons.schedule_rounded, size: 16, color: Palette.inkSoft), formatDuration(seconds)),
      _fact(const SpriteThumb('icon_coin', size: 16), '+$income'),
      _fact(const SpriteThumb('icon_star', size: 16), '+$xp'),
    ];
    if (MediaQuery.textScalerOf(context).scale(10) > 11) return Wrap(spacing: 7, runSpacing: 2, children: facts);
    return FittedBox(fit: BoxFit.scaleDown, child: Row(spacing: 7, children: facts));
  }

  static Widget _fact(Widget icon, String text) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [icon, const SizedBox(width: 2), Text(text, style: _heavy.copyWith(fontSize: 14.5, color: Palette.inkSoft))],
        ),
      );
}

class _PriceTag extends StatelessWidget {
  final int price;
  final bool enabled;
  const _PriceTag(this.price, {required this.enabled});

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: Container(
          height: 46,
          padding: const EdgeInsets.fromLTRB(5, 0, 7, 0),
          decoration: panel(radius: 16, color: enabled ? Palette.leaf : Palette.grey),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SpriteThumb('icon_coin', size: 25),
              const SizedBox(width: 3),
              Text('$price', style: _heavy.copyWith(fontSize: 19, color: Palette.white, shadows: outline(Palette.ink))),
            ],
          ),
        ),
      );
}

/// Bottom sheet with a title, the player's coins and a list of [ShopTile]s.
Future<T?> showShop<T>(BuildContext context, String title, int coins, List<Widget> Function(BuildContext) tiles) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(c).height * 0.72),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 16, 12),
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.4,
                  child: Row(
                    children: [
                      Expanded(
                        flex: 5,
                        child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(title, style: _heavy.copyWith(fontSize: 25))),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 3,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Row(children: [
                            const SpriteThumb('icon_coin', size: 30),
                            const SizedBox(width: 5),
                            Text('$coins', style: _heavy.copyWith(fontSize: 21)),
                          ]),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Flexible(child: ListView(shrinkWrap: true, padding: EdgeInsets.zero, children: tiles(c))),
            ],
          ),
        ),
      ),
    );
