import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../engine/link_share_server.dart';
import '../../engine/transfer_engine.dart';
import '../app_scope.dart';
import '../qr_pairing.dart';
import '../theme/design_tokens.dart';

/// Opens the calm "Can't see your device?" sheet with QR pairing, network
/// refresh, and "Share via Link" (local Wi-Fi HTTP download link + QR code).
Future<void> showCantSeeDeviceSheet(
  BuildContext context, {
  required List<SendSource> stagedFiles,
  required Future<List<SendSource>> Function() onPickFilesFirst,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => _CantSeeDeviceSheet(
      stagedFiles: stagedFiles,
      onPickFilesFirst: onPickFilesFirst,
    ),
  );
}

class _CantSeeDeviceSheet extends StatelessWidget {
  const _CantSeeDeviceSheet({
    required this.stagedFiles,
    required this.onPickFilesFirst,
  });

  final List<SendSource> stagedFiles;
  final Future<List<SendSource>> Function() onPickFilesFirst;

  Future<void> _openLinkShare(BuildContext context) async {
    var files = stagedFiles;
    if (files.isEmpty) {
      files = await onPickFilesFirst();
      if (files.isEmpty || !context.mounted) return;
    }
    Navigator.pop(context);
    await showLinkShareDialog(context, files);
  }

  @override
  Widget build(BuildContext context) {
    final engine = AppScope.of(context).engine;
    final theme = Theme.of(context);
    final b = theme.brightness;
    final accent = b == Brightness.dark
        ? IdColors.accentBlue
        : IdColors.linkLight;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          IdSpacing.lg,
          0,
          IdSpacing.lg,
          IdSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Can\'t see your device?', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Make sure both devices are on the same Wi-Fi, or try another way to connect.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: IdSpacing.md),
            if (canScanQr) ...[
              _SheetActionTile(
                icon: Icons.qr_code_scanner_rounded,
                accent: accent,
                title: 'Scan QR code',
                subtitle: 'Point your camera at the other device',
                onTap: () {
                  Navigator.pop(context);
                  unawaited(scanQrAndPair(context));
                },
              ),
              const SizedBox(height: IdSpacing.sm),
            ],
            _SheetActionTile(
              icon: Icons.qr_code_2_rounded,
              accent: accent,
              title: 'Show QR code',
              subtitle: 'Let another phone scan this device',
              onTap: () {
                Navigator.pop(context);
                unawaited(showMyQr(context));
              },
            ),
            const SizedBox(height: IdSpacing.sm),
            _SheetActionTile(
              key: const ValueKey('share-via-link-action'),
              icon: Icons.link_rounded,
              accent: accent,
              title: 'Share via link',
              subtitle: stagedFiles.isEmpty
                  ? 'Pick files and send to any browser on Wi-Fi'
                  : 'Send ${stagedFiles.length} selected ${stagedFiles.length == 1 ? 'file' : 'files'} to any browser',
              onTap: () => unawaited(_openLinkShare(context)),
            ),
            const SizedBox(height: IdSpacing.sm),
            _SheetActionTile(
              icon: Icons.refresh_rounded,
              accent: accent,
              title: 'Search this network',
              subtitle: 'Scan nearby Wi-Fi addresses again',
              onTap: () {
                Navigator.pop(context);
                unawaited(engine.scanNetwork());
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetActionTile extends StatelessWidget {
  const _SheetActionTile({
    super.key,
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final b = Theme.of(context).brightness;
    return Material(
      color: IdGlass.inner(b),
      borderRadius: BorderRadius.circular(IdRadii.card),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(IdRadii.sm),
                ),
                child: Icon(icon, color: accent, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.bodyLarge
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

/// Modal dialog hosting the live local Wi-Fi HTTP download server + QR code.
/// Stops the server automatically when dismissed.
Future<void> showLinkShareDialog(
  BuildContext context,
  List<SendSource> files,
) async {
  final engine = AppScope.of(context).engine;
  final addresses = await engine.localAddresses();
  if (!context.mounted) return;
  if (addresses.isEmpty) {
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('No Wi-Fi connection'),
        content: const Text(
          'Connect to a Wi-Fi network or hotspot first to share a download link.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    return;
  }

  final server = await LinkShareServer.start(
    files: files,
    host: addresses.first,
  );
  if (!context.mounted) {
    await server.stop();
    return;
  }

  try {
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Share via link'),
        content: SizedBox(
          width: 300,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Open this link or scan the QR code on any device on the same Wi-Fi.',
                  textAlign: TextAlign.center,
                  style: Theme.of(c).textTheme.bodySmall,
                ),
                const SizedBox(height: IdSpacing.md),
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.all(IdSpacing.sm),
                  child: QrImageView(
                    data: server.url,
                    size: 200,
                    semanticsLabel: 'Download link QR code',
                  ),
                ),
                const SizedBox(height: IdSpacing.md),
                SelectableText(
                  server.url,
                  textAlign: TextAlign.center,
                  style: Theme.of(c).textTheme.bodySmall
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: IdSpacing.sm),
                TextButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: server.url));
                    if (c.mounted) {
                      ScaffoldMessenger.maybeOf(c)?.showSnackBar(
                        const SnackBar(content: Text('Link copied')),
                      );
                    }
                  },
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: const Text('Copy link'),
                ),
                Text(
                  'Link stops working as soon as you close this window.',
                  textAlign: TextAlign.center,
                  style: Theme.of(c).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Stop sharing'),
          ),
        ],
      ),
    );
  } finally {
    await server.stop();
  }
}
