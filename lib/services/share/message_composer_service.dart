import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/money/money.dart';
import '../../features/dashboard/accounting_providers.dart';
import '../../features/dashboard/loan_ext.dart';

enum MessageTemplateType { politeBalance, dueReminder, paymentReceived, fullDetails }

class MessageTemplateContext {
  final String personName;
  final String? personPhone;
  final String? personEmail;
  final DateTime date;
  final String reason;
  final Money amount;
  final Money interest; // remaining interest
  final Money balance;
  final String myName;
  final Money? totalInterest;
  final Money? paid;
  final Money? waiver;
  final DateTime? dueDate;
  final String? upiId;
  final bool isGiven;

  const MessageTemplateContext({
    required this.personName,
    this.personPhone,
    this.personEmail,
    required this.date,
    required this.reason,
    required this.amount,
    required this.interest,
    required this.balance,
    required this.myName,
    this.totalInterest,
    this.paid,
    this.waiver,
    this.dueDate,
    this.upiId,
    this.isGiven = true,
  });

  factory MessageTemplateContext.fromLoan(
    LoanWithSummary i, {
    required String myName,
    String? upiId,
  }) =>
      MessageTemplateContext(
        personName: i.partyName,
        personPhone: i.person?.phone,
        personEmail: i.person?.email,
        date: i.loan.transactionDate,
        reason: i.loan.reason ?? '',
        amount: i.summary.originalPrincipal,
        interest: i.summary.remainingInterest,
        balance: i.summary.totalOutstanding,
        myName: myName,
        totalInterest: i.summary.totalInterestAccrued,
        paid: i.summary.totalPaid,
        waiver: i.summary.totalWaiver,
        dueDate: i.loan.dueDate,
        upiId: upiId,
        isGiven: i.isGiven,
      );
}

/// Builds polite, editable Hindi/English ledger messages and launches the
/// phone's native SMS, Email or WhatsApp app so the user always presses Send.
/// Never requests SEND_SMS permission.
class MessageComposerService {
  static String _m(Money x) => '₹${x.formatInr().replaceFirst('₹', '').trim()}';

  static String renderTemplate({
    required MessageTemplateType type,
    required MessageTemplateContext ctx,
    required String languageCode,
  }) {
    final hi = languageCode == 'hi';
    final df = DateFormat('dd/MM/yyyy');
    final dateStr = df.format(ctx.date);
    final amount = _m(ctx.amount);
    final interest = _m(ctx.interest);
    final balance = _m(ctx.balance);
    final paid = _m(ctx.paid ?? Money(0));
    final waiver = _m(ctx.waiver ?? Money(0));
    final totalInt = _m(ctx.totalInterest ?? ctx.interest);
    final reason = ctx.reason.trim().isEmpty
        ? (hi ? 'लेन-देन' : 'ledger entry')
        : ctx.reason.trim();
    final sender = ctx.myName.trim().isEmpty ? 'SaakhBahi' : ctx.myName.trim();
    final name = ctx.personName;
    final due = ctx.dueDate == null ? null : df.format(ctx.dueDate!);
    final upi = (ctx.upiId ?? '').trim();

    if (type == MessageTemplateType.fullDetails) {
      final lines = hi
          ? [
              '📒 हिसाब विवरण — SaakhBahi',
              'नाम: $name',
              'तारीख: $dateStr',
              'कारण: $reason',
              'मूल राशि: $amount',
              'कुल ब्याज: $totalInt',
              'भुगतान हुआ: $paid',
              if ((ctx.waiver?.paise ?? 0) != 0) 'छूट: $waiver',
              'कुल बकाया: $balance',
              if (due != null) 'देय तिथि: $due',
              if (upi.isNotEmpty && ctx.isGiven) 'UPI: $upi',
              '— $sender',
            ]
          : [
              '📒 Account Details — SaakhBahi',
              'Name: $name',
              'Date: $dateStr',
              'Reason: $reason',
              'Principal: $amount',
              'Total interest: $totalInt',
              'Paid so far: $paid',
              if ((ctx.waiver?.paise ?? 0) != 0) 'Waiver: $waiver',
              'Balance ${ctx.isGiven ? "due" : "payable"}: $balance',
              if (due != null) 'Due date: $due',
              if (upi.isNotEmpty && ctx.isGiven) 'UPI: $upi',
              '— $sender',
            ];
      return lines.join('\n');
    }

    // Money Taken (user owes the other person): wording must flip.
    if (!ctx.isGiven) {
      final dueTxt = due == null ? '' : (hi ? ', देय तिथि $due' : ', due $due');
      if (type == MessageTemplateType.paymentReceived) {
        return hi
            ? 'नमस्ते $name जी, $reason के लिए मैंने अब तक $paid का भुगतान किया है। शेष देय $balance। — $sender'
            : 'Hello $name, I have paid $paid so far for $reason. Remaining payable: $balance. — $sender';
      }
      return hi
          ? 'नमस्ते $name जी, $dateStr के $reason का हिसाब: कुल $amount, भुगतान $paid, शेष देय $balance$dueTxt। — $sender'
          : 'Hello $name, account for $reason ($dateStr): total $amount, paid $paid, remaining payable $balance$dueTxt. — $sender';
    }

    if (hi) {
      return switch (type) {
        MessageTemplateType.politeBalance =>
          'नमस्ते $name जी, $dateStr को $reason के लिए $amount दर्ज हैं (ब्याज: $interest)। आज तक बाकी $balance। — $sender',
        MessageTemplateType.dueReminder =>
          'नमस्ते $name जी, विनम्र स्मरण: $dateStr के $reason ($amount) का कुल बकाया $balance है${due == null ? '' : ' (देय तिथि: $due)'}। सुविधा अनुसार भुगतान की पुष्टि करें। — $sender',
        _ =>
          'नमस्ते $name जी, आपके भुगतान के लिए धन्यवाद। $reason खाते में अब शेष बकाया $balance है। — $sender',
      };
    }
    return switch (type) {
      MessageTemplateType.politeBalance =>
        'Hello $name, $amount is recorded on $dateStr for $reason (interest: $interest). Balance due as of today: $balance. — $sender',
      MessageTemplateType.dueReminder =>
        'Hello $name, a gentle reminder regarding $reason ($amount dated $dateStr). Current balance due is $balance${due == null ? '' : ' (due $due)'}. — $sender',
      _ =>
        'Hello $name, thank you for your payment. Your updated remaining balance for $reason is $balance. — $sender',
    };
  }

