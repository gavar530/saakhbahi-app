import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/database/app_database.dart';
import '../../core/money/loan_ledger_engine.dart';
import '../../core/money/money.dart';
import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/glass_card/glass_card.dart';
import '../../widgets/modern/modern_ui.dart';
import '../attachments/attachments_section.dart';
import '../dashboard/accounting_providers.dart';
import '../loans/add_edit_loan_screen.dart';
import '../loans/loan_detail_screen.dart';
import 'add_edit_person_screen.dart';

/// Bilingual helper for the NEW strings in this file (no ARB changes needed).
class _T {
  _T(BuildContext context) : _hi = isHindi(context);

  final bool _hi;

  String get all => _hi ? 'सभी' : 'All';
  String get open => _hi ? 'खुले' : 'Open';
  String get settled => _hi ? 'हिसाब बराबर' : 'Settled';
  String get notFound =>
      _hi ? 'यह व्यक्ति नहीं मिला' : 'This person could not be found';
  String get shareStatement => _hi ? 'स्टेटमेंट शेयर करें' : 'Share statement';
  String get copied => _hi ? 'कॉपी हो गया' : 'Copied';
  String get actionFailed =>
      _hi ? 'कुछ गलत हो गया। फिर कोशिश करें।' : 'Something went wrong. Try again.';
  String get consentOk => _hi ? 'ID सहमति दर्ज' : 'ID consent recorded';
  String get contactInfo => _hi ? 'संपर्क और जानकारी' : 'Contact & details';
  String get noMatching =>
      _hi ? 'इस फ़िल्टर में कोई एंट्री नहीं' : 'No entries for this filter';
  String get deleteBody => _hi
      ? 'यह व्यक्ति सूची से हट जाएगा।'
      : 'This person will be removed from your list.';
  String deleteTitle(String name) =>
      _hi ? '"$name" को हटाएँ?' : 'Delete "$name"?';
  String deleteWarnOpen(int n) => _hi
      ? 'इनके $n खुले लेन-देन हैं। व्यक्ति हटाने पर ये एंट्रियाँ भी अलग-थलग हो सकती हैं। पक्का हटाना है?'
      : 'This person still has $n open entr${n == 1 ? 'y' : 'ies'}. Deleting may leave them orphaned. Delete anyway?';
}

enum _LoanFilter { all, open, overdue, paid }

class PersonDetailScreen extends ConsumerStatefulWidget {
  final int personId;

  const PersonDetailScreen({super.key, required this.personId});

  @override
  ConsumerState<PersonDetailScreen> createState() =>
      _PersonDetailScreenState();
}

class _PersonDetailScreenState extends ConsumerState<PersonDetailScreen> {
  _LoanFilter _filter = _LoanFilter.all;
  bool _leaving = false;

  static String? _clean(String? v) {
    final s = v?.trim();
    return (s == null || s.isEmpty) ? null : s;
  }

  Future<void> _copy(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    HapticFeedback.selectionClick();
    if (!mounted) return;
    showAppSnack(context, _T(context).copied);
  }

