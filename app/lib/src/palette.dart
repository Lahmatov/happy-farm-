import 'dart:ui';

/// Every colour of the app, from docs/ART_BIBLE.md. A pair is (shade, light).
abstract final class Palette {
  /// Contours and text.
  static const ink = Color(0xFF4A2A16);
  static const inkSoft = Color(0xFF80573A); // secondary text on cream
  static const white = Color(0xFFFFFFFF);

  static const creamShade = Color(0xFFEFDCB6);
  static const cream = Color(0xFFFFFAEA);

  static const meadowShade = Color(0xFF86B84A);
  static const meadow = Color(0xFF9CC95A);

  static const leafShade = Color(0xFF3F8F3A);
  static const leaf = Color(0xFF7FC244);

  static const pathShade = Color(0xFFD3AB6C);
  static const path = Color(0xFFE8C88C);

  static const woodShade = Color(0xFF9A5F2E);
  static const wood = Color(0xFFDCA05A);

  static const redShade = Color(0xFFB8322A);
  static const red = Color(0xFFE8543F);

  static const goldShade = Color(0xFFF0A21A);
  static const gold = Color(0xFFFFDC4E);

  static const greyShade = Color(0xFFA79A86);
  static const grey = Color(0xFFCFC4B0);

  static const sky = Color(0xFF8FD3F2);
  static const skyLight = Color(0xFFE6F7FF);
}

/// White digits and labels on coloured art need a contour of their own.
List<Shadow> outline(Color c, [double w = 1.5]) =>
    [for (final o in [Offset(-w, 0), Offset(w, 0), Offset(0, -w), Offset(0, w * 1.6), Offset(-w, w), Offset(w, w)]) Shadow(color: c, offset: o)];
