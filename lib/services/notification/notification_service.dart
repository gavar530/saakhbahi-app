import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Standard reminder offsets requested by SaakhBahi:
/// 7 days before, 3 days before, 1 day before, on due date, and 1 day overdue.
const List<int> kReminderOffsetDays = [-7, -3, -1, 0, 1];

class PlannedReminder {
  final int loanId;
  final int offsetDays;
  final int notificationId;
  final DateTime scheduledAt;

  /// Private body shown only when device is unlocked.
  final String unlockedTitle;
  final String unlockedBody;

  /// Generic privacy-safe text shown on Android Lock Screen (hides name & amount!).
  final String lockScreenPublicTitle;
  final String lockScreenPublicBody;

  const PlannedReminder({
    required this.loanId,
    required this.offsetDays,
    required this.notificationId,
    required this.scheduledAt,
    required this.unlockedTitle,
    required this.unlockedBody,
    required this.lockScreenPublicTitle,
    required this.lockScreenPublicBody,
  });
}

/// Pure, testable planner for due-date reminder schedules.
class ReminderPlanner {
  /// Generates a deterministic, collision-free 32-bit notification ID per (loanId, offsetDays).
  static int notificationIdFor(int loanId, int offsetDays) {
    final offsetBucket = offsetDays + 10; // maps -7..+1 -> 3..11
    return (loanId * 20) + offsetBucket;
  }

  /// Plans upcoming reminders for a loan using the user's preferred [hour]:[minute].
  /// Skips any reminder whose scheduled timestamp is already in the past relative to [now].
  static List<PlannedReminder> planForLoan({
    required int loanId,
    required DateTime dueDate,
    required int reminderHour,
    required int reminderMinute,
    required String languageCode,
    required DateTime now,
  }) {
    final dueDay = DateTime(dueDate.year, dueDate.month, dueDate.day);
    final isHindi = languageCode == 'hi';
    final planned = <PlannedReminder>[];

    for (final offset in kReminderOffsetDays) {
      final targetDay = dueDay.add(Duration(days: offset));
      final scheduledAt = DateTime(
        targetDay.year,
        targetDay.month,
        targetDay.day,
        reminderHour.clamp(0, 23),
        reminderMinute.clamp(0, 59),
      );
      if (!scheduledAt.isAfter(now)) continue;

      final unlockedTitle = isHindi ? 'SaakhBahi भुगतान रिमाइंडर' : 'SaakhBahi Payment Reminder';
      final unlockedBody = _bodyForOffset(offset, isHindi);

      // Lock-screen public strings NEVER include person names or rupee amounts.
      final publicTitle = isHindi ? 'SaakhBahi' : 'SaakhBahi';
      final publicBody = isHindi
          ? 'आपके पास एक निजी रिमाइंडर है। देखने के लिए ऐप अनलॉक करें।'
          : 'You have a private reminder. Unlock app to view details.';

      planned.add(
        PlannedReminder(
          loanId: loanId,
          offsetDays: offset,
          notificationId: notificationIdFor(loanId, offset),
          scheduledAt: scheduledAt,
          unlockedTitle: unlockedTitle,
          unlockedBody: unlockedBody,
          lockScreenPublicTitle: publicTitle,
          lockScreenPublicBody: publicBody,
        ),
      );
    }

    return planned;
  }

  static String _bodyForOffset(int offset, bool isHindi) {
    if (isHindi) {
      return switch (offset) {
        -7 => 'भुगतान की तारीख 7 दिन बाद है। विवरण देखने के लिए ऐप खोलें।',
        -3 => 'भुगतान की तारीख 3 दिन बाद है। विवरण देखने के लिए ऐप खोलें।',
        -1 => 'कल भुगतान की तारीख है। विवरण देखने के लिए ऐप खोलें।',
        0 => 'आज भुगतान की तारीख है। विवरण देखने के लिए ऐप खोलें।',
        _ => 'भुगतान की तारीख निकल चुकी है (Overdue)। विवरण देखने के लिए ऐप खोलें।',
      };
    }
    return switch (offset) {
      -7 => 'A payment due date is in 7 days. Open app to view details.',
      -3 => 'A payment due date is in 3 days. Open app to view details.',
      -1 => 'A payment due date is tomorrow. Open app to view details.',
      0 => 'A payment due date is today. Open app to view details.',
      _ => 'A payment is now overdue. Open app to view details.',
    };
  }
}