  Future<void> _delete(Person person, int openCount) async {
    final l10n = AppLocalizations.of(context);
    final t = _T(context);
    final ok = await showConfirm(
      context,
      title: t.deleteTitle(person.name),
      body: openCount > 0 ? t.deleteWarnOpen(openCount) : t.deleteBody,
      confirmLabel: MaterialLocalizations.of(context).deleteButtonTooltip,
      cancelLabel: l10n.cancelBtn,
      destructive: true,
    );
    if (!ok || !mounted) return;

    setState(() => _leaving = true);
    try {
      final db = await ref.read(appDatabaseProvider.future);
      await db.softDeletePerson(person.id);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e, st) {
      debugPrint('Delete person failed: $e\n$st');
      if (!mounted) return;
      setState(() => _leaving = false);
      showAppSnack(context, t.actionFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_leaving) return const _BlankScaffold();

    final l10n = AppLocalizations.of(context);
    final t = _T(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final lowRam = ref.watch(appPreferencesProvider).lowRamMode;

    final personsAsync = ref.watch(activePersonsProvider);
    final loansAsync = ref.watch(allLoanSummariesProvider);
    final persons = personsAsync.value ?? const <Person>[];
    final person = persons.where((p) => p.id == widget.personId).firstOrNull;

    if (person == null) {
      return _StatusScaffold(
        loading: personsAsync.isLoading && !personsAsync.hasValue,
        message: t.notFound,
      );
    }

    final allLoans = loansAsync.value ?? const [];
    final personLoans =
        allLoans.where((l) => l.loan.personId == widget.personId).toList();
    personLoans.sort(
      (a, b) => b.loan.transactionDate.compareTo(a.loan.transactionDate),
    );

    var receivePaise = 0;
    var givePaise = 0;
    var openCount = 0;
    var overdueCount = 0;
    var paidCount = 0;
    for (final l in personLoans) {
      final out = l.summary.totalOutstanding.paise;
      if (l.isGiven) {
        receivePaise += out;
      } else {
        givePaise += out;
      }
      final status = l.summary.status;
      if (status == LoanAccountStatus.paid) {
        paidCount++;
      } else {
        openCount++;
        if (status == LoanAccountStatus.overdue) overdueCount++;
      }
    }
    final netPaise = receivePaise - givePaise;
    final totalPaise = receivePaise + givePaise;
    final ratio = totalPaise == 0 ? 0.0 : receivePaise / totalPaise;

    bool passes(LoanAccountStatus s) => switch (_filter) {
          _LoanFilter.all => true,
          _LoanFilter.open => s != LoanAccountStatus.paid,
          _LoanFilter.overdue => s == LoanAccountStatus.overdue,
          _LoanFilter.paid => s == LoanAccountStatus.paid,
        };
    final visible =
        personLoans.where((l) => passes(l.summary.status)).toList();

    final dateFmt = DateFormat('dd MMM yyyy');

    Future<void> shareStatement() async {
      try {
        final buf = StringBuffer()
          ..writeln(person.name)
          ..writeln('${l10n.moneyToReceive}: ${Money(receivePaise).formatInr()}')
          ..writeln('${l10n.moneyToGive}: ${Money(givePaise).formatInr()}');
        final openItems = personLoans
            .where(
              (l) =>
                  l.summary.status != LoanAccountStatus.paid &&
                  l.summary.totalOutstanding.isPositive,
            )
            .take(30)
            .toList();
        if (openItems.isNotEmpty) {
          buf.writeln();
          for (final l in openItems) {
            final reason = l.loan.reason?.trim();
            final dir = l.isGiven ? l10n.moneyToReceive : l10n.moneyToGive;
            buf.writeln(
              '• ${dateFmt.format(l.loan.transactionDate)}'
              '${(reason == null || reason.isEmpty) ? '' : ' • $reason'}'
              ' — ${l.summary.totalOutstanding.formatInr()} ($dir)',
            );
          }
        }
        await SharePlus.instance.share(
          ShareParams(text: buf.toString().trim(), subject: person.name),
        );
      } catch (e, st) {
        debugPrint('Share statement failed: $e\n$st');
        if (mounted) showAppSnack(context, t.actionFailed);
      }
    }

    // Info rows (copyable). Empty values are skipped.
    final phone = _clean(person.phone);
    final altPhone = _clean(person.altPhone);
    final email = _clean(person.email);
    final address = _clean(person.address);
    final father = _clean(person.fatherOrSpouseName);
    final shop = _clean(person.workOrShopName);
    final gName = _clean(person.guarantorName);
    final gPhone = _clean(person.guarantorPhone);
    final wName = _clean(person.witnessName);
    final wPhone = _clean(person.witnessPhone);
    final notes = _clean(person.privateNotes);

    String join2(String? a, String? b) =>
        [if (a != null) a, if (b != null) b].join(' • ');

    final infoRows = <_InfoItem>[
      if (phone != null)
        _InfoItem(Icons.phone_outlined, l10n.phoneLabel, phone, phone),
      if (altPhone != null)
        _InfoItem(
          Icons.phone_android_outlined,
          l10n.altPhoneLabel,
          altPhone,
          altPhone,
        ),
      if (email != null)
        _InfoItem(Icons.email_outlined, l10n.emailLabel, email, email),
      if (address != null)
        _InfoItem(
          Icons.location_on_outlined,
          l10n.addressLabel,
          address,
          address,
        ),
      if (father != null)
        _InfoItem(
          Icons.family_restroom_rounded,
          l10n.fatherSpouseLabel,
          father,
          father,
        ),
      if (shop != null)
        _InfoItem(Icons.storefront_rounded, l10n.workShopLabel, shop, shop),
      if (gName != null || gPhone != null)
        _InfoItem(
          Icons.verified_user_outlined,
          l10n.guarantorNameLabel,
          join2(gName, gPhone),
          gPhone ?? gName!,
        ),
      if (wName != null || wPhone != null)
        _InfoItem(
          Icons.visibility_outlined,
          l10n.witnessNameLabel,
          join2(wName, wPhone),
          wPhone ?? wName!,
        ),
      if (notes != null)
        _InfoItem(
          Icons.lock_outline_rounded,
          l10n.privateNotesLabel,
          notes,
          notes,
        ),
    ];

    final netLabel = netPaise > 0
        ? l10n.moneyToReceive
        : (netPaise < 0 ? l10n.moneyToGive : t.settled);

    final counts = <_LoanFilter, int>{
      _LoanFilter.all: personLoans.length,
      _LoanFilter.open: openCount,
      _LoanFilter.overdue: overdueCount,
      _LoanFilter.paid: paidCount,
    };
    String filterLabel(_LoanFilter f) => switch (f) {
          _LoanFilter.all => t.all,
          _LoanFilter.open => t.open,
          _LoanFilter.overdue => l10n.statusOverdue,
          _LoanFilter.paid => l10n.statusPaid,
        };
    Color filterColor(_LoanFilter f) => switch (f) {
          _LoanFilter.all => SaakhColors.accentTeal,
          _LoanFilter.open => ModernColors.blue,
          _LoanFilter.overdue => SaakhColors.dangerRed,
          _LoanFilter.paid => SaakhColors.receiveGreen,
        };

    return GradientScaffoldBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          scrolledUnderElevation: 0,
          title: Text(person.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          actions: [
            IconButton(
              tooltip: t.shareStatement,
              icon: const Icon(Icons.ios_share_rounded),
              onPressed: shareStatement,
            ),
            IconButton(
              tooltip: l10n.editPersonTitle,
              icon: const Icon(Icons.edit_outlined),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AddEditPersonScreen(existing: person),
                  ),
                );
              },
            ),
            IconButton(
              tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _delete(person, openCount),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    AddEditLoanScreen(preselectedPersonId: person.id),
              ),
            );
          },
          icon: const Icon(Icons.add),
          label: Text(l10n.newEntryBtn),
        ),
        body: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _PersonHero(
                    name: person.name,
                    subtitle: join2(phone, shop),
                    netText:
                        '${netPaise < 0 ? '-' : ''}${Money(netPaise.abs()).formatInr()}',
                    netLabel: netLabel,
                    netIcon: netPaise > 0
                        ? Icons.south_west_rounded
                        : (netPaise < 0
                            ? Icons.north_east_rounded
                            : Icons.check_circle_rounded),
                    receiveLabel: l10n.moneyToReceive,
                    receiveText: Money(receivePaise).formatInr(),
                    giveLabel: l10n.moneyToGive,
                    giveText: Money(givePaise).formatInr(),
                    ratio: ratio,
                    hasData: totalPaise > 0,
                    consentText: person.idConsentRecorded ? t.consentOk : null,
                    lowRamMode: lowRam,
                  ),
                  if (infoRows.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    GlassCard(
                      lowRamMode: lowRam,
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SectionTitle(
                            icon: Icons.contact_page_rounded,
                            title: t.contactInfo,
                          ),
                          const SizedBox(height: 6),
                          for (final row in infoRows)
                            _InfoRow(item: row, onCopy: () => _copy(row.copy)),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  AttachmentsSection(
                    entityType: 'person',
                    entityId: person.id,
                    requireConsentForDocs: true,
                  ),
                  const SizedBox(height: 20),
                  Text(
                    l10n.transactionsHistoryTitle,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (personLoans.isNotEmpty)
                    SizedBox(
                      height: 40,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        children: [
                          for (final f in _LoanFilter.values)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: _FilterPill(
                                label: filterLabel(f),
                                count: counts[f] ?? 0,
                                color: filterColor(f),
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
                  const SizedBox(height: 12),
                  if (personLoans.isEmpty)
                    GlassCard(
                      lowRamMode: lowRam,
                      child: Text(
                        l10n.emptyLoansTitle,
                        textAlign: TextAlign.center,
                      ),
                    )
                  else if (visible.isEmpty)
                    GlassCard(
                      lowRamMode: lowRam,
                      child: Text(t.noMatching, textAlign: TextAlign.center),
                    ),
                ]),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, i) {
                    final item = visible[i];
                    final status = item.summary.status;
                    final color = item.isGiven
                        ? SaakhColors.receiveGreen
                        : SaakhColors.giveOrange;
                    final reason = item.loan.reason?.trim();
                    final title = (reason == null || reason.isEmpty)
                        ? (item.isGiven
                            ? l10n.moneyGivenLabel
                            : l10n.moneyTakenLabel)
                        : reason;
                    final out = item.summary.totalOutstanding.paise;
                    final paid = item.summary.totalPaid.paise;
                    final paidRatio =
                        (paid + out) <= 0 ? 0.0 : paid / (paid + out);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _LoanRow(
                        title: title,
                        subtitle: dateFmt.format(item.loan.transactionDate),
                        statusText: _statusLabel(l10n, status),
                        statusColor: _statusColor(status),
                        amountText: item.summary.totalOutstanding.formatInr(),
                        principalText:
                            '${l10n.principalShort}: ${Money(item.loan.principalPaise).formatInr()}',
                        color: color,
                        isGiven: item.isGiven,
                        paidRatio: paidRatio.clamp(0.0, 1.0).toDouble(),
                        lowRamMode: lowRam,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  LoanDetailScreen(loanId: item.loan.id),
                            ),
                          );
                        },
                      ),
                    );
                  },
                  childCount: visible.length,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Color _statusColor(LoanAccountStatus s) => switch (s) {
        LoanAccountStatus.pending => ModernColors.amber,
        LoanAccountStatus.partiallyPaid => ModernColors.blue,
        LoanAccountStatus.overdue => SaakhColors.dangerRed,
        LoanAccountStatus.paid => SaakhColors.receiveGreen,
      };

  static String _statusLabel(AppLocalizations l10n, LoanAccountStatus status) {
    return switch (status) {
      LoanAccountStatus.pending => l10n.statusPending,
      LoanAccountStatus.partiallyPaid => l10n.statusPartiallyPaid,
      LoanAccountStatus.overdue => l10n.statusOverdue,
      LoanAccountStatus.paid => l10n.statusPaid,
    };
  }
}

