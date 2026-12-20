import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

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
    background: Color(0xFF09090D),
    surface: Color(0xFF14141C),
    surfaceElevated: Color(0xFF1D1D28),

    accent: Color(0xFFE53935),
    accentSoft: Color(0x33E53935),

    textPrimary: Color(0xFFF5F5F7),
    textSecondary: Color(0xFFA7A7B3),

    border: Color(0xFF2C2C3A),

    focus: Color(0xFFFF6B63),
    focusSoft: Color(0x40E53935),
    focusBorder: Color(0xFFFF6B63),

    disabled: Color(0xFF555561),
  );

  // TEMA CLARO
  static const light = AppPalette(
    background: Color(0xFFF7F7FA),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFEDEDF3),

    accent: Color(0xFFD32F2F),
    accentSoft: Color(0x1FD32F2F),

    textPrimary: Color(0xFF17171C),
    textSecondary: Color(0xFF5D5D6C),

    border: Color(0xFFDADAE4),

    focus: Color(0xFFD32F2F),
    focusSoft: Color(0x26D32F2F),
    focusBorder: Color(0xFFB71C1C),

    disabled: Color(0x00ffaaaa),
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

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.background,
      splashFactory: InkSparkle.splashFactory,

      extensions: [palette],

      // ICONOS
      iconTheme: IconThemeData(color: palette.textPrimary),

      // TEXTO
      textTheme: TextTheme(
        bodyLarge: TextStyle(color: palette.textPrimary),
        bodyMedium: TextStyle(color: palette.textSecondary),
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
          TargetPlatform.windows: ZoomPageTransitionsBuilder(),
          TargetPlatform.linux: ZoomPageTransitionsBuilder(),
          TargetPlatform.macOS: ZoomPageTransitionsBuilder(),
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
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 22, vertical: 15),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return BorderSide(color: palette.focusBorder, width: 3);
            }
            return BorderSide.none;
          }),
        ),
      ),

      // BOTONES OUTLINED
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStatePropertyAll(palette.textPrimary),
          side: WidgetStateProperty.resolveWith((states) {
            return BorderSide(
              color: states.contains(WidgetState.focused)
                  ? palette.focusBorder
                  : palette.border,
              width: states.contains(WidgetState.focused) ? 3 : 1,
            );
          }),
        ),
      ),

      // CAMPOS DE TEXTO
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: palette.surface,
        labelStyle: TextStyle(color: palette.textSecondary),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.focusBorder, width: 2),
        ),
      ),

      // NAVEGACIÓN INFERIOR
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: palette.surface,
        indicatorColor: palette.accentSoft,
        elevation: 0,
        height: 68,
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(
            color: palette.textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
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
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: TextStyle(color: palette.background, fontSize: 12),
      ),
    );
  }
}
