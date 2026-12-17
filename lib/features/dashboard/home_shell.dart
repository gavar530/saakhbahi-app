import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/glass_card/glass_card.dart';
import '../loans/add_edit_loan_screen.dart';
import '../loans/loan_detail_screen.dart';
import '../persons/people_list_screen.dart';
import '../reminders/reminders_screen.dart';
import '../reports/calendar_view_screen.dart';
import '../reports/reports_screen.dart';
import '../settings/settings_screen.dart';
import 'accounting_providers.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);

    final pages = <Widget>[
      _LiveDashboardView(lowRamMode: prefs.lowRamMode),
      const PeopleListScreen(),
      const AddEditLoanScreen(embeddedInTab: true),
      const RemindersScreen(),
      const SettingsScreen(),
    ];

    return Scaffold(
      body: GradientScaffoldBackground(
        child: SafeArea(child: pages[_tabIndex]),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home_rounded),
            label: l10n.navHome,
          ),
          NavigationDestination(
            icon: const Icon(Icons.people_outline),
            selectedIcon: const Icon(Icons.people_rounded),
            label: l10n.navPeople,
          ),
          NavigationDestination(
            icon: const Icon(Icons.add_box_outlined),
            selectedIcon: const Icon(Icons.add_box_rounded),
            label: l10n.navEntry,
          ),
          NavigationDestination(
            icon: const Icon(Icons.alarm_outlined),
            selectedIcon: const Icon(Icons.alarm_rounded),
            label: l10n.navReminders,
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_outlined),
            selectedIcon: const Icon(Icons.settings_rounded),
            label: l10n.navSettings,
          ),
        ],
      ),
    );
  }
}

class _LiveDashboardView extends ConsumerWidget {
  final bool lowRamMode;

  const _LiveDashboardView({required this.lowRamMode});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final totals = ref.watch(dashboardTotalsProvider);

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.appTitle,
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                Text(
                  l10n.encryptedOfflineBadge,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: SaakhColors.accentTeal),
                ),
              ],
            ),
            Row(
              children: [
                IconButton(
                  tooltip: l10n.calendarViewTitle,
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const CalendarViewScreen()),
                    );
                  },
                  icon: const Icon(Icons.calendar_month_outlined),
                ),
                IconButton(
                  tooltip: l10n.reportsTitle,
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const ReportsScreen()),
                    );
                  },
                  icon: const Icon(Icons.bar_chart_rounded),
                ),
                IconButton(
                  tooltip: l10n.settingsLockNow,
                  onPressed: () => ref.read(appGateProvider.notifier).lockNow(),
                  icon: const Icon(Icons.lock_outline_rounded),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                label: l10n.moneyToReceive,
                amount: totals.totalToReceive.formatInr(),
                color: SaakhColors.receiveGreen,
                icon: Icons.south_west_rounded,
                lowRamMode: lowRamMode,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MetricCard(
                label: l10n.moneyToGive,
                amount: totals.totalToGive.formatInr(),
                color: SaakhColors.giveOrange,
                icon: Icons.north_east_rounded,
                lowRamMode: lowRamMode,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                label: l10n.thisMonthInterestLabel,
                amount: totals.thisMonthInterest.formatInr(),
                color: SaakhColors.accentTeal,
                icon: Icons.trending_up_rounded,
                lowRamMode: lowRamMode,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MetricCard(
                label: l10n.statusOverdue,
                amount: '${totals.overdueCount}',
                color: totals.overdueCount > 0
                    ? SaakhColors.dangerRed
                    : SaakhColors.accentTeal,
                icon: Icons.warning_amber_rounded,
                lowRamMode: lowRamMode,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          l10n.recentTransactionsTitle,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        if (totals.recentLoans.isEmpty)
          GlassCard(
            lowRamMode: lowRamMode,
            child: Text(l10n.emptyLoansTitle, textAlign: TextAlign.center),
          )
        else
          ...totals.recentLoans.map((item) {
            final color = item.isGiven
                ? SaakhColors.receiveGreen
                : SaakhColors.giveOrange;
            return Padding(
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
                  lowRamMode: lowRamMode,
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Icon(
                        item.isGiven
                            ? Icons.south_west_rounded
                            : Icons.north_east_rounded,
                        color: color,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.person?.name ?? '#${item.loan.personId}',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              item.loan.reason ??
                                  DateFormat('dd MMM yyyy')
                                      .format(item.loan.transactionDate),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      Text(
                        item.summary.totalOutstanding.formatInr(),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        const SizedBox(height: 14),
        GlassCard(
          lowRamMode: lowRamMode,
          padding: const EdgeInsets.all(12),
          child: Text(
            l10n.legalDisclaimer,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

class _DueDatesOverviewTab extends ConsumerWidget {
  final bool lowRamMode;

  const _DueDatesOverviewTab({required this.lowRamMode});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final totals = ref.watch(dashboardTotalsProvider);
    final items = [...totals.overdueLoans, ...totals.upcomingLoans];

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
        if (items.isEmpty)
          GlassCard(
            lowRamMode: lowRamMode,
            child: Text(l10n.emptyDueDatesTitle, textAlign: TextAlign.center),
          )
        else
          ...items.map((item) => Padding(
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
                    lowRamMode: lowRamMode,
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

class _MetricCard extends StatelessWidget {
  final String label;
  final String amount;
  final Color color;
  final IconData icon;
  final bool lowRamMode;

  const _MetricCard({
    required this.label,
    required this.amount,
    required this.color,
    required this.icon,
    required this.lowRamMode,
  });

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      lowRamMode: lowRamMode,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            amount,
            style: Theme.of(context)
                .textTheme
                .titleLarge
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
