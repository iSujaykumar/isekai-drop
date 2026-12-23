import 'package:flutter/material.dart';

import '../../engine/transfer_engine.dart';
import '../theme/design_tokens.dart';
import 'common.dart';

DisplayTrust trustOfNearby(NearbyDevice d) {
  final t = d.trusted;
  if (t == null) {
    return d.looksLikePaired != null
        ? DisplayTrust.identityChanged
        : DisplayTrust.unknown;
  }
  if (d.fingerprintMismatch) return DisplayTrust.identityChanged;
  return trustOf(t);
}

DisplayTrust trustOf(TrustedDevice d) => switch (d.status) {
  TrustStatus.verified => DisplayTrust.verified,
  TrustStatus.trusted => DisplayTrust.trusted,
  TrustStatus.identityChanged => DisplayTrust.identityChanged,
  TrustStatus.revoked => DisplayTrust.revoked,
};

/// Crisp nearby device tile: platform icon, friendly name, subtle online dot,
/// and a warning icon only if a previously trusted device's key changed.
class NearbyTile extends StatelessWidget {
  const NearbyTile({
    super.key,
    required this.device,
    required this.onTap,
    this.sending = false,
  });

  final NearbyDevice device;
  final VoidCallback onTap;
  final bool sending;

  @override
  Widget build(BuildContext context) {
    final trust = trustOfNearby(device);
    final warn =
        trust == DisplayTrust.identityChanged || trust == DisplayTrust.revoked;
    final b = Theme.of(context).brightness;
    final scheme = Theme.of(context).colorScheme;
    final accent = b == Brightness.dark
        ? IdColors.accentBlue
        : IdColors.linkLight;
    final status = idStatus(context);

    return Material(
      color: IdGlass.inner(b),
      borderRadius: BorderRadius.circular(IdRadii.card),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('nearby-device-${device.deviceId}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: IdSpacing.md,
            vertical: 14,
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: (warn ? status.danger : accent).withValues(
                    alpha: b == Brightness.dark ? 0.16 : 0.10,
                  ),
                  borderRadius: BorderRadius.circular(IdRadii.sm),
                ),
                child: Icon(
                  platformIcon(device.platform),
                  color: warn ? status.danger : accent,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            device.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyLarge
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                        if (warn) ...[
                          const SizedBox(width: 6),
                          Tooltip(
                            message: trust == DisplayTrust.identityChanged
                                ? 'Device key changed — tap to review'
                                : 'Blocked device',
                            child: Icon(
                              Icons.warning_amber_rounded,
                              size: 17,
                              color: status.danger,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: warn ? status.danger : IdColors.ready(b),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            warn
                                ? (trust == DisplayTrust.identityChanged
                                      ? 'Key changed'
                                      : 'Blocked')
                                : platformLabel(device.platform),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: IdSpacing.sm),
              if (sending)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Icon(
                  Icons.arrow_forward_rounded,
                  size: 18,
                  color: warn ? status.danger : scheme.onSurfaceVariant,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Responsive grid/list of nearby devices with zero radar clutter.
class NearbyDevicesView extends StatelessWidget {
  const NearbyDevicesView({
    super.key,
    required this.devices,
    required this.onTap,
  });

  final List<NearbyDevice> devices;
  final void Function(NearbyDevice device) onTap;

  @override
  Widget build(BuildContext context) {
    if (devices.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, box) {
        final twoCol = box.maxWidth >= 560 && devices.length >= 2;
        if (!twoCol) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < devices.length; i++) ...[
                NearbyTile(device: devices[i], onTap: () => onTap(devices[i])),
                if (i < devices.length - 1)
                  const SizedBox(height: IdSpacing.sm),
              ],
            ],
          );
        }
        final tileW = (box.maxWidth - IdSpacing.sm) / 2;
        return Wrap(
          spacing: IdSpacing.sm,
          runSpacing: IdSpacing.sm,
          children: [
            for (final d in devices)
              SizedBox(
                width: tileW,
                child: NearbyTile(device: d, onTap: () => onTap(d)),
              ),
          ],
        );
      },
    );
  }
}
