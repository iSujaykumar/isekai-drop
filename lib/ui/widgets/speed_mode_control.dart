import 'package:flutter/material.dart';

import '../../engine/core/speed_mode.dart';
import '../../settings/settings_controller.dart';
import '../app_scope.dart';
import '../theme/design_tokens.dart';

/// Settings > Connection control: Balanced (default) vs Max Speed.
class SpeedModeSetting extends StatelessWidget {
  const SpeedModeSetting({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final settings = scope.settings;
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final max = settings.maxSpeed;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Transfer speed mode',
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: IdSpacing.xs),
            Text(
              max
                  ? 'Full RAM, CPU, and parallel streams for maximum throughput.'
                  : 'Normal memory and battery usage. Recommended for everyday sharing.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: IdSpacing.sm),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<String>(
                key: const ValueKey('speed-mode-selector'),
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: SettingsController.speedBalanced,
                    icon: Icon(Icons.balance_outlined, size: 18),
                    label: Text(
                      'Balanced',
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  ButtonSegment(
                    value: SettingsController.speedMax,
                    icon: Icon(Icons.bolt_rounded, size: 18),
                    label: Text(
                      'Max Speed',
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
                selected: {settings.speedMode},
                onSelectionChanged: (s) {
                  final next = s.first;
                  settings.setSpeedMode(next);
                  scope.engine.setMaxSpeedMode(
                    next == SettingsController.speedMax,
                  );
                },
              ),
            ),
            AnimatedCrossFade(
              duration: IdMotion.fast,
              crossFadeState: max
                  ? CrossFadeState.showFirst
                  : CrossFadeState.showSecond,
              firstChild: Padding(
                padding: const EdgeInsets.only(top: IdSpacing.sm),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 16,
                      color: idStatus(context).warning,
                    ),
                    const SizedBox(width: IdSpacing.sm),
                    Expanded(
                      child: Text(
                        kMaxSpeedNote,
                        key: const ValueKey('max-speed-note'),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: idStatus(context).warning,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              secondChild: const SizedBox.shrink(),
            ),
          ],
        );
      },
    );
  }
}

/// Compact 1-tap switcher pill shown on mobile Home or docked desktop sidebar.
class SpeedModePill extends StatelessWidget {
  const SpeedModePill({super.key, this.expand = false});

  /// Full-width style for the bottom of the docked desktop sidebar.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final settings = scope.settings;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final max = settings.maxSpeed;
        final b = Theme.of(context).brightness;
        final accent = b == Brightness.dark
            ? IdColors.accentBlue
            : IdColors.linkLight;
        final pill = Semantics(
          button: true,
          label:
              'Speed mode: ${max ? 'Max Speed' : 'Balanced'}. Tap to switch.',
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: InkWell(
              key: const ValueKey('speed-mode-pill'),
              borderRadius: BorderRadius.circular(expand ? 10 : IdRadii.pill),
              onTap: () {
                final next = max
                    ? SettingsController.speedBalanced
                    : SettingsController.speedMax;
                settings.setSpeedMode(next);
                scope.engine.setMaxSpeedMode(
                  next == SettingsController.speedMax,
                );
              },
              child: AnimatedContainer(
                duration: IdMotion.fast,
                padding: EdgeInsets.symmetric(
                  horizontal: expand ? 12 : 14,
                  vertical: 8,
                ),
                constraints: const BoxConstraints(minHeight: 38),
                decoration: BoxDecoration(
                  color: max ? accent.withValues(alpha: 0.14) : IdGlass.fill(b),
                  borderRadius: BorderRadius.circular(
                    expand ? 10 : IdRadii.pill,
                  ),
                  border: Border.all(
                    color: max
                        ? accent.withValues(alpha: 0.45)
                        : IdGlass.border(b),
                  ),
                ),
                child: Row(
                  mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                  children: [
                    Icon(
                      max ? Icons.bolt_rounded : Icons.balance_outlined,
                      size: 16,
                      color: max
                          ? accent
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 7),
                    if (expand)
                      Expanded(
                        child: Text(
                          max ? 'Max Speed' : 'Balanced',
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: max
                                    ? Theme.of(context).colorScheme.onSurface
                                    : Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      )
                    else
                      Text(
                        max ? 'Max Speed' : 'Balanced',
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: max
                              ? Theme.of(context).colorScheme.onSurface
                              : Theme.of(context).colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.swap_horiz_rounded,
                      size: 14,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        return expand ? pill : Center(child: pill);
      },
    );
  }
}
