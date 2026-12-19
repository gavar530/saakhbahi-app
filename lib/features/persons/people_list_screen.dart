import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money/money.dart';
import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/glass_card/glass_card.dart';
import '../dashboard/accounting_providers.dart';
import 'add_edit_person_screen.dart';
import 'person_detail_screen.dart';

/// Bilingual helper for the NEW strings in this file (no ARB changes needed).
/// Move them into your .arb files whenever you like.
class _T {
  _T(BuildContext context)
      : _hi = Localizations.localeOf(context).languageCode == 'hi';

  final bool _hi;

  String get all => _hi ? 'सभी' : 'All';
  String get settled => _hi ? 'हिसाब बराबर' : 'Settled';
  String get sortName => _hi ? 'नाम (A–Z)' : 'Name (A–Z)';
  String get sortBalance => _hi ? 'सबसे ज़्यादा बकाया' : 'Highest balance';
  String get sortTooltip => _hi ? 'क्रमबद्ध करें' : 'Sort';
  String get clear => _hi ? 'हटाएँ' : 'Clear';
  String get noResults => _hi ? 'कोई नतीजा नहीं मिला' : 'No results found';
  String get clearFilters => _hi ? 'फ़िल्टर हटाएँ' : 'Clear filters';
  String get somethingWrong =>
      _hi ? 'कुछ गलत हो गया' : 'Something went wrong';
  String get retry => _hi ? 'फिर कोशिश करें' : 'Retry';
  String get openDetails => _hi ? 'विवरण खोलें' : 'Open details';
  String get copyNumber => _hi ? 'नंबर कॉपी करें' : 'Copy number';
  String get copied => _hi ? 'कॉपी हो गया' : 'Copied';
  String results(int n) => _hi ? '$n नतीजे' : '$n result${n == 1 ? '' : 's'}';
}

enum _Sort { name, balance }

enum _Filter { all, receive, give, settled }

/// Light-weight view model, so the UI never depends on the Person class shape
/// and nothing can throw on empty / null fields.
class _PersonVm {
  const _PersonVm({
    required this.id,
    required this.name,
    required this.phone,
    required this.shop,
    required this.net,
    required this.loanCount,
  });

  final int id;
  final String name;
  final String? phone;
  final String? shop;

  /// Paise. Positive = money to receive, negative = money to give.
  final int net;
  final int loanCount;

  String get initial {
    final n = name.trim();
    return n.isEmpty ? '?' : String.fromCharCode(n.runes.first).toUpperCase();
  }

  String get letter {
    final i = initial;
    final code = i.codeUnitAt(0);
    return (code >= 48 && code <= 57) || i == '?' ? '#' : i;
  }

  String get subtitle {
    final p = phone;
    final s = shop;
    return [if (p != null) p, if (s != null) s].join(' • ');
  }
}

class _Entry {
  const _Entry.header(String this.letter) : person = null;
  const _Entry.person(_PersonVm this.person) : letter = null;

  final String? letter;
  final _PersonVm? person;

  Key get key =>
      person != null ? ValueKey<String>('p${person!.id}') : ValueKey<String>('h$letter');
}

// ───────────────────────── Screen ─────────────────────────

class PeopleListScreen extends ConsumerStatefulWidget {
  const PeopleListScreen({super.key});

  @override
  ConsumerState<PeopleListScreen> createState() => _PeopleListScreenState();
}

class _PeopleListScreenState extends ConsumerState<PeopleListScreen> {
  static final RegExp _nonDigit = RegExp(r'\D');

  final TextEditingController _ctrl = TextEditingController();
  Timer? _debounce;

  String _query = ''; // trimmed + lower-cased
  _Filter _filter = _Filter.all;
  _Sort _sort = _Sort.name;

