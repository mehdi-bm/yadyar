// Run explicitly with: flutter test test/tool/capture_store_screenshots.dart
// Uses a separate temporary database and synthetic data only.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:yadyar_app/database/database_helper.dart';
import 'package:yadyar_app/main.dart';
import 'package:yadyar_app/models/note.dart';
import 'package:yadyar_app/models/reminder.dart';
import 'package:yadyar_app/models/shopping_item.dart';
import 'package:yadyar_app/models/shopping_list.dart';
import 'package:yadyar_app/models/subscription.dart';
import 'package:yadyar_app/models/subscription_payment.dart';
import 'package:yadyar_app/repositories/note_repository.dart';
import 'package:yadyar_app/repositories/reminder_repository.dart';
import 'package:yadyar_app/repositories/shopping_list_repository.dart';
import 'package:yadyar_app/repositories/subscription_repository.dart';
import 'package:yadyar_app/theme/app_theme.dart';
import 'package:yadyar_app/widgets/app_logo.dart';

void main() {
  testWidgets('capture store screenshots with synthetic data', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    databaseFactory = databaseFactoryFfiNoIsolate;

    await tester.runAsync(() async {
      final scratch = await Directory.systemTemp.createTemp(
        'yadyar-store-demo-',
      );
      await databaseFactory.setDatabasesPath(scratch.path);
      for (final entry in {
        'Vazirmatn': 'assets/fonts/Vazirmatn-Regular.ttf',
        // Flutter tests use Ahem for text styles without an explicit family.
        // Give that fallback the same real font as the production app.
        'Ahem': 'assets/fonts/Vazirmatn-Regular.ttf',
        'MaterialIcons': 'fonts/MaterialIcons-Regular.otf',
      }.entries) {
        await (FontLoader(
          entry.key,
        )..addFont(rootBundle.load(entry.value))).load();
      }
      await _seedDemoData();
    });

    final captureKey = GlobalKey();
    final themeController = ThemeController(ThemeMode.light);
    await tester.pumpWidget(
      RepaintBoundary(
        key: captureKey,
        child: YadyarApp(themeController: themeController),
      ),
    );
    await _settle(tester);

    Future<void> capture(String name) async {
      await _settle(tester);
      expect(tester.takeException(), isNull);
      final boundary =
          captureKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 3);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final file = File('release/cafebazaar/screenshots/$name.png');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    Future<void> tab(int index) async {
      final nav = tester.widget<NavigationBar>(find.byType(NavigationBar));
      nav.onDestinationSelected!(index);
      await _settle(tester);
    }

    await capture('01-dashboard');
    await tab(1);
    await capture('02-notes');
    await tab(2);
    await capture('03-bills');
    await tab(3);
    await capture('04-shopping-lists');
    await tester.tap(find.text('خرید هفتگی'));
    await capture('05-shopping-items');
    await tester.pageBack();
    await _settle(tester);
    await tab(0);
    await tester.tap(find.byType(ThemeModeButton));
    await capture('06-dashboard-dark');

    tester.view.physicalSize = const Size(512, 512);
    tester.view.devicePixelRatio = 1;
    final iconKey = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: iconKey,
        child: const Directionality(
          textDirection: TextDirection.rtl,
          child: Center(child: AppLogo(size: 512)),
        ),
      ),
    );
    await tester.pump();
    final iconBoundary =
        iconKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final icon = await iconBoundary.toImage();
      final bytes = await icon.toByteData(format: ui.ImageByteFormat.png);
      await File(
        'release/cafebazaar/icon-512.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
      icon.dispose();
    });

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(DatabaseHelper.instance.close);
    debugDisableShadows = true;
  });
}

Future<void> _settle(WidgetTester tester) async {
  // FFI work happens outside the test's fake clock.
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
  await tester.pumpAndSettle();
}

Future<void> _seedDemoData() async {
  final notes = NoteRepository();
  final reminders = ReminderRepository();
  final bills = SubscriptionRepository();
  final shopping = ShoppingListRepository();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final demoNotes = [
    (
      'برنامه امروز',
      'مرور برنامه‌ها، مطالعه و پیاده‌روی عصرگاهی',
      'روزانه',
      0xFFFFB74D,
    ),
    (
      'کتاب‌هایی که می‌خوانم',
      'هر روز چند صفحه مطالعه؛ یادداشت نکات مهم',
      'شخصی',
      0xFF81C784,
    ),
    ('ایده‌های تازه', 'فهرست ایده‌ها برای پروژه‌های آینده', 'کار', 0xFF64B5F6),
    ('وسایل سفر', 'کتاب، لباس، شارژر و بطری آب', 'سفر', 0xFFBA68C8),
  ];
  for (var i = 0; i < demoNotes.length; i++) {
    final item = demoNotes[i];
    final id = await notes.insert(
      Note(
        title: item.$1,
        content: item.$2,
        tag: item.$3,
        isPinned: i < 2,
        colorValue: item.$4,
        createdAt: now,
        updatedAt: now.subtract(Duration(minutes: i)),
      ),
    );
    if (i == 0) {
      await reminders.insert(
        Reminder(
          noteId: id,
          title: item.$1,
          dateTime: today.add(const Duration(hours: 20)),
        ),
      );
    }
  }
  final demoBills = [
    ('قبض اینترنت', 250000.0, 2, 'اینترنت'),
    ('اشتراک کتاب', 120000.0, 5, 'اشتراک نرم‌افزار'),
    ('قبض برق', 180000.0, -2, 'برق'),
    ('اشتراک آموزش', 300000.0, 12, 'سایر'),
  ];
  for (final item in demoBills) {
    final id = await bills.insert(
      Subscription(
        title: item.$1,
        amount: item.$2,
        dueDate: today.add(Duration(days: item.$3)),
        category: item.$4,
      ),
    );
    await bills.insertPayment(
      SubscriptionPayment(
        subscriptionId: id,
        paidDate: today.subtract(const Duration(days: 5)),
        amount: item.$2,
      ),
    );
  }
  final weeklyId = await shopping.insert(
    ShoppingList(name: 'خرید هفتگی', createdAt: now, colorValue: 0xFF66BB6A),
  );
  await shopping.insert(
    ShoppingList(name: 'وسایل خانه', createdAt: now, colorValue: 0xFF42A5F5),
  );
  final items = [
    ('سیب', 'میوه و سبزیجات', '2', 'کیلوگرم', 80000.0, false),
    ('شیر', 'لبنیات', '2', 'بطری', 45000.0, false),
    ('نان', 'نان و غلات', '3', 'عدد', 15000.0, true),
    ('برنج', 'نان و غلات', '1', 'کیلوگرم', 160000.0, false),
    ('ماست', 'لبنیات', '1', 'عدد', 60000.0, true),
  ];
  for (var i = 0; i < items.length; i++) {
    final item = items[i];
    await shopping.insertItem(
      ShoppingItem(
        shoppingListId: weeklyId,
        name: item.$1,
        category: item.$2,
        quantity: item.$3,
        unit: item.$4,
        price: item.$5,
        isChecked: item.$6,
        isImportant: i == 0,
      ),
    );
  }
}
