import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../engine/platform_engine.dart' show ConnectionInfo;
import '../theme/design_tokens.dart';
import '../ui_env.dart';
import 'speed_mode_control.dart';
import 'wifi_band.dart';

class DesktopNavItem {
  const DesktopNavItem(this.label, this.icon, this.selectedIcon);
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Full-height docked left sidebar for macOS & Windows desktop layouts.
class DesktopSidebar extends StatefulWidget {
  const DesktopSidebar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    this.networkLoad,
  });

  final List<DesktopNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final Future<ConnectionInfo> Function()? networkLoad;

  @override
  State<DesktopSidebar> createState() => _DesktopSidebarState();
}

class _DesktopSidebarState extends State<DesktopSidebar> {
  ConnectionInfo? _info;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final load =
        widget.networkLoad ??
        (UiEnv.of(context).readPlatform ? readConnectionInfoSafe : null);
    load?.call().then((i) {
      if (mounted) setState(() => _info = i);
    }, onError: (_) {});
  }

  static Future<ConnectionInfo> readConnectionInfoSafe() async {
    return NetworkStatusLine.defaultLoad();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final sidebarBg = dark ? IdColors.darkSidebar : IdColors.lightSidebar;
    final border = IdGlass.border(Theme.of(context).brightness);

    final (statusLabel, isOffline) = _compactStatus(_info);
    final statusDot = isOffline
        ? idStatus(context).warning
        : IdColors.ready(Theme.of(context).brightness);

    return Container(
      key: const ValueKey('desktop-sidebar'),
      width: IdLayout.sidebarWidth,
      decoration: BoxDecoration(
        color: sidebarBg,
        border: Border(right: BorderSide(color: border, width: 1)),
      ),
      child: SafeArea(
        right: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top brand header + compact live network status
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
              child: Row(
                children: [
                  const _MiniPortalIcon(size: 32),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Isekai Drop',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                fontFamily: IdFonts.display,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: statusDot,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                statusLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(fontSize: 11.5),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Divider(color: border, height: 1),
            // Navigation list pinned right below the header
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 12, 10, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < widget.items.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: _SidebarNavRow(
                        item: widget.items[i],
                        selected: i == widget.selectedIndex,
                        onTap: () => widget.onSelected(i),
                      ),
                    ),
                ],
              ),
            ),
            const Spacer(),
            // Subtle bottom divider + compact Speed Mode pill
            Divider(color: border, height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 6),
                    child: Text(
                      'SPEED MODE',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        letterSpacing: 1.1,
                        fontWeight: FontWeight.w600,
                        fontSize: 10.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SpeedModePill(expand: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static (String, bool) _compactStatus(ConnectionInfo? i) {
    if (i == null) return ('Ready', false);
    final (text, problem, _) = networkStatus(i);
    if (i.method.startsWith('No network') ||
        i.method.startsWith('Mobile data')) {
      return ('Offline', true);
    }
    if (text.contains('hotspot')) return ('Hotspot', false);
    if (i.ethernet) return ('Ethernet', false);
    final band = wifiBandLabel(i.frequencyMhz);
    if (band != null) return ('Wi-Fi · $band', problem);
    if (i.method.startsWith('Wi-Fi')) return ('Connected', false);
    return ('Connected', false);
  }
}

class _SidebarNavRow extends StatefulWidget {
  const _SidebarNavRow({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final DesktopNavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_SidebarNavRow> createState() => _SidebarNavRowState();
}

class _SidebarNavRowState extends State<_SidebarNavRow> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final accent = dark ? IdColors.accentBlue : IdColors.linkLight;
    final bg = widget.selected
        ? accent.withValues(alpha: dark ? 0.16 : 0.11)
        : _hover
        ? (dark ? const Color(0x0DFFFFFF) : const Color(0x0A0F0F12))
        : Colors.transparent;
    final fg = widget.selected
        ? (dark ? IdColors.darkOnSurface : IdColors.linkLight)
        : (_hover ? scheme.onSurface : scheme.onSurfaceVariant);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: IdMotion.fast,
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(10),
              border: widget.selected
                  ? Border.all(
                      color: accent.withValues(alpha: dark ? 0.30 : 0.22),
                    )
                  : null,
            ),
            child: Row(
              children: [
                Icon(
                  widget.selected ? widget.item.selectedIcon : widget.item.icon,
                  size: 19,
                  color: widget.selected ? accent : fg,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    widget.item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: IdFonts.body,
                      fontSize: 13.5,
                      fontWeight: widget.selected
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: fg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Crisp geometric portal-ring monogram mark matching the app icon.
class _MiniPortalIcon extends StatelessWidget {
  const _MiniPortalIcon({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF0A0A0C),
        borderRadius: BorderRadius.circular(size * 0.25),
        border: Border.all(color: const Color(0x22FFFFFF), width: 1),
      ),
      child: CustomPaint(painter: _PortalMarkPainter()),
    );
  }
}

class _PortalMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide * 0.29;
    final stroke = size.shortestSide * 0.072;
    final whitePaint = Paint()
      ..color = const Color(0xFFF5F5F7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Two arcs leaving NE and SW gaps
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawArc(rect, 0.14, 1.80, false, whitePaint);
    canvas.drawArc(rect, 2.78, 1.80, false, whitePaint);

    // Diagonal NE arrow
    final s = size.shortestSide;
    final p1 = Offset(c.dx - s * 0.09, c.dy + s * 0.09);
    final tip = Offset(c.dx + s * 0.19, c.dy - s * 0.19);
    canvas.drawLine(p1, tip, whitePaint);
    canvas.drawLine(tip, Offset(tip.dx - s * 0.16, tip.dy), whitePaint);
    canvas.drawLine(tip, Offset(tip.dx, tip.dy + s * 0.16), whitePaint);

    // Electric blue orbital dot at SW break
    final dot = Offset(
      c.dx - r * math.cos(math.pi / 4),
      c.dy + r * math.sin(math.pi / 4),
    );
    canvas.drawCircle(
      dot,
      size.shortestSide * 0.055,
      Paint()..color = IdColors.accentBlue,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
