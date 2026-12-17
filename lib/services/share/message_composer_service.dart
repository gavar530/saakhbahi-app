import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/money/money.dart';

enum MessageTemplateType {
  politeBalance,
  dueReminder,
  paymentReceived,
}

class MessageTemplateContext {
  final String personName;
  final String? personPhone;
  final String? personEmail;
  final DateTime date;
  final String reason;
  final Money amount;
  final Money interest;
  final Money balance;
  final String myName;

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
  });
}

/// Builds polite, editable Hindi/English ledger messages and launches the
/// phone's native SMS, Email, or WhatsApp app so the user always presses Send.
/// Never requests SEND_SMS permission.
class MessageComposerService {
  static String renderTemplate({
    required MessageTemplateType type,
    required MessageTemplateContext ctx,
    required String languageCode,
  }) {
    final dateStr = DateFormat('dd/MM/yyyy').format(ctx.date);
    final amountStr = ctx.amount.formatInr().replaceFirst('₹', '');
    final interestStr = ctx.interest.formatInr().replaceFirst('₹', '');
    final balanceStr = ctx.balance.formatInr().replaceFirst('₹', '');
    final reason = ctx.reason.trim().isEmpty
        ? (languageCode == 'hi' ? 'लेन-देन' : 'ledger entry')
        : ctx.reason.trim();
    final sender = ctx.myName.trim().isEmpty ? 'SaakhBahi' : ctx.myName.trim();

    if (languageCode == 'hi') {
      return switch (type) {
        MessageTemplateType.politeBalance =>
          'नमस्ते ${ctx.personName} जी, $dateStr को $reason के लिए ₹$amountStr दर्ज हैं (ब्याज: ₹$interestStr)। आज तक बाकी ₹$balanceStr। — $sender',
        MessageTemplateType.dueReminder =>
          'नमस्ते ${ctx.personName} जी, विनम्र स्मरण: $dateStr के $reason (₹$amountStr) का कुल बकाया ₹$balanceStr है। सुविधा अनुसार भुगतान की पुष्टि करें। — $sender',
        MessageTemplateType.paymentReceived =>
          'नमस्ते ${ctx.personName} जी, आपके भुगतान के लिए धन्यवाद। $reason खाते में अब शेष बकाया ₹$balanceStr है। — $sender',
      };
    }

    return switch (type) {
      MessageTemplateType.politeBalance =>
        'Hello ${ctx.personName}, ₹$amountStr is recorded on $dateStr for $reason (interest: ₹$interestStr). Balance due as of today: ₹$balanceStr. — $sender',
      MessageTemplateType.dueReminder =>
        'Hello ${ctx.personName}, a gentle reminder regarding $reason (₹$amountStr dated $dateStr). Current balance due is ₹$balanceStr. — $sender',
      MessageTemplateType.paymentReceived =>
        'Hello ${ctx.personName}, thank you for your payment. Your updated remaining balance for $reason is ₹$balanceStr. — $sender',
    };
  }

  static String defaultEmailSubject({
    required MessageTemplateContext ctx,
    required String languageCode,
  }) {
    if (languageCode == 'hi') {
      return 'हिसाब विवरण: ${ctx.personName} (${ctx.balance.formatInr()})';
    }
    return 'Account Update: ${ctx.personName} (${ctx.balance.formatInr()})';
  }

  /// Normalizes phone digits for WhatsApp (defaults 10-digit Indian numbers to +91).
  static String normalizePhoneForWhatsApp(String rawPhone) {
    final digits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 10) return '91$digits';
    return digits;
  }

  static Uri buildSmsUri({required String? phone, required String body}) {
    final cleanPhone = (phone ?? '').replaceAll(RegExp(r'[^0-9+]'), '');
    return Uri(
      scheme: 'sms',
      path: cleanPhone,
      queryParameters: {'body': body},
    );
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
    final normalized = phone == null ? '' : normalizePhoneForWhatsApp(phone);
    final encoded = Uri.encodeComponent(body);
    if (normalized.isEmpty) {
      return Uri.parse('whatsapp://send?text=$encoded');
    }
    return Uri.parse('whatsapp://send?phone=$normalized&text=$encoded');
  }

  static Future<bool> launchUriExternal(Uri uri) async {
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
