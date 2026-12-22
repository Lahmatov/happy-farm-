import 'dart:math';

import 'package:flutter/material.dart';

import 'api.dart';
import 'messages.dart';
import 'widgets.dart';
import 'models.dart';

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
      }
      widget.onLoggedIn(farm);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = localize(e.message));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF7CC8F2), Color(0xFFDDF4FF), Color(0xFFDDF4FF)], stops: [0, 0.45, 1]),
            ),
          ),
          const ClipPath(
            clipper: _Hill(),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Color(0xFF86C945),
                image: DecorationImage(image: AssetImage('assets/sprites/ground_grass.png'), repeat: ImageRepeat.repeat, scale: 2.4),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 360),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const _Title('Ферма 2007'),
                      const SizedBox(
                        width: 340,
                        height: 250,
                        child: Stack(
                          clipBehavior: Clip.none, // the shadow of the tree reaches past the box
                          children: [
                            Positioned(right: -78, top: 0, child: SpriteThumb('decor_tree', size: 256)),
                            Positioned(left: -8, top: 14, child: SpriteThumb('decor_barn', size: 226)),
                            Positioned(left: 122, bottom: -58, child: SpriteThumb('decor_cow', size: 208)),
                            Positioned(right: -28, bottom: -20, child: SpriteThumb('decor_chicken', size: 104)),
                            Positioned(left: 26, bottom: -2, child: SpriteThumb('decor_sunflowers', size: 96)),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
                        decoration: panel(radius: 24),
                        child: Column(
                          children: [
                            TextField(
                              controller: _name,
                              maxLength: 20,
                              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: ink),
                              decoration: InputDecoration(labelText: 'Имя фермера', errorText: _error),
                              onSubmitted: (_) => _busy ? null : _submit(),
                            ),
                            const SizedBox(height: 6),
                            SizedBox(width: double.infinity, child: GameButton(label: 'Начать играть', busy: _busy, onPressed: _busy ? null : _submit)),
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
    TextStyle style(Paint? stroke) => TextStyle(fontSize: 52, fontWeight: FontWeight.w900, height: 1.15, foreground: stroke, color: stroke == null ? const Color(0xFFFFC928) : null);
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
            ExcludeSemantics(child: Text(text, style: style(pen(const Color(0xFF7A4718), 15)))),
            ExcludeSemantics(child: Text(text, style: style(pen(Colors.white, 7)))),
            Text(text, style: style(null)),
          ],
        ),
      ),
    );
  }
}