class NotificationPermissionStatus {
  final bool notificationsGranted;
  final bool exactAlarmGranted;

  const NotificationPermissionStatus({
    required this.notificationsGranted,
    required this.exactAlarmGranted,
  });
}

/// Offline local notification service for SaakhBahi.
///
/// Key guarantees:
/// - Lock-screen privacy (`NotificationVisibility.private`) hides sensitive info.
/// - Graceful degradation when notification or exact-alarm permission is denied.
/// - Works across device reboots & app updates via Manifest boot receivers.
class NotificationService {
  static const String _channelId = 'saakhbahi_due_reminders_v1';
  static const String _channelName = 'Payment Reminders';
  static const String _channelDesc =
      'Offline due-date reminders for SaakhBahi private ledger';
  static const MethodChannel _securityChannel =
      MethodChannel('com.saakhbahi.app/security');

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  NotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  Future<void> initialize() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: androidInit);
    await _plugin.initialize(settings);
    _initialized = true;
  }

  /// Requests Android 13+ notification permission and checks exact alarm capability.
  /// Never throws if denied — app continues functioning normally.
  Future<NotificationPermissionStatus> requestPermissions() async {
    await initialize();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) {
      return const NotificationPermissionStatus(
        notificationsGranted: false,
        exactAlarmGranted: false,
      );
    }

    bool notifOk = false;
    bool exactOk = false;
    try {
      notifOk = (await android.requestNotificationsPermission()) ?? false;
    } catch (_) {}
    try {
      exactOk = (await android.canScheduleExactNotifications()) ?? false;
    } catch (_) {}

    return NotificationPermissionStatus(
      notificationsGranted: notifOk,
      exactAlarmGranted: exactOk,
    );
  }

  Future<bool> requestExactAlarmPermission() async {
    await initialize();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return false;
    try {
      return (await android.requestExactAlarmsPermission()) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Opens Android Battery Optimization settings so reminders fire reliably on
  /// aggressive OEM ROMs (MIUI, OneUI, ColorOS, FunTouchOS).
  Future<void> openBatteryOptimizationSettings() async {
    try {
      await _securityChannel.invokeMethod<bool>('openBatteryOptimizationSettings');
    } catch (_) {}
  }

  /// Schedules a list of [PlannedReminder] entries, falling back automatically
  /// to inexact scheduling when Exact Alarm permission is not granted.
  Future<List<PlannedReminder>> scheduleReminders(
    List<PlannedReminder> reminders,
  ) async {
    await initialize();
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final canExact =
        (await android?.canScheduleExactNotifications()) ?? false;
    final scheduleMode = canExact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    final scheduled = <PlannedReminder>[];
    for (final item in reminders) {
      try {
        final tzTime = tz.TZDateTime.from(item.scheduledAt, tz.local);
        final details = NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: _channelDesc,
            importance: Importance.high,
            priority: Priority.high,
            visibility: NotificationVisibility.private,
            category: AndroidNotificationCategory.reminder,
          ),
        );

        await _plugin.zonedSchedule(
          item.notificationId,
          item.unlockedTitle,
          item.unlockedBody,
          tzTime,
          details,
          androidScheduleMode: scheduleMode,
          payload: 'loan:${item.loanId}',
        );
        scheduled.add(item);
      } catch (_) {
        // Keep app operational even if OS denies scheduling.
      }
    }
    return scheduled;
  }

  /// Cancels all 5 standard reminder notifications for a specific loan.
  Future<void> cancelRemindersForLoan(int loanId) async {
    await initialize();
    for (final offset in kReminderOffsetDays) {
      try {
        await _plugin.cancel(ReminderPlanner.notificationIdFor(loanId, offset));
      } catch (_) {}
    }
  }
}
