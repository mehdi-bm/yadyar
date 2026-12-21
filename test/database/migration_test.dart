import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:yadyar_app/database/database_helper.dart';
import 'package:yadyar_app/models/subscription_payment.dart';
import 'package:yadyar_app/repositories/subscription_repository.dart';

Future<void> _createLegacyReminders(Database db) => db.execute('''
  CREATE TABLE reminders (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    noteId INTEGER,
    title TEXT NOT NULL,
    dateTime TEXT NOT NULL,
    repeatType TEXT NOT NULL,
    isActive INTEGER NOT NULL DEFAULT 1
  )
''');

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test(
    'upgrading v6 adds tasks and reminder sounds without changing existing records',
    () async {
      final dir = await Directory.systemTemp.createTemp('yadyar_tasks_upgrade');
      addTearDown(() => dir.delete(recursive: true));
      final path = p.join(dir.path, 'test.db');
      final legacy = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 6,
          onCreate: (db, _) async {
            await _createLegacyReminders(db);
            await db.insert('reminders', {
              'title': 'یادآور قبلی',
              'dateTime': '2026-12-24T10:00:00.000',
              'repeatType': 'none',
            });
            await db.execute(
              'CREATE TABLE notes (id INTEGER PRIMARY KEY, title TEXT NOT NULL)',
            );
            await db.insert('notes', {'id': 42, 'title': 'یادداشت قبلی'});
          },
        ),
      );
      await legacy.close();

      final helper = DatabaseHelper(path: path);
      addTearDown(helper.close);
      final database = await helper.database;
      expect(await database.query('todo_tasks'), isEmpty);
      final reminder = (await database.query('reminders')).single;
      expect(reminder['title'], 'یادآور قبلی');
      expect(reminder['soundKey'], isNull);
      expect((await database.query('notes')).single['title'], 'یادداشت قبلی');
    },
  );

  test(
    'upgrading an existing v1 database adds subscription_payments without data loss',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'yadyar_migration_test',
      );
      addTearDown(() => dir.delete(recursive: true));
      final path = p.join(dir.path, 'test.db');

      // یک پایگاه‌داده نسخه ۱ (بدون جدول subscription_payments) شبیه‌سازی می‌شود،
      // دقیقاً همان چیزی که کاربران نصب‌شده قبل از این مرحله دارند.
      final v1Db = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, version) async {
            await _createLegacyReminders(db);
            await db.execute('''
            CREATE TABLE subscriptions (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              title TEXT NOT NULL,
              amount REAL NOT NULL,
              dueDate TEXT NOT NULL,
              repeatType TEXT NOT NULL,
              category TEXT NOT NULL,
              reminderDaysBefore INTEGER NOT NULL DEFAULT 0,
              isPaid INTEGER NOT NULL DEFAULT 0,
              lastPaidDate TEXT
            )
          ''');
          },
        ),
      );
      final existingId = await v1Db.insert('subscriptions', {
        'title': 'اشتراک قدیمی',
        'amount': 50000.0,
        'dueDate': DateTime(2026, 8, 1).toIso8601String(),
        'repeatType': 'monthly',
        'category': 'اینترنت',
        'reminderDaysBefore': 3,
        'isPaid': 0,
        'lastPaidDate': null,
      });
      await v1Db.close();

      // اکنون همان فایل با DatabaseHelper واقعی (نسخه ۲) باز می‌شود؛ onUpgrade باید اجرا شود.
      final helper = DatabaseHelper(path: path);
      final repository = SubscriptionRepository(databaseHelper: helper);

      final subscriptions = await repository.getAll();
      expect(subscriptions, hasLength(1));
      expect(subscriptions.first.id, existingId);
      expect(subscriptions.first.title, 'اشتراک قدیمی');

      final paymentId = await repository.insertPayment(
        SubscriptionPayment(
          subscriptionId: subscriptions.first.id!,
          paidDate: DateTime.now(),
          amount: 50000,
        ),
      );
      expect(paymentId, greaterThan(0));

      final payments = await repository.getPaymentsBySubscriptionId(
        subscriptions.first.id!,
      );
      expect(payments, hasLength(1));

      await helper.close();
    },
  );

  test(
    'upgrading an existing v2 database adds remainingOccurrences without data loss',
    () async {
      final dir = await Directory.systemTemp.createTemp(
        'yadyar_migration_test_v2',
      );
      addTearDown(() => dir.delete(recursive: true));
      final path = p.join(dir.path, 'test.db');

      // یک پایگاه‌داده نسخه ۲ (بدون ستون remainingOccurrences) شبیه‌سازی می‌شود.
      final v2Db = await databaseFactory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 2,
          onCreate: (db, version) async {
            await _createLegacyReminders(db);
            await db.execute('''
            CREATE TABLE subscriptions (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              title TEXT NOT NULL,
              amount REAL NOT NULL,
              dueDate TEXT NOT NULL,
              repeatType TEXT NOT NULL,
              category TEXT NOT NULL,
              reminderDaysBefore INTEGER NOT NULL DEFAULT 0,
              isPaid INTEGER NOT NULL DEFAULT 0,
              lastPaidDate TEXT
            )
          ''');
            await db.execute('''
            CREATE TABLE subscription_payments (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              subscriptionId INTEGER NOT NULL,
              paidDate TEXT NOT NULL,
              amount REAL NOT NULL,
              FOREIGN KEY (subscriptionId) REFERENCES subscriptions (id) ON DELETE CASCADE
            )
          ''');
          },
        ),
      );
      final existingId = await v2Db.insert('subscriptions', {
        'title': 'قسط وام',
        'amount': 2000000.0,
        'dueDate': DateTime(2026, 9, 1).toIso8601String(),
        'repeatType': 'monthly',
        'category': 'سایر',
        'reminderDaysBefore': 3,
        'isPaid': 0,
        'lastPaidDate': null,
      });
      await v2Db.close();

      final helper = DatabaseHelper(path: path);
      final repository = SubscriptionRepository(databaseHelper: helper);

      final subscriptions = await repository.getAll();
      expect(subscriptions, hasLength(1));
      expect(subscriptions.first.id, existingId);
      expect(subscriptions.first.title, 'قسط وام');
      // ستون جدید برای رکوردهای قدیمی باید null باشد (یعنی تکرار بی‌نهایت).
      expect(subscriptions.first.remainingOccurrences, isNull);

      await repository.update(
        subscriptions.first.copyWith(remainingOccurrences: 12),
      );
      final updated = await repository.getById(existingId);
      expect(updated!.remainingOccurrences, 12);

      await helper.close();
    },
  );
}
