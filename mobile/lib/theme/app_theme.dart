import 'package:flutter/material.dart';

/// Design tokens ported from app.css (:root light + [data-theme=dark]).
class AppColors {
  final Color bg;
  final Color surface;
  final Color surface2;
  final Color text;
  final Color text2;
  final Color text3;
  final Color divider;
  final Color divider2;
  final Color accent;
  final Color accentSoft;
  final Color gain;
  final Color gainSoft;
  final Color decline;
  final Color declineSoft;

  const AppColors({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.text,
    required this.text2,
    required this.text3,
    required this.divider,
    required this.divider2,
    required this.accent,
    required this.accentSoft,
    required this.gain,
    required this.gainSoft,
    required this.decline,
    required this.declineSoft,
  });

  static const light = AppColors(
    bg: Color(0xFFF9FAFB),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFF3F4F6),
    text: Color(0xFF111827),
    text2: Color(0xFF6B7280),
    text3: Color(0xFF9CA3AF),
    divider: Color(0xFFE9EBEF),
    divider2: Color(0xFFE5E7EB),
    accent: Color(0xFF2E8B7F),
    accentSoft: Color(0xFFE7F1EF),
    gain: Color(0xFF5C9277),
    gainSoft: Color(0xFFEAF1ED),
    decline: Color(0xFFBE954C),
    declineSoft: Color(0xFFF5EEDF),
  );

  static const dark = AppColors(
    bg: Color(0xFF0F1217),
    surface: Color(0xFF171B21),
    surface2: Color(0xFF1E232B),
    text: Color(0xFFE7EAEF),
    text2: Color(0xFF9BA3AF),
    text3: Color(0xFF6B7480),
    divider: Color(0xFF252B33),
    divider2: Color(0xFF2B323B),
    accent: Color(0xFF4FB3A4),
    accentSoft: Color(0xFF16332F),
    gain: Color(0xFF74A98C),
    gainSoft: Color(0xFF172A22),
    decline: Color(0xFFCDA868),
    declineSoft: Color(0xFF2C2615),
  );
}

/// Extension so widgets can do `context.c` for the active palette.
class AppColorsTheme extends ThemeExtension<AppColorsTheme> {
  final AppColors c;
  const AppColorsTheme(this.c);

  @override
  AppColorsTheme copyWith({AppColors? c}) => AppColorsTheme(c ?? this.c);

  @override
  AppColorsTheme lerp(ThemeExtension<AppColorsTheme>? other, double t) => this;
}

extension AppColorsContext on BuildContext {
  AppColors get c => Theme.of(this).extension<AppColorsTheme>()!.c;
}

/// Spacing & radii constants.
class Radii {
  static const double card = 16;
  static const double sm = 10;
  static const double btn = 11;
  static const double btnLg = 13;
  static const double input = 10;
  static const double modal = 20;
  static const double pill = 999;
}

const double kMaxWidth = 980;

class AppTheme {
  static ThemeData build(bool dark) {
    final c = dark ? AppColors.dark : AppColors.light;
    // Material 3 is the default in this Flutter version; the platform system
    // font already matches the original's `system-ui` stack.
    final base = dark ? ThemeData.dark() : ThemeData.light();
    return base.copyWith(
      scaffoldBackgroundColor: c.bg,
      canvasColor: c.bg,
      colorScheme: (dark ? const ColorScheme.dark() : const ColorScheme.light())
          .copyWith(
            primary: c.accent,
            surface: c.surface,
            onSurface: c.text,
            secondary: c.accent,
          ),
      dividerColor: c.divider,
      textTheme: base.textTheme
          .apply(bodyColor: c.text, displayColor: c.text)
          .copyWith(),
      extensions: [AppColorsTheme(c)],
      splashFactory: NoSplash.splashFactory,
    );
  }
}

/// Tabular figures text style helper.
const kNum = TextStyle(fontFeatures: [FontFeature.tabularFigures()]);