// ───────────────────────── Components ─────────────────────────

class _InfoItem {
  const _InfoItem(this.icon, this.label, this.value, this.copy);

  final IconData icon;
  final String label;
  final String value;
  final String copy;
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.item, required this.onCopy});

  final _InfoItem item;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return PressableScale(
      onTap: onCopy,
      scale: 0.985,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconBubble(icon: item.icon, color: ModernColors.blue, size: 34),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.label,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: cs.onSurface.withAlpha(160),
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    item.value,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.copy_rounded,
              size: 16,
              color: cs.onSurface.withAlpha(120),
            ),
          ],
        ),
      ),
    );
  }
}

class _PersonHero extends StatelessWidget {
  const _PersonHero({
    required this.name,
    required this.subtitle,
    required this.netText,
    required this.netLabel,
    required this.netIcon,
    required this.receiveLabel,
    required this.receiveText,
    required this.giveLabel,
    required this.giveText,
    required this.ratio,
    required this.hasData,
    required this.consentText,
    required this.lowRamMode,
  });

  final String name;
  final String subtitle;
  final String netText;
  final String netLabel;
  final IconData netIcon;
  final String receiveLabel;
  final String receiveText;
  final String giveLabel;
  final String giveText;
  final double ratio;
  final bool hasData;
  final String? consentText;
  final bool lowRamMode;