  // Balances are cached and only recomputed when the loans list changes.
  final Map<int, int> _net = <int, int>{};
  final Map<int, int> _count = <int, int>{};
  Object? _lastLoans;

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  // ───────── actions ─────────

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 220), () {
      if (!mounted) return;
      setState(() => _query = value.trim().toLowerCase());
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _ctrl.clear();
    setState(() => _query = '');
  }

  void _resetFilters() {
    _debounce?.cancel();
    _ctrl.clear();
    setState(() {
      _query = '';
      _filter = _Filter.all;
    });
  }

  Future<void> _refresh() async {
    ref.invalidate(activePersonsProvider);
    ref.invalidate(allLoanSummariesProvider);
    await Future<void>.delayed(const Duration(milliseconds: 450));
  }

  void _addPerson() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const AddEditPersonScreen()),
    );
  }

  void _open(_PersonVm p) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PersonDetailScreen(personId: p.id),
      ),
    );
  }

  Future<void> _showActions(_PersonVm p) async {
    HapticFeedback.mediumImpact();
    final t = _T(context);
    final phone = p.phone;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: _Avatar(
                  initial: p.initial,
                  color: SaakhColors.accentTeal,
                  size: 44,
                ),
                title: Text(
                  p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: p.subtitle.isEmpty ? null : Text(p.subtitle),
              ),
              ListTile(
                leading: const Icon(Icons.open_in_new_rounded),
                title: Text(t.openDetails),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _open(p);
                },
              ),
              if (phone != null)
                ListTile(
                  leading: const Icon(Icons.copy_rounded),
                  title: Text(t.copyNumber),
                  onTap: () async {
                    Navigator.of(sheetContext).pop();
                    await Clipboard.setData(ClipboardData(text: phone));
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(t.copied),
                        behavior: SnackBarBehavior.floating,
                        duration: const Duration(milliseconds: 1500),
                      ),
                    );
                  },
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  // ───────── filtering helpers ─────────

  bool _matches(_PersonVm p) {
    if (_query.isEmpty) return true;
    if (p.name.toLowerCase().contains(_query)) return true;
    if (p.shop?.toLowerCase().contains(_query) ?? false) return true;
    final phone = p.phone;
    if (phone != null) {
      if (phone.toLowerCase().contains(_query)) return true;
      final qd = _query.replaceAll(_nonDigit, '');
      if (qd.isNotEmpty && phone.replaceAll(_nonDigit, '').contains(qd)) {
        return true;
      }
    }
    return false;
  }

  static bool _passes(_Filter f, int net) {
    return switch (f) {
      _Filter.all => true,
      _Filter.receive => net > 0,
      _Filter.give => net < 0,
      _Filter.settled => net == 0,
    };
  }

  static int _byName(_PersonVm a, _PersonVm b) =>
      a.name.toLowerCase().compareTo(b.name.toLowerCase());

  // ───────── build ─────────

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = _T(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final accent = SaakhColors.accentTeal;
    final lowRam = ref.watch(appPreferencesProvider).lowRamMode;

    final personsAsync = ref.watch(activePersonsProvider);
    final loansAsync = ref.watch(allLoanSummariesProvider);
    final loans = loansAsync.value ?? const [];

    // Per-person net balance (positive = to receive, negative = to give).
    if (!identical(loans, _lastLoans)) {
      _lastLoans = loans;
      _net.clear();
      _count.clear();
      for (final l in loans) {
        final out = l.summary.totalOutstanding.paise;
        if (out <= 0) continue;
        final id = l.loan.personId;
        _net[id] = (_net[id] ?? 0) + (l.isGiven ? out : -out);
        _count[id] = (_count[id] ?? 0) + 1;
      }
    }

    final persons = personsAsync.value;
    final loading = (persons == null && personsAsync.isLoading) ||
        (loansAsync.isLoading && !loansAsync.hasValue);
    final failed = persons == null && personsAsync.hasError;

    final vms = <_PersonVm>[
      if (persons != null)
        for (final p in persons)
          _PersonVm(
            id: p.id,
            name: p.name,
            phone: _clean(p.phone),
            shop: _clean(p.workOrShopName),
            net: _net[p.id] ?? 0,
            loanCount: _count[p.id] ?? 0,
          ),
    ];

    // Search → counts per filter → filter → sort → alphabet headers.
    final searched = vms.where(_matches).toList();
    final counts = <_Filter, int>{
      for (final f in _Filter.values)
        f: searched.where((p) => _passes(f, p.net)).length,
    };
    final filtered = searched.where((p) => _passes(_filter, p.net)).toList();

    if (_sort == _Sort.name) {
      filtered.sort(_byName);
    } else {
      filtered.sort((a, b) {
        final c = b.net.abs().compareTo(a.net.abs());
        return c != 0 ? c : _byName(a, b);
      });
    }

    final entries = <_Entry>[];
    String? lastLetter;
    for (final p in filtered) {
      if (_sort == _Sort.name && p.letter != lastLetter) {
        lastLetter = p.letter;
        entries.add(_Entry.header(p.letter));
      }
      entries.add(_Entry.person(p));
    }

    var maxAbs = 0;
    var totalReceive = 0;
    var totalGive = 0;
    for (final p in vms) {
      maxAbs = math.max(maxAbs, p.net.abs());
      if (p.net > 0) totalReceive += p.net;
      if (p.net < 0) totalGive += -p.net;
    }

    final active = _query.isNotEmpty || _filter != _Filter.all;

    String labelFor(_Filter f) => switch (f) {
          _Filter.all => t.all,
          _Filter.receive => l10n.moneyToReceive,
          _Filter.give => l10n.moneyToGive,
          _Filter.settled => t.settled,
        };
    Color colorFor(_Filter f) => switch (f) {
          _Filter.all => accent,
          _Filter.receive => SaakhColors.receiveGreen,
          _Filter.give => SaakhColors.giveOrange,
          _Filter.settled => cs.onSurface.withAlpha(150),
        };

    // ───────── body states ─────────
    Widget body;
    if (loading) {
      body = _SkeletonList(key: const ValueKey('loading'), animate: !lowRam);
    } else if (failed) {
      body = _MessageView(
        key: const ValueKey('error'),
        icon: Icons.cloud_off_rounded,
        title: t.somethingWrong,
        actionLabel: t.retry,
        onAction: _refresh,
        lowRamMode: lowRam,
      );
    } else if (vms.isEmpty) {
      body = _MessageView(
        key: const ValueKey('empty'),
        icon: Icons.people_outline,
        title: l10n.emptyPeopleTitle,
        actionLabel: l10n.addPersonBtn,
        onAction: _addPerson,
        lowRamMode: lowRam,
      );
    } else if (entries.isEmpty) {
      body = _MessageView(
        key: const ValueKey('no-results'),
        icon: Icons.search_off_rounded,
        title: t.noResults,
        actionLabel: t.clearFilters,
        onAction: _resetFilters,
        lowRamMode: lowRam,
      );
    } else {
      final indexByKey = <Key, int>{
        for (var i = 0; i < entries.length; i++) entries[i].key: i,
      };
      var personIndex = 0;
      body = RefreshIndicator(
        key: const ValueKey('list'),
        color: accent,
        onRefresh: _refresh,
        child: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          physics: const BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          ),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                child: active
                    ? Text(
                        t.results(filtered.length),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: cs.onSurface.withAlpha(170),
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    : _SummaryStrip(
                        peopleLabel: l10n.peopleTitle,
                        peopleCount: vms.length,
                        receiveLabel: l10n.moneyToReceive,
                        receiveText: Money(totalReceive).formatInr(),
                        giveLabel: l10n.moneyToGive,
                        giveText: Money(totalGive).formatInr(),
                        lowRamMode: lowRam,
                      ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) {
                    final e = entries[i];
                    final person = e.person;
                    if (person == null) {
                      return KeyedSubtree(
                        key: e.key,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 6, bottom: 8),
                          child: Text(
                            e.letter ?? '',
                            style: TextStyle(
                              color: accent,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      );
                    }
                    final idx = personIndex++;
                    return KeyedSubtree(
                      key: e.key,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _FadeSlideIn(
                          index: idx,
                          enabled: !lowRam,
                          child: _PersonTile(
                            vm: person,
                            query: _query,
                            maxAbs: maxAbs,
                            lowRamMode: lowRam,
                            receiveLabel: l10n.moneyToReceive,
                            giveLabel: l10n.moneyToGive,
                            settledLabel: t.settled,
                            onTap: () => _open(person),
                            onLongPress: () => _showActions(person),
                          ),
                        ),
                      ),
                    );
                  },
                  childCount: entries.length,
                  findChildIndexCallback: (key) => indexByKey[key],
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        // ── header ──
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        l10n.peopleTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (vms.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withAlpha(30),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${vms.length}',
                          style: TextStyle(
                            color: accent,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: _addPerson,
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: Text(l10n.addPersonBtn),
              ),
            ],
          ),
        ),
        // ── search + sort ──
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: Row(
            children: [
              Expanded(
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _ctrl,
                  builder: (context, value, child) {
                    final border = OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: BorderSide.none,
                    );
                    return TextField(
                      controller: _ctrl,
                      textInputAction: TextInputAction.search,
                      onChanged: _onQueryChanged,
                      onTapOutside: (_) =>
                          FocusManager.instance.primaryFocus?.unfocus(),
                      decoration: InputDecoration(
                        hintText: l10n.searchPeopleHint,
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: value.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: t.clear,
                                icon: const Icon(Icons.close_rounded),
                                onPressed: _clearSearch,
                              ),
                        filled: true,
                        fillColor: cs.onSurface.withAlpha(16),
                        contentPadding:
                            const EdgeInsets.symmetric(vertical: 15),
                        border: border,
                        enabledBorder: border,
                        focusedBorder: border.copyWith(
                          borderSide: BorderSide(
                            color: accent.withAlpha(170),
                            width: 1.4,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<_Sort>(
                tooltip: t.sortTooltip,
                initialValue: _sort,
                onSelected: (s) {
                  HapticFeedback.selectionClick();
                  setState(() => _sort = s);
                },
                itemBuilder: (context) => [
                  CheckedPopupMenuItem<_Sort>(
                    value: _Sort.name,
                    checked: _sort == _Sort.name,
                    child: Text(t.sortName),
                  ),
                  CheckedPopupMenuItem<_Sort>(
                    value: _Sort.balance,
                    checked: _sort == _Sort.balance,
                    child: Text(t.sortBalance),
                  ),
                ],
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: _sort == _Sort.name
                        ? cs.onSurface.withAlpha(16)
                        : accent.withAlpha(36),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(
                    Icons.sort_rounded,
                    color: _sort == _Sort.name
                        ? cs.onSurface.withAlpha(210)
                        : accent,
                  ),
                ),
              ),
            ],
          ),
        ),
        // ── filter chips with live counts ──
        SizedBox(
          height: 40,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            physics: const BouncingScrollPhysics(),
            children: [
              for (final f in _Filter.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _FilterPill(
                    label: labelFor(f),
                    count: counts[f] ?? 0,
                    color: colorFor(f),
                    selected: _filter == f,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _filter = f);
                    },
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: body,
          ),
        ),
      ],
    );
  }

  static String? _clean(String? value) {
    final v = value?.trim();
    return (v == null || v.isEmpty) ? null : v;
  }
}

