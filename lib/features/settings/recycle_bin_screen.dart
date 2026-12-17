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

class RecycleBinScreen extends ConsumerWidget {
  const RecycleBinScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final deletedPersons = ref.watch(deletedPersonsProvider).value ?? const [];
    final deletedLoans = ref.watch(deletedLoansProvider).value ?? const [];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.recycleBinTitle)),
      body: GradientScaffoldBackground(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            GlassCard(
              lowRamMode: prefs.lowRamMode,
              child: Text(l10n.recycleBinSubtitle),
            ),
            const SizedBox(height: 16),
            if (deletedPersons.isEmpty && deletedLoans.isEmpty)
              GlassCard(
                lowRamMode: prefs.lowRamMode,
                child: Text(l10n.recycleBinEmpty, textAlign: TextAlign.center),
              ),
            ...deletedPersons.map((p) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GlassCard(
                    lowRamMode: prefs.lowRamMode,
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        const Icon(Icons.person_off_outlined),
                        const SizedBox(width: 12),
                        Expanded(child: Text(p.name)),
                        TextButton(
                          onPressed: () async {
                            final db = await ref.read(appDatabaseProvider.future);
                            await db.restorePerson(p.id);
                          },
                          child: Text(l10n.restoreBtn),
                        ),
                      ],
                    ),
                  ),
                )),
            ...deletedLoans.map((l) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: GlassCard(
                    lowRamMode: prefs.lowRamMode,
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        const Icon(Icons.receipt_long_outlined),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '${Money(l.principalPaise).formatInr()} — ${l.reason ?? l.direction}',
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            final db = await ref.read(appDatabaseProvider.future);
                            await db.restoreLoan(l.id);
                          },
                          child: Text(l10n.restoreBtn),
                        ),
                      ],
                    ),
                  ),
                )),
          ],
        ),
      ),
    );
  }
}
