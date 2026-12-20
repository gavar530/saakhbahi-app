import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/money/money.dart';
import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../services/share/message_composer_service.dart';
import '../../widgets/glass_card/glass_card.dart';
import '../dashboard/accounting_providers.dart';
import '../dashboard/loan_ext.dart';
import '../loans/loan_detail_screen.dart';
// Adjust this path to where your composer screen lives:
import '../messages/message_composer_screen.dart';

class CalendarViewScreen extends ConsumerStatefulWidget {
  const CalendarViewScreen({super.key});

  @override
  ConsumerState<CalendarViewScreen> createState() => _CalendarViewScreenState();
}

class _CalendarViewScreenState extends ConsumerState<CalendarViewScreen> {
  DateTime _visibleMonth = DateTime(DateTime.now().year, DateTime.now().month);
  int _selectedDay = DateTime.now().day;

  void _shift(int delta) => setState(() {
        _visibleMonth =
            DateTime(_visibleMonth.year, _visibleMonth.month + delta);
        _selectedDay = 1;
      });

  void _goToday() {
    final n = DateTime.now();
    setState(() {
      _visibleMonth = DateTime(n.year, n.month);
      _selectedDay = n.day;
    });
  }

  String _monthLabel(String lang) {
    try {
      return DateFormat('MMMM yyyy', lang).format(_visibleMonth);
    } catch (_) {
      return DateFormat('MMMM yyyy').format(_visibleMonth);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final lang = prefs.locale.languageCode;
    final hi = lang == 'hi';
    String t(String h, String e) => hi ? h : e;
    final allLoans = ref.watch(allLoanSummariesProvider).value ?? const [];

    final daysInMonth =
        DateTime(_visibleMonth.year, _visibleMonth.month + 1, 0).day;
    final firstWeekday =
        DateTime(_visibleMonth.year, _visibleMonth.month, 1).weekday; // 1=Mon
    final now = DateTime.now();

    final eventsByDay = <int, List<LoanWithSummary>>{};
    int receive = 0, give = 0, pending = 0;
    for (final item in allLoans) {
      final due = item.loan.dueDate;
      if (due != null &&
          due.year == _visibleMonth.year &&
          due.month == _visibleMonth.month) {
        eventsByDay.putIfAbsent(due.day, () => []).add(item);
        if (!item.isSettled) {
          pending++;
          final o = item.summary.totalOutstanding.paise;
          item.isGiven ? receive += o : give += o;
        }
      }
    }
    final totalOverdue = allLoans.where((e) => e.isOverdue).length;
    final selectedItems = eventsByDay[_selectedDay] ?? const <LoanWithSummary>[];
    final weekdays = hi
        ? ['सो', 'मं', 'बु', 'गु', 'शु', 'श', 'र']
        : ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.calendarViewTitle),
        actions: [
          IconButton(
            tooltip: t('आज', 'Today'),
            icon: const Icon(Icons.today_outlined),
            onPressed: _goToday,
          ),
        ],
      ),
      body: GradientScaffoldBackground(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (totalOverdue > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  '⚠ ${t("कुल लेट एंट्री", "Total overdue entries")}: $totalOverdue',
                  style: const TextStyle(
                      color: Colors.redAccent, fontWeight: FontWeight.bold),
                ),
              ),
            GestureDetector(
              onHorizontalDragEnd: (d) {
                final v = d.primaryVelocity ?? 0;
                if (v > 300) _shift(-1);
                if (v < -300) _shift(1);
              },
              child: GlassCard(
                lowRamMode: prefs.lowRamMode,
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                            icon: const Icon(Icons.chevron_left),
                            onPressed: () => _shift(-1)),
                        Text(
                          _monthLabel(lang),
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        IconButton(
                            icon: const Icon(Icons.chevron_right),
                            onPressed: () => _shift(1)),
                      ],
                    ),
                    Row(
                      children: [
                        for (final w in weekdays)
                          Expanded(
                            child: Center(
                              child: Text(w,
                                  style: Theme.of(context).textTheme.bodySmall),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 7,
                        mainAxisSpacing: 6,
                        crossAxisSpacing: 6,
                      ),
                      itemCount: (firstWeekday - 1) + daysInMonth,
                      itemBuilder: (context, idx) {
                        if (idx < firstWeekday - 1) {
                          return const SizedBox.shrink();
                        }
                        final day = idx - (firstWeekday - 1) + 1;
                        final list = eventsByDay[day] ?? const [];
                        final hasPending = list.any((e) => !e.isSettled);
                        final hasOver = list.any((e) => e.isOverdue);
                        final selected = day == _selectedDay;
                        final isToday = day == now.day &&
                            _visibleMonth.month == now.month &&
                            _visibleMonth.year == now.year;
                        final dotColor = hasOver
                            ? Colors.redAccent
                            : (hasPending
                                ? SaakhColors.giveOrange
                                : SaakhColors.receiveGreen);

                        return InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => setState(() => _selectedDay = day),
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              border: isToday && !selected
                                  ? Border.all(
                                      color: SaakhColors.accentTeal, width: 1.5)
                                  : null,
                              color: selected
                                  ? SaakhColors.accentTeal
                                  : (hasOver
                                      ? Colors.redAccent.withValues(alpha: 0.22)
                                      : (hasPending
                                          ? SaakhColors.giveOrange
                                              .withValues(alpha: 0.25)
                                          : Colors.transparent)),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '$day',
                                  style: TextStyle(
                                    fontWeight:
                                        selected || list.isNotEmpty || isToday
                                            ? FontWeight.bold
                                            : FontWeight.normal,
                                    color:
                                        selected ? SaakhColors.darkBgStart : null,
                                  ),
                                ),
                                if (list.isNotEmpty)
                                  Container(
                                    width: 5,
                                    height: 5,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: selected
                                          ? SaakhColors.darkBgStart
                                          : dotColor,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            GlassCard(
              lowRamMode: prefs.lowRamMode,
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _Stat(t('इस माह बाकी', 'Due this month'), '$pending', null),
                  _Stat(t('लेना', 'Receive'), Money(receive).formatInr(),
                      SaakhColors.receiveGreen),
                  _Stat(t('देना', 'Give'), Money(give).formatInr(),
                      SaakhColors.giveOrange),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (selectedItems.isEmpty)
              GlassCard(
                lowRamMode: prefs.lowRamMode,
                child: Text(l10n.emptyDueDatesTitle, textAlign: TextAlign.center),
              )
            else
              ...selectedItems.map((item) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => LoanDetailScreen(loanId: item.loan.id),
                        ),
                      ),
                      child: GlassCard(
                        lowRamMode: prefs.lowRamMode,
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(item.partyName,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold)),
                                  if ((item.loan.reason ?? '').isNotEmpty)
                                    Text(item.loan.reason!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style:
                                            Theme.of(context).textTheme.bodySmall),
                                  Text(
                                    item.isOverdue
                                        ? '${t("लेट", "Overdue")}: ${item.daysOverdue} ${t("दिन", "days")}'
                                        : (item.isSettled
                                            ? t('चुकता ✔', 'Settled ✔')
                                            : t('बाकी', 'Pending')),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: item.isOverdue
                                          ? Colors.redAccent
                                          : null,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              item.summary.totalOutstanding.formatInr(),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: item.isGiven
                                    ? SaakhColors.receiveGreen
                                    : SaakhColors.giveOrange,
                              ),
                            ),
                            if (!item.isSettled)
                              IconButton(
                                tooltip: t('रिमाइंडर भेजें', 'Send reminder'),
                                icon: const Icon(Icons.send_outlined),
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => MessageComposerScreen(
                                      loanWithSummary: item,
                                      initialTemplate:
                                          MessageTemplateType.dueReminder,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  )),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  const _Stat(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Text(label, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 2),
          Text(value,
              style: TextStyle(fontWeight: FontWeight.bold, color: color)),
        ],
      );
}
