import 'package:flutter/material.dart';

/// Design tokens: single source of colours, spacing, radii and type sizes.
///
/// Studio neutral palette:
/// - Dark: soft charcoal canvas (#161618 / #1C1C1E), layered cards (#242427 /
///   #2C2C2E), sparse dividers (#38383A).
/// - Light: crisp neutral canvas (#F2F2F7), pure white cards (#FFFFFF).
/// - One calm accent: #007AFF (Light) / #0A84FF (Dark).
/// - Semantic green (#34C759) for connected/done, red (#FF3B30) for errors.
class IdColors {
  IdColors._();

  // Single calm accent (Apple system blue family).
  static const Color accentDark = Color(0xFF0A84FF);
  static const Color accentLight = Color(0xFF007AFF);

  // Kept aliases for existing callers.
  static const Color accentBlue = accentDark;
  static const Color accentPurple = accentDark;
  static const Color accentGlow = accentDark;
  static const Color linkLight = accentLight;
  static const Color gradientCyanLight = accentLight;

  // Primary button fills (calm accent).
  static const Color pill = accentDark;
  static const Color pillText = Color(0xFFFFFFFF);
  static const Color pillLight = accentLight;
  static const Color pillLightText = Color(0xFFFFFFFF);

  // Dark neutral surfaces.
  static const Color darkBackground = Color(0xFF161618);
  static const Color darkSidebar = Color(0xCC1C1C1E);
  static const Color darkSurface = Color(0xFF242427);
  static const Color darkSurfaceRaised = Color(0xFF2C2C2E);
  static const Color darkDivider = Color(0xFF38383A);
  static const Color darkOnSurface = Color(0xFFF5F5F7);
  static const Color darkOnSurfaceMuted = Color(0xFF98989D);

  // Light neutral surfaces.
  static const Color lightBackground = Color(0xFFF2F2F7);
  static const Color lightSidebar = Color(0xD9F8F8FA);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceRaised = Color(0xFFEBEBF0);
  static const Color lightDivider = Color(0xFFD1D1D6);
  static const Color lightOnSurface = Color(0xFF1C1C1E);
  static const Color lightOnSurfaceMuted = Color(0xFF636366);

  // Semantic status colors (WCAG AA >= 4.5:1 against both canvas & card).
  static const Color lightSuccess = Color(0xFF146C31);
  static const Color lightWarning = Color(0xFF8A4F00);
  static const Color lightDanger = Color(0xFFC4161C);
  static const Color success = Color(0xFF34C759);
  static const Color warning = Color(0xFFFFB340);
  static const Color danger = Color(0xFFFF6961);

  static const Color readyDot = success;
  static const Color readyDotLight = Color(0xFF248A3D);

  static const LinearGradient brandGradient = LinearGradient(
    colors: [accentDark, accentDark],
  );
  static const LinearGradient brandGradientLight = LinearGradient(
    colors: [accentLight, accentLight],
  );

  static LinearGradient gradientFor(Brightness brightness) =>
      brightness == Brightness.dark ? brandGradient : brandGradientLight;

  static Color onGradient(Brightness brightness) => Colors.white;

  static Color glass(Brightness b) => IdGlass.fill(b);
  static Color glassBorder(Brightness b) => IdGlass.border(b);
  static LinearGradient gradient(Brightness b) => gradientFor(b);
  static Color ring(Brightness b) =>
      b == Brightness.dark ? darkDivider : lightDivider;
  static Color deviceFill(Brightness b) =>
      b == Brightness.dark ? darkSurfaceRaised : lightSurface;
  static Color portalFill(Brightness b) =>
      b == Brightness.dark ? darkSurface : lightSurface;
  static const Color accentCyan = accentDark;
  static Color ready(Brightness b) =>
      b == Brightness.dark ? readyDot : readyDotLight;
}

/// Surface tone hierarchy — separates cards by tone contrast, not 1px borders.
class IdGlass {
  IdGlass._();

  static Color fill(Brightness b) =>
      b == Brightness.dark ? IdColors.darkSurface : IdColors.lightSurface;

  static Color inner(Brightness b) => b == Brightness.dark
      ? IdColors.darkSurfaceRaised
      : IdColors.lightSurfaceRaised;

  static Color border(Brightness b) =>
      b == Brightness.dark ? IdColors.darkDivider : IdColors.lightDivider;

  static Color solid(Brightness b) =>
      b == Brightness.dark ? IdColors.darkSurface : IdColors.lightSurface;

  static Color navFill(Brightness b) =>
      b == Brightness.dark ? const Color(0xEB1C1C1E) : const Color(0xEBFFFFFF);
}

class IdSpacing {
  IdSpacing._();
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;

  static const double cardGap = 12;
  static const double gap = cardGap;
  static const double cardPad = 14;
  static const double panelPad = 20;
}

/// Single consistent corner radius scale across the entire app:
/// - 10: small controls & chips
/// - 14: cards & tiles
/// - 18: sheets & dialogs
class IdRadii {
  IdRadii._();
  static const double sm = 10;
  static const double md = 10;
  static const double lg = 18;
  static const double pill = 999;

  static const double card = 14;
  static const double panel = 18;
  static const double xl = panel;
  static const double navPhone = 18;
  static const double navDesktop = 18;
  static const double button = 10;
  static const double iconBox = 10;
}

/// Native system fonts on every platform (SF Pro, Segoe UI, Roboto).
class IdFonts {
  IdFonts._();
  static const String? display = null;
  static const String? body = null;
}

/// Clean 4-size type scale (caption 12, body 14, title 18, headline 26).
class IdTypeSizes {
  IdTypeSizes._();
  static const double caption = 12;
  static const double body = 14;
  static const double title = 18;
  static const double headline = 26;
  static const double display = 26;
  static const double navLabel = 12;
}

class IdLayout {
  IdLayout._();

  static const double desktopBreakpoint = 680;
  static const double minTouchTarget = 48;
  static const double maxContentWidth = 600;
  static const double desktopMaxWidth = 1080;
  static const double sidebarWidth = 224;
}

class IdMotion {
  IdMotion._();
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration normal = Duration(milliseconds: 260);
  static const Curve curve = Curves.easeOutCubic;
}

/// Status colours of the current theme (dark or light).
@immutable
class IdStatusColors extends ThemeExtension<IdStatusColors> {
  const IdStatusColors({
    required this.success,
    required this.warning,
    required this.danger,
  });

  final Color success;
  final Color warning;
  final Color danger;

  static const dark = IdStatusColors(
    success: IdColors.success,
    warning: IdColors.warning,
    danger: IdColors.danger,
  );
  static const light = IdStatusColors(
    success: IdColors.lightSuccess,
    warning: IdColors.lightWarning,
    danger: IdColors.lightDanger,
  );

  @override
  IdStatusColors copyWith({Color? success, Color? warning, Color? danger}) =>
      IdStatusColors(
        success: success ?? this.success,
        warning: warning ?? this.warning,
        danger: danger ?? this.danger,
      );

  @override
  IdStatusColors lerp(IdStatusColors? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

IdStatusColors idStatus(BuildContext context) =>
    Theme.of(context).extension<IdStatusColors>() ?? IdStatusColors.dark;

ButtonStyle idDangerButton(ColorScheme scheme) =>
    FilledButton.styleFrom(
      backgroundColor: scheme.error,
      foregroundColor: scheme.onError,
      minimumSize: const Size(48, IdLayout.minTouchTarget),
    ).copyWith(
      backgroundBuilder: (context, states, child) =>
          ColoredBox(color: scheme.error, child: child),
    );
