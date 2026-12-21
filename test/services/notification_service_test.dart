import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:yadyar_app/database/database_helper.dart';
import 'package:yadyar_app/models/reminder.dart';
import 'package:yadyar_app/models/subscription.dart';
import 'package:yadyar_app/repositories/reminder_repository.dart';
import 'package:yadyar_app/repositories/subscription_repository.dart';
import 'package:yadyar_app/services/notification_service.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'updates pending alarms on upgrade and retries an interrupted change',
    () async {
      final scratch = await Directory.systemTemp.createTemp('yadyar-sound-');
      databaseFactory = databaseFactoryFfiNoIsolate;
      await databaseFactory.setDatabasesPath(scratch.path);
      addTearDown(() async {
        final path = await DatabaseHelper.instance.resolveDatabasePath();
        await DatabaseHelper.instance.close();
        await databaseFactory.deleteDatabase(path);
        await scratch.delete();
      });
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      SharedPreferences.setMockInitialValues({});

      final date = DateTime.now().add(const Duration(days: 3));
      final reminderId = await ReminderRepository().insert(
        Reminder(
          title: 'یادآور',
          dateTime: date,
          repeatType: ReminderRepeatType.daily,
        ),
      );
      final customReminderId = await ReminderRepository().insert(
        Reminder(
          title: 'یادآور با صدای اختصاصی',
          dateTime: date,
          soundKey: ReminderSound.melody.name,
        ),
      );
      final billId = await SubscriptionRepository().insert(
        Subscription(
          title: 'قبض',
          amount: 100,
          dueDate: date,
          category: 'آب',
          reminderDaysBefore: 1,
        ),
      );
      final billNotificationId = 1000000000 + billId;
      final scheduled = <Map<Object?, Object?>>[];
      var failNextBill = false;
      var cancellations = 0;
      const channel = MethodChannel(
        'dexterous.com/flutter/local_notifications',
      );
      binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        switch (call.method) {
          case 'initialize':
          case 'canScheduleExactNotifications':
            return true;
          case 'pendingNotificationRequests':
            return [
              {'id': reminderId, 'payload': 'reminder:$reminderId'},
              {'id': customReminderId, 'payload': 'reminder:$customReminderId'},
              {'id': billNotificationId, 'payload': 'subscription:$billId'},
              {'id': 42, 'payload': 'other:42'},
            ];
          case 'zonedSchedule':
            final arguments = call.arguments as Map<Object?, Object?>;
            if (failNextBill && arguments['id'] == billNotificationId) {
              failNextBill = false;
              throw PlatformException(code: 'schedule_failed');
            }
            scheduled.add(arguments);
            return null;
          case 'cancel':
            cancellations++;
            return null;
          default:
            throw UnsupportedError(call.method);
        }
      });
      addTearDown(
        () => binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );

      final notifications = NotificationService.instance;
      await notifications.initialize();
      expect(scheduled.map((call) => call['id']), [
        reminderId,
        customReminderId,
        billNotificationId,
      ]);
      expect(scheduled.first['matchDateTimeComponents'], 0);
      expect(scheduled.last['matchDateTimeComponents'], isNull);
      Map<Object?, Object?> androidDetails(Map<Object?, Object?> call) =>
          call['platformSpecifics'] as Map<Object?, Object?>;
      expect(scheduled.map((call) => androidDetails(call)['sound']), [
        'reminder_chime',
        'reminder_melody',
        'reminder_chime',
      ]);
      final originalDates = scheduled
          .map((call) => call['scheduledDateTime'])
          .toList();

      scheduled.clear();
      failNextBill = true;
      await expectLater(
        notifications.setReminderSound(ReminderSound.pulse),
        throwsA(isA<PlatformException>()),
      );
      expect(scheduled.map((call) => call['id']), [
        reminderId,
        customReminderId,
      ]);

      scheduled.clear();
      await notifications.setReminderSound(ReminderSound.pulse);
      expect(scheduled.map((call) => call['id']), [
        reminderId,
        customReminderId,
        billNotificationId,
      ]);
      expect(scheduled.map((call) => call['scheduledDateTime']), originalDates);
      expect(scheduled.map((call) => androidDetails(call)['sound']), [
        'reminder_pulse',
        'reminder_melody',
        'reminder_pulse',
      ]);
      expect(cancellations, 0);
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getString('reminder_sound'), 'pulse');
    },
  );
}