  static String defaultEmailSubject({
    required MessageTemplateContext ctx,
    required String languageCode,
  }) {
    final b = _m(ctx.balance);
    return languageCode == 'hi'
        ? 'हिसाब विवरण: ${ctx.personName} ($b)'
        : 'Account Update: ${ctx.personName} ($b)';
  }

  /// Plain-text summary of many entries, for the Share sheet.
  static String statementShareText({
    required String title,
    required List<LoanWithSummary> items,
    required String myName,
    required String languageCode,
    String? filterNote,
    int maxLines = 40,
  }) {
    final hi = languageCode == 'hi';
    final df = DateFormat('dd/MM/yy');
    int rec = 0, give = 0, intr = 0, paid = 0, overdue = 0;
    for (final i in items) {
      final o = i.summary.totalOutstanding.paise;
      i.isGiven ? rec += o : give += o;
      intr += i.summary.totalInterestAccrued.paise;
      paid += i.summary.totalPaid.paise;
      if (i.isOverdue) overdue++;
    }
    final b = StringBuffer()
      ..writeln('📒 SaakhBahi — $title')
      ..writeln('${hi ? "तैयार करने वाला" : "Prepared by"}: ${myName.trim().isEmpty ? "SaakhBahi User" : myName.trim()} • ${df.format(DateTime.now())}');
    if ((filterNote ?? '').isNotEmpty) b.writeln(filterNote);
    b
      ..writeln('')
      ..writeln('${hi ? "कुल लेना" : "To receive"}: ${_m(Money(rec))}')
      ..writeln('${hi ? "कुल देना" : "To give"}: ${_m(Money(give))}')
      ..writeln('${hi ? "नेट" : "Net"}: ${_m(Money(rec - give))}')
      ..writeln('${hi ? "ब्याज" : "Interest"}: ${_m(Money(intr))} • ${hi ? "भुगतान" : "Paid"}: ${_m(Money(paid))}')
      ..writeln('${hi ? "एंट्री" : "Entries"}: ${items.length} • ${hi ? "लेट" : "Overdue"}: $overdue')
      ..writeln('');
    var n = 0;
    for (final i in items) {
      if (n++ >= maxLines) {
        b.writeln(hi
            ? '… और ${items.length - maxLines} एंट्री (पूरी सूची PDF में)'
            : '… +${items.length - maxLines} more (see PDF)');
        break;
      }
      final due = i.loan.dueDate == null ? '' : ' • ${df.format(i.loan.dueDate!)}';
      final flag = i.isOverdue ? ' ⚠' : (i.isSettled ? ' ✔' : '');
      b.writeln('$n. ${i.partyName} — ${i.isGiven ? (hi ? "दिया" : "Given") : (hi ? "लिया" : "Taken")} — ${_m(i.summary.totalOutstanding)}$due$flag');
    }
    return b.toString().trimRight();
  }

  /// Normalizes phone for WhatsApp (adds 91 for Indian 10-digit numbers).
  static String normalizePhoneForWhatsApp(String rawPhone) {
    var d = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (d.startsWith('00')) d = d.substring(2);
    if (d.length == 10) return '91$d';
    if (d.length == 11 && d.startsWith('0')) return '91${d.substring(1)}';
    return d;
  }

  static Uri buildSmsUri({required String? phone, required String body}) {
    final clean = (phone ?? '').replaceAll(RegExp(r'[^0-9+]'), '');
    // Manual encoding: Uri(queryParameters) turns spaces into '+', which SMS apps show literally.
    return Uri.parse('sms:$clean?body=${Uri.encodeComponent(body)}');
  }

  static Uri buildEmailUri({
    required String? email,
    required String subject,
    required String body,
  }) {
    final query = 'subject=${Uri.encodeComponent(subject)}'
        '&body=${Uri.encodeComponent(body)}';
    return Uri.parse('mailto:${(email ?? '').trim()}?$query');
  }

  static Uri buildWhatsAppUri({required String? phone, required String body}) {
    final n = phone == null ? '' : normalizePhoneForWhatsApp(phone);
    final enc = Uri.encodeComponent(body);
    return n.isEmpty
        ? Uri.parse('whatsapp://send?text=$enc')
        : Uri.parse('whatsapp://send?phone=$n&text=$enc');
  }

  static Future<bool> launchUriExternal(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  /// WhatsApp app first, wa.me web link as fallback (e.g. WhatsApp Business only).
  static Future<bool> launchWhatsApp({required String? phone, required String body}) async {
    if (await launchUriExternal(buildWhatsAppUri(phone: phone, body: body))) {
      return true;
    }
    final n = phone == null ? '' : normalizePhoneForWhatsApp(phone);
    return launchUriExternal(
      Uri.parse('https://wa.me/$n?text=${Uri.encodeComponent(body)}'),
    );
  }
}
