import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/money/interest_calculator.dart';
import '../../core/money/loan_ledger_engine.dart';
import '../../core/money/money.dart';
import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../services/pdf/pdf_report_service.dart';
import '../../widgets/glass_card/glass_card.dart';
import '../../widgets/modern/modern_ui.dart';
import '../attachments/attachments_section.dart';
import '../dashboard/accounting_providers.dart';
import '../messages/message_composer_screen.dart';
import '../payments/add_payment_screen.dart';
import '../persons/person_detail_screen.dart';

/// Bilingual helper for the NEW strings in this file (no ARB changes needed).
class _T {
  _T(BuildContext context) : _hi = isHindi(context);

  final bool _hi;

  String get notFound =>
      _hi ? 'यह एंट्री नहीं मिली' : 'This entry could not be found';
  String get actionFailed =>
      _hi ? 'कुछ गलत हो गया। फिर कोशिश करें।' : 'Something went wrong. Try again.';
  String get shareSummary => _hi ? 'सारांश शेयर करें' : 'Share summary';
  String get terms => _hi ? 'शर्तें' : 'Terms';
  String get interest => _hi ? 'ब्याज' : 'Interest';
  String get dueDate => _hi ? 'देय तिथि' : 'Due date';
  String get collateral => _hi ? 'गिरवी / जमानत' : 'Collateral';
  String get witness => _hi ? 'गवाह' : 'Witness';
  String get payment => _hi ? 'भुगतान का तरीका' : 'Payment mode';
  String get dueToday => _hi ? 'आज देय' : 'Due today';
  String dueIn(int d) => _hi ? '$d दिन में देय' : 'Due in $d day${d == 1 ? '' : 's'}';
  String overdueBy(int d) =>
      _hi ? '$d दिन से बकाया' : 'Overdue by $d day${d == 1 ? '' : 's'}';
  String repaid(int pct) => _hi ? '$pct% चुकता' : '$pct% repaid';
  String get deleteEntryTitle => _hi ? 'यह एंट्री हटाएँ?' : 'Delete this entry?';
  String get deleteEntryBody => _hi
      ? 'इस एंट्री और इसके भुगतान सूची से हट जाएँगे।'
      : 'This entry and its payments will be removed from your list.';
  String get deletePaymentTitle =>
      _hi ? 'यह भुगतान हटाएँ?' : 'Delete this payment?';
  String get deletePaymentBody => _hi
      ? 'हटाने पर बकाया राशि फिर से बढ़ जाएगी।'
      : 'The outstanding amount will go back up.';
  String get exporting => _hi ? 'PDF बन रही है…' : 'Preparing PDF…';
}

class LoanDetailScreen extends ConsumerStatefulWidget {
  final int loanId;

  const LoanDetailScreen({super.key, required this.loanId});

  @override
  ConsumerState<LoanDetailScreen> createState() => _LoanDetailScreenState();
}

class _LoanDetailScreenState extends ConsumerState<LoanDetailScreen> {
  bool _exporting = false;
  bool _leaving = false;

