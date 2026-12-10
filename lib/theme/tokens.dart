import 'package:flutter/material.dart';

/// Cyber Potter design-system tokens (brief pp. 119–136).
///
/// Warm neutrals carry most of the screen; Potter Navy anchors headings,
/// navigation and primary buttons; Logo Spark is used sparingly for
/// highlights and selected states.
class CpColors {
  CpColors._();

  static const canvas = Color(0xFFF0EDE8); // Warm Canvas: main background (60%)
  static const paper = Color(0xFFFAF9F6); // Soft Paper: cards, surfaces (20%)
  static const pebble = Color(0xFFD7D2CA); // Pebble: borders, dividers
  static const ink = Color(0xFF24313B); // Graphite Ink: body text
  static const navy = Color(0xFF011A3D); // Potter Navy: headings, nav, buttons
  static const quietBlue = Color(0xFF6F8FA3); // Quiet Blue: supporting UI
  static const spark = Color(0xFF1F9EF0); // Logo Spark: accents (3%)

  // Supporting tints derived from the palette.
  static const sparkText = Color(0xFF0B6BAE); // Spark dark enough for text
  static const sparkSoft = Color(0xFFE2F0FA);
  static const blueSoft = Color(0xFFE5EBEF);
  static const warm = Color(0xFFA9521C); // Warm warning accent, used sparingly
  static const warmSoft = Color(0xFFF6E5D8);
  static const success = Color(0xFF2F6B4E);
  static const successSoft = Color(0xFFDFEDE5);
  static const muted = Color(0xFF56636D); // Secondary text with AA contrast

  /// Avatar backgrounds (profiles use avatars, never photos).
  static const avatarBackgrounds = <Color>[
    sparkSoft,
    warmSoft,
    successSoft,
    Color(0xFFECE4F4),
    Color(0xFFF4EBC9),
    blueSoft,
  ];
}

/// 8px spacing scale.
class CpSpace {
  CpSpace._();
  static const xs = 4.0;
  static const s = 8.0;
  static const m = 12.0;
  static const l = 16.0;
  static const xl = 20.0;
  static const xxl = 24.0;
  static const x3 = 32.0;
  static const x4 = 48.0;
  static const gutter = 20.0;
}

class CpRadius {
  CpRadius._();
  static const card = 18.0;
  static const feature = 20.0;
  static const input = 12.0;
  static const button = 12.0;
  static const sheet = 20.0;
}
