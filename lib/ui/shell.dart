import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../engine/platform_engine.dart'
    show askNotificationPermission, setKeepScreenOn, takeSharedFiles;
import '../engine/pick_result.dart';

import '../engine/transfer_engine.dart';
import '../engine/core/safe_files.dart';
import 'app_scope.dart';
import 'notification_ask.dart';
import 'received_text.dart';
import 'ui_env.dart';
import 'shell_nav.dart';
import 'screens/connect_screen.dart';
import 'screens/devices_screen.dart';
import 'screens/transfer_screen.dart';
import 'screens/files_screen.dart';
import 'screens/history_screen.dart';
import 'screens/home_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/trusted_screen.dart';
import 'theme/design_tokens.dart';
import 'widgets/common.dart';
import 'widgets/desktop_sidebar.dart';
import 'widgets/device_widgets.dart';
import 'widgets/radar.dart';
import 'widgets/wifi_band.dart';

class _Dest {
  const _Dest(this.label, this.icon, this.selectedIcon);
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const _dests = [
  _Dest('Nearby', Icons.radar_outlined, Icons.radar),
  _Dest('History', Icons.schedule_outlined, Icons.schedule),
  _Dest('Devices', Icons.smartphone_outlined, Icons.smartphone),
  _Dest('Settings', Icons.menu_outlined, Icons.menu),
];

/// Main frame. Phone/tablet: bottom bar. Desktop: side rail (separate layout).
class AppShell extends StatefulWidget {
  const AppShell({super.key, this.takeShared = takeSharedFiles});

  /// D1: files shared from another app (Android; tests pass a fake).
  final Future<PickResult> Function() takeShared;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  int _index = 0;
  bool _desktop = false;
  TransferEngine? _engine;
  PendingRequest? _showing;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = AppScope.of(context);
    final e = scope.engine;
    final maxSpeed = scope.settings.maxSpeed;
    if (e != _engine) {
      _engine?.removeListener(_onEngine);
      _engine = e..addListener(_onEngine);
      e.setMaxSpeedMode(maxSpeed);
      WidgetsBinding.instance.addPostFrameCallback((_) => _onEngine());
    } else if (e.maxSpeedMode != maxSpeed) {
      e.setMaxSpeedMode(maxSpeed);
    }
  }

  @override
  void initState() {
    super.initState();
    shellTabRequest.addListener(_onTabRequest);
    WidgetsBinding.instance.addObserver(this);
    _checkShared();
  }

