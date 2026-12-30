import 'dart:math';

import 'package:flutter/material.dart';

import 'about.dart';
import 'api.dart';
import 'messages.dart';
import 'models.dart';
import 'palette.dart';
import 'widgets.dart';

class LoginScreen extends StatefulWidget {
  final ApiClient api;
  final Future<void> Function(String token) saveToken;
  final void Function(Farm farm) onLoggedIn;
  const LoginScreen({super.key, required this.api, required this.saveToken, required this.onLoggedIn});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _name = TextEditingController();
  // One id per screen lifetime, so a retry after a lost reply reuses the account.
  final _clientId = List.generate(16, (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0')).join();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final farm = await widget.api.register(_name.text, _clientId);
      try {
        await widget.saveToken(widget.api.token!);
      } catch (_) {
        // The account exists already; let the player in for this session rather than
        // stranding them (registering again would fail with "name taken").
        if (mounted) await _warnNotSaved();
      }
      widget.onLoggedIn(farm);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = localize(e.message));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _warnNotSaved() => showDialog<void>(
        context: context,
        barrierDismissible: false, // it must be read
        builder: (c) => AlertDialog(
          scrollable: true, // large system text on a small phone
          title: const Text('Вход не сохранён', textAlign: TextAlign.center),
          content: const Text(
            'Телефон может не запомнить эту ферму. Играть можно, но если закрыть игру, возможно, придётся начать заново под другим именем.',
            textAlign: TextAlign.center,
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Играть'))],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Palette.sky, Palette.skyLight, Palette.skyLight], stops: [0, 0.45, 1]),
            ),
          ),
          const CustomPaint(painter: _Clouds()),
          const ClipPath(
            clipper: _Hill(),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Palette.meadow,
                image: DecorationImage(image: AssetImage('assets/sprites/ground_grass.png'), repeat: ImageRepeat.repeat, scale: 2.4),
              ),
            ),
          ),
          // Plants in the foreground close the lower corners.
          const Positioned(left: -34, bottom: -6, child: SpriteThumb('decor_bush', size: 190)),
          const Positioned(right: -52, bottom: -22, child: SpriteThumb('decor_flowers', size: 190)),
          SafeArea(
            child: Align(
              alignment: const Alignment(0, -0.3),
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Padding(padding: EdgeInsets.symmetric(horizontal: 14), child: _Title('Ферма 2007')),
                      const FittedBox(child: _Welcome()),
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 20),
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
                        decoration: panel(radius: 24),
                        child: Column(
                          children: [
                            TextField(
                              controller: _name,
                              maxLength: 20,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: Palette.ink),
                              decoration: InputDecoration(labelText: 'Имя фермера', errorText: _error),
                              onSubmitted: (_) => _busy ? null : _submit(),
                            ),
                            const SizedBox(height: 6),
                            SizedBox(width: double.infinity, child: GameButton(label: 'Начать играть', busy: _busy, onPressed: _busy ? null : _submit)),
                            TextButton(onPressed: () => showLicenses(context), child: const Text('Лицензии')),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The farm in one picture. Shadows reach past the box.
class _Welcome extends StatelessWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context) => const SizedBox(
        width: 340,
        height: 262,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(left: 96, top: -14, child: SpriteThumb('decor_pine', size: 176)),
            Positioned(left: 132, top: 4, child: SpriteThumb('decor_pine', size: 150)),
            Positioned(right: -84, top: 4, child: SpriteThumb('decor_tree', size: 262)),
            Positioned(left: -8, top: 22, child: SpriteThumb('decor_barn', size: 236)),
            Positioned(left: 112, bottom: -52, child: SpriteThumb('decor_cow', size: 226)),
            Positioned(right: -36, bottom: -20, child: SpriteThumb('decor_chicken', size: 128)),
            Positioned(left: 8, bottom: -6, child: SpriteThumb('decor_sunflowers', size: 120)),
          ],
        ),
      );
}

/// Flat two-tone clouds, clear of the title.
class _Clouds extends CustomPainter {
  const _Clouds();

  @override
  void paint(Canvas canvas, Size size) {
    for (final (x, y, k) in const [(0.17, 0.075, 1.0), (0.80, 0.06, 1.1), (0.10, 0.30, 0.8), (0.93, 0.33, 0.7)]) {
      for (final (color, shift) in const [(Color(0xFFCDEBFA), 5.0), (Palette.white, 0.0)]) {
        final puffs = Path();
        for (final (px, py, r) in const [(-34.0, 4.0, 15.0), (-14.0, -6.0, 21.0), (12.0, -3.0, 18.0), (32.0, 5.0, 13.0)]) {
          puffs.addOval(Rect.fromCircle(center: Offset(px, py), radius: r));
        }
        puffs.addRRect(RRect.fromLTRBR(-48, 2, 45, 19, const Radius.circular(9)));
        canvas
          ..save()
          ..translate(size.width * x, size.height * y + shift * k)
          ..scale(k)
          ..drawPath(puffs, Paint()..color = color)
          ..restore();
      }
    }
  }

  @override
  bool shouldRepaint(_Clouds old) => false;
}

/// The meadow on the horizon: everything below a gentle curve.
class _Hill extends CustomClipper<Path> {
  const _Hill();

  @override
  Path getClip(Size s) => Path()
    ..moveTo(0, s.height * 0.40)
    ..quadraticBezierTo(s.width * 0.5, s.height * 0.31, s.width, s.height * 0.40)
    ..lineTo(s.width, s.height)
    ..lineTo(0, s.height)
    ..close();

  @override
  bool shouldReclip(_Hill old) => false;
}

/// Game title: yellow letters with a thick white and brown outline.
class _Title extends StatelessWidget {
  final String text;
  const _Title(this.text);

  @override
  Widget build(BuildContext context) {
    TextStyle style(Paint? stroke) => TextStyle(fontSize: 52, fontWeight: FontWeight.w900, height: 1.15, foreground: stroke, color: stroke == null ? Palette.goldShade : null);
    Paint pen(Color c, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = w
      ..color = c;
    return FittedBox(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Stack(
          children: [
            ExcludeSemantics(child: Text(text, style: style(pen(Palette.ink, 15)))),
            ExcludeSemantics(child: Text(text, style: style(pen(Palette.cream, 7)))),
            Text(text, style: style(null)),
          ],
        ),
      ),
    );
  }
}
