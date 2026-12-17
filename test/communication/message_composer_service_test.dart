import 'package:flutter_test/flutter_test.dart';
import 'package:saakhbahi/core/money/money.dart';
import 'package:saakhbahi/services/share/message_composer_service.dart';

void main() {
  group('MessageComposerService — Templates & Native Intents', () {
    final ctx = MessageTemplateContext(
      personName: 'रमेश',
      personPhone: '9876543210',
      personEmail: 'ramesh@example.com',
      date: DateTime(2026, 12, 1),
      reason: 'दुकान सामान',
      amount: Money.fromRupees(10000),
      interest: Money.fromRupees(600),
      balance: Money.fromRupees(10600),
      myName: 'राजेश',
    );

    test('renders polite Hindi template with all placeholders filled', () {
      final text = MessageComposerService.renderTemplate(
        type: MessageTemplateType.politeBalance,
        ctx: ctx,
        languageCode: 'hi',
      );
      expect(text, contains('नमस्ते रमेश जी'));
      expect(text, contains('01/12/2026'));
      expect(text, contains('दुकान सामान'));
      expect(text, contains('₹10,000'));
      expect(text, contains('₹10,600'));
      expect(text, contains('— राजेश'));
    });

    test('builds valid SMS, Email (with Subject), and WhatsApp (+91) URIs', () {
      final sms = MessageComposerService.buildSmsUri(
        phone: ctx.personPhone,
        body: 'Test SMS',
      );
      expect(sms.scheme, 'sms');
      expect(sms.path, '9876543210');

      final mail = MessageComposerService.buildEmailUri(
        email: ctx.personEmail,
        subject: 'Account Update',
        body: 'Hello',
      );
      expect(mail.scheme, 'mailto');
      expect(mail.toString(), contains('subject=Account%20Update'));

      final wa = MessageComposerService.buildWhatsAppUri(
        phone: ctx.personPhone,
        body: 'Namaste',
      );
      expect(wa.scheme, 'whatsapp');
      expect(wa.toString(), contains('phone=919876543210'));
    });
  });
}
