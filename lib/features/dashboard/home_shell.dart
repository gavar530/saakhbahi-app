import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/money/money.dart';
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

// ───────────────────────── Modern palette ─────────────────────────
// Semantic colors (receive / give / danger / teal) still come from SaakhColors
// so the rest of the app stays consistent. These are the extra "2026" accents.
class _Ui {
  static const Color blue = Color(0xFF3B82F6);
  static const Color violet = Color(0xFF8B5CF6);
  static const Color pink = Color(0xFFEC4899);
  static const Color amber = Color(0xFFF59E0B);
  static const List<Color> aurora = [
    Color(0xFF0F766E),
    Color(0xFF2563EB),
    Color(0xFF7C3AED),
  ];
}

/// Small bilingual helper for the NEW strings in this file (so no ARB changes
/// are required). Move these into your .arb files whenever you like.
class _T {
  _T(BuildContext context)
      : _hi = Localizations.localeOf(context).languageCode == 'hi';

  final bool _hi;

  String get goodMorning => _hi ? 'सुप्रभात' : 'Good morning';
  String get goodAfternoon => _hi ? 'शुभ दोपहर' : 'Good afternoon';
  String get goodEvening => _hi ? 'शुभ संध्या' : 'Good evening';
  String get netBalance => _hi ? 'कुल शेष' : 'Net balance';
  String get dueSoon => _hi ? 'जल्द देय' : 'Due soon';
  String get seeAll => _hi ? 'सब देखें' : 'See all';
  String get hideAmounts => _hi ? 'राशि छिपाएँ' : 'Hide amounts';
  String get showAmounts => _hi ? 'राशि दिखाएँ' : 'Show amounts';

  String greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return goodMorning;
    if (h < 17) return goodAfternoon;
    return goodEvening;
  }
}

void _push(BuildContext context, Widget page) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
}