// ───────────────────────── Components ─────────────────────────

class _PersonTile extends StatelessWidget {
  const _PersonTile({
    required this.vm,
    required this.query,
    required this.maxAbs,
    required this.lowRamMode,
    required this.receiveLabel,
    required this.giveLabel,
    required this.settledLabel,
    required this.onTap,
    required this.onLongPress,
  });

  final _PersonVm vm;
  final String query;
  final int maxAbs;
  final bool lowRamMode;
  final String receiveLabel;
  final String giveLabel;
  final String settledLabel;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final net = vm.net;
    final isReceive = net > 0;
    final settled = net == 0;
    final color = settled
        ? cs.onSurface.withAlpha(150)
        : (isReceive ? SaakhColors.receiveGreen : SaakhColors.giveOrange);
    final ratio = maxAbs == 0
        ? 0.0
        : (net.abs() / maxAbs).clamp(0.06, 1.0).toDouble();
    final subtitle = vm.subtitle;

    return _Pressable(
      onTap: onTap,
      onLongPress: onLongPress,
      child: GlassCard(
        lowRamMode: lowRamMode,
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                _Avatar(
                  initial: vm.initial,
                  color: settled ? SaakhColors.accentTeal : color,
                  size: 46,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _HighlightText(
                        text: vm.name,
                        query: query,
                        highlightColor: SaakhColors.accentTeal,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        _HighlightText(
                          text: subtitle,
                          query: query,
                          highlightColor: SaakhColors.accentTeal,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (settled)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: SaakhColors.accentTeal.withAlpha(30),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.check_circle_rounded,
                              size: 14,
                              color: SaakhColors.accentTeal,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              settledLabel,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: SaakhColors.accentTeal,
                              ),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      Text(
                        Money(net.abs()).formatInr(),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15.5,
                          color: color,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isReceive
                                ? Icons.south_west_rounded
                                : Icons.north_east_rounded,
                            size: 13,
                            color: color,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            isReceive ? receiveLabel : giveLabel,
                            style: TextStyle(fontSize: 11, color: color),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ],
            ),
            if (!settled) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: SizedBox(
                        height: 4,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: ColoredBox(color: color.withAlpha(30)),
                            ),
                            TweenAnimationBuilder<double>(
                              tween: Tween<double>(begin: 0, end: ratio),
                              duration: const Duration(milliseconds: 700),
                              curve: Curves.easeOutCubic,
                              builder: (context, v, child) =>
                                  FractionallySizedBox(
                                alignment: Alignment.centerLeft,
                                widthFactor: v,
                                child: ColoredBox(color: color),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (vm.loanCount > 0) ...[
                    const SizedBox(width: 12),
                    Icon(
                      Icons.receipt_long_rounded,
                      size: 13,
                      color: cs.onSurface.withAlpha(150),
                    ),
                    const SizedBox(width: 3),
                    Text(
                      '${vm.loanCount}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({
    required this.initial,
    required this.color,
    required this.size,
  });

  final String initial;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color.withAlpha(80), color.withAlpha(28)],
        ),
      ),
      child: Text(
        initial,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: size * 0.4,
        ),
      ),
    );
  }
}