  @override
  Widget build(BuildContext context) {
    if (_leaving) return const _BlankScaffold();

    final l10n = AppLocalizations.of(context);
    final t = _T(context);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final lowRam = ref.watch(appPreferencesProvider).lowRamMode;

    final loansAsync = ref.watch(allLoanSummariesProvider);
    final allLoans = loansAsync.value ?? const [];
    final item = allLoans.where((l) => l.loan.id == widget.loanId).firstOrNull;

    if (item == null) {
      return _StatusScaffold(
        loading: loansAsync.isLoading && !loansAsync.hasValue,
        message: t.notFound,
      );
    }

    final dateFmt = DateFormat('dd MMM yyyy');
    final color =
        item.isGiven ? SaakhColors.receiveGreen : SaakhColors.giveOrange;
    final status = item.summary.status;
    final outstanding = item.summary.totalOutstanding;
    final paidPaise = item.summary.totalPaid.paise;
    final repaidRatio = (paidPaise + outstanding.paise) <= 0
        ? 0.0
        : (paidPaise / (paidPaise + outstanding.paise)).clamp(0.0, 1.0).toDouble();
    final personName = item.person?.name ?? l10n.entryDetailTitle;

    // ── due countdown ──
    final due = item.loan.dueDate;
    String? dueText;
    Color dueColor = SaakhColors.accentTeal;
    if (due != null && status != LoanAccountStatus.paid) {
      final days = DateUtils.dateOnly(due)
          .difference(DateUtils.dateOnly(DateTime.now()))
          .inDays;
      if (days < 0) {
        dueText = t.overdueBy(-days);
        dueColor = SaakhColors.dangerRed;
      } else if (days == 0) {
        dueText = t.dueToday;
        dueColor = ModernColors.amber;
      } else {
        dueText = t.dueIn(days);
        dueColor = days <= 3 ? ModernColors.amber : SaakhColors.accentTeal;
      }
    }

    // ── actions (closures keep the strongly-typed `item`) ──
    Future<void> exportPdf() async {
      if (_exporting) return;
      final proceed = await showConfirm(
        context,
        title: l10n.unencryptedExportTitle,
        body: l10n.unencryptedExportWarning,
        confirmLabel: l10n.exportProceedBtn,
        cancelLabel: l10n.cancelBtn,
      );
      if (!proceed || !mounted) return;

      setState(() => _exporting = true);
      try {
        final db = await ref.read(appDatabaseProvider.future);
        final profile = await db.getUserProfile();
        final bytes = await PdfReportService.generateLoanReceiptPdf(
          item: item,
          myName: profile?.fullName ?? '',
        );
        final file = await PdfReportService.writeTempExportFile(
          bytes: bytes,
          fileName: 'saakhbahi_receipt_${item.loan.id}.pdf',
        );
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(file.path)],
            subject: 'SaakhBahi PDF Receipt',
          ),
        );
      } catch (e, st) {
        debugPrint('PDF export failed: $e\n$st');
        if (mounted) showAppSnack(context, t.actionFailed);
      } finally {
        if (mounted) setState(() => _exporting = false);
      }
    }

    Future<void> shareSummary() async {
      try {
        final reason = item.loan.reason?.trim();
        final buf = StringBuffer()
          ..writeln(personName)
          ..writeln(
            '${item.isGiven ? l10n.moneyToReceive : l10n.moneyToGive}: ${outstanding.formatInr()}',
          )
          ..writeln(
            '${l10n.originalPrincipalLabel}: ${item.summary.originalPrincipal.formatInr()}',
          )
          ..writeln(
            '${l10n.totalPaidLabel}: ${item.summary.totalPaid.formatInr()}',
          )
          ..writeln(dateFmt.format(item.loan.transactionDate));
        if (reason != null && reason.isNotEmpty) buf.writeln(reason);
        if (due != null) buf.writeln('${t.dueDate}: ${dateFmt.format(due)}');
        await SharePlus.instance.share(
          ShareParams(text: buf.toString().trim(), subject: personName),
        );
      } catch (e, st) {
        debugPrint('Share summary failed: $e\n$st');
        if (mounted) showAppSnack(context, t.actionFailed);
      }
    }

    Future<void> deleteLoan() async {
      final ok = await showConfirm(
        context,
        title: t.deleteEntryTitle,
        body: t.deleteEntryBody,
        confirmLabel: MaterialLocalizations.of(context).deleteButtonTooltip,
        cancelLabel: l10n.cancelBtn,
        destructive: true,
      );
      if (!ok || !mounted) return;
      setState(() => _leaving = true);
      try {
        final db = await ref.read(appDatabaseProvider.future);
        await db.softDeleteLoan(item.loan.id);
        if (!mounted) return;
        Navigator.of(context).pop();
      } catch (e, st) {
        debugPrint('Delete loan failed: $e\n$st');
        if (!mounted) return;
        setState(() => _leaving = false);
        showAppSnack(context, t.actionFailed);
      }
    }

    Future<void> deletePayment(int paymentId) async {
      final ok = await showConfirm(
        context,
        title: t.deletePaymentTitle,
        body: t.deletePaymentBody,
        confirmLabel: MaterialLocalizations.of(context).deleteButtonTooltip,
        cancelLabel: l10n.cancelBtn,
        destructive: true,
      );
      if (!ok || !mounted) return;
      try {
        final db = await ref.read(appDatabaseProvider.future);
        await db.softDeletePayment(paymentId, item.loan.id);
      } catch (e, st) {
        debugPrint('Delete payment failed: $e\n$st');
        if (mounted) showAppSnack(context, t.actionFailed);
      }
    }

    // ── terms rows (only meaningful, non-empty ones) ──
    InterestMode? mode;
    for (final m in InterestMode.values) {
      if (m.dbValue == item.loan.interestMode) mode = m;
    }
    InterestType? type;
    for (final m in InterestType.values) {
      if (m.dbValue == item.loan.interestType) type = m;
    }
    TimeCalcMode? calc;
    for (final m in TimeCalcMode.values) {
      if (m.dbValue == item.loan.timeCalcMode) calc = m;
    }
    final hasInterest = mode != null && mode != InterestMode.none;
    final bps = item.loan.interestRateBps;
    final rateText = bps % 100 == 0
        ? (bps ~/ 100).toString()
        : (bps / 100).toStringAsFixed(2);
    final modeLabel = mode == InterestMode.rupeesPer100PerMonth
        ? l10n.interestPer100Month
        : l10n.interestAnnualPercent;
    final typeLabel = type == InterestType.compound
        ? l10n.interestCompound
        : l10n.interestSimple;
    final calcLabel =
        calc == TimeCalcMode.days ? l10n.timeDays : l10n.timeFullMonths;
    final collateral = item.loan.collateralDesc?.trim();
    final witness = item.loan.witnessName?.trim();

    final terms = <_TermItem>[
      if (due != null)
        _TermItem(Icons.event_rounded, t.dueDate, dateFmt.format(due)),
      if (hasInterest) ...[
        _TermItem(Icons.percent_rounded, t.interest, '$modeLabel • $rateText'),
        _TermItem(Icons.functions_rounded, l10n.interestTypeLabel, typeLabel),
        _TermItem(Icons.timelapse_rounded, l10n.timeCalcLabel, calcLabel),
      ],
      _TermItem(
        Icons.payments_outlined,
        t.payment,
        item.loan.paymentMode.toUpperCase(),
      ),
      if (collateral != null && collateral.isNotEmpty)
        _TermItem(Icons.shield_outlined, t.collateral, collateral),
      if (witness != null && witness.isNotEmpty)
        _TermItem(Icons.visibility_outlined, t.witness, witness),
    ];

    final payments = [...item.payments]
      ..sort((a, b) => b.paymentDate.compareTo(a.paymentDate));

    final reason = item.loan.reason?.trim();
    final heroColors = item.isGiven ? ModernColors.receive : ModernColors.give;

    return GradientScaffoldBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          scrolledUnderElevation: 0,
          title: Text(personName, maxLines: 1, overflow: TextOverflow.ellipsis),
          actions: [
            IconButton(
              tooltip: l10n.sendMessageTitle,
              icon: const Icon(Icons.send_outlined),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MessageComposerScreen(loanWithSummary: item),
                  ),
                );
              },
            ),
            _exporting
                ? const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14),
                    child: Center(
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.2),
                      ),
                    ),
                  )
                : IconButton(
                    tooltip: l10n.exportPdfReceiptBtn,
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    onPressed: exportPdf,
                  ),
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'share') shareSummary();
                if (v == 'delete') deleteLoan();
              },
              itemBuilder: (context) => [
                PopupMenuItem<String>(
                  value: 'share',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.ios_share_rounded),
                    title: Text(t.shareSummary),
                  ),
                ),
                PopupMenuItem<String>(
                  value: 'delete',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.delete_outline,
                      color: SaakhColors.dangerRed,
                    ),
                    title: Text(
                      MaterialLocalizations.of(context).deleteButtonTooltip,
                      style: TextStyle(color: SaakhColors.dangerRed),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        floatingActionButton: outstanding.isPositive
            ? FloatingActionButton.extended(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AddPaymentScreen(loanWithSummary: item),
                    ),
                  );
                },
                icon: const Icon(Icons.payments_outlined),
                label: Text(l10n.addPaymentBtn),
              )
            : null,
        body: ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
          children: [
            // ── hero ──
            HeroCard(
              colors: heroColors,
              lowRamMode: lowRam,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(36),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              item.isGiven
                                  ? Icons.south_west_rounded
                                  : Icons.north_east_rounded,
                              size: 15,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              item.isGiven
                                  ? l10n.moneyToReceive
                                  : l10n.moneyToGive,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _statusLabel(l10n, status),
                          style: TextStyle(
                            color: _statusColor(status),
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      outstanding.formatInr(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 38,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (reason != null && reason.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      reason,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                  const SizedBox(height: 18),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween<double>(begin: 0, end: repaidRatio),
                      duration: const Duration(milliseconds: 900),
                      curve: Curves.easeOutCubic,
                      builder: (context, v, child) => LinearProgressIndicator(
                        value: v,
                        minHeight: 8,
                        backgroundColor: Colors.white24,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          t.repaid((repaidRatio * 100).round()),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        dateFmt.format(item.loan.transactionDate),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                  if (dueText != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.schedule_rounded, size: 16, color: dueColor),
                          const SizedBox(width: 6),
                          Text(
                            dueText,
                            style: TextStyle(
                              color: dueColor,
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            // ── person shortcut ──
            if (item.person != null)
              PressableScale(
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          PersonDetailScreen(personId: item.loan.personId),
                    ),
                  );
                },
                child: GlassCard(
                  lowRamMode: lowRam,
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      AvatarBubble(
                        initial: initialOf(personName),
                        color: SaakhColors.accentTeal,
                        size: 42,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              personName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if ((item.person?.phone ?? '').trim().isNotEmpty)
                              Text(
                                item.person!.phone!,
                                style: theme.textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: cs.onSurface.withAlpha(140),
                      ),
                    ],
                  ),
                ),
              ),
            if (item.person != null) const SizedBox(height: 14),
            // ── breakdown ──
            GlassCard(
              lowRamMode: lowRam,
              child: Column(
                children: [
                  _RowPair(
                    label: l10n.originalPrincipalLabel,
                    value: item.summary.originalPrincipal.formatInr(),
                  ),
                  _RowPair(
                    label: l10n.remainingPrincipalLabel,
                    value: item.summary.remainingPrincipal.formatInr(),
                  ),
                  _RowPair(
                    label: l10n.remainingInterestLabel,
                    value: item.summary.remainingInterest.formatInr(),
                  ),
                  _RowPair(
                    label: l10n.totalPaidLabel,
                    value: item.summary.totalPaid.formatInr(),
                    valueColor: SaakhColors.receiveGreen,
                  ),
                  if (item.summary.totalWaiver.isPositive)
                    _RowPair(
                      label: l10n.waiverLabel,
                      value: item.summary.totalWaiver.formatInr(),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            // ── terms ──
            GlassCard(
              lowRamMode: lowRam,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionTitle(
                    icon: Icons.description_outlined,
                    title: t.terms,
                    color: ModernColors.violet,
                  ),
                  const SizedBox(height: 8),
                  for (final row in terms) _TermRow(item: row),
                ],
              ),
            ),
            const SizedBox(height: 14),
            AttachmentsSection(entityType: 'loan', entityId: item.loan.id),
            const SizedBox(height: 20),
            Text(
              l10n.paymentHistoryTitle,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            if (payments.isEmpty)
              GlassCard(
                lowRamMode: lowRam,
                child: Text(
                  l10n.emptyPaymentsTitle,
                  textAlign: TextAlign.center,
                ),
              )
            else
              for (final pay in payments)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _PaymentCard(
                    amountText: Money(pay.amountPaise).formatInr(),
                    metaText:
                        '${dateFmt.format(pay.paymentDate)} • ${pay.paymentMode.toUpperCase()}',
                    principalText:
                        '${l10n.principalShort}: ${Money(pay.principalAppliedPaise).formatInr()}',
                    interestText:
                        '${l10n.interestShort}: ${Money(pay.interestAppliedPaise).formatInr()}',
                    principalPaise: pay.principalAppliedPaise,
                    interestPaise: pay.interestAppliedPaise,
                    deleteTooltip:
                        MaterialLocalizations.of(context).deleteButtonTooltip,
                    lowRamMode: lowRam,
                    onDelete: () => deletePayment(pay.id),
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

class _RowPair extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _RowPair({required this.label, required this.value, this.valueColor});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: cs.onSurface.withAlpha(190)),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            style: TextStyle(fontWeight: FontWeight.w800, color: valueColor),
          ),
        ],
      ),
    );
  }
}

class _TermItem {
  const _TermItem(this.icon, this.label, this.value);

  final IconData icon;
  final String label;
  final String value;
}

class _TermRow extends StatelessWidget {
  const _TermRow({required this.item});

  final _TermItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBubble(icon: item.icon, color: ModernColors.violet, size: 34),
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
                Text(
                  item.value,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentCard extends StatelessWidget {
  const _PaymentCard({
    required this.amountText,
    required this.metaText,
    required this.principalText,
    required this.interestText,
    required this.principalPaise,
    required this.interestPaise,
    required this.deleteTooltip,
    required this.lowRamMode,
    required this.onDelete,
  });

  final String amountText;
  final String metaText;
  final String principalText;
  final String interestText;
  final int principalPaise;
  final int interestPaise;
  final String deleteTooltip;
  final bool lowRamMode;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = principalPaise + interestPaise;
    final principalFlex =
        total <= 0 ? 1 : principalPaise.clamp(0, total).toInt();
    final interestFlex = total <= 0 ? 0 : interestPaise.clamp(0, total).toInt();

    return GlassCard(
      lowRamMode: lowRamMode,
      padding: const EdgeInsets.fromLTRB(14, 14, 6, 14),
      child: Row(
        children: [
          IconBubble(
            icon: Icons.check_circle_outline,
            color: SaakhColors.receiveGreen,
            size: 42,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  amountText,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(metaText, style: theme.textTheme.bodySmall),
                const SizedBox(height: 8),
                if (total > 0)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: SizedBox(
                      height: 5,
                      child: Row(
                        children: [
                          if (principalFlex > 0)
                            Expanded(
                              flex: principalFlex,
                              child: ColoredBox(color: ModernColors.blue),
                            ),
                          if (interestFlex > 0)
                            Expanded(
                              flex: interestFlex,
                              child: ColoredBox(color: ModernColors.violet),
                            ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 12,
                  runSpacing: 2,
                  children: [
                    _Dot(color: ModernColors.blue, text: principalText),
                    _Dot(color: ModernColors.violet, text: interestText),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: deleteTooltip,
            icon: const Icon(Icons.delete_outline, size: 20),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          text,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11.5),
        ),
      ],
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
                        Icons.receipt_long_outlined,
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
