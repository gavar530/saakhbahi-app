import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';
import '../../services/pdf/pdf_report_service.dart';
import '../../services/share/message_composer_service.dart';
import '../../widgets/glass_card/glass_card.dart';
import '../dashboard/accounting_providers.dart';

class MessageComposerScreen extends ConsumerStatefulWidget {
  final LoanWithSummary loanWithSummary;
  final MessageTemplateType initialTemplate;

  const MessageComposerScreen({
    super.key,
    required this.loanWithSummary,
    this.initialTemplate = MessageTemplateType.politeBalance,
  });

  @override
  ConsumerState<MessageComposerScreen> createState() =>
      _MessageComposerScreenState();
}

class _MessageComposerScreenState extends ConsumerState<MessageComposerScreen> {
  late MessageTemplateType _templateType = widget.initialTemplate;
  final _subjectCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController();
  final _upiCtrl = TextEditingController();
  String _myName = '';
  String? _langOverride;
  bool _busy = false;

  String get _lang =>
      _langOverride ?? ref.read(appPreferencesProvider).locale.languageCode;
  bool get _hi => _lang == 'hi';
  String _t(String hi, String en) => _hi ? hi : en;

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
    final ctx = MessageTemplateContext.fromLoan(
      widget.loanWithSummary,
      myName: _myName,
      upiId: _upiCtrl.text,
    );
    setState(() {
      _subjectCtrl.text =
          MessageComposerService.defaultEmailSubject(ctx: ctx, languageCode: _lang);
      _bodyCtrl.text = MessageComposerService.renderTemplate(
          type: _templateType, ctx: ctx, languageCode: _lang);
    });
  }

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _bodyCtrl.dispose();
    _upiCtrl.dispose();
    super.dispose();
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _open(Future<bool> Function() launch) async {
    if (_bodyCtrl.text.trim().isEmpty) {
      _snack(_t('संदेश खाली है', 'Message is empty'));
      return;
    }
    if (!await launch()) {
      _snack(_t('ऐप नहीं खुल सका', 'Could not open the app'));
    }
  }

  Future<void> _shareText() => SharePlus.instance.share(
        ShareParams(text: _bodyCtrl.text, subject: _subjectCtrl.text),
      );

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _bodyCtrl.text));
    _snack(_t('कॉपी हो गया', 'Copied'));
  }

  Future<void> _sharePdf() async {
    setState(() => _busy = true);
    try {
      final item = widget.loanWithSummary;
      final bytes = await PdfReportService.generateLoanReceiptPdf(
        item: item,
        myName: _myName,
        upiId: _upiCtrl.text,
      );
      final file = await PdfReportService.writeTempExportFile(
        bytes: bytes,
        fileName:
            'saakhbahi_receipt_${item.loan.id}_${DateTime.now().millisecondsSinceEpoch}.pdf',
      );
      await SharePlus.instance.share(ShareParams(
        files: [XFile(file.path)],
        text: _bodyCtrl.text,
        subject: _subjectCtrl.text,
      ));
    } catch (e) {
      _snack('${_t("PDF नहीं बन सका", "PDF failed")}: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final person = widget.loanWithSummary.person;
    final len = _bodyCtrl.text.length;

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
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'hi', label: Text('हिंदी')),
                      ButtonSegment(value: 'en', label: Text('English')),
                    ],
                    selected: {_lang == 'hi' ? 'hi' : 'en'},
                    onSelectionChanged: (s) {
                      _langOverride = s.first;
                      _applyTemplate();
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<MessageTemplateType>(
                    initialValue: _templateType,
                    decoration: InputDecoration(labelText: l10n.templateLabel),
                    items: [
                      DropdownMenuItem(
                          value: MessageTemplateType.politeBalance,
                          child: Text(l10n.templatePoliteBalance)),
                      DropdownMenuItem(
                          value: MessageTemplateType.dueReminder,
                          child: Text(l10n.templateDueReminder)),
                      DropdownMenuItem(
                          value: MessageTemplateType.paymentReceived,
                          child: Text(l10n.templatePaymentThanks)),
                      DropdownMenuItem(
                          value: MessageTemplateType.fullDetails,
                          child: Text(_t('पूरा विवरण', 'Full details'))),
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
                    controller: _upiCtrl,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _applyTemplate(),
                    decoration: InputDecoration(
                      labelText: _t('आपकी UPI ID (वैकल्पिक)', 'Your UPI ID (optional)'),
                      helperText: _t('दर्ज करके Done दबाएँ — संदेश/PDF में जुड़ जाएगी',
                          'Press Done to add it to message & PDF'),
                      prefixIcon: const Icon(Icons.qr_code_2),
                    ),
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
                    minLines: 5,
                    maxLines: 12,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: l10n.messageBodyLabel,
                      counterText: '$len',
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(l10n.manualSendHint,
                      style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 16),
                  Row(children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _open(() async =>
                            MessageComposerService.launchUriExternal(
                                MessageComposerService.buildSmsUri(
                                    phone: person?.phone, body: _bodyCtrl.text))),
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
                        onPressed: () => _open(() =>
                            MessageComposerService.launchWhatsApp(
                                phone: person?.phone, body: _bodyCtrl.text)),
                        icon: const Icon(Icons.chat_outlined),
                        label: const Text('WhatsApp'),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () => _open(() =>
                        MessageComposerService.launchUriExternal(
                            MessageComposerService.buildEmailUri(
                                email: person?.email,
                                subject: _subjectCtrl.text,
                                body: _bodyCtrl.text))),
                    icon: const Icon(Icons.email_outlined),
                    label: Text(l10n.openEmailAppBtn),
                  ),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _shareText,
                        icon: const Icon(Icons.share_outlined),
                        label: Text(_t('शेयर', 'Share')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _copy,
                        icon: const Icon(Icons.copy_outlined),
                        label: Text(_t('कॉपी', 'Copy')),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: _busy ? null : _sharePdf,
                    icon: _busy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.picture_as_pdf_outlined),
                    label: Text(_t('PDF रसीद + संदेश शेयर करें',
                        'Share PDF receipt + message')),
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
