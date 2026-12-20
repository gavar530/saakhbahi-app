import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/security/app_providers.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/glass_card/glass_card.dart';
import '../app_share/app_share_and_devices_screen.dart';
import '../cloud_backup/cloud_backup_hub_screen.dart';
import '../connect/connect_qr_screen.dart';
import '../contacts/encrypted_contacts_picker_screen.dart';
import '../self_profile/ui/self_profile_screen.dart';
import 'backup_screen.dart';
import 'recycle_bin_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const _releaseUrl =
      'https://github.com/gavar530/saakhbahi-app/releases/latest';

  void _open(BuildContext context, Widget page) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => page));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final n = ref.read(appPreferencesProvider.notifier);
    final low = prefs.lowRamMode;
    final hi = prefs.locale.languageCode == 'hi';
    String t(String h, String e) => hi ? h : e;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      children: [
        Text(
          l10n.settingsTitle,
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        _Section(
          title: t('दिखावट', 'Appearance'),
          lowRam: low,
          children: [
            _SegTile<String>(
              icon: Icons.language,
              title: l10n.settingsLanguage,
              segments: const [
                ButtonSegment(value: 'hi', label: Text('हिन्दी')),
                ButtonSegment(value: 'en', label: Text('English')),
              ],
              selected: prefs.locale.languageCode,
              onChanged: (v) => n.setLocale(Locale(v)),
            ),
            _SegTile<ThemeMode>(
              icon: Icons.brightness_6_outlined,
              title: l10n.settingsTheme,
              segments: [
                ButtonSegment(
                    value: ThemeMode.dark, label: Text(l10n.themeDark)),
                ButtonSegment(
                    value: ThemeMode.light, label: Text(l10n.themeLight)),
              ],
              selected: prefs.themeMode,
              onChanged: n.setThemeMode,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.speed_outlined),
              title: Text(l10n.settingsLowRam),
              subtitle: Text(l10n.settingsLowRamSubtitle),
              value: low,
              onChanged: n.setLowRamMode,
            ),
          ],
        ),
        _Section(
          title: t('सुरक्षा', 'Security'),
          lowRam: low,
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.screenshot_monitor_outlined),
              title: Text(l10n.blockScreenshotsLabel),
              value: prefs.screenshotBlocked,
              onChanged: n.setScreenshotBlocked,
            ),
            _NavTile(
              icon: Icons.lock_outline,
              title: l10n.settingsLockNow,
              onTap: () => ref.read(appGateProvider.notifier).lockNow(),
            ),
          ],
        ),
        _Section(
          title: t('मेरा डेटा', 'My data'),
          lowRam: low,
          children: [
            _NavTile(
              icon: Icons.person_outline,
              title: t('मेरी प्रोफ़ाइल', 'My Profile Vault'),
              onTap: () => _open(context, const SelfProfileScreen()),
            ),
            _NavTile(
              icon: Icons.contacts_outlined,
              title: t('सुरक्षित कॉन्टैक्ट्स', 'Encrypted Contacts'),
              onTap: () =>
                  _open(context, const EncryptedContactsPickerScreen()),
            ),
            _NavTile(
              icon: Icons.delete_sweep_outlined,
              title: l10n.recycleBinTitle,
              onTap: () => _open(context, const RecycleBinScreen()),
            ),
          ],
        ),
        _Section(
          title: t('बैकअप और कनेक्शन', 'Backup & connections'),
          lowRam: low,
          children: [
            _NavTile(
              icon: Icons.backup_outlined,
              title: l10n.backupScreenTitle,
              onTap: () => _open(context, const BackupScreen()),
            ),
            _NavTile(
              icon: Icons.cloud_upload_outlined,
              title: t('क्लाउड बैकअप', 'Cloud Backup Hub'),
              onTap: () => _open(context, const CloudBackupHubScreen()),
            ),
            _NavTile(
              icon: Icons.qr_code_2_rounded,
              title: l10n.connectQrTitle,
              onTap: () => _open(context, const ConnectQrScreen()),
            ),
            _NavTile(
              icon: Icons.share_outlined,
              title: t('ऐप और डिवाइस शेयर करें', 'Share App & Devices'),
              onTap: () => _open(
                context,
                AppShareAndDevicesScreen(githubReleaseUrl: _releaseUrl),
              ),
            ),
          ],
        ),
        GlassCard(
          lowRamMode: low,
          child: Text(
            l10n.legalDisclaimer,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.lowRam,
    required this.children,
  });

  final String title;
  final bool lowRam;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              title,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          GlassCard(
            lowRamMode: lowRam,
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) const Divider(),
                  children[i],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon),
        title: Text(title),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      );
}

/// Title on top, segmented button below: no overflow on small phones.
class _SegTile<T> extends StatelessWidget {
  const _SegTile({
    required this.icon,
    required this.title,
    required this.segments,
    required this.selected,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final List<ButtonSegment<T>> segments;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(icon),
            title: Text(title),
          ),
          SegmentedButton<T>(
            segments: segments,
            selected: {selected},
            showSelectedIcon: false,
            onSelectionChanged: (s) => onChanged(s.first),
          ),
          const SizedBox(height: 4),
        ],
      );
}
