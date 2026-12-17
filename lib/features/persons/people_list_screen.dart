import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/money/money.dart';
import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/glass_card/glass_card.dart';
import '../dashboard/accounting_providers.dart';
import 'add_edit_person_screen.dart';
import 'person_detail_screen.dart';

class PeopleListScreen extends ConsumerStatefulWidget {
  const PeopleListScreen({super.key});

  @override
  ConsumerState<PeopleListScreen> createState() => _PeopleListScreenState();
}

class _PeopleListScreenState extends ConsumerState<PeopleListScreen> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final personsAsync = ref.watch(activePersonsProvider);
    final loans = ref.watch(allLoanSummariesProvider).value ?? const [];

    // Compute per-person net balance (positive = to receive, negative = to give)
    final netByPerson = <int, int>{};
    for (final l in loans) {
      final out = l.summary.totalOutstanding.paise;
      if (out <= 0) continue;
      netByPerson[l.loan.personId] =
          (netByPerson[l.loan.personId] ?? 0) + (l.isGiven ? out : -out);
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  l10n.peopleTitle,
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AddEditPersonScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: Text(l10n.addPersonBtn),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: TextField(
            onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
            decoration: InputDecoration(
              hintText: l10n.searchPeopleHint,
              prefixIcon: const Icon(Icons.search),
            ),
          ),
        ),
        Expanded(
          child: personsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text(e.toString())),
            data: (persons) {
              final filtered = _search.isEmpty
                  ? persons
                  : persons.where((p) {
                      return p.name.toLowerCase().contains(_search) ||
                          (p.phone?.toLowerCase().contains(_search) ?? false) ||
                          (p.workOrShopName?.toLowerCase().contains(_search) ??
                              false);
                    }).toList();

              if (filtered.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: GlassCard(
                      lowRamMode: prefs.lowRamMode,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.people_outline,
                              size: 48, color: SaakhColors.accentTeal),
                          const SizedBox(height: 12),
                          Text(
                            l10n.emptyPeopleTitle,
                            style: Theme.of(context).textTheme.titleMedium,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                itemCount: filtered.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, idx) {
                  final person = filtered[idx];
                  final net = netByPerson[person.id] ?? 0;
                  final isReceive = net >= 0;
                  final badgeColor = net == 0
                      ? Colors.grey
                      : (isReceive
                          ? SaakhColors.receiveGreen
                          : SaakhColors.giveOrange);

                  return InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => PersonDetailScreen(personId: person.id),
                        ),
                      );
                    },
                    child: GlassCard(
                      lowRamMode: prefs.lowRamMode,
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 22,
                            backgroundColor:
                                SaakhColors.accentTeal.withValues(alpha: 0.2),
                            child: Text(
                              person.name.characters.first.toUpperCase(),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: SaakhColors.accentTeal,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  person.name,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (person.phone != null ||
                                    person.workOrShopName != null)
                                  Text(
                                    [
                                      if (person.phone != null) person.phone!,
                                      if (person.workOrShopName != null)
                                        person.workOrShopName!,
                                    ].join(' • '),
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                Money(net.abs()).formatInr(),
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: badgeColor,
                                ),
                              ),
                              if (net != 0)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      isReceive
                                          ? Icons.south_west_rounded
                                          : Icons.north_east_rounded,
                                      size: 14,
                                      color: badgeColor,
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      isReceive
                                          ? l10n.moneyToReceive
                                          : l10n.moneyToGive,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: badgeColor,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
