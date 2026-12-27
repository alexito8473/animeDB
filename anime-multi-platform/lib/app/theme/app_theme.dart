import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Paleta de AnimeDB con estética de plataforma de streaming (Netflix).
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.accent,
    required this.accentSoft,
    required this.textPrimary,
    required this.textSecondary,
    required this.border,
    required this.focus,
    required this.focusSoft,
    required this.focusBorder,
    required this.disabled,
  });

  // TEMA OSCURO
  static const dark = AppPalette(
    background: Color(0xFF141414),
    surface: Color(0xFF1F1F1F),
    surfaceElevated: Color(0xFF2A2A2A),

    accent: Color(0xFFE50914),
    accentSoft: Color(0x33E50914),

    textPrimary: Color(0xFFFFFFFF),
    textSecondary: Color(0xFFB3B3B3),

    border: Color(0xFF333333),

    focus: Color(0xFFFF4D57),
    focusSoft: Color(0x40E50914),
    focusBorder: Color(0xFFFFFFFF),

    disabled: Color(0xFF5A5A5A),
  );

  // TEMA CLARO
  static const light = AppPalette(
    background: Color(0xFFF5F5F5),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFEAEAEA),

    accent: Color(0xFFE50914),
    accentSoft: Color(0x1FE50914),

    textPrimary: Color(0xFF141414),
    textSecondary: Color(0xFF565656),

    border: Color(0xFFD8D8D8),

    focus: Color(0xFFE50914),
    focusSoft: Color(0x26E50914),
    focusBorder: Color(0xFF141414),

    disabled: Color(0xFFBDBDBD),
  );

  final Color background;
  final Color surface;
  final Color surfaceElevated;

  final Color accent;
  final Color accentSoft;

  final Color textPrimary;
  final Color textSecondary;

  final Color border;

  // Estados de foco para mando y teclado.
  final Color focus;
  final Color focusSoft;
  final Color focusBorder;

  final Color disabled;

  @override
  AppPalette copyWith({
    Color? background,
    Color? surface,
    Color? surfaceElevated,
    Color? accent,
    Color? accentSoft,
    Color? textPrimary,
    Color? textSecondary,
    Color? border,
    Color? focus,
    Color? focusSoft,
    Color? focusBorder,
    Color? disabled,
  }) {
    return AppPalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      border: border ?? this.border,
      focus: focus ?? this.focus,
      focusSoft: focusSoft ?? this.focusSoft,
      focusBorder: focusBorder ?? this.focusBorder,
      disabled: disabled ?? this.disabled,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;

    return AppPalette(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      border: Color.lerp(border, other.border, t)!,
      focus: Color.lerp(focus, other.focus, t)!,
      focusSoft: Color.lerp(focusSoft, other.focusSoft, t)!,
      focusBorder: Color.lerp(focusBorder, other.focusBorder, t)!,
      disabled: Color.lerp(disabled, other.disabled, t)!,
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.dark;

  bool get isDarkTheme => Theme.of(this).brightness == Brightness.dark;
}

// --------------------------------------------------
// TEMA PRINCIPAL
// --------------------------------------------------

abstract class AppTheme {
  static ThemeData dark() => _build(AppPalette.dark, Brightness.dark);

  static ThemeData light() => _build(AppPalette.light, Brightness.light);

  static ThemeData _build(AppPalette palette, Brightness brightness) {
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: palette.accent,
          brightness: brightness,
        ).copyWith(
          primary: palette.accent,
          onPrimary: Colors.white,
          secondary: palette.focus,
          onSecondary: Colors.white,
          surface: palette.surface,
          onSurface: palette.textPrimary,
          onSurfaceVariant: palette.textSecondary,
          surfaceContainerHighest: palette.surfaceElevated,
          outline: palette.border,
          outlineVariant: palette.border.withValues(alpha: 0.6),
        );

    const buttonRadius = BorderRadius.all(Radius.circular(6));
    final fieldRadius = BorderRadius.circular(6);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.background,
      canvasColor: palette.background,
      splashFactory: InkSparkle.splashFactory,

      extensions: [palette],

      // ICONOS
      iconTheme: IconThemeData(color: palette.textPrimary),

      // TEXTO
      textTheme: TextTheme(
        headlineLarge: TextStyle(
          color: palette.textPrimary,
          fontWeight: FontWeight.w900,
          letterSpacing: -1.0,
        ),
        headlineMedium: TextStyle(
          color: palette.textPrimary,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
        ),
        titleLarge: TextStyle(
          color: palette.textPrimary,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
        titleMedium: TextStyle(
          color: palette.textPrimary,
          fontWeight: FontWeight.w700,
        ),
        bodyLarge: TextStyle(color: palette.textPrimary, height: 1.4),
        bodyMedium: TextStyle(color: palette.textSecondary, height: 1.4),
        labelLarge: const TextStyle(fontWeight: FontWeight.w700),
      ),

      // FOCO GLOBAL
      focusColor: palette.focusSoft,
      hoverColor: palette.focusSoft,
      highlightColor: palette.focusSoft,

      // ANIMACIONES DE INTERACCIÓN
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: ZoomPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
        },
      ),

      // SELECCIÓN DE TEXTO
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: palette.accent,
        selectionColor: palette.accentSoft,
        selectionHandleColor: palette.accent,
      ),

      // DIVISORES
      dividerTheme: DividerThemeData(
        color: palette.border.withValues(alpha: 0.7),
        space: 1,
      ),

      // BOTONES
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return palette.disabled;
            }
            if (states.contains(WidgetState.focused)) {
              return palette.focus;
            }
            return palette.accent;
          }),
          foregroundColor: const WidgetStatePropertyAll(Colors.white),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.2),
          ),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          ),
          shape: const WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: buttonRadius),
          ),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return BorderSide(color: palette.focusBorder, width: 2.5);
            }
            return BorderSide.none;
          }),
        ),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return palette.disabled;
            }
            if (states.contains(WidgetState.focused)) {
              return palette.focus;
            }
            return palette.accent;
          }),
          foregroundColor: const WidgetStatePropertyAll(Colors.white),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.2),
          ),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          ),
          shape: const WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: buttonRadius),
          ),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return BorderSide(color: palette.focusBorder, width: 2.5);
            }
            return BorderSide.none;
          }),
        ),
      ),

      // BOTONES OUTLINED
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStatePropertyAll(palette.textPrimary),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return palette.focusSoft;
            }
            return Colors.transparent;
          }),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.2),
          ),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          ),
          shape: const WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: buttonRadius),
          ),
          side: WidgetStateProperty.resolveWith((states) {
            return BorderSide(
              color: states.contains(WidgetState.focused)
                  ? palette.focusBorder
                  : palette.border,
              width: states.contains(WidgetState.focused) ? 2.5 : 1,
            );
          }),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.textPrimary,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),

      // CAMPOS DE TEXTO
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surfaceElevated,
        hintStyle: TextStyle(color: palette.textSecondary.withValues(alpha: 0.7)),
        labelStyle: TextStyle(color: palette.textSecondary),
        prefixIconColor: palette.textSecondary,
        suffixIconColor: palette.textSecondary,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: BorderSide(color: palette.focusBorder, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: const BorderSide(color: Color(0xFFFF6B63)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: fieldRadius,
          borderSide: const BorderSide(color: Color(0xFFFF6B63), width: 2),
        ),
      ),

      // CHIPS
      chipTheme: ChipThemeData(
        backgroundColor: palette.surfaceElevated,
        selectedColor: palette.accent,
        side: BorderSide(color: palette.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        labelStyle: TextStyle(color: palette.textPrimary, fontSize: 12),
        secondaryLabelStyle: const TextStyle(color: Colors.white, fontSize: 12),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      ),

      // TARJETAS
      cardTheme: CardThemeData(
        color: palette.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),

      // DIÁLOGOS
      dialogTheme: DialogThemeData(
        backgroundColor: palette.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        titleTextStyle: TextStyle(
          color: palette.textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.w800,
        ),
      ),

      // MENSAJES
      snackBarTheme: SnackBarThemeData(
        backgroundColor: palette.surfaceElevated,
        contentTextStyle: TextStyle(color: palette.textPrimary),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),

      // NAVEGACIÓN INFERIOR
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: palette.surface,
        indicatorColor: palette.accentSoft,
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          return TextStyle(
            color: states.contains(WidgetState.selected)
                ? palette.textPrimary
                : palette.textSecondary,
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          return IconThemeData(
            color: states.contains(WidgetState.focused)
                ? palette.focus
                : states.contains(WidgetState.selected)
                ? palette.accent
                : palette.textSecondary,
          );
        }),
      ),

      // NAVEGACIÓN LATERAL
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: palette.surface,
        indicatorColor: palette.accentSoft,
        selectedIconTheme: IconThemeData(color: palette.accent),
        unselectedIconTheme: IconThemeData(color: palette.textSecondary),
        selectedLabelTextStyle: TextStyle(
          color: palette.textPrimary,
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelTextStyle: TextStyle(color: palette.textSecondary),
      ),

      // TOOLTIPS
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: palette.textPrimary,
          borderRadius: BorderRadius.circular(4),
        ),
        textStyle: TextStyle(color: palette.background, fontSize: 12),
      ),
    );
  }
}
