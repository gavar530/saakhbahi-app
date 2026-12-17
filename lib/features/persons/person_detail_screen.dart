import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/money/loan_ledger_engine.dart';
import '../../core/money/money.dart';
import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/glass_card/glass_card.dart';
import '../dashboard/accounting_providers.dart';
import '../loans/add_edit_loan_screen.dart';
import '../loans/loan_detail_screen.dart';
import '../attachments/attachments_section.dart';
import 'add_edit_person_screen.dart';

class PersonDetailScreen extends ConsumerWidget {
  final int personId;

  const PersonDetailScreen({super.key, required this.personId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final persons = ref.watch(activePersonsProvider).value ?? const [];
    final person = persons.where((p) => p.id == personId).firstOrNull;
    final allLoans = ref.watch(allLoanSummariesProvider).value ?? const [];
    final personLoans =
        allLoans.where((l) => l.loan.personId == personId).toList();

    if (person == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    int receivePaise = 0;
    int givePaise = 0;
    for (final l in personLoans) {
      final out = l.summary.totalOutstanding.paise;
      if (l.isGiven) {
        receivePaise += out;
      } else {
        givePaise += out;
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(person.name),
        actions: [
          IconButton(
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
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final db = await ref.read(appDatabaseProvider.future);
              await db.softDeletePerson(person.id);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => AddEditLoanScreen(preselectedPersonId: person.id),
            ),
          );
        },
        icon: const Icon(Icons.add),
        label: Text(l10n.newEntryBtn),
      ),
      body: GradientScaffoldBackground(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 90),
          children: [
            Row(
              children: [
                Expanded(
                  child: GlassCard(
                    lowRamMode: prefs.lowRamMode,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.south_west_rounded,
                                size: 16, color: SaakhColors.receiveGreen),
                            const SizedBox(width: 4),
                            Text(
                              l10n.moneyToReceive,
                              style: const TextStyle(
                                color: SaakhColors.receiveGreen,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          Money(receivePaise).formatInr(),
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: GlassCard(
                    lowRamMode: prefs.lowRamMode,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.north_east_rounded,
                                size: 16, color: SaakhColors.giveOrange),
                            const SizedBox(width: 4),
                            Text(
                              l10n.moneyToGive,
                              style: const TextStyle(
                                color: SaakhColors.giveOrange,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          Money(givePaise).formatInr(),
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (person.phone != null ||
                person.workOrShopName != null ||
                person.fatherOrSpouseName != null ||
                person.privateNotes != null)
              GlassCard(
                lowRamMode: prefs.lowRamMode,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (person.phone != null)
                      Text('${l10n.phoneLabel}: ${person.phone}'),
                    if (person.fatherOrSpouseName != null)
                      Text('${l10n.fatherSpouseLabel}: ${person.fatherOrSpouseName}'),
                    if (person.workOrShopName != null)
                      Text('${l10n.workShopLabel}: ${person.workOrShopName}'),
                    if (person.guarantorName != null)
                      Text('${l10n.guarantorNameLabel}: ${person.guarantorName}'),
                    if (person.privateNotes != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        '${l10n.privateNotesLabel}: ${person.privateNotes}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: 14),
            AttachmentsSection(
              entityType: 'person',
              entityId: person.id,
              requireConsentForDocs: true,
            ),
            const SizedBox(height: 16),
            Text(
              l10n.transactionsHistoryTitle,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            if (personLoans.isEmpty)
              GlassCard(
                lowRamMode: prefs.lowRamMode,
                child: Text(l10n.emptyLoansTitle, textAlign: TextAlign.center),
              )
            else
              ...personLoans.map((item) {
                final color = item.isGiven
                    ? SaakhColors.receiveGreen
                    : SaakhColors.giveOrange;
                final dateStr =
                    DateFormat('dd MMM yyyy').format(item.loan.transactionDate);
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
                      lowRamMode: prefs.lowRamMode,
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
                                  item.loan.reason ??
                                      (item.isGiven
                                          ? l10n.moneyGivenLabel
                                          : l10n.moneyTakenLabel),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700),
                                ),
                                Text(
                                  '$dateStr • ${_statusLabel(l10n, item.summary.status)}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                item.summary.totalOutstanding.formatInr(),
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: color,
                                ),
                              ),
                              Text(
                                '${l10n.principalShort}: ${Money(item.loan.principalPaise).formatInr()}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  String _statusLabel(AppLocalizations l10n, LoanAccountStatus status) {
    return switch (status) {
      LoanAccountStatus.pending => l10n.statusPending,
      LoanAccountStatus.partiallyPaid => l10n.statusPartiallyPaid,
      LoanAccountStatus.overdue => l10n.statusOverdue,
      LoanAccountStatus.paid => l10n.statusPaid,
    };
  }
}
