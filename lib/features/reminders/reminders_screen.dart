import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/ui_helpers.dart';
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

  // ───────────────────────── helpers ─────────────────────────

  bool get _notificationsOk => _permStatus?.notificationsGranted ?? false;

  void _toast(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? SaakhColors.dangerRed : null,
        content: Text(message),
      ));
  }

  int _cmpDue(DateTime? a, DateTime? b) {
    if (a == null && b == null) return 0;
    if (a == null) return 1;
    if (b == null) return -1;
    return a.compareTo(b);
  }

  Future<void> _loadState() async {
    try {
      final km = ref.read(keyManagerProvider);
      final saved = await km.getReminderTime();
      final perm =
          await ref.read(notificationServiceProvider).requestPermissions();
      if (!mounted) return;
      setState(() {
        _preferredTime = TimeOfDay(hour: saved.$1, minute: saved.$2);
        _permStatus = perm;
      });
    } catch (_) {
      _toast(
        context.tr('Could not read reminder settings.',
            'रिमाइंडर सेटिंग पढ़ी नहीं जा सकी।'),
        error: true,
      );
    }
  }

  Future<void> _pickReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _preferredTime,
      helpText: context.tr('Daily reminder time', 'रोज़ के रिमाइंडर का समय'),
    );
    if (picked == null || !mounted) return;

    try {
      await ref
          .read(keyManagerProvider)
          .setReminderTime(picked.hour, picked.minute);
    } catch (_) {
      _toast(
        context.tr('Could not save the time.', 'समय सेव नहीं हो सका।'),
        error: true,
      );
      return;
    }
    if (!mounted) return;
    setState(() => _preferredTime = picked);
    await _rescheduleAll();
  }

  Future<void> _rescheduleAll() async {
    if (_rescheduling) return;

    // Without notification permission nothing would ever fire.
    if (!_notificationsOk) {
      await _loadState(); // asks again if the system still allows it
      if (!mounted) return;
      if (!_notificationsOk) {
        _toast(
          context.tr(
            'Allow notifications in phone settings to get reminders.',
            'रिमाइंडर पाने के लिए फ़ोन सेटिंग में नोटिफ़िकेशन की अनुमति दें।',
          ),
          error: true,
        );
        return;
      }
    }

    final loans = ref.read(allLoanSummariesProvider).value;
    if (loans == null) {
      _toast(context.tr('Loans are still loading. Try again in a moment.',
          'उधार लोड हो रहे हैं। थोड़ी देर बाद फिर कोशिश करें।'));
      return;
    }

    setState(() => _rescheduling = true);
    try {
      final service = ref.read(notificationServiceProvider);
      final localeCode = ref.read(appPreferencesProvider).locale.languageCode;
      final now = DateTime.now();

      var count = 0;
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

      HapticFeedback.lightImpact();
      _toast('${AppLocalizations.of(context).remindersScheduledMsg} ($count)');
    } catch (e) {
      _toast(
        '${context.tr('Could not schedule reminders', 'रिमाइंडर शेड्यूल नहीं हो सके')}: $e',
        error: true,
      );
    } finally {
      if (mounted) setState(() => _rescheduling = false);
    }
  }

  /// Polite, ready-to-paste message for WhatsApp / SMS (no extra package).
  Future<void> _copyReminderMessage({
    required String? name,
    required int amountPaise,
    required DateTime? due,
  }) async {
    final amount = formatPaiseInr(amountPaise);
    final dueText = due == null ? null : DateFormat('dd MMM yyyy').format(due);
    final who = (name == null || name.isEmpty) ? '' : ' $name';

    final message = context.isHindi
        ? 'नमस्ते$who जी, आपके $amount बकाया हैं'
            '${dueText != null ? ' (देय तिथि: $dueText)' : ''}। '
            'कृपया सुविधानुसार भुगतान कर दें। धन्यवाद 🙏'
        : 'Hello$who, a gentle reminder that $amount is pending'
            '${dueText != null ? ' (due $dueText)' : ''}. '
            'Kindly pay when convenient. Thank you 🙏';

    await Clipboard.setData(ClipboardData(text: message));
    HapticFeedback.selectionClick();
    _toast(context.tr('Message copied. Paste it in WhatsApp or SMS.',
        'मैसेज कॉपी हो गया। WhatsApp या SMS में पेस्ट करें।'));
  }

  // ───────────────────────── UI pieces ─────────────────────────

  Widget _statCard(
    BuildContext context, {
    required bool lowRam,
    required IconData icon,
    required Color color,
    required String label,
    required int count,
    required int paise,
  }) {
    return GlassCard(
      lowRamMode: lowRam,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            formatPaiseInr(paise),
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: count > 0 ? color : null,
                ),
          ),
          const SizedBox(height: 2),
          Text(
            context.tr('$count loan${count == 1 ? '' : 's'}', '$count उधार'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String text, Color color) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 10),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 18,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            text,
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Widget _dueTile(
    BuildContext context, {
    required bool lowRam,
    required int loanId,
    required String? personName,
    required DateTime? due,
    required int amountPaise,
    required bool overdue,
  }) {
    final color = overdue ? SaakhColors.dangerRed : SaakhColors.accentTeal;
    String? whenText;
    if (due != null) {
      final d = daysFromToday(due);
      if (d < 0) {
        whenText = context.tr('${-d} days overdue', '${-d} दिन से बकाया');
      } else if (d == 0) {
        whenText = context.tr('Due today', 'आज देय');
      } else if (d == 1) {
        whenText = context.tr('Due tomorrow', 'कल देय');
      } else {
        whenText = context.tr('Due in $d days', '$d दिन में देय');
      }
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => LoanDetailScreen(loanId: loanId),
            ),
          );
        },
        child: GlassCard(
          lowRamMode: lowRam,
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
          child: Row(
            children: [
              Icon(Icons.event_note_outlined, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      personName ?? '#$loanId',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (due != null)
                      Text(
                        '${DateFormat('dd MMM yyyy').format(due)}'
                        '${whenText != null ? '  •  $whenText' : ''}',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: overdue ? color : null),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                formatPaiseInr(amountPaise),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              IconButton(
                tooltip: context.tr(
                    'Copy reminder message', 'रिमाइंडर मैसेज कॉपी करें'),
                icon: const Icon(Icons.content_copy_rounded, size: 20),
                onPressed: () => _copyReminderMessage(
                  name: personName,
                  amountPaise: amountPaise,
                  due: due,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final lowRam = prefs.lowRamMode;
    final totals = ref.watch(dashboardTotalsProvider);

    final overdue = [...totals.overdueLoans]
      ..sort((a, b) => _cmpDue(a.loan.dueDate, b.loan.dueDate));
    final upcoming = [...totals.upcomingLoans]
      ..sort((a, b) => _cmpDue(a.loan.dueDate, b.loan.dueDate));

    final overduePaise = overdue.fold<int>(
        0, (sum, e) => sum + e.summary.totalOutstanding.paise);
    final upcomingPaise = upcoming.fold<int>(
        0, (sum, e) => sum + e.summary.totalOutstanding.paise);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
      children: [
        Text(
          l10n.navReminders,
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 14),

        // ── summary ──
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _statCard(
                context,
                lowRam: lowRam,
                icon: Icons.warning_amber_rounded,
                color: SaakhColors.dangerRed,
                label: context.tr('Overdue', 'बकाया (देर)'),
                count: overdue.length,
                paise: overduePaise,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _statCard(
                context,
                lowRam: lowRam,
                icon: Icons.schedule_rounded,
                color: SaakhColors.accentTeal,
                label: context.tr('Upcoming', 'आने वाले'),
                count: upcoming.length,
                paise: upcomingPaise,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // ── settings ──
        GlassCard(
          lowRamMode: lowRam,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.access_time,
                    color: SaakhColors.accentTeal),
                title: Text(l10n.reminderTimeLabel),
                subtitle: Text(l10n.reminderScheduleSummary),
                trailing: FilledButton.tonal(
                  onPressed: _rescheduling ? null : _pickReminderTime,
                  child: Text(_preferredTime.format(context)),
                ),
              ),
              const Divider(),
              if (_permStatus == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: LinearProgressIndicator(minHeight: 2),
                )
              else
                Row(
                  children: [
                    Icon(
                      _notificationsOk
                          ? Icons.notifications_active_outlined
                          : Icons.notifications_off_outlined,
                      color: _notificationsOk
                          ? SaakhColors.receiveGreen
                          : SaakhColors.giveOrange,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _notificationsOk
                            ? l10n.notificationPermissionOk
                            : l10n.notificationPermissionMissing,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    if (!(_permStatus?.exactAlarmGranted ?? true))
                      TextButton(
                        onPressed: () async {
                          try {
                            await ref
                                .read(notificationServiceProvider)
                                .requestExactAlarmPermission();
                          } catch (_) {}
                          await _loadState();
                        },
                        child: Text(l10n.exactAlarmBtn),
                      ),
                  ],
                ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _rescheduling ? null : _rescheduleAll,
                icon: _rescheduling
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.sync_rounded),
                label: Text(l10n.rescheduleAllBtn),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // ── battery guide ──
        GlassCard(
          lowRamMode: lowRam,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: ExpansionTile(
            tilePadding: EdgeInsets.zero,
            shape: const Border(),
            collapsedShape: const Border(),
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
                      onPressed: () async {
                        try {
                          await ref
                              .read(notificationServiceProvider)
                              .openBatteryOptimizationSettings();
                        } catch (_) {
                          _toast(
                            context.tr('Could not open settings.',
                                'सेटिंग खुल नहीं सकी।'),
                            error: true,
                          );
                        }
                      },
                      icon: const Icon(Icons.settings_outlined),
                      label: Text(l10n.openBatterySettingsBtn),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // ── due lists ──
        if (overdue.isEmpty && upcoming.isEmpty)
          GlassCard(
            lowRamMode: lowRam,
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            child: Column(
              children: [
                const Icon(Icons.event_available_outlined,
                    size: 40, color: SaakhColors.receiveGreen),
                const SizedBox(height: 10),
                Text(l10n.emptyDueDatesTitle, textAlign: TextAlign.center),
              ],
            ),
          ),
        if (overdue.isNotEmpty) ...[
          _sectionTitle(
            context,
            context.tr('Overdue', 'देर हो चुकी'),
            SaakhColors.dangerRed,
          ),
          ...overdue.map((item) => _dueTile(
                context,
                lowRam: lowRam,
                loanId: item.loan.id,
                personName: item.person?.name,
                due: item.loan.dueDate,
                amountPaise: item.summary.totalOutstanding.paise,
                overdue: true,
              )),
        ],
        if (upcoming.isNotEmpty) ...[
          _sectionTitle(
            context,
            context.tr('Upcoming', 'आने वाली'),
            SaakhColors.accentTeal,
          ),
          ...upcoming.map((item) => _dueTile(
                context,
                lowRam: lowRam,
                loanId: item.loan.id,
                personName: item.person?.name,
                due: item.loan.dueDate,
                amountPaise: item.summary.totalOutstanding.paise,
                overdue: false,
              )),
        ],
      ],
    );
  }
}
