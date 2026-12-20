import 'package:flutter/material.dart';

import '../../engine/platform_engine.dart' show currentBuildNumber;
import '../../engine/transfer_engine.dart';
import '../app_scope.dart';
import '../diag_report.dart';
import '../theme/design_tokens.dart';
import '../widgets/common.dart';

/// Clean About screen: version, device key, and third-party licences only.
/// Contains no external repository links.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key, this.buildNumber = currentBuildNumber});

  final Future<String?> Function() buildNumber;

  @override
  Widget build(BuildContext context) {
    final engine = AppScope.of(context).engine;
    final theme = Theme.of(context);
    final fp = engine.myFingerprint;
    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: PageBody(
        children: [
          SectionCard(
            title: 'Version',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Isekai Drop $kAppVersion',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 2),
                FutureBuilder<String?>(
                  future: buildNumber(),
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const Text('Build: ...');
                    }
                    final b = snap.data;
                    return Text(
                      b == null || b.isEmpty ? 'Local build' : 'Build $b',
                      style: theme.textTheme.bodySmall,
                    );
                  },
                ),
                const SizedBox(height: IdSpacing.xs),
                Text(
                  'Private, direct encrypted file sharing between your devices.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          SectionCard(
            title: 'This device\'s key',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Short: ${shortFingerprint(fp)}',
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: IdSpacing.xs),
                SelectableText(
                  fp,
                  style: const TextStyle(fontFamily: 'monospace'),
                ),
                const SizedBox(height: IdSpacing.xs),
                Text(
                  'Your other devices recognize this device by this key. It '
                  'changes only if the app is reinstalled or reset.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          SectionCard(
            title: 'Open-source licences',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'View licences for the third-party Flutter and Dart packages '
                  'included in this app.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: IdSpacing.sm),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, IdLayout.minTouchTarget),
                  ),
                  onPressed: () => showLicensePage(
                    context: context,
                    applicationName: 'Isekai Drop',
                    applicationVersion: kAppVersion,
                  ),
                  icon: const Icon(Icons.gavel_outlined),
                  label: const Text('View licences'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
