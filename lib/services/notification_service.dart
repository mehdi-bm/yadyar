import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/reminder.dart';
import '../models/subscription.dart';
import '../repositories/reminder_repository.dart';
import '../repositories/subscription_repository.dart';

enum ReminderSound {
  chime('زنگ واضح', 'yadyar_reminders_chime', 'reminder_chime'),
  pulse('هشدار سه‌ضرب', 'yadyar_reminders_pulse', 'reminder_pulse'),
  bell('ناقوس', 'yadyar_reminders_bell', 'reminder_bell'),
  melody('آهنگ کوتاه', 'yadyar_reminders_melody', 'reminder_melody'),
  alert('هشدار سریع', 'yadyar_reminders_alert', 'reminder_alert'),
  system('صدای پیش‌فرض گوشی', 'yadyar_reminders');

  static ReminderSound? fromKey(String? key) =>
      values.where((sound) => sound.name == key).firstOrNull;

  const ReminderSound(this.label, this.channelId, [this._resource]);

  final String label;
  final String channelId;
  final String? _resource;

  AndroidNotificationSound? get _androidSound {
    final resource = _resource;
    return resource == null
        ? null
        : RawResourceAndroidNotificationSound(resource);
  }
}

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const _permissionRequestedKey = 'notification_permission_requested';
  static const _reminderSoundKey = 'reminder_sound';
  static const _scheduledSoundKey = 'scheduled_reminder_sound';
  static const _subscriptionIdOffset = 1000000000;
  static const _previewId = -1;
  static const _channelDescription = 'یادآوری یادداشت‌ها، اشتراک‌ها و قبض‌ها';
  static const _settingsChannel = MethodChannel('yadyar/notification_settings');

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;
  ReminderSound _reminderSound = ReminderSound.chime;

  ReminderSound get reminderSound => _reminderSound;

  static bool get supportsReminderSound =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> initialize() async {
    if (_isInitialized || kIsWeb) return;

    tz_data.initializeTimeZones();
    try {
      final localTimezone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(localTimezone.identifier));
    } on Object {
      // DateTime.now().timeZoneOffset keeps scheduling useful on an unusual
      // device timezone that is not present in the bundled timezone database.
      final offset = DateTime.now().timeZoneOffset;
      final fallback = offset == const Duration(hours: 3, minutes: 30)
          ? 'Asia/Tehran'
          : 'UTC';
      tz.setLocalLocation(tz.getLocation(fallback));
    }

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );
    await _notifications.initialize(settings: settings);
    _isInitialized = true;

    if (supportsReminderSound) {
      final preferences = await SharedPreferences.getInstance();
      final savedName = preferences.getString(_reminderSoundKey);
      _reminderSound = ReminderSound.fromKey(savedName) ?? ReminderSound.chime;
      try {
        await _applySoundToPendingNotifications(preferences);
      } on Object catch (error) {
        // Keep the new sound for future reminders and retry pending ones on launch.
        debugPrint('Could not update pending reminder sounds: $error');
      }
    }
  }

  Future<void> setReminderSound(ReminderSound sound) async {
    final preferences = await SharedPreferences.getInstance();
    if (sound != _reminderSound) {
      if (!await preferences.remove(_scheduledSoundKey) ||
          !await preferences.setString(_reminderSoundKey, sound.name)) {
        throw StateError('Could not save reminder sound');
      }
      _reminderSound = sound;
    }
    await _applySoundToPendingNotifications(preferences);
  }

  Future<void> _applySoundToPendingNotifications(
    SharedPreferences preferences,
  ) async {
    final sound = _reminderSound;
    if (preferences.getString(_scheduledSoundKey) == sound.name) return;

    final pending = await _notifications.pendingNotificationRequests();
    final reminders = ReminderRepository();
    final subscriptions = SubscriptionRepository();
    for (final request in pending) {
      // Scheduling with the same ID replaces its alarm without first canceling it.
      if (request.payload == 'reminder:${request.id}') {
        final reminder = await reminders.getById(request.id);
        if (reminder != null) await _scheduleReminder(reminder, request.id);
      } else if (request.id >= _subscriptionIdOffset) {
        final id = request.id - _subscriptionIdOffset;
        if (request.payload != 'subscription:$id') continue;
        final subscription = await subscriptions.getById(id);
        if (subscription != null) {
          await _scheduleSubscription(subscription, request.id);
        }
      }
    }
    if (!await preferences.setString(_scheduledSoundKey, sound.name)) {
      throw StateError('Could not save scheduled reminder sound');
    }
  }

  Future<bool> previewReminderSound(ReminderSound sound) async {
    final android = _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (await android?.areNotificationsEnabled() == false &&
        await android?.requestNotificationsPermission() != true) {
      return false;
    }
    await _notifications.cancel(id: _previewId);
    await _notifications.show(
      id: _previewId,
      title: 'آزمایش صدای یادآوری',
      body: sound.label,
      notificationDetails: _notificationDetails(sound, timeoutAfter: 8000),
    );
    return true;
  }

  Future<void> openReminderSoundSettings(ReminderSound sound) async {
    final details = _notificationDetails(sound).android!;
    await _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(
          AndroidNotificationChannel(
            details.channelId,
            details.channelName,
            description: details.channelDescription,
            importance: details.importance,
            playSound: details.playSound,
            sound: details.sound,
          ),
        );
    await _settingsChannel.invokeMethod<void>('open', details.channelId);
  }

  Future<void> requestPermissionOnFirstLaunch() async {
    if (!_isInitialized || kIsWeb) return;

    final preferences = await SharedPreferences.getInstance();
    if (preferences.getBool(_permissionRequestedKey) ?? false) return;

    await _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    await _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestExactAlarmsPermission();
    await _notifications
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);

    await preferences.setBool(_permissionRequestedKey, true);
  }

  Future<void> scheduleReminderNotification(Reminder reminder) async {
    final id = reminder.id;
    if (!_isInitialized || id == null) return;

    await cancelReminder(id);
    await _scheduleReminder(reminder, id);
  }

  Future<void> _scheduleReminder(Reminder reminder, int id) async {
    if (!reminder.isActive) return;

    final matchComponents = switch (reminder.repeatType) {
      ReminderRepeatType.none => null,
      ReminderRepeatType.daily => DateTimeComponents.time,
      ReminderRepeatType.weekly => DateTimeComponents.dayOfWeekAndTime,
      ReminderRepeatType.monthly => DateTimeComponents.dayOfMonthAndTime,
    };
    final scheduledDate = _nextReminderDate(reminder);
    if (scheduledDate == null) return;

    await _notifications.zonedSchedule(
      id: id,
      title: 'یادآور',
      body: reminder.title,
      scheduledDate: scheduledDate,
      notificationDetails: _notificationDetails(
        ReminderSound.fromKey(reminder.soundKey) ?? _reminderSound,
      ),
      androidScheduleMode: await _androidScheduleMode(),
      matchDateTimeComponents: matchComponents,
      payload: 'reminder:$id',
    );
  }

  Future<void> scheduleSubscriptionReminder(Subscription subscription) async {
    final id = subscription.id;
    if (!_isInitialized || id == null) return;

    await cancelReminder(id, isSubscription: true);
    await _scheduleSubscription(subscription, _subscriptionNotificationId(id));
  }

  Future<void> _scheduleSubscription(
    Subscription subscription,
    int notificationId,
  ) async {
    if (subscription.isPaid) return;

    final date = subscription.dueDate.subtract(
      Duration(days: subscription.reminderDaysBefore),
    );
    final scheduledDate = tz.TZDateTime.from(date, tz.local);
    if (!scheduledDate.isAfter(tz.TZDateTime.now(tz.local))) return;

    await _notifications.zonedSchedule(
      id: notificationId,
      title: 'یادآور سررسید',
      body:
          'سررسید ${subscription.title} تا '
          '${subscription.reminderDaysBefore} روز دیگر',
      scheduledDate: scheduledDate,
      notificationDetails: _notificationDetails(_reminderSound),
      androidScheduleMode: await _androidScheduleMode(),
      payload: 'subscription:${subscription.id}',
    );
  }

  Future<void> cancelReminder(int id, {bool isSubscription = false}) async {
    if (!_isInitialized) return;
    await _notifications.cancel(
      id: isSubscription ? _subscriptionNotificationId(id) : id,
    );
  }

  tz.TZDateTime? _nextReminderDate(Reminder reminder) {
    var date = tz.TZDateTime.from(reminder.dateTime, tz.local);
    final now = tz.TZDateTime.now(tz.local);
    if (date.isAfter(now)) return date;

    switch (reminder.repeatType) {
      case ReminderRepeatType.none:
        return null;
      case ReminderRepeatType.daily:
        do {
          date = tz.TZDateTime(
            tz.local,
            date.year,
            date.month,
            date.day + 1,
            reminder.dateTime.hour,
            reminder.dateTime.minute,
            reminder.dateTime.second,
          );
        } while (!date.isAfter(now));
      case ReminderRepeatType.weekly:
        do {
          date = tz.TZDateTime(
            tz.local,
            date.year,
            date.month,
            date.day + 7,
            reminder.dateTime.hour,
            reminder.dateTime.minute,
            reminder.dateTime.second,
          );
        } while (!date.isAfter(now));
      case ReminderRepeatType.monthly:
        do {
          var year = date.year;
          var month = date.month + 1;
          if (month > 12) {
            month = 1;
            year++;
          }
          while (reminder.dateTime.day > _daysInMonth(year, month)) {
            month++;
            if (month > 12) {
              month = 1;
              year++;
            }
          }
          date = tz.TZDateTime(
            tz.local,
            year,
            month,
            reminder.dateTime.day,
            reminder.dateTime.hour,
            reminder.dateTime.minute,
            reminder.dateTime.second,
          );
        } while (!date.isAfter(now));
    }
    return date;
  }

  int _daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

  Future<AndroidScheduleMode> _androidScheduleMode() async {
    final android = _notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final canScheduleExactly = await android?.canScheduleExactNotifications();
    return canScheduleExactly == false
        ? AndroidScheduleMode.inexactAllowWhileIdle
        : AndroidScheduleMode.exactAllowWhileIdle;
  }

  int _subscriptionNotificationId(int id) => _subscriptionIdOffset + id;

  static NotificationDetails _notificationDetails(
    ReminderSound sound, {
    int? timeoutAfter,
  }) => NotificationDetails(
    android: AndroidNotificationDetails(
      sound.channelId,
      'یادآورهای یادیار · ${sound.label}',
      channelDescription: _channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
      sound: sound._androidSound,
      timeoutAfter: timeoutAfter,
    ),
    iOS: const DarwinNotificationDetails(),
  );
}