/// Text with the search query highlighted. Falls back to plain text when the
/// lower-cased string changes length (rare locale edge cases).
class _HighlightText extends StatelessWidget {
  const _HighlightText({
    required this.text,
    required this.query,
    required this.highlightColor,
    this.style,
  });

  final String text;
  final String query;
  final Color highlightColor;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final plain = Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    if (query.isEmpty) return plain;

    final lower = text.toLowerCase();
    if (lower.length != text.length) return plain;

    final spans = <TextSpan>[];
    var start = 0;
    while (true) {
      final i = lower.indexOf(query, start);
      if (i < 0) {
        if (start < text.length) spans.add(TextSpan(text: text.substring(start)));
        break;
      }
      if (i > start) spans.add(TextSpan(text: text.substring(start, i)));
      spans.add(
        TextSpan(
          text: text.substring(i, i + query.length),
          style: TextStyle(
            color: highlightColor,
            fontWeight: FontWeight.w800,
            backgroundColor: highlightColor.withAlpha(30),
          ),
        ),
      );
      start = i + query.length;
    }
    if (spans.isEmpty) return plain;

    return Text.rich(
      TextSpan(children: spans, style: style),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _SummaryStrip extends StatelessWidget {
  const _SummaryStrip({
    required this.peopleLabel,
    required this.peopleCount,
    required this.receiveLabel,
    required this.receiveText,
    required this.giveLabel,
    required this.giveText,
    required this.lowRamMode,
  });

  final String peopleLabel;
  final int peopleCount;
  final String receiveLabel;
  final String receiveText;
  final String giveLabel;
  final String giveText;
  final bool lowRamMode;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _StatTile(
            icon: Icons.people_rounded,
            label: peopleLabel,
            value: '$peopleCount',
            color: SaakhColors.accentTeal,
            lowRamMode: lowRamMode,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatTile(
            icon: Icons.south_west_rounded,
            label: receiveLabel,
            value: receiveText,
            color: SaakhColors.receiveGreen,
            lowRamMode: lowRamMode,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatTile(
            icon: Icons.north_east_rounded,
            label: giveLabel,
            value: giveText,
            color: SaakhColors.giveOrange,
            lowRamMode: lowRamMode,
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    required this.lowRamMode,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final bool lowRamMode;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GlassCard(
      lowRamMode: lowRamMode,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurface.withAlpha(180),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.count,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? color.withAlpha(38) : cs.onSurface.withAlpha(14),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? color.withAlpha(150) : Colors.transparent,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: selected ? color : cs.onSurface.withAlpha(200),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: selected
                      ? color.withAlpha(50)
                      : cs.onSurface.withAlpha(20),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: selected ? color : cs.onSurface.withAlpha(170),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MessageView extends StatelessWidget {
  const _MessageView({
    super.key,
    required this.icon,
    required this.title,
    required this.lowRamMode,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final bool lowRamMode;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final label = actionLabel;
    final action = onAction;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: GlassCard(
          lowRamMode: lowRamMode,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 48, color: SaakhColors.accentTeal),
              const SizedBox(height: 12),
              Text(
                title,
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              if (label != null && action != null) ...[
                const SizedBox(height: 16),
                FilledButton(onPressed: action, child: Text(label)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Pulsing placeholder cards shown while data loads (replaces the bare spinner).
class _SkeletonList extends StatefulWidget {
  const _SkeletonList({super.key, required this.animate});

  final bool animate;

  @override
  State<_SkeletonList> createState() => _SkeletonListState();
}

class _SkeletonListState extends State<_SkeletonList>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    if (widget.animate) _c.repeat(reverse: true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      itemCount: 6,
      separatorBuilder: (context, index) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        return AnimatedBuilder(
          animation: _c,
          builder: (context, child) {
            final v = widget.animate ? Curves.easeInOut.transform(_c.value) : 0.5;
            return Container(
              height: 78,
              decoration: BoxDecoration(
                color: cs.onSurface.withAlpha((12 + 14 * v).round()),
                borderRadius: BorderRadius.circular(20),
              ),
            );
          },
        );
      },
    );
  }
}

class _FadeSlideIn extends StatelessWidget {
  const _FadeSlideIn({
    required this.index,
    required this.enabled,
    required this.child,
  });

  final int index;
  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enabled || index > 9) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: Duration(milliseconds: 260 + index * 50),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, (1 - v) * 14), child: child),
      ),
      child: child,
    );
  }
}

/// Soft press-scale + haptics (tap and long-press).
class _Pressable extends StatefulWidget {
  const _Pressable({
    required this.child,
    required this.onTap,
    this.onLongPress,
  });

  final Widget child;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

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
        onLongPress: widget.onLongPress == null
            ? null
            : () {
                _set(false);
                widget.onLongPress!();
              },
        child: AnimatedScale(
          scale: _down ? 0.97 : 1.0,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      ),
    );
  }
}
