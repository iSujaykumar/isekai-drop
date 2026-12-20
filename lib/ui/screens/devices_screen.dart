import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../theme/design_tokens.dart';
import '../widgets/common.dart';
import '../widgets/device_widgets.dart';

/// Phone tab: pair a device, and the devices this phone already trusts.
class DevicesScreen extends StatelessWidget {
  const DevicesScreen({
    super.key,
    required this.onConnect,
    required this.onTrusted,
  });

  final VoidCallback onConnect;
  final VoidCallback onTrusted;

  @override
  Widget build(BuildContext context) {
    final engine = AppScope.of(context).engine;
    return ListenableBuilder(
      listenable: engine,
      builder: (context, _) {
        final saved = engine.trustedDevices;
        final width = MediaQuery.sizeOf(context).width;
        final twoCol = width >= 960;
        final pairCard = SectionCard(
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            minTileHeight: IdLayout.minTouchTarget,
            leading: const Icon(Icons.qr_code_2_outlined),
            title: const Text('Pair with a QR code'),
            subtitle: const Text('Or connect by typing an address'),
            trailing: const Icon(Icons.chevron_right),
            onTap: onConnect,
          ),
        );
        final trustedSection = saved.isEmpty
            ? const SectionCard(
                child: EmptyLine(
                  icon: Icons.phone_android,
                  text: 'No trusted devices yet',
                ),
              )
            : twoCol
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'TRUSTED',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                letterSpacing: 1.2,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                      TextButton(
                        onPressed: onTrusted,
                        child: const Text('Manage'),
                      ),
                    ],
                  ),
                  const SizedBox(height: IdSpacing.xs),
                  LayoutBuilder(
                    builder: (context, box) {
                      final cardW = (box.maxWidth - IdSpacing.md) / 2;
                      return Wrap(
                        spacing: IdSpacing.md,
                        runSpacing: IdSpacing.sm,
                        children: [
                          for (final d in saved)
                            SizedBox(
                              width: cardW,
                              child: SectionCard(
                                child: ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  minTileHeight: IdLayout.minTouchTarget,
                                  leading: Icon(platformIcon(d.platform)),
                                  title: Text(
                                    d.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: TrustBadge(trust: trustOf(d)),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              )
            : SectionCard(
                title: 'Saved trusted devices',
                trailing: TextButton(
                  onPressed: onTrusted,
                  child: const Text('Manage'),
                ),
                child: Column(
                  children: [
                    for (final d in saved)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        minTileHeight: IdLayout.minTouchTarget,
                        leading: Icon(platformIcon(d.platform)),
                        title: Text(d.name),
                        subtitle: TrustBadge(trust: trustOf(d)),
                      ),
                  ],
                ),
              );

        return PageBody(
          title: 'Devices',
          subtitle: 'Pair new devices and manage the ones you already trust.',
          children: [
            Text(
              'PAIR',
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(letterSpacing: 1.2, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: IdSpacing.sm),
            pairCard,
            const SizedBox(height: IdSpacing.md),
            if (!twoCol) ...[
              Text(
                'TRUSTED',
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(letterSpacing: 1.2, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: IdSpacing.sm),
            ],
            trustedSection,
          ],
        );
      },
    );
  }
}
