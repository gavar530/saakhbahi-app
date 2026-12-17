import 'package:flutter_test/flutter_test.dart';
import 'package:saakhbahi/services/notification/notification_service.dart';

void main() {
  group('ReminderPlanner — 5-Stage Due Reminders & Lock-Screen Privacy', () {
    test('plans all 5 offsets (-7, -3, -1, 0, +1) at user-selected time', () {
      final planned = ReminderPlanner.planForLoan(
        loanId: 12,
        dueDate: DateTime(2026, 12, 25),
        reminderHour: 10,
        reminderMinute: 30,
        languageCode: 'hi',
        now: DateTime(2026, 12, 10, 8, 0),
      );

      expect(planned.length, 5);
      expect(planned.map((e) => e.offsetDays).toList(), [-7, -3, -1, 0, 1]);
      expect(planned.first.scheduledAt, DateTime(2026, 12, 18, 10, 30));
      expect(planned.last.scheduledAt, DateTime(2026, 12, 26, 10, 30));
    });

    test('skips past reminder dates cleanly without crashing', () {
      final planned = ReminderPlanner.planForLoan(
        loanId: 5,
        dueDate: DateTime(2026, 12, 20),
        reminderHour: 9,
        reminderMinute: 0,
        languageCode: 'en',
        now: DateTime(2026, 12, 19, 12, 0), // Only due day (0) and overdue (+1) remain
      );

      expect(planned.map((e) => e.offsetDays).toList(), [0, 1]);
    });

    test('lock-screen public notification hides sensitive names and amounts', () {
      final planned = ReminderPlanner.planForLoan(
        loanId: 7,
        dueDate: DateTime(2026, 12, 30),
        reminderHour: 9,
        reminderMinute: 0,
        languageCode: 'hi',
        now: DateTime(2026, 12, 1),
      );

      for (final r in planned) {
        expect(r.lockScreenPublicBody, isNot(contains('₹')));
        expect(r.unlockedBody, isNot(contains('₹')));
      }
    });
  });
}