  /// D1: Android hands over shared files when the app starts or comes
  /// back (Share > Isekai Drop while it was open).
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
    if (i == ShellTab.send && _desktop) {
      _go(ShellTab.home);
    } else {
      _go(i);
    }
  }

  @override
  void dispose() {
    shellTabRequest.removeListener(_onTabRequest);
    WidgetsBinding.instance.removeObserver(this);
    _engine?.removeListener(_onEngine);
    super.dispose();
  }

  /// Shows approval dialogs for incoming pairing and transfer requests.
  bool _screenOn = false;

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

  /// One-tap "pair and send": the files arrive right after the pairing
  /// was accepted, without a second question. Open their progress screen.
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
    final pairing = r.kind == RequestKind.pairing;
    final isText = r.kind == RequestKind.text;
    final nav = Navigator.of(context);
    BuildContext? dialogCtx;
    var open = true;
    // Audit #7: close the dialog when the request ends without an answer
    // here (timeout, or the other device gave up).
    unawaited(
      r.decision.then((_) {
        final c = dialogCtx;
        if (open && c != null && c.mounted) Navigator.of(c).pop();
      }),
    );
    final answer = await showDialog<Object>(
      context: context,
      barrierDismissible: false,
      builder: (c) {
        dialogCtx = c;
        var codesMatch = r.qrVerified;
        return StatefulBuilder(
          builder: (c, set) {
            final risky = r.fileNames.where(isRiskyFileName).toList();
            final canAccept = !pairing || r.qrVerified || codesMatch;
            return AlertDialog(
              title: Text(
                pairing
                    ? 'Accept ${r.peerName}?'
                    : isText
                    ? '${r.peerName} wants to send you a text'
                    : '${r.peerName} wants to send you files',
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: isText
                      ? [
                          Text(
                            'A short text (${r.textBody?.characters.length ?? 0} '
                            'characters) from ${platformLabel(r.peerPlatform)} '
                            'device "${r.peerName}". It is shown after you accept.',
                          ),
                        ]
                      : pairing
                      ? [
                          const Text(
                            'INCOMING',
                            style: TextStyle(
                              letterSpacing: 1.4,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            r.offerCount > 0
                                ? '${platformLabel(r.peerPlatform)} device "${r.peerName}" wants to send you '
                                      '${formatCount(r.offerCount, 'file')}, ${formatBytes(r.totalBytes)}.'
                                : '${platformLabel(r.peerPlatform)} device "${r.peerName}" wants to connect.',
                          ),
                          for (final n in r.fileNames.take(3))
                            Text('- $n', overflow: TextOverflow.ellipsis),
                          const SizedBox(height: IdSpacing.sm),
                          const Text(
                            'Accept to pair: both devices remember each other, so '
                            'next time files go straight to the usual question. '
                            'If you did not start this, tap Decline.',
                          ),
                          if (r.replacesName != null) ...[
                            const SizedBox(height: IdSpacing.sm),
                            Text(
                              'You paired a device named "${r.replacesName}" before, '
                              'with a different key. This is probably that device after '
                              'Isekai Drop was reinstalled or reset on it. Accept only '
                              'if that is true; accepting replaces the old pairing.',
                              key: const ValueKey('pair-replaces'),
                              style: TextStyle(
                                color: idStatus(context).warning,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                          if (r.keyChanged) ...[
                            const SizedBox(height: IdSpacing.sm),
                            Text(
                              'WARNING: a device with this id was paired before with a DIFFERENT key. '
                              'Accept only if you reinstalled or reset Isekai Drop on it. '
                              'Accepting replaces the old key.',
                              style: TextStyle(
                                color: idStatus(context).danger,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                          const SizedBox(height: IdSpacing.md),
                          if (r.qrVerified)
                            const Text(
                              'This device scanned your QR code, so the keys already match.',
                            )
                          else ...[
                            Text(
                              'Required: the other screen must show this same code',
                              style: Theme.of(c).textTheme.bodySmall,
                            ),
                            SelectableText(
                              r.code ?? '',
                              style: const TextStyle(
                                fontFamily: IdFonts.display,
                                fontWeight: FontWeight.w700,
                                fontSize: 22,
                                letterSpacing: 2,
                              ),
                            ),
                            CheckboxListTile(
                              key: const ValueKey('pair-codes-match'),
                              contentPadding: EdgeInsets.zero,
                              controlAffinity: ListTileControlAffinity.leading,
                              value: codesMatch,
                              onChanged: (v) =>
                                  set(() => codesMatch = v ?? false),
                              title: const Text(
                                'The other screen shows this same code',
                              ),
                            ),
                          ],
                          if (risky.isNotEmpty) ...[
                            const SizedBox(height: IdSpacing.sm),
                            Text(
                              riskyFileWarning(risky),
                              key: const ValueKey('risky-files'),
                              style: TextStyle(
                                color: idStatus(context).danger,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ]
                      : [
                          const Text(
                            'INCOMING',
                            style: TextStyle(
                              letterSpacing: 1.4,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            '${formatCount(r.fileNames.length, 'file')} · ${formatBytes(r.totalBytes)}',
                            style: Theme.of(c).textTheme.titleMedium,
                          ),
                          Text(
                            'From trusted ${platformLabel(r.peerPlatform)} device "${r.peerName}".',
                          ),
                          const SizedBox(height: IdSpacing.sm),
                          if (r.resumeBytes > 0)
                            Text(
                              'Continues an interrupted transfer: ${formatBytes(r.resumeBytes)} are already here.',
                            ),
                          for (final n in r.fileNames.take(5))
                            Text('- $n', overflow: TextOverflow.ellipsis),
                          if (r.fileNames.length > 5)
                            Text('...and ${r.fileNames.length - 5} more'),
                          if (risky.isNotEmpty) ...[
                            const SizedBox(height: IdSpacing.sm),
                            Text(
                              riskyFileWarning(risky),
                              key: const ValueKey('risky-files'),
                              style: TextStyle(
                                color: idStatus(context).danger,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                          if (r.peerVerified)
                            StatefulBuilder(
                              builder: (c2, set) => CheckboxListTile(
                                key: const ValueKey('request-always'),
                                contentPadding: EdgeInsets.zero,
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                                minTileHeight: IdLayout.minTouchTarget,
                                value: r.alwaysAllow,
                                onChanged: (v) =>
                                    set(() => r.alwaysAllow = v ?? false),
                                title: const Text('Always allow this device'),
                                subtitle: const Text(
                                  'Files from it are received without this '
                                  'question. Turn off in Settings > Trusted devices.',
                                ),
                              ),
                            ),
                        ],
                ),
              ),
              actionsPadding: const EdgeInsets.fromLTRB(
                IdSpacing.md,
                0,
                IdSpacing.md,
                IdSpacing.md,
              ),
              actions: [
                DialogActionRow(
                  secondaryKey: const ValueKey('request-decline'),
                  secondaryLabel: 'Decline',
                  secondaryIcon: Icons.close,
                  onSecondary: () => Navigator.pop(c, false),
                  primaryKey: const ValueKey('request-accept'),
                  primaryLabel: risky.isNotEmpty ? 'Accept anyway' : 'Accept',
                  primaryIcon: Icons.check,
                  onPrimary: canAccept
                      ? () {
                          if (pairing && codesMatch && !r.qrVerified) {
                            r.codeWasChecked = true;
                          }
                          Navigator.pop(c, true);
                        }
                      : null,
                  minHeight: 52,
                ),
                if (pairing)
                  Align(
                    alignment: Alignment.center,
                    child: TextButton.icon(
                      key: const ValueKey('request-block'),
                      style: TextButton.styleFrom(
                        foregroundColor: idStatus(context).danger,
                        minimumSize: const Size(0, IdLayout.minTouchTarget),
                      ),
                      onPressed: () => Navigator.pop(c, 'block'),
                      icon: const Icon(Icons.block),
                      label: const Text(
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
    if (ok == true && isText) {
      r.approve();
      if (mounted) {
        await showReceivedText(context, from: r.peerName, body: r.textBody!);
      }
    } else if (ok == true) {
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

  /// D2: Android 13+ needs permission for the progress notification.
  /// Asked once, at the first transfer, after our own explanation.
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

  Widget _navPill({required Widget child}) {
    final b = Theme.of(context).brightness;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: IdGlass.navFill(b),
        borderRadius: BorderRadius.circular(IdRadii.navPhone),
        border: Border.all(color: IdGlass.border(b)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(IdRadii.navPhone),
        child: child,
      ),
    );
  }

  void _openTrusted() => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => const TrustedDevicesScreen()));

  Widget _desktopHome(double width) {
    final engine = _engine;
    if (engine == null) return const SizedBox.shrink();
    final showRightPane = width >= 920;
    return ListenableBuilder(
      listenable: engine,
      builder: (context, _) {
        final n = engine.nearby.length;
        final scheme = Theme.of(context).colorScheme;
        final mainPane = SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            IdSpacing.xl,
            28,
            showRightPane ? IdSpacing.lg : IdSpacing.xl,
            28,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Nearby',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          n == 0
                              ? 'Keep Isekai Drop open on your devices. They appear here automatically.'
                              : '${formatCount(n, 'device')} nearby. Click a device to send right away.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: IdSpacing.sm),
                  const NetworkStatusLine(),
                ],
              ),
              const SizedBox(height: IdSpacing.lg),
              // Unified Nearby Devices radar / clickable device cards
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: IdSpacing.lg,
                  vertical: IdSpacing.md,
                ),
                decoration: BoxDecoration(
                  color: IdGlass.fill(Theme.of(context).brightness),
                  borderRadius: BorderRadius.circular(IdRadii.card),
                  border: Border.all(
                    color: IdGlass.border(Theme.of(context).brightness),
                  ),
                ),
                child: n == 0
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            const YouRadar(size: 112),
                            const SizedBox(width: IdSpacing.lg),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Looking for nearby devices',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Devices on the same Wi-Fi or hotspot will show up here for one-click sending.',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${formatCount(n, 'device')} on this network',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: IdSpacing.sm),
                          for (final d in engine.nearby)
                            NearbyTile(
                              device: d,
                              onTap: () {
                                final trusted = d.trusted;
                                pendingSendTarget.value =
                                    trusted != null && trusted.isTrusted
                                    ? trusted.id
                                    : 'nearby:${d.deviceId}';
                              },
                            ),
                        ],
                      ),
              ),
              const SizedBox(height: IdSpacing.md),
              // Compact desktop drop & send card (natural-width buttons)
              const FilesScreen(isDesktop: true, maxWidth: 960),
              if (!showRightPane) ...[
                const SizedBox(height: IdSpacing.md),
                _ActivityPanel(engine: engine, compact: true),
              ],
            ],
          ),
        );

        if (!showRightPane) return mainPane;

        final rightWidth = (width * 0.28).clamp(264.0, 380.0);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: mainPane),
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 28, IdSpacing.xl, 28),
              child: SizedBox(
                width: rightWidth,
                child: _ActivityPanel(engine: engine),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final desktop = c.maxWidth >= IdLayout.desktopBreakpoint;
        _desktop = desktop;
        final pages = <Widget>[
          desktop
              ? _desktopHome(c.maxWidth)
              : HomeScreen(
                  onSend: () => _go(ShellTab.send),
                  onConnect: () => _go(ShellTab.connect),
                ),
          const HistoryScreen(),
          DevicesScreen(
            onConnect: () => _go(ShellTab.connect),
            onTrusted: _openTrusted,
          ),
          SettingsScreen(onTrusted: _openTrusted),
          desktop
              ? const SizedBox.shrink()
              : const FilesScreen(isDesktop: false),
          const ConnectScreen(),
        ];
        final animateTabs =
            !(MediaQuery.maybeDisableAnimationsOf(context) ?? false) &&
            UiEnv.of(context).animations;
        final body = animateTabs
            ? TweenAnimationBuilder<double>(
                key: ValueKey(_index),
                tween: Tween(begin: 0.92, end: 1.0),
                duration: IdMotion.fast,
                curve: IdMotion.curve,
                builder: (_, v, child) => Opacity(opacity: v, child: child),
                child: IndexedStack(index: _index, children: pages),
              )
            : IndexedStack(index: _index, children: pages);
        final title = switch (_index) {
          ShellTab.history => 'History',
          ShellTab.devices => 'Devices',
          ShellTab.settings => 'Settings',
          ShellTab.send => 'Send',
          ShellTab.connect => 'Connect',
          _ => null,
        };
        final barIndex = switch (_index) {
          ShellTab.history => ShellTab.history,
          ShellTab.devices || ShellTab.connect => ShellTab.devices,
          ShellTab.settings => ShellTab.settings,
          _ => ShellTab.home,
        };

        // Back on any screen except Nearby goes to Nearby first.
        return PopScope(
          canPop: _index == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _go(0);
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
                        selectedIndex: barIndex,
                        onSelected: _go,
                      ),
                      Expanded(
                        child: Scaffold(
                          backgroundColor: Colors.transparent,
                          // Desktop pages render their own aligned headers
                          // inside the main container (Connect keeps back bar).
                          appBar: _index == ShellTab.connect
                              ? AppBar(title: const Text('Connect'))
                              : null,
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
                  bottomNavigationBar: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: _navPill(
                        child: NavigationBar(
                          selectedIndex: barIndex,
                          onDestinationSelected: _go,
                          height:
                              MediaQuery.textScalerOf(context).scale(1) > 1.3
                              ? null
                              : 68,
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
                    ),
                  ),
                ),
        );
      },
    );
  }
}

class _ActivityPanel extends StatelessWidget {
  const _ActivityPanel({required this.engine, this.compact = false});

  final TransferEngine engine;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final b = Theme.of(context).brightness;
    final scheme = Theme.of(context).colorScheme;
    final jobs = engine.jobs.take(8).toList();
    final active = jobs.where((j) => j.isActive).toList();
    final recent = jobs.where((j) => !j.isActive).toList();

    return Container(
      key: const ValueKey('desktop-activity-panel'),
      decoration: BoxDecoration(
        color: IdGlass.fill(b),
        borderRadius: BorderRadius.circular(IdRadii.card),
        border: Border.all(color: IdGlass.border(b)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Activity',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (recent.isNotEmpty)
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    onPressed: engine.clearFinishedJobs,
                    child: const Text('Clear'),
                  ),
              ],
            ),
          ),
          Divider(color: IdGlass.border(b), height: 1),
          if (jobs.isEmpty)
            compact
                ? _emptyState(context, scheme)
                : Expanded(child: Center(child: _emptyState(context, scheme)))
          else if (compact)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  for (final j in active) _ActivityRow(job: j),
                  for (final j in recent) _ActivityRow(job: j),
                ],
              ),
            )
          else
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  for (final j in active) _ActivityRow(job: j),
                  for (final j in recent) _ActivityRow(job: j),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _emptyState(BuildContext context, ColorScheme scheme) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: IdGlass.inner(Theme.of(context).brightness),
            shape: BoxShape.circle,
            border: Border.all(
              color: IdGlass.border(Theme.of(context).brightness),
            ),
          ),
          child: Icon(
            Icons.swap_vert_rounded,
            size: 22,
            color: scheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Ready to send or receive',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 4),
        Text(
          'Active transfers and recent activity appear here.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    ),
  );
}

class _ActivityRow extends StatelessWidget {
  const _ActivityRow({required this.job});
  final TransferJob job;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final b = Theme.of(context).brightness;
    final dark = b == Brightness.dark;
    final accent = dark ? IdColors.accentBlue : IdColors.linkLight;
    return ListenableBuilder(
      listenable: job,
      builder: (context, _) {
        final pct = (job.progress * 100).round();
        final speed = job.currentSpeed;
        final sending = job.direction == JobDirection.sending;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Material(
            color: IdGlass.inner(b),
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => TransferScreen(job: job),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (job.isActive)
                          SizedBox(
                            width: 34,
                            height: 34,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                CircularProgressIndicator(
                                  value: job.state == JobState.waiting
                                      ? null
                                      : job.progress,
                                  strokeWidth: 3,
                                  color: accent,
                                  backgroundColor: IdGlass.border(b),
                                ),
                                Text(
                                  '$pct%',
                                  style: const TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          Icon(
                            job.state == JobState.completed
                                ? Icons.check_circle_outline
                                : Icons.error_outline,
                            size: 22,
                            color: job.state == JobState.completed
                                ? idStatus(context).success
                                : idStatus(context).danger,
                          ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${sending ? 'To' : 'From'} ${job.peerName}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                              Text(
                                job.isActive
                                    ? '${formatBytes(job.bytesDone)} / ${formatBytes(job.totalBytes)}'
                                          '${speed != null ? ' · ${formatSpeed(speed)}' : ''}'
                                    : '${jobStatusLabel(job)} · ${formatBytes(job.totalBytes)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (job.isActive) ...[
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(0, 32),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                            ),
                            onPressed: () =>
                                job.paused ? job.resume() : job.pause(),
                            child: Text(job.paused ? 'Resume' : 'Pause'),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: scheme.error,
                              minimumSize: const Size(0, 32),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                            ),
                            onPressed: job.cancel,
                            child: const Text('Cancel'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
