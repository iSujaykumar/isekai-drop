import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../engine/core/safe_files.dart';
import '../engine/platform_engine.dart'
    show askNotificationPermission, setKeepScreenOn, takeSharedFiles;
import '../engine/pick_result.dart';
import '../engine/transfer_engine.dart';
import 'app_scope.dart';
import 'notification_ask.dart';
import 'received_text.dart';
import 'screens/history_screen.dart';
import 'screens/home_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/transfer_screen.dart';
import 'screens/trusted_screen.dart';
import 'shell_nav.dart';
import 'theme/design_tokens.dart';
import 'ui_env.dart';
import 'widgets/common.dart';
import 'widgets/desktop_sidebar.dart';

class _Dest {
  const _Dest(this.label, this.icon, this.selectedIcon);
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const _dests = [
  _Dest('Send', Icons.send_outlined, Icons.send),
  _Dest('History', Icons.schedule_outlined, Icons.schedule),
  _Dest('Settings', Icons.settings_outlined, Icons.settings),
];

/// Main frame: 3 clean tabs (Send, History, Settings).
/// Phone/tablet: bottom navigation bar with gear icon for Settings.
/// Desktop (macOS/Windows): clean docked left sidebar.
class AppShell extends StatefulWidget {
  const AppShell({super.key, this.takeShared = takeSharedFiles});

  /// Files shared from another app (Android; tests pass a fake).
  final Future<PickResult> Function() takeShared;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  int _index = ShellTab.send;
  TransferEngine? _engine;
  PendingRequest? _showing;
  bool _screenOn = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = AppScope.of(context);
    final e = scope.engine;
    // Automatically select the fastest reliable stream setting in the background.
    final autoMax = !Platform.isAndroid && !Platform.isIOS;
    if (e != _engine) {
      _engine?.removeListener(_onEngine);
      _engine = e..addListener(_onEngine);
      e.setMaxSpeedMode(autoMax);
      WidgetsBinding.instance.addPostFrameCallback((_) => _onEngine());
    }
  }

  @override
  void initState() {
    super.initState();
    shellTabRequest.addListener(_onTabRequest);
    WidgetsBinding.instance.addObserver(this);
    _checkShared();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkShared();
  }

  void _checkShared() {
    widget.takeShared().then((r) {
      if (mounted) deliverShared(r);
    }, onError: (Object e) => _engine?.recordException('take_shared', e));
  }

  void _onTabRequest() {
    final i = shellTabRequest.value;
    if (i == null || !mounted) return;
    shellTabRequest.value = null;
    if (i >= 0 && i < _dests.length) {
      _go(i);
    } else {
      _go(ShellTab.send);
    }
  }

  @override
  void dispose() {
    shellTabRequest.removeListener(_onTabRequest);
    WidgetsBinding.instance.removeObserver(this);
    _engine?.removeListener(_onEngine);
    super.dispose();
  }

