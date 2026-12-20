import 'package:flutter/material.dart';

/// Design tokens: the single source of colours, spacing, radii and type
/// sizes for Isekai Drop. Screens must use these instead of raw numbers.
///
/// Obsidian studio theme: true obsidian surfaces, subtle 1dp hairline borders,
/// crisp off-white primary actions, Electric Blue accent, and muted Emerald
/// strictly for active encrypted/connected states.
class IdColors {
  IdColors._();

  // Signature accent: Electric Blue (#3B82F6).
  static const Color accentBlue = Color(0xFF3B82F6);
  // Kept token name for compatibility; maps to the single Electric Blue accent.
  static const Color accentPurple = accentBlue;
  // Dark-theme link / text primary: lighter blue for >= 7:1 contrast on obsidian.
  static const Color accentGlow = Color(0xFF60A5FA);

  /// Light-theme link / primary. Clears 4.5:1 on white and light background.
  static const Color linkLight = Color(0xFF1D4ED8);

  /// Primary action button fills (high-contrast monochrome CTAs).
  static const Color pill = Color(0xFFF5F5F7);
  static const Color pillText = Color(0xFF0A0A0C);

  /// Light-theme primary action fill.
  static const Color pillLight = Color(0xFF0F0F12);
  static const Color pillLightText = Color(0xFFFFFFFF);

  /// Kept token name; flat electric blue (no neon cyan).
  static const Color gradientCyanLight = linkLight;

  // Dark obsidian surfaces.
  static const Color darkBackground = Color(0xFF0A0A0C);
  static const Color darkSidebar = Color(0xFF111114);
  static const Color darkSurface = Color(0xFF141417);
  static const Color darkSurfaceRaised = Color(0xFF1D1D22);
  static const Color darkOnSurface = Color(0xFFF5F5F7);
  static const Color darkOnSurfaceMuted = Color(0xFF9A9AA3);

  // Light neutral surfaces.
  static const Color lightBackground = Color(0xFFF4F4F6);
  static const Color lightSidebar = Color(0xFFECECF0);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceRaised = Color(0xFFE4E4EA);
  static const Color lightOnSurface = Color(0xFF0F0F12);
  static const Color lightOnSurfaceMuted = Color(0xFF52525B);

  // Status colours (all clear WCAG AA >= 4.5:1 on their theme surfaces).
  // Muted Emerald strictly for active encrypted/connected state.
  static const Color lightSuccess = Color(0xFF15803D);
  static const Color lightWarning = Color(0xFF92400E);
  static const Color lightDanger = Color(0xFFB91C1C);
  static const Color success = Color(0xFF22C55E);
  static const Color warning = Color(0xFFF59E0B);
  static const Color danger = Color(0xFFF87171);

  /// Small "ready" / encrypted dots on the status pill.
  static const Color readyDot = Color(0xFF22C55E);
  static const Color readyDotLight = Color(0xFF15803D);

  // Flat solid single-accent fills (replaces previous purple/cyan gradients).
  static const LinearGradient brandGradient = LinearGradient(
    colors: [accentBlue, accentBlue],
  );

  static const LinearGradient brandGradientLight = LinearGradient(
    colors: [linkLight, linkLight],
  );

  static LinearGradient gradientFor(Brightness brightness) =>
      brightness == Brightness.dark ? brandGradient : brandGradientLight;

  /// Text on accent fills.
  static Color onGradient(Brightness brightness) =>
      brightness == Brightness.dark ? Colors.white : Colors.white;

  static Color glass(Brightness b) => IdGlass.fill(b);
  static Color glassBorder(Brightness b) => IdGlass.border(b);
  static LinearGradient gradient(Brightness b) => gradientFor(b);
  static Color ring(Brightness b) =>
      b == Brightness.dark ? const Color(0xFF2E2E36) : const Color(0xFFD4D4DC);
  static Color deviceFill(Brightness b) =>
      b == Brightness.dark ? darkSurfaceRaised : Colors.white;
  static Color portalFill(Brightness b) =>
      b == Brightness.dark ? darkSurface : Colors.white;
  static const Color accentCyan = accentBlue;
  static Color ready(Brightness b) =>
      b == Brightness.dark ? readyDot : readyDotLight;
}

/// Surface and hairline border fills.
class IdGlass {
  IdGlass._();

  static Color fill(Brightness b) =>
      b == Brightness.dark ? IdColors.darkSurface : IdColors.lightSurface;

  static Color inner(Brightness b) => b == Brightness.dark
      ? IdColors.darkSurfaceRaised
      : IdColors.lightSurfaceRaised;

  static Color border(Brightness b) => b == Brightness.dark
      ? const Color(0x14FFFFFF) // 1dp subtle hairline (8% white)
      : const Color(0x140F0F12); // 1dp subtle hairline (8% obsidian)

  static Color solid(Brightness b) =>
      b == Brightness.dark ? IdColors.darkSurface : IdColors.lightSurface;

  static Color navFill(Brightness b) => b == Brightness.dark
      ? const Color(0xF5141417) // near-solid obsidian card surface
      : const Color(0xF5FFFFFF);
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

class IdRadii {
  IdRadii._();
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 20;
  static const double pill = 999;

  static const double card = 16;
  static const double panel = 20;
  static const double xl = panel;
  static const double navPhone = 28;
  static const double navDesktop = 20;
  static const double button = 14;
  static const double iconBox = 12;
}

class IdFonts {
  IdFonts._();
  static const String display = 'Space Grotesk';
  static const String body = 'Inter';
}

class IdTypeSizes {
  IdTypeSizes._();
  static const double caption = 12;
  static const double body = 14;
  static const double title = 20;
  static const double headline = 28;
  static const double display = 34;
  static const double navLabel = 11;
}

class IdLayout {
  IdLayout._();

  /// Widths at or above this use the native desktop sidebar layout.
  /// Normal Mac/Windows windows stay desktop-native instead of showing a
  /// phone bottom tab bar.
  static const double desktopBreakpoint = 680;

  /// Minimum size of anything the user taps (accessibility).
  static const double minTouchTarget = 48;

  /// Mobile/narrow max content width.
  static const double maxContentWidth = 600;

  /// Wide desktop container max width (keeps content aligned on 4K displays).
  static const double desktopMaxWidth = 1080;

  /// Docked desktop sidebar width.
  static const double sidebarWidth = 228;
}

class IdMotion {
  IdMotion._();
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 280);
  static const Curve curve = Curves.easeOutCubic;
}

/// Status colours of the current theme (dark or light), so success /
/// warning / error text keeps WCAG AA contrast in both themes.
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

/// Status colours for [context] (dark set when the theme has none).
IdStatusColors idStatus(BuildContext context) =>
    Theme.of(context).extension<IdStatusColors>() ?? IdStatusColors.dark;

/// Filled button that stays the error colour.
ButtonStyle idDangerButton(ColorScheme scheme) =>
    FilledButton.styleFrom(
      backgroundColor: scheme.error,
      foregroundColor: scheme.onError,
      minimumSize: const Size(48, IdLayout.minTouchTarget),
    ).copyWith(
      backgroundBuilder: (context, states, child) =>
          ColoredBox(color: scheme.error, child: child),
    );
