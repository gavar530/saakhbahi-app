import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../services/share/message_composer_service.dart';
import '../../widgets/glass_card/glass_card.dart';
import '../dashboard/accounting_providers.dart';

class MessageComposerScreen extends ConsumerStatefulWidget {
  final LoanWithSummary loanWithSummary;

  const MessageComposerScreen({super.key, required this.loanWithSummary});

  @override
  ConsumerState<MessageComposerScreen> createState() =>
      _MessageComposerScreenState();
}

class _MessageComposerScreenState extends ConsumerState<MessageComposerScreen> {
  MessageTemplateType _templateType = MessageTemplateType.politeBalance;
  final _subjectCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController();
  String _myName = '';

  @override
  void initState() {
    super.initState();
    _loadSenderAndRender();
  }

  Future<void> _loadSenderAndRender() async {
    final db = await ref.read(appDatabaseProvider.future);
    final profile = await db.getUserProfile();
    if (!mounted) return;
    _myName = profile?.fullName ?? '';
    _applyTemplate();
  }

  void _applyTemplate() {
    final lang = ref.read(appPreferencesProvider).locale.languageCode;
    final item = widget.loanWithSummary;
    final ctx = MessageTemplateContext(
      personName: item.person?.name ?? '',
      personPhone: item.person?.phone,
      personEmail: item.person?.email,
      date: item.loan.transactionDate,
      reason: item.loan.reason ?? '',
      amount: item.summary.originalPrincipal,
      interest: item.summary.remainingInterest,
      balance: item.summary.totalOutstanding,
      myName: _myName,
    );
    setState(() {
      _subjectCtrl.text = MessageComposerService.defaultEmailSubject(
        ctx: ctx,
        languageCode: lang,
      );
      _bodyCtrl.text = MessageComposerService.renderTemplate(
        type: _templateType,
        ctx: ctx,
        languageCode: lang,
      );
    });
  }

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final person = widget.loanWithSummary.person;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.sendMessageTitle)),
      body: GradientScaffoldBackground(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            GlassCard(
              lowRamMode: prefs.lowRamMode,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<MessageTemplateType>(
                    initialValue: _templateType,
                    decoration: InputDecoration(labelText: l10n.templateLabel),
                    items: [
                      DropdownMenuItem(
                        value: MessageTemplateType.politeBalance,
                        child: Text(l10n.templatePoliteBalance),
                      ),
                      DropdownMenuItem(
                        value: MessageTemplateType.dueReminder,
                        child: Text(l10n.templateDueReminder),
                      ),
                      DropdownMenuItem(
                        value: MessageTemplateType.paymentReceived,
                        child: Text(l10n.templatePaymentThanks),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) {
                        _templateType = v;
                        _applyTemplate();
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _subjectCtrl,
                    decoration: InputDecoration(
                      labelText: l10n.emailSubjectLabel,
                      prefixIcon: const Icon(Icons.subject_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _bodyCtrl,
                    maxLines: 5,
                    decoration: InputDecoration(
                      labelText: l10n.messageBodyLabel,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    l10n.manualSendHint,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            final uri = MessageComposerService.buildSmsUri(
                              phone: person?.phone,
                              body: _bodyCtrl.text,
                            );
                            MessageComposerService.launchUriExternal(uri);
                          },
                          icon: const Icon(Icons.sms_outlined),
                          label: const Text('SMS'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: SaakhColors.receiveGreen,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () {
                            final uri = MessageComposerService.buildWhatsAppUri(
                              phone: person?.phone,
                              body: _bodyCtrl.text,
                            );
                            MessageComposerService.launchUriExternal(uri);
                          },
                          icon: const Icon(Icons.chat_outlined),
                          label: const Text('WhatsApp'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () {
                      final uri = MessageComposerService.buildEmailUri(
                        email: person?.email,
                        subject: _subjectCtrl.text,
                        body: _bodyCtrl.text,
                      );
                      MessageComposerService.launchUriExternal(uri);
                    },
                    icon: const Icon(Icons.email_outlined),
                    label: Text(l10n.openEmailAppBtn),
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
