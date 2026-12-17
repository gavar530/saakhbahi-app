import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/glass_card/glass_card.dart';
import '../dashboard/accounting_providers.dart';
import '../loans/loan_detail_screen.dart';

class CalendarViewScreen extends ConsumerStatefulWidget {
  const CalendarViewScreen({super.key});

  @override
  ConsumerState<CalendarViewScreen> createState() => _CalendarViewScreenState();
}

class _CalendarViewScreenState extends ConsumerState<CalendarViewScreen> {
  DateTime _visibleMonth = DateTime(DateTime.now().year, DateTime.now().month);
  int _selectedDay = DateTime.now().day;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final allLoans = ref.watch(allLoanSummariesProvider).value ?? const [];

    final daysInMonth =
        DateTime(_visibleMonth.year, _visibleMonth.month + 1, 0).day;
    final firstWeekday =
        DateTime(_visibleMonth.year, _visibleMonth.month, 1).weekday; // 1=Mon

    // Map day -> loans due or created on that day in visible month
    final eventsByDay = <int, List<LoanWithSummary>>{};
    for (final item in allLoans) {
      final due = item.loan.dueDate;
      if (due != null &&
          due.year == _visibleMonth.year &&
          due.month == _visibleMonth.month) {
        eventsByDay.putIfAbsent(due.day, () => []).add(item);
      }
    }

    final selectedItems = eventsByDay[_selectedDay] ?? const <LoanWithSummary>[];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.calendarViewTitle)),
      body: GradientScaffoldBackground(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            GlassCard(
              lowRamMode: prefs.lowRamMode,
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.chevron_left),
                        onPressed: () {
                          setState(() {
                            _visibleMonth = DateTime(
                              _visibleMonth.year,
                              _visibleMonth.month - 1,
                            );
                            _selectedDay = 1;
                          });
                        },
                      ),
                      Text(
                        DateFormat('MMMM yyyy').format(_visibleMonth),
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_right),
                        onPressed: () {
                          setState(() {
                            _visibleMonth = DateTime(
                              _visibleMonth.year,
                              _visibleMonth.month + 1,
                            );
                            _selectedDay = 1;
                          });
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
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
                      final hasEvents = eventsByDay.containsKey(day);
                      final selected = day == _selectedDay;

                      return InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => setState(() => _selectedDay = day),
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            color: selected
                                ? SaakhColors.accentTeal
                                : (hasEvents
                                    ? SaakhColors.giveOrange.withValues(alpha: 0.25)
                                    : Colors.transparent),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '$day',
                                style: TextStyle(
                                  fontWeight: selected || hasEvents
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                  color: selected ? SaakhColors.darkBgStart : null,
                                ),
                              ),
                              if (hasEvents)
                                Container(
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: selected
                                        ? SaakhColors.darkBgStart
                                        : SaakhColors.giveOrange,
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
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                item.person?.name ?? '#${item.loan.personId}',
                                style: const TextStyle(fontWeight: FontWeight.bold),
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
