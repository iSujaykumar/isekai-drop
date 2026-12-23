import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../diag_report.dart' show kAppVersion;
import '../guides/guides.dart';
import '../theme/design_tokens.dart';
import '../widgets/common.dart';
import 'about_screen.dart';
import 'fast_direct_screen.dart';

/// Clean everyday Settings: only 3 sections (General, Transfers, Help & About).
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, this.onTrusted});

  /// Kept optional for callers; trusted device management lives in Devices.
  final VoidCallback? onTrusted;

  Future<void> _editName(BuildContext context) async {
    final settings = AppScope.of(context).settings;
    final ctrl = TextEditingController(text: settings.deviceName);
    final res = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Device name'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 40,
          decoration: const InputDecoration(
            labelText: 'Name shown to other devices',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, ctrl.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (res != null) await settings.setDeviceName(res);
  }

  Future<void> _setAuto(BuildContext context, bool on) async {
    final settings = AppScope.of(context).settings;
    if (!on) return settings.setAutoReceiveVerified(false);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Turn on auto-accept?'),
        content: const Text(
          'Your trusted devices will be able to send files without asking '
          'you first. You can turn this off at any time.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Turn on'),
          ),
        ],
      ),
    );
    if (ok == true) await settings.setAutoReceiveVerified(true);
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final settings = scope.settings;
    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final theme = Theme.of(context);
        Widget sectionHeading(String text) => Padding(
          padding: const EdgeInsets.only(
            top: IdSpacing.sm,
            bottom: IdSpacing.sm,
          ),
          child: Text(
            text,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        );

        final generalSection = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            sectionHeading('General'),
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    minTileHeight: IdLayout.minTouchTarget,
                    title: const Text('Device name'),
                    subtitle: Text(settings.deviceName),
                    trailing: const Icon(
                      Icons.edit_outlined,
                      semanticLabel: 'Rename',
                    ),
                    onTap: () => _editName(context),
                  ),
                  SettingSwitch(
                    value: settings.visibleOnNetwork,
                    onChanged: (v) => settings.setVisibleOnNetwork(v),
                    title: 'Visible to nearby devices',
                    summary: 'Others on your Wi-Fi can find this device',
                    info:
                        'Off: this device stops announcing itself nearby. '
                        'Paired devices and QR/typed-address connections still work.',
                  ),
                  const SizedBox(height: IdSpacing.sm),
                  Text(
                    'Theme',
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: IdSpacing.sm),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SegmentedButton<ThemeMode>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.system,
                          label: Text('System', softWrap: false),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          label: Text('Dark', softWrap: false),
                        ),
                        ButtonSegment(
                          value: ThemeMode.light,
                          label: Text('Light', softWrap: false),
                        ),
                      ],
                      selected: {settings.themeMode},
                      onSelectionChanged: (s) => settings.setThemeMode(s.first),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );

        final transfersSection = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            sectionHeading('Transfers'),
            SectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SettingSwitch(
                    value: settings.autoReceiveVerified,
                    onChanged: (v) => _setAuto(context, v),
                    title: 'Auto-accept from trusted devices',
                    summary: 'Off: you are asked every time (recommended)',
                    info:
                        'Off: you are asked every time (recommended). On: files sent from '
                        'devices you previously trusted download automatically without asking. '
                        'Blocked or changed-key devices are always refused.',
                  ),
                  SettingSwitch(
                    value: settings.requireCodeCheck,
                    onChanged: (v) => settings.setRequireCodeCheck(v),
                    title: 'Require code check for new devices',
                    summary: 'Off: accept new devices with one tap',
                    info:
                        'Off (default): first-time sends show a simple Decline / Accept prompt. '
                        'On: both screens also display a 16-digit code to compare before accepting.',
                  ),
                  if (onTrusted != null)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      minTileHeight: IdLayout.minTouchTarget,
                      leading: const Icon(Icons.devices_outlined),
                      title: const Text('Trusted devices'),
                      subtitle: ListenableBuilder(
                        listenable: scope.engine,
                        builder: (context, _) {
                          final count = scope.engine.trustedDevices
                              .where((d) => d.isTrusted)
                              .length;
                          return Text(
                            count == 0
                                ? 'No trusted devices yet'
                                : formatCount(count, 'device'),
                          );
                        },
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: onTrusted,
                    ),
                  if (scope.engine.canHostDirect) ...[
                    const Divider(height: IdSpacing.lg),
                    const FastDirectSetting(),
                  ],
                  ListenableBuilder(
                    listenable: scope.engine,
                    builder: (context, _) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      minTileHeight: IdLayout.minTouchTarget,
                      title: const Text('Save location'),
                      subtitle: Text(scope.engine.receiveLocationNote),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );

        final helpSection = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            sectionHeading('Help & About'),
            SectionCard(
              child: Column(
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    minTileHeight: IdLayout.minTouchTarget,
                    leading: const Icon(Icons.menu_book_outlined),
                    title: const Text('Help & guides'),
                    subtitle: const Text(
                      'Hotspot, permissions, troubleshooting',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const GuidesScreen(),
                      ),
                    ),
                  ),
                  ListTile(
                    key: const Key('settings-version'),
                    contentPadding: EdgeInsets.zero,
                    minTileHeight: IdLayout.minTouchTarget,
                    leading: const Icon(Icons.info_outline),
                    title: const Text('About Isekai Drop'),
                    subtitle: const Text(
                      'Version $kAppVersion · open-source licences',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AboutScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );

        final wideGrid = MediaQuery.sizeOf(context).width >= 1000;
        return PageBody(
          title: 'Settings',
          subtitle: 'Manage this device, transfers, and appearance.',
          children: wideGrid
              ? [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            generalSection,
                            const SizedBox(height: IdSpacing.xs),
                            helpSection,
                          ],
                        ),
                      ),
                      const SizedBox(width: IdSpacing.lg),
                      Expanded(child: transfersSection),
                    ],
                  ),
                ]
              : [generalSection, transfersSection, helpSection],
        );
      },
    );
  }
}
