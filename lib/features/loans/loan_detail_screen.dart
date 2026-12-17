import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/money/money.dart';
import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/glass_card/glass_card.dart';
import '../dashboard/accounting_providers.dart';
import 'package:share_plus/share_plus.dart';
import '../../services/pdf/pdf_report_service.dart';
import '../attachments/attachments_section.dart';
import '../messages/message_composer_screen.dart';
import '../payments/add_payment_screen.dart';

class LoanDetailScreen extends ConsumerWidget {
  final int loanId;

  const LoanDetailScreen({super.key, required this.loanId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final allLoans = ref.watch(allLoanSummariesProvider).value ?? const [];
    final item = allLoans.where((l) => l.loan.id == loanId).firstOrNull;

    if (item == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final color =
        item.isGiven ? SaakhColors.receiveGreen : SaakhColors.giveOrange;

    return Scaffold(
      appBar: AppBar(
        title: Text(item.person?.name ?? l10n.entryDetailTitle),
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
          IconButton(
            tooltip: l10n.exportPdfReceiptBtn,
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () async {
              final proceed = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text(l10n.unencryptedExportTitle),
                  content: Text(l10n.unencryptedExportWarning),
                  actions: [
                    TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(l10n.cancelBtn)),
                    FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(l10n.exportProceedBtn)),
                  ],
                ),
              );
              if (proceed != true) return;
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
                ShareParams(files: [XFile(file.path)], subject: 'SaakhBahi PDF Receipt'),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final db = await ref.read(appDatabaseProvider.future);
              await db.softDeleteLoan(item.loan.id);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
      ),
      floatingActionButton: item.summary.totalOutstanding.isPositive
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
      body: GradientScaffoldBackground(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 90),
          children: [
            GlassCard(
              lowRamMode: prefs.lowRamMode,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        item.isGiven
                            ? Icons.south_west_rounded
                            : Icons.north_east_rounded,
                        color: color,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        item.isGiven
                            ? l10n.moneyToReceive
                            : l10n.moneyToGive,
                        style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    item.summary.totalOutstanding.formatInr(),
                    style: Theme.of(context)
                        .textTheme
                        .headlineMedium
                        ?.copyWith(fontWeight: FontWeight.bold, color: color),
                  ),
                  const Divider(height: 24),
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
            AttachmentsSection(
              entityType: 'loan',
              entityId: item.loan.id,
            ),
            const SizedBox(height: 16),
            Text(
              l10n.paymentHistoryTitle,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            if (item.payments.isEmpty)
              GlassCard(
                lowRamMode: prefs.lowRamMode,
                child: Text(l10n.emptyPaymentsTitle, textAlign: TextAlign.center),
              )
            else
              ...item.payments.map((pay) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GlassCard(
                    lowRamMode: prefs.lowRamMode,
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle_outline,
                            color: SaakhColors.receiveGreen),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                Money(pay.amountPaise).formatInr(),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              Text(
                                '${DateFormat('dd MMM yyyy').format(pay.paymentDate)} • ${pay.paymentMode.toUpperCase()}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              Text(
                                '${l10n.principalShort}: ${Money(pay.principalAppliedPaise).formatInr()} | ${l10n.interestShort}: ${Money(pay.interestAppliedPaise).formatInr()}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 20),
                          onPressed: () async {
                            final db = await ref.read(appDatabaseProvider.future);
                            await db.softDeletePayment(pay.id, item.loan.id);
                          },
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _RowPair extends StatelessWidget {
  final String label;
  final String value;

  const _RowPair({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
