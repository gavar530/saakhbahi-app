import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/security/app_providers.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/glass_card/glass_card.dart';
import '../connect/connect_qr_screen.dart';
import 'backup_screen.dart';
import 'recycle_bin_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final notifier = ref.read(appPreferencesProvider.notifier);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          l10n.settingsTitle,
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        GlassCard(
          lowRamMode: prefs.lowRamMode,
          child: Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.language),
                title: Text(l10n.settingsLanguage),
                trailing: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'hi', label: Text('हिन्दी')),
                    ButtonSegment(value: 'en', label: Text('EN')),
                  ],
                  selected: {prefs.locale.languageCode},
                  onSelectionChanged: (set) =>
                      notifier.setLocale(Locale(set.first)),
                ),
              ),
              const Divider(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.brightness_6_outlined),
                title: Text(l10n.settingsTheme),
                trailing: SegmentedButton<ThemeMode>(
                  segments: [
                    ButtonSegment(
                      value: ThemeMode.dark,
                      label: Text(l10n.themeDark),
                    ),
                    ButtonSegment(
                      value: ThemeMode.light,
                      label: Text(l10n.themeLight),
                    ),
                  ],
                  selected: {prefs.themeMode},
                  onSelectionChanged: (set) => notifier.setThemeMode(set.first),
                ),
              ),
              const Divider(),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.speed_outlined),
                title: Text(l10n.settingsLowRam),
                subtitle: Text(l10n.settingsLowRamSubtitle),
                value: prefs.lowRamMode,
                onChanged: notifier.setLowRamMode,
              ),
              const Divider(),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.screenshot_monitor_outlined),
                title: Text(l10n.blockScreenshotsLabel),
                value: prefs.screenshotBlocked,
                onChanged: notifier.setScreenshotBlocked,
              ),
              const Divider(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.qr_code_2_rounded),
                title: Text(l10n.connectQrTitle),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const ConnectQrScreen()),
                  );
                },
              ),
              const Divider(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.backup_outlined),
                title: Text(l10n.backupScreenTitle),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const BackupScreen()),
                  );
                },
              ),
              const Divider(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.delete_sweep_outlined),
                title: Text(l10n.recycleBinTitle),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const RecycleBinScreen(),
                    ),
                  );
                },
              ),
              const Divider(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.lock_outline),
                title: Text(l10n.settingsLockNow),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => ref.read(appGateProvider.notifier).lockNow(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        GlassCard(
          lowRamMode: prefs.lowRamMode,
          child: Text(
            l10n.legalDisclaimer,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}