  @override
  Widget build(BuildContext context) {
    return HeroCard(
      lowRamMode: lowRamMode,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withAlpha(40),
                  border: Border.all(
                    color: Colors.white.withAlpha(90),
                    width: 1.5,
                  ),
                ),
                child: Text(
                  initialOf(name),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12.5,
                        ),
                      ),
                    if (consentText != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.verified_user_rounded,
                              size: 13,
                              color: Colors.white70,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                consentText!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Icon(netIcon, color: Colors.white70, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  netLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              netText,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 34,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 16),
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
                      builder: (context, v, child) => FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: v,
                        child: ColoredBox(color: SaakhColors.receiveGreen),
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
                  color: SaakhColors.receiveGreen,
                  label: receiveLabel,
                  value: receiveText,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Legend(
                  color: SaakhColors.giveOrange,
                  label: giveLabel,
                  value: giveText,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({
    required this.color,
    required this.label,
    required this.value,
  });

  final Color color;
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
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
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

class _LoanRow extends StatelessWidget {
  const _LoanRow({
    required this.title,
    required this.subtitle,
    required this.statusText,
    required this.statusColor,
    required this.amountText,
    required this.principalText,
    required this.color,
    required this.isGiven,
    required this.paidRatio,
    required this.lowRamMode,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String statusText;
  final Color statusColor;
  final String amountText;
  final String principalText;
  final Color color;
  final bool isGiven;
  final double paidRatio;
  final bool lowRamMode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PressableScale(
      onTap: onTap,
      child: GlassCard(
        lowRamMode: lowRamMode,
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                IconBubble(
                  icon: isGiven
                      ? Icons.south_west_rounded
                      : Icons.north_east_rounded,
                  color: color,
                  size: 42,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              subtitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withAlpha(34),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              statusText,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: statusColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      amountText,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15.5,
                        color: color,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      principalText,
                      style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ],
            ),
            if (paidRatio > 0) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: paidRatio,
                  minHeight: 4,
                  backgroundColor: statusColor.withAlpha(30),
                  valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BlankScaffold extends StatelessWidget {
  const _BlankScaffold();

  @override
  Widget build(BuildContext context) {
    return GradientScaffoldBackground(
      child: const Scaffold(backgroundColor: Colors.transparent),
    );
  }
}

class _StatusScaffold extends StatelessWidget {
  const _StatusScaffold({required this.loading, required this.message});

  final bool loading;
  final String message;

  @override
  Widget build(BuildContext context) {
    return GradientScaffoldBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          scrolledUnderElevation: 0,
        ),
        body: Center(
          child: loading
              ? const CircularProgressIndicator()
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.person_off_outlined,
                        size: 48,
                        color: SaakhColors.accentTeal,
                      ),
                      const SizedBox(height: 12),
                      Text(message, textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        child: Text(
                          MaterialLocalizations.of(context).backButtonTooltip,
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}
