import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/money/money.dart';
import '../../core/security/app_providers.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/glass_card/glass_card.dart';

final deletedPersonsProvider = StreamProvider<List<Person>>((ref) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  yield* db.watchDeletedPersons();
});

final deletedLoansProvider = StreamProvider<List<Loan>>((ref) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  yield* db.watchDeletedLoans();
});

String _t(BuildContext c, String hi, String en) =>
    Localizations.localeOf(c).languageCode == 'hi' ? hi : en;

class RecycleBinScreen extends ConsumerWidget {
  const RecycleBinScreen({super.key});

  Future<void> _guard(
    BuildContext context,
    Future<void> Function() job,
    String okMsg,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    String msg;
    try {
      await job();
      msg = okMsg;
    } catch (e) {
      msg = e.toString();
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final low = ref.watch(appPreferencesProvider).lowRamMode;
    final personsAsync = ref.watch(deletedPersonsProvider);
    final loansAsync = ref.watch(deletedLoansProvider);

    final persons = personsAsync.value ?? const <Person>[];
    final loans = loansAsync.value ?? const <Loan>[];
    final loading = (personsAsync.isLoading && !personsAsync.hasValue) ||
        (loansAsync.isLoading && !loansAsync.hasValue);
    final error = personsAsync.error ?? loansAsync.error;
    final total = persons.length + loans.length;
    final okMsg = _t(context, 'रिस्टोर हो गया', 'Restored');
    final titleStyle = Theme.of(context)
        .textTheme
        .titleMedium
        ?.copyWith(fontWeight: FontWeight.bold);

    Future<void> restoreAll() => _guard(context, () async {
          final db = await ref.read(appDatabaseProvider.future);
          for (final person in persons) {
            await db.restorePerson(person.id);
          }
          for (final loan in loans) {
            await db.restoreLoan(loan.id);
          }
        }, okMsg);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.recycleBinTitle)),
      body: GradientScaffoldBackground(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
              20, 20, 20, 20 + MediaQuery.paddingOf(context).bottom),
          children: [
            GlassCard(
              lowRamMode: low,
              child: Text(l10n.recycleBinSubtitle),
            ),
            const SizedBox(height: 16),
            if (loading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (error != null && total == 0)
              GlassCard(
                lowRamMode: low,
                child: Text(error.toString(), textAlign: TextAlign.center),
              )
            else if (total == 0)
              GlassCard(
                lowRamMode: low,
                child: Text(l10n.recycleBinEmpty, textAlign: TextAlign.center),
              )
            else ...[
              if (total > 1)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: OutlinedButton.icon(
                    onPressed: restoreAll,
                    icon: const Icon(Icons.restore_from_trash_outlined),
                    label: Text(
                        '${_t(context, 'सभी रिस्टोर करें', 'Restore all')} ($total)'),
                  ),
                ),
              if (persons.isNotEmpty) ...[
                Text(_t(context, 'लोग', 'People'), style: titleStyle),
                const SizedBox(height: 8),
                for (final person in persons)
                  _BinTile(
                    lowRam: low,
                    icon: Icons.person_off_outlined,
                    title: person.name,
                    restoreLabel: l10n.restoreBtn,
                    onRestore: () => _guard(context, () async {
                      final db = await ref.read(appDatabaseProvider.future);
                      await db.restorePerson(person.id);
                    }, okMsg),
                  ),
                const SizedBox(height: 6),
              ],
              if (loans.isNotEmpty) ...[
                Text(_t(context, 'लेन-देन', 'Loans'), style: titleStyle),
                const SizedBox(height: 8),
                for (final loan in loans)
                  _BinTile(
                    lowRam: low,
                    icon: Icons.receipt_long_outlined,
                    title:
                        '${Money(loan.principalPaise).formatInr()} — ${loan.reason ?? loan.direction}',
                    restoreLabel: l10n.restoreBtn,
                    onRestore: () => _guard(context, () async {
                      final db = await ref.read(appDatabaseProvider.future);
                      await db.restoreLoan(loan.id);
                    }, okMsg),
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _BinTile extends StatelessWidget {
  const _BinTile({
    required this.lowRam,
    required this.icon,
    required this.title,
    required this.restoreLabel,
    required this.onRestore,
  });

  final bool lowRam;
  final IconData icon;
  final String title;
  final String restoreLabel;
  final VoidCallback onRestore;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: GlassCard(
          lowRamMode: lowRam,
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(icon),
              const SizedBox(width: 12),
              Expanded(
                child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
              ),
              TextButton(onPressed: onRestore, child: Text(restoreLabel)),
            ],
          ),
        ),
      );
}
