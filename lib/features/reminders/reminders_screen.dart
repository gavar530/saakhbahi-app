import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../services/notification/notification_service.dart';
import '../../widgets/glass_card/glass_card.dart';
import '../dashboard/accounting_providers.dart';
import '../loans/loan_detail_screen.dart';

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService();
});

class RemindersScreen extends ConsumerStatefulWidget {
  const RemindersScreen({super.key});

  @override
  ConsumerState<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends ConsumerState<RemindersScreen> {
  TimeOfDay _preferredTime = const TimeOfDay(hour: 9, minute: 0);
  NotificationPermissionStatus? _permStatus;
  bool _rescheduling = false;

  @override
  void initState() {
    super.initState();
    _loadState();
  }

  Future<void> _loadState() async {
    final km = ref.read(keyManagerProvider);
    final saved = await km.getReminderTime();
    final perm = await ref.read(notificationServiceProvider).requestPermissions();
    if (!mounted) return;
    setState(() {
      _preferredTime = TimeOfDay(hour: saved.$1, minute: saved.$2);
      _permStatus = perm;
    });
  }

  Future<void> _pickReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _preferredTime,
    );
    if (picked == null) return;
    await ref
        .read(keyManagerProvider)
        .setReminderTime(picked.hour, picked.minute);
    setState(() => _preferredTime = picked);
    await _rescheduleAll();
  }

  Future<void> _rescheduleAll() async {
    setState(() => _rescheduling = true);
    try {
      final service = ref.read(notificationServiceProvider);
      final localeCode = ref.read(appPreferencesProvider).locale.languageCode;
      final loans = ref.read(allLoanSummariesProvider).value ?? const [];
      final now = DateTime.now();

      int count = 0;
      for (final item in loans) {
        await service.cancelRemindersForLoan(item.loan.id);
        if (item.summary.totalOutstanding.isZero || item.loan.dueDate == null) {
          continue;
        }
        final planned = ReminderPlanner.planForLoan(
          loanId: item.loan.id,
          dueDate: item.loan.dueDate!,
          reminderHour: _preferredTime.hour,
          reminderMinute: _preferredTime.minute,
          languageCode: localeCode,
          now: now,
        );
        final scheduled = await service.scheduleReminders(planned);
        count += scheduled.length;
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${AppLocalizations.of(context).remindersScheduledMsg} ($count)',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _rescheduling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final totals = ref.watch(dashboardTotalsProvider);
    final dueItems = [...totals.overdueLoans, ...totals.upcomingLoans];

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          l10n.navReminders,
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 14),
        GlassCard(
          lowRamMode: prefs.lowRamMode,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.access_time, color: SaakhColors.accentTeal),
                title: Text(l10n.reminderTimeLabel),
                subtitle: Text(l10n.reminderScheduleSummary),
                trailing: FilledButton.tonal(
                  onPressed: _pickReminderTime,
                  child: Text(_preferredTime.format(context)),
                ),
              ),
              const Divider(),
              Row(
                children: [
                  Icon(
                    (_permStatus?.notificationsGranted ?? false)
                        ? Icons.notifications_active_outlined
                        : Icons.notifications_off_outlined,
                    color: (_permStatus?.notificationsGranted ?? false)
                        ? SaakhColors.receiveGreen
                        : SaakhColors.giveOrange,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      (_permStatus?.notificationsGranted ?? false)
                          ? l10n.notificationPermissionOk
                          : l10n.notificationPermissionMissing,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  if (!(_permStatus?.exactAlarmGranted ?? true))
                    TextButton(
                      onPressed: () async {
                        await ref
                            .read(notificationServiceProvider)
                            .requestExactAlarmPermission();
                        await _loadState();
                      },
                      child: Text(l10n.exactAlarmBtn),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                onPressed: _rescheduling ? null : _rescheduleAll,
                icon: const Icon(Icons.sync_rounded),
                label: Text(l10n.rescheduleAllBtn),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GlassCard(
          lowRamMode: prefs.lowRamMode,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: ExpansionTile(
            tilePadding: EdgeInsets.zero,
            leading: const Icon(Icons.battery_saver_outlined,
                color: SaakhColors.giveOrange),
            title: Text(
              l10n.batteryGuideTitle,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.batteryGuideBody,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () => ref
                          .read(notificationServiceProvider)
                          .openBatteryOptimizationSettings(),
                      icon: const Icon(Icons.settings_outlined),
                      label: Text(l10n.openBatterySettingsBtn),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (dueItems.isEmpty)
          GlassCard(
            lowRamMode: prefs.lowRamMode,
            child: Text(l10n.emptyDueDatesTitle, textAlign: TextAlign.center),
          )
        else
          ...dueItems.map((item) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => LoanDetailScreen(loanId: item.loan.id),
                      ),
                    );
                  },
                  child: GlassCard(
                    lowRamMode: prefs.lowRamMode,
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Icon(
                          Icons.event_note_outlined,
                          color: item.summary.status.dbValue == 'overdue'
                              ? SaakhColors.dangerRed
                              : SaakhColors.accentTeal,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.person?.name ?? '#${item.loan.personId}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
                              if (item.loan.dueDate != null)
                                Text(
                                  DateFormat('dd MMM yyyy')
                                      .format(item.loan.dueDate!),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                            ],
                          ),
                        ),
                        Text(
                          item.summary.totalOutstanding.formatInr(),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              )),
      ],
    );
  }
}