  void _onEngine() {
    if (!mounted) return;
    final active = _engine!.jobs.any((j) => j.isActive);
    if (active != _screenOn) {
      _screenOn = active;
      unawaited(setKeepScreenOn(active));
      if (active) _askNotifications();
    }
    if (_showing != null) return;
    PendingRequest? next;
    for (final r in _engine!.pending) {
      if (!r.decided) {
        next = r;
        break;
      }
    }
    if (next == null) return;
    _showing = next;
    final req = next;
    unawaited(
      _ask(req).whenComplete(() {
        _showing = null;
        if (mounted) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _onEngine());
        }
      }),
    );
  }

  Future<void> _openIncoming(Set<String> before, PendingRequest r) async {
    final nav = Navigator.of(context);
    for (var i = 0; i < 40 && mounted; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      for (final j in _engine?.jobs ?? const <TransferJob>[]) {
        if (!before.contains(j.id) &&
            j.direction == JobDirection.receiving &&
            j.peerName == r.peerName) {
          if (mounted) {
            unawaited(
              nav.push(
                MaterialPageRoute<void>(builder: (_) => TransferScreen(job: j)),
              ),
            );
          }
          return;
        }
      }
    }
  }

  Future<void> _ask(PendingRequest r) async {
    final settings = AppScope.of(context).settings;
    final pairing = r.kind == RequestKind.pairing;
    final isText = r.kind == RequestKind.text;
    final requireCode = pairing && !r.qrVerified && settings.requireCodeCheck;
    final nav = Navigator.of(context);
    BuildContext? dialogCtx;
    var open = true;

    unawaited(
      r.decision.then((_) {
        final c = dialogCtx;
        if (open && c != null && c.mounted) Navigator.of(c).pop();
      }),
    );

    final Widget content = StatefulBuilder(
      builder: (c, set) {
        final risky = r.fileNames.where(isRiskyFileName).toList();
        var codesMatch = r.qrVerified;
        return StatefulBuilder(
          builder: (c2, setInner) {
            final canAccept = !requireCode || codesMatch;
            final theme = Theme.of(c2);
            final status = idStatus(c2);
            final accent = theme.brightness == Brightness.dark
                ? IdColors.accentBlue
                : IdColors.linkLight;

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(IdRadii.sm),
                      ),
                      child: Icon(
                        platformIcon(r.peerPlatform),
                        color: accent,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.peerName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium,
                          ),
                          Text(
                            isText
                                ? 'Sending text'
                                : pairing
                                ? (r.offerCount > 0
                                      ? '${formatCount(r.offerCount, 'file')} · ${formatBytes(r.totalBytes)}'
                                      : 'Wants to connect')
                                : '${formatCount(r.fileNames.length, 'file')} · ${formatBytes(r.totalBytes)}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: IdSpacing.md),
                if (isText)
                  Text(
                    'A short text (${r.textBody?.characters.length ?? 0} '
                    'characters) from ${r.peerName}. It will be shown after you accept.',
                    style: theme.textTheme.bodyMedium,
                  )
                else ...[
                  if (r.resumeBytes > 0)
                    Padding(
                      padding: const EdgeInsets.only(bottom: IdSpacing.xs),
                      child: Text(
                        'Resumes an interrupted transfer (${formatBytes(r.resumeBytes)} already saved).',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  for (final n in r.fileNames.take(5))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        n,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  if (r.fileNames.length > 5)
                    Text(
                      'and ${r.fileNames.length - 5} more',
                      style: theme.textTheme.bodySmall,
                    ),
                ],
                if (r.replacesName != null) ...[
                  const SizedBox(height: IdSpacing.sm),
                  Text(
                    'You previously trusted "${r.replacesName}" with a different key. '
                    'Accept only if you reinstalled or reset Isekai Drop on it.',
                    key: const ValueKey('pair-replaces'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: status.warning,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (r.keyChanged) ...[
                  const SizedBox(height: IdSpacing.sm),
                  Text(
                    'Warning: a device with this ID was trusted before with a different key. '
                    'Accept only if you reinstalled or reset Isekai Drop on it.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: status.danger,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (requireCode) ...[
                  const SizedBox(height: IdSpacing.md),
                  Text(
                    'Check that the other screen shows this code',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    r.code ?? '',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  CheckboxListTile(
                    key: const ValueKey('pair-codes-match'),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: codesMatch,
                    onChanged: (v) => setInner(() => codesMatch = v ?? false),
                    title: const Text('The other screen shows this same code'),
                  ),
                ],
                if (risky.isNotEmpty) ...[
                  const SizedBox(height: IdSpacing.sm),
                  Text(
                    riskyFileWarning(risky),
                    key: const ValueKey('risky-files'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: status.danger,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                const SizedBox(height: IdSpacing.lg),
                DialogActionRow(
                  secondaryKey: const ValueKey('request-decline'),
                  secondaryLabel: 'Decline',
                  onSecondary: () => Navigator.pop(c2, false),
                  primaryKey: const ValueKey('request-accept'),
                  primaryLabel: risky.isNotEmpty ? 'Accept anyway' : 'Accept',
                  onPrimary: canAccept
                      ? () {
                          if (requireCode && codesMatch) {
                            r.codeWasChecked = true;
                          }
                          Navigator.pop(c2, true);
                        }
                      : null,
                  minHeight: 50,
                ),
                if (pairing)
                  Align(
                    alignment: Alignment.center,
                    child: TextButton(
                      key: const ValueKey('request-block'),
                      style: TextButton.styleFrom(
                        foregroundColor: status.danger,
                        minimumSize: const Size(0, 40),
                      ),
                      onPressed: () => Navigator.pop(c2, 'block'),
                      child: const Text(
                        'Block this device',
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );

    final isDesktop =
        MediaQuery.sizeOf(context).width >= IdLayout.desktopBreakpoint;
    final Object? answer;
    if (isDesktop) {
      answer = await showDialog<Object>(
        context: context,
        barrierDismissible: false,
        builder: (c) {
          dialogCtx = c;
          return AlertDialog(
            contentPadding: const EdgeInsets.all(IdSpacing.lg),
            content: SizedBox(
              width: 380,
              child: SingleChildScrollView(child: content),
            ),
          );
        },
      );
    } else {
      answer = await showModalBottomSheet<Object>(
        context: context,
        isDismissible: false,
        enableDrag: false,
        isScrollControlled: true,
        builder: (c) {
          dialogCtx = c;
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                IdSpacing.lg,
                IdSpacing.lg,
                IdSpacing.lg,
                IdSpacing.lg,
              ),
              child: content,
            ),
          );
        },
      );
    }
    open = false;

    final ok = answer == true;
    if (r.decided) {
      if (r.expired && mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text('Request expired - nobody answered in time.'),
          ),
        );
      }
      return;
    }
    if (ok && isText) {
      r.approve();
      if (mounted) {
        await showReceivedText(context, from: r.peerName, body: r.textBody!);
      }
    } else if (ok) {
      final before = {for (final j in _engine!.jobs) j.id};
      r.approve();
      if (pairing && r.offerCount > 0) unawaited(_openIncoming(before, r));
      final job = r.job;
      if (job != null && mounted) {
        unawaited(
          nav.push(
            MaterialPageRoute<void>(builder: (_) => TransferScreen(job: job)),
          ),
        );
      }
    } else if (answer == 'block') {
      r.block();
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          const SnackBar(
            content: Text('Blocked. Unblock it in Settings > Trusted devices.'),
          ),
        );
      }
    } else {
      r.decline();
    }
  }

  void _askNotifications() {
    if (!Platform.isAndroid || !UiEnv.of(context).readPlatform) return;
    final settings = AppScope.of(context).settings;
    unawaited(
      maybeAskNotifications(
        context,
        alreadyAsked: () => settings.notificationsAsked,
        markAsked: settings.markNotificationsAsked,
        askSystem: askNotificationPermission,
      ),
    );
  }

  void _go(int i) => setState(() => _index = i);

  void _openTrusted() => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => const TrustedDevicesScreen()));

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final desktop = c.maxWidth >= IdLayout.desktopBreakpoint;
        final pages = <Widget>[
          const HomeScreen(),
          const HistoryScreen(),
          SettingsScreen(onTrusted: _openTrusted),
        ];
        final animateTabs =
            !(MediaQuery.maybeDisableAnimationsOf(context) ?? false) &&
            UiEnv.of(context).animations;
        final body = animateTabs
            ? TweenAnimationBuilder<double>(
                key: ValueKey(_index),
                tween: Tween(begin: 0.94, end: 1.0),
                duration: IdMotion.fast,
                curve: IdMotion.curve,
                builder: (_, v, child) => Opacity(opacity: v, child: child),
                child: IndexedStack(index: _index, children: pages),
              )
            : IndexedStack(index: _index, children: pages);
        final title = switch (_index) {
          ShellTab.history => 'History',
          ShellTab.settings => 'Settings',
          _ => null,
        };

        return PopScope(
          canPop: _index == ShellTab.send,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _go(ShellTab.send);
          },
          child: desktop
              ? Scaffold(
                  backgroundColor: Colors.transparent,
                  body: Row(
                    children: [
                      DesktopSidebar(
                        items: [
                          for (final d in _dests)
                            DesktopNavItem(d.label, d.icon, d.selectedIcon),
                        ],
                        selectedIndex: _index,
                        onSelected: _go,
                      ),
                      Expanded(
                        child: Scaffold(
                          backgroundColor: Colors.transparent,
                          body: body,
                        ),
                      ),
                    ],
                  ),
                )
              : Scaffold(
                  backgroundColor: Colors.transparent,
                  appBar: title == null ? null : AppBar(title: Text(title)),
                  body: body,
                  bottomNavigationBar: NavigationBar(
                    selectedIndex: _index,
                    onDestinationSelected: _go,
                    height: MediaQuery.textScalerOf(context).scale(1) > 1.3
                        ? null
                        : 72,
                    destinations: [
                      for (final d in _dests)
                        NavigationDestination(
                          icon: Icon(d.icon),
                          selectedIcon: Icon(d.selectedIcon),
                          label: d.label,
                        ),
                    ],
                  ),
                ),
        );
      },
    );
  }
}