// ───────────────────────── Shell ─────────────────────────

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell>
    with SingleTickerProviderStateMixin {
  static const int _entryIndex = 2;

  int _tabIndex = 0;

  /// Tabs are built lazily (first visit) and then kept alive, so scroll
  /// position and half-filled forms are NOT lost when switching tabs.
  final Set<int> _visited = <int>{0};

  late final AnimationController _tabFade;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _tabFade = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      value: 1.0,
    );
    _fade = _tabFade.drive(CurveTween(curve: Curves.easeOut));
  }

  @override
  void dispose() {
    _tabFade.dispose();
    super.dispose();
  }

  void _go(int index) {
    if (index == _tabIndex) return;
    HapticFeedback.selectionClick();
    setState(() {
      _tabIndex = index;
      _visited.add(index);
    });
    if (!ref.read(appPreferencesProvider).lowRamMode) {
      _tabFade.forward(from: 0.35);
    }
  }

  Widget _buildPage(int index, bool lowRamMode) {
    switch (index) {
      case 0:
        return _LiveDashboardView(lowRamMode: lowRamMode, onGoTab: _go);
      case 1:
        return const PeopleListScreen();
      case 2:
        return const AddEditLoanScreen(embeddedInTab: true);
      case 3:
        return const RemindersScreen();
      default:
        return const SettingsScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final overdue = ref.watch(
      dashboardTotalsProvider.select((t) => t.overdueCount),
    );

    final items = <_NavItem>[
      _NavItem(
        icon: Icons.home_outlined,
        selectedIcon: Icons.home_rounded,
        label: l10n.navHome,
      ),
      _NavItem(
        icon: Icons.people_outline,
        selectedIcon: Icons.people_rounded,
        label: l10n.navPeople,
      ),
      _NavItem(
        icon: Icons.add_rounded,
        selectedIcon: Icons.add_rounded,
        label: l10n.navEntry,
      ),
      _NavItem(
        icon: Icons.alarm_outlined,
        selectedIcon: Icons.alarm_rounded,
        label: l10n.navReminders,
        badge: overdue,
      ),
      _NavItem(
        icon: Icons.settings_outlined,
        selectedIcon: Icons.settings_rounded,
        label: l10n.navSettings,
      ),
    ];

    // Android back: from any other tab go to Home first, then exit.
    return PopScope(
      canPop: _tabIndex == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _go(0);
      },
      child: GradientScaffoldBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            bottom: false,
            child: FadeTransition(
              opacity: _fade,
              child: Stack(
                children: List<Widget>.generate(items.length, (i) {
                  return Offstage(
                    offstage: i != _tabIndex,
                    child: TickerMode(
                      enabled: i == _tabIndex,
                      child: _visited.contains(i)
                          ? _buildPage(i, prefs.lowRamMode)
                          : const SizedBox.shrink(),
                    ),
                  );
                }),
              ),
            ),
          ),
          bottomNavigationBar: _FloatingNavBar(
            items: items,
            index: _tabIndex,
            centerIndex: _entryIndex,
            lowRamMode: prefs.lowRamMode,
            onChanged: _go,
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── Floating glass navigation ─────────────────────────

class _NavItem {
  const _NavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    this.badge = 0,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final int badge;
}

class _FloatingNavBar extends StatelessWidget {
  const _FloatingNavBar({
    required this.items,
    required this.index,
    required this.centerIndex,
    required this.lowRamMode,
    required this.onChanged,
  });

  final List<_NavItem> items;
  final int index;
  final int centerIndex;
  final bool lowRamMode;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(32);

    Widget bar = Container(
      height: 72,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: cs.surface.withAlpha(lowRamMode ? 242 : 168),
        borderRadius: radius,
        border: Border.all(color: cs.onSurface.withAlpha(26)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (var i = 0; i < items.length; i++)
            if (i == centerIndex)
              _CenterNavButton(
                label: items[i].label,
                selected: i == index,
                lowRamMode: lowRamMode,
                onTap: () => onChanged(i),
              )
            else
              _NavButton(
                item: items[i],
                selected: i == index,
                onTap: () => onChanged(i),
              ),
        ],
      ),
    );

    if (!lowRamMode) {
      bar = ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: bar,
        ),
      );
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: lowRamMode
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withAlpha(46),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
          ),
          child: bar,
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _NavItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accent = SaakhColors.accentTeal;

    Widget icon = Icon(
      selected ? item.selectedIcon : item.icon,
      size: 24,
      color: selected ? accent : cs.onSurface.withAlpha(165),
    );
    if (item.badge > 0) {
      icon = Badge(
        backgroundColor: SaakhColors.dangerRed,
        label: Text(item.badge > 99 ? '99+' : '${item.badge}'),
        child: icon,
      );
    }

    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          padding: EdgeInsets.symmetric(horizontal: selected ? 12 : 4),
          decoration: BoxDecoration(
            color: selected ? accent.withAlpha(36) : Colors.transparent,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              icon,
              AnimatedSize(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                child: selected
                    ? Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 56),
                          child: Text(
                            item.label,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CenterNavButton extends StatelessWidget {
  const _CenterNavButton({
    required this.label,
    required this.selected,
    required this.lowRamMode,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool lowRamMode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = SaakhColors.accentTeal;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedScale(
          scale: selected ? 1.08 : 1.0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutBack,
          child: Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [accent, _Ui.blue],
              ),
              boxShadow: lowRamMode
                  ? null
                  : [
                      BoxShadow(
                        color: accent.withAlpha(selected ? 140 : 80),
                        blurRadius: selected ? 22 : 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
            ),
            child: const Icon(Icons.add_rounded, color: Colors.white, size: 30),
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── Dashboard ─────────────────────────

class _LiveDashboardView extends ConsumerStatefulWidget {
  const _LiveDashboardView({required this.lowRamMode, required this.onGoTab});

  final bool lowRamMode;
  final ValueChanged<int> onGoTab;

  @override
  ConsumerState<_LiveDashboardView> createState() => _LiveDashboardViewState();
}

class _LiveDashboardViewState extends ConsumerState<_LiveDashboardView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance;
  bool _hidden = false; // privacy: mask all amounts

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.lowRamMode ? 200 : 900),
    )..forward();
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  Animation<double> _interval(double begin, double end) {
    return _entrance.drive(
      CurveTween(curve: Interval(begin, end, curve: Curves.easeOutCubic)),
    );
  }

  Widget _reveal(double begin, double end, Widget child) {
    final a = _interval(begin, end);
    return FadeTransition(
      opacity: a,
      child: SlideTransition(
        position: a.drive(
          Tween<Offset>(begin: const Offset(0, 0.06), end: Offset.zero),
        ),
        child: child,
      ),
    );
  }

  Future<void> _refresh() async {
    ref.invalidate(dashboardTotalsProvider);
    await Future<void>.delayed(const Duration(milliseconds: 450));
  }

  String _mask(String value) => _hidden ? '••••••' : value;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = _T(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final lowRam = widget.lowRamMode;
    final totals = ref.watch(dashboardTotalsProvider);

    final recent = totals.recentLoans.toList();
    final due = [...totals.overdueLoans, ...totals.upcomingLoans].take(10).toList();

    final receive = totals.totalToReceive;
    final give = totals.totalToGive;
    final netPaise = receive.paise - give.paise;
    final isPositive = netPaise >= 0;
    final recvD = receive.paise.toDouble();
    final giveD = give.paise.toDouble();
    final sum = recvD + giveD;
    final ratio = sum <= 0 ? 0.0 : (recvD / sum).clamp(0.0, 1.0).toDouble();

    final dateFmt = DateFormat('dd MMM yyyy');
    final shortFmt = DateFormat('dd MMM');

    Widget pad(Widget child) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: child,
        );

    SliverToBoxAdapter box(Widget child, {double top = 0}) {
      return SliverToBoxAdapter(
        child: Padding(padding: EdgeInsets.only(top: top), child: child),
      );
    }

    final header = Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t.greeting(),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: cs.onSurface.withAlpha(170),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                l10n.appTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: SaakhColors.accentTeal.withAlpha(28),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: SaakhColors.accentTeal.withAlpha(90),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.verified_user_rounded,
                      size: 13,
                      color: SaakhColors.accentTeal,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        l10n.encryptedOfflineBadge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: SaakhColors.accentTeal,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        _GlassIconButton(
          icon: Icons.lock_outline_rounded,
          tooltip: l10n.settingsLockNow,
          onTap: () => ref.read(appGateProvider.notifier).lockNow(),
        ),
      ],
    );

    final hero = _HeroCard(
      netLabel: t.netBalance,
      netText: _mask(
        '${netPaise < 0 ? '-' : ''}${Money(netPaise.abs()).formatInr()}',
      ),
      isPositive: isPositive,
      receiveLabel: l10n.moneyToReceive,
      receiveText: _mask(receive.formatInr()),
      giveLabel: l10n.moneyToGive,
      giveText: _mask(give.formatInr()),
      ratio: ratio,
      hasData: sum > 0,
      hidden: _hidden,
      toggleTooltip: _hidden ? t.showAmounts : t.hideAmounts,
      onToggleHidden: () {
        HapticFeedback.selectionClick();
        setState(() => _hidden = !_hidden);
      },
      lowRamMode: lowRam,
    );

    final quickActions = SizedBox(
      height: 84,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        physics: const BouncingScrollPhysics(),
        children: [
          _QuickAction(
            icon: Icons.add_rounded,
            label: l10n.navEntry,
            color: SaakhColors.accentTeal,
            onTap: () => widget.onGoTab(2),
          ),
          _QuickAction(
            icon: Icons.people_rounded,
            label: l10n.navPeople,
            color: _Ui.blue,
            onTap: () => widget.onGoTab(1),
          ),
          _QuickAction(
            icon: Icons.bar_chart_rounded,
            label: l10n.reportsTitle,
            color: _Ui.violet,
            onTap: () => _push(context, const ReportsScreen()),
          ),
          _QuickAction(
            icon: Icons.calendar_month_rounded,
            label: l10n.calendarViewTitle,
            color: _Ui.pink,
            onTap: () => _push(context, const CalendarViewScreen()),
          ),
          _QuickAction(
            icon: Icons.alarm_rounded,
            label: l10n.navReminders,
            color: _Ui.amber,
            onTap: () => widget.onGoTab(3),
          ),
        ],
      ),
    );

    final metrics = Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                label: l10n.moneyToReceive,
                amount: _mask(receive.formatInr()),
                color: SaakhColors.receiveGreen,
                icon: Icons.south_west_rounded,
                lowRamMode: lowRam,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MetricCard(
                label: l10n.moneyToGive,
                amount: _mask(give.formatInr()),
                color: SaakhColors.giveOrange,
                icon: Icons.north_east_rounded,
                lowRamMode: lowRam,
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
                amount: _mask(totals.thisMonthInterest.formatInr()),
                color: SaakhColors.accentTeal,
                icon: Icons.trending_up_rounded,
                lowRamMode: lowRam,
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
                lowRamMode: lowRam,
              ),
            ),
          ],
        ),
      ],
    );

    final dueSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        pad(
          _SectionHeader(
            title: t.dueSoon,
            actionLabel: t.seeAll,
            onAction: () => widget.onGoTab(3),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 132,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            physics: const BouncingScrollPhysics(),
            itemCount: due.length,
            separatorBuilder: (context, index) => const SizedBox(width: 12),
            itemBuilder: (context, i) {
              final item = due[i];
              final dueDate = item.loan.dueDate;
              return _DueCard(
                name: item.person?.name ?? '#${item.loan.personId}',
                dateText: dueDate == null ? '' : dateFmt.format(dueDate),
                amount: _mask(item.summary.totalOutstanding.formatInr()),
                overdue: item.summary.status.dbValue == 'overdue',
                overdueLabel: l10n.statusOverdue,
                lowRamMode: lowRam,
                onTap: () =>
                    _push(context, LoanDetailScreen(loanId: item.loan.id)),
              );
            },
          ),
        ),
      ],
    );

    return RefreshIndicator(
      color: SaakhColors.accentTeal,
      onRefresh: _refresh,
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          box(_reveal(0.0, 0.4, pad(header)), top: 16),
          box(_reveal(0.08, 0.55, pad(hero)), top: 18),
          box(_reveal(0.18, 0.65, quickActions), top: 18),
          box(_reveal(0.26, 0.75, pad(metrics)), top: 18),
          if (due.isNotEmpty)
            box(_reveal(0.34, 0.85, dueSection), top: 22),
          box(
            _reveal(
              0.42,
              0.95,
              pad(_SectionHeader(title: l10n.recentTransactionsTitle)),
            ),
            top: 22,
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 10)),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverFadeTransition(
              opacity: _interval(0.45, 1.0),
              sliver: recent.isEmpty
                  ? SliverToBoxAdapter(
                      child: GlassCard(
                        lowRamMode: lowRam,
                        child: Text(
                          l10n.emptyLoansTitle,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, i) {
                          final item = recent[i];
                          final color = item.isGiven
                              ? SaakhColors.receiveGreen
                              : SaakhColors.giveOrange;
                          final reason = item.loan.reason?.trim();
                          final subtitle = (reason == null || reason.isEmpty)
                              ? (item.isGiven
                                  ? l10n.moneyToReceive
                                  : l10n.moneyToGive)
                              : reason;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _LoanTile(
                              name: item.person?.name ??
                                  '#${item.loan.personId}',
                              subtitle: subtitle,
                              amount: _mask(
                                item.summary.totalOutstanding.formatInr(),
                              ),
                              dateText: shortFmt
                                  .format(item.loan.transactionDate),
                              color: color,
                              isGiven: item.isGiven,
                              lowRamMode: lowRam,
                              onTap: () => _push(
                                context,
                                LoanDetailScreen(loanId: item.loan.id),
                              ),
                            ),
                          );
                        },
                        childCount: recent.length,
                      ),
                    ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
              child: GlassCard(
                lowRamMode: lowRam,
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 16,
                      color: cs.onSurface.withAlpha(150),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.legalDisclaimer,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Dashboard components ─────────────────────────

/// Aurora gradient hero: net balance, receive/give split bar, privacy toggle.
class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.netLabel,
    required this.netText,
    required this.isPositive,
    required this.receiveLabel,
    required this.receiveText,
    required this.giveLabel,
    required this.giveText,
    required this.ratio,
    required this.hasData,
    required this.hidden,
    required this.toggleTooltip,
    required this.onToggleHidden,
    required this.lowRamMode,
  });

  final String netLabel;
  final String netText;
  final bool isPositive;
  final String receiveLabel;
  final String receiveText;
  final String giveLabel;
  final String giveText;
  final double ratio;
  final bool hasData;
  final bool hidden;
  final String toggleTooltip;
  final VoidCallback onToggleHidden;
  final bool lowRamMode;

  @override
  Widget build(BuildContext context) {
    const radius = 28.0;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _Ui.aurora,
        ),
        boxShadow: lowRamMode
            ? null
            : [
                BoxShadow(
                  color: _Ui.blue.withAlpha(90),
                  blurRadius: 30,
                  offset: const Offset(0, 14),
                ),
              ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Stack(
          children: [
            Positioned(
              right: -40,
              top: -40,
              child: _Orb(size: 150, alpha: 24),
            ),
            Positioned(
              left: -30,
              bottom: -50,
              child: _Orb(size: 130, alpha: 16),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          netLabel,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: toggleTooltip,
                        onPressed: onToggleHidden,
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          hidden
                              ? Icons.visibility_off_rounded
                              : Icons.visibility_rounded,
                          color: Colors.white70,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          transitionBuilder: (child, anim) => FadeTransition(
                            opacity: anim,
                            child: SlideTransition(
                              position: anim.drive(
                                Tween<Offset>(
                                  begin: const Offset(0, 0.25),
                                  end: Offset.zero,
                                ),
                              ),
                              child: child,
                            ),
                          ),
                          layoutBuilder: (current, previous) => Stack(
                            alignment: Alignment.centerLeft,
                            children: [
                              ...previous,
                              if (current != null) current,
                            ],
                          ),
                          child: FittedBox(
                            key: ValueKey<String>(netText),
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              netText,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 34,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withAlpha(40),
                        ),
                        child: Icon(
                          isPositive
                              ? Icons.trending_up_rounded
                              : Icons.trending_down_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox(
                      height: 8,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: ColoredBox(
                              color: hasData
                                  ? SaakhColors.giveOrange.withAlpha(215)
                                  : Colors.white24,
                            ),
                          ),
                          if (hasData)
                            TweenAnimationBuilder<double>(
                              tween: Tween<double>(begin: 0, end: ratio),
                              duration: const Duration(milliseconds: 900),
                              curve: Curves.easeOutCubic,
                              builder: (context, v, child) =>
                                  FractionallySizedBox(
                                alignment: Alignment.centerLeft,
                                widthFactor: v,
                                child: ColoredBox(
                                  color: SaakhColors.receiveGreen,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _Legend(
                          dotColor: SaakhColors.receiveGreen,
                          label: receiveLabel,
                          value: receiveText,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _Legend(
                          dotColor: SaakhColors.giveOrange,
                          label: giveLabel,
                          value: giveText,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Orb extends StatelessWidget {
  const _Orb({required this.size, required this.alpha});

  final double size;
  final int alpha;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withAlpha(alpha),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({
    required this.dotColor,
    required this.label,
    required this.value,
  });

  final Color dotColor;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        excludeSemantics: true,
        onTap: onTap,
        child: _Pressable(
          onTap: onTap,
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: cs.onSurface.withAlpha(18),
              border: Border.all(color: cs.onSurface.withAlpha(30)),
            ),
            child: Icon(icon, color: cs.onSurface.withAlpha(220), size: 22),
          ),
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: _Pressable(
        onTap: onTap,
        child: SizedBox(
          width: 76,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: color.withAlpha(34),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: color.withAlpha(60)),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: SaakhColors.accentTeal,
              visualDensity: VisualDensity.compact,
            ),
            child: Text(actionLabel!),
          ),
      ],
    );
  }
}

class _IconBubble extends StatelessWidget {
  const _IconBubble({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: color.withAlpha(36),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, color: color, size: 20),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.amount,
    required this.color,
    required this.icon,
    required this.lowRamMode,
  });

  final String label;
  final String amount;
  final Color color;
  final IconData icon;
  final bool lowRamMode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassCard(
      lowRamMode: lowRamMode,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _IconBubble(icon: icon, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface.withAlpha(190),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              amount,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DueCard extends StatelessWidget {
  const _DueCard({
    required this.name,
    required this.dateText,
    required this.amount,
    required this.overdue,
    required this.overdueLabel,
    required this.lowRamMode,
    required this.onTap,
  });

  final String name;
  final String dateText;
  final String amount;
  final bool overdue;
  final String overdueLabel;
  final bool lowRamMode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = overdue ? SaakhColors.dangerRed : SaakhColors.accentTeal;
    final chipText = overdue ? overdueLabel : dateText;

    return SizedBox(
      width: 188,
      child: _Pressable(
        onTap: onTap,
        child: GlassCard(
          lowRamMode: lowRamMode,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withAlpha(34),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      overdue
                          ? Icons.warning_amber_rounded
                          : Icons.event_rounded,
                      size: 13,
                      color: color,
                    ),
                    if (chipText.isNotEmpty) ...[
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          chipText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: color,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (overdue && dateText.isNotEmpty)
                    Text(dateText, style: theme.textTheme.bodySmall),
                  const SizedBox(height: 2),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      amount,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                        color: color,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoanTile extends StatelessWidget {
  const _LoanTile({
    required this.name,
    required this.subtitle,
    required this.amount,
    required this.dateText,
    required this.color,
    required this.isGiven,
    required this.lowRamMode,
    required this.onTap,
  });

  final String name;
  final String subtitle;
  final String amount;
  final String dateText;
  final Color color;
  final bool isGiven;
  final bool lowRamMode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final trimmed = name.trim();
    final initial = trimmed.isEmpty
        ? '?'
        : String.fromCharCode(trimmed.runes.first).toUpperCase();

    return _Pressable(
      onTap: onTap,
      child: GlassCard(
        lowRamMode: lowRamMode,
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [color.withAlpha(70), color.withAlpha(28)],
                ),
              ),
              child: Text(
                initial,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  amount,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isGiven
                          ? Icons.south_west_rounded
                          : Icons.north_east_rounded,
                      size: 12,
                      color: color,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      dateText,
                      style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Tap target with a soft press-scale and haptic tick.
class _Pressable extends StatefulWidget {
  const _Pressable({required this.child, required this.onTap});

  final Widget child;
  final VoidCallback onTap;

  @override
  State<_Pressable> createState() => _PressableState();
}

class _PressableState extends State<_Pressable> {
  bool _down = false;

  void _set(bool value) {
    if (_down != value && mounted) setState(() => _down = value);
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(true),
        onTapUp: (_) => _set(false),
        onTapCancel: () => _set(false),
        onTap: () {
          HapticFeedback.selectionClick();
          widget.onTap();
        },
        child: AnimatedScale(
          scale: _down ? 0.965 : 1.0,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      ),
    );
  }
}
