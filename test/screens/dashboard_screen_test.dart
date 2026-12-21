import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:yadyar_app/database/database_helper.dart';
import 'package:yadyar_app/models/note.dart';
import 'package:yadyar_app/models/reminder.dart';
import 'package:yadyar_app/models/shopping_item.dart';
import 'package:yadyar_app/models/shopping_list.dart';
import 'package:yadyar_app/models/subscription.dart';
import 'package:yadyar_app/providers/notes_provider.dart';
import 'package:yadyar_app/repositories/note_repository.dart';
import 'package:yadyar_app/repositories/reminder_repository.dart';
import 'package:yadyar_app/repositories/shopping_list_repository.dart';
import 'package:yadyar_app/repositories/subscription_repository.dart';
import 'package:yadyar_app/screens/dashboard_screen.dart';
import 'package:yadyar_app/screens/notes/note_edit_screen.dart';
import 'package:yadyar_app/screens/reminders/reminder_edit_screen.dart';
import 'package:yadyar_app/screens/reminders/reminders_screen.dart';
import 'package:yadyar_app/screens/support/support_screen.dart';
import 'package:yadyar_app/theme/app_theme.dart';

void main() {
  setUpAll(() {
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  late DatabaseHelper databaseHelper;

  setUp(() {
    databaseHelper = DatabaseHelper(path: inMemoryDatabasePath);
  });

  tearDown(() async {
    await databaseHelper.close();
  });

  testWidgets('dashboard captions sit below their icons at phone widths', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    for (final (width, scale) in [(360.0, 1.0), (320.0, 2.0)]) {
      tester.view.physicalSize = Size(width, 720);
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => ThemeController(),
          child: MaterialApp(
            theme: AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: child!,
              ),
            ),
            home: DashboardScreen(
              onNavigateToTab: (_) {},
              noteRepository: NoteRepository(databaseHelper: databaseHelper),
              reminderRepository: ReminderRepository(
                databaseHelper: databaseHelper,
              ),
              subscriptionRepository: SubscriptionRepository(
                databaseHelper: databaseHelper,
              ),
              shoppingRepository: ShoppingListRepository(
                databaseHelper: databaseHelper,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      const captions = [
        (Icons.help_outline, 'پشتیبانی'),
        (Icons.brightness_auto_outlined, 'تم'),
      ];
      final appBar = find.byType(AppBar);
      for (final (icon, label) in captions) {
        final labelFinder = find.descendant(
          of: appBar,
          matching: find.text(label),
        );
        final button = find.descendant(
          of: appBar,
          matching: find.widgetWithIcon(IconButton, icon),
        );
        expect(labelFinder, findsOneWidget);
        expect(button.hitTestable(), findsOneWidget);
        final iconFinder = find.descendant(
          of: button,
          matching: find.byIcon(icon),
        );
        expect(
          tester.getTopLeft(labelFinder).dy,
          greaterThan(tester.getBottomLeft(iconFinder).dy),
        );
        expect(
          tester.getCenter(labelFinder).dx,
          closeTo(tester.getCenter(iconFinder).dx, 1),
        );
      }
      expect(tester.takeException(), isNull);
    }
  }, variant: const TargetPlatformVariant({TargetPlatform.android}));

  testWidgets('dashboard shortcuts open distinct note and reminder editors', (
    tester,
  ) async {
    final notes = NoteRepository(databaseHelper: databaseHelper);
    final reminders = ReminderRepository(databaseHelper: databaseHelper);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeController()),
          ChangeNotifierProvider(
            create: (_) => NotesProvider(
              noteRepository: notes,
              reminderRepository: reminders,
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: DashboardScreen(
            onNavigateToTab: (_) {},
            noteRepository: notes,
            reminderRepository: reminders,
            subscriptionRepository: SubscriptionRepository(
              databaseHelper: databaseHelper,
            ),
            shoppingRepository: ShoppingListRepository(
              databaseHelper: databaseHelper,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('یادداشت'));
    await tester.pumpAndSettle();
    expect(find.byType(NoteEditScreen), findsOneWidget);
    expect(find.text('صدای یادآور'), findsNothing);
    final enableReminder = find.text('افزودن یادآور');
    await tester.scrollUntilVisible(
      enableReminder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(enableReminder);
    await tester.pumpAndSettle();
    final noteSound = find.text('صدای یادآور');
    await tester.scrollUntilVisible(
      noteSound,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(noteSound);
    await tester.pumpAndSettle();
    await tester.tap(noteSound);
    await tester.pumpAndSettle();
    expect(
      find.widgetWithText(RadioListTile<String>, 'پیش‌فرض برنامه'),
      findsOneWidget,
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('یادآور'));
    await tester.pumpAndSettle();
    expect(find.byType(ReminderEditScreen), findsOneWidget);
    expect(find.byType(NoteEditScreen), findsNothing);
    const title = 'تماس فردا';
    await tester.enterText(find.byType(TextFormField), title);
    await tester.tap(find.text('روزانه'));
    await tester.ensureVisible(find.text('صدای یادآور'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('صدای یادآور'));
    await tester.pumpAndSettle();
    final melody = find.text('آهنگ کوتاه');
    await tester.ensureVisible(melody);
    await tester.pumpAndSettle();
    await tester.tap(melody);
    final confirmSound = find.text('انتخاب صدا');
    await tester.scrollUntilVisible(confirmSound, 160);
    await tester.ensureVisible(confirmSound);
    await tester.pumpAndSettle();
    await tester.tap(confirmSound);
    await tester.pumpAndSettle();
    expect(find.text('آهنگ کوتاه'), findsOneWidget);
    final save = find.text('ذخیره یادآور');
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pumpAndSettle();

    final reminder = (await reminders.getAll()).single;
    expect(reminder.title, title);
    expect(reminder.noteId, isNull);
    expect(reminder.repeatType, ReminderRepeatType.daily);
    expect(reminder.soundKey, 'melody');
    expect(await notes.getAll(), isEmpty);

    final viewAll = find.text('مشاهده همه').first;
    await tester.ensureVisible(viewAll);
    await tester.tap(viewAll);
    await tester.pumpAndSettle();
    expect(find.byType(RemindersScreen), findsOneWidget);
    await tester.tap(find.text(title));
    await tester.pumpAndSettle();
    expect(find.text('ویرایش یادآور'), findsOneWidget);
    expect(find.text('آهنگ کوتاه'), findsOneWidget);
  }, variant: const TargetPlatformVariant({TargetPlatform.android}));

  testWidgets(
    'dashboard reflects real reminders, overdue bills and shopping lists',
    (tester) async {
      final noteRepo = NoteRepository(databaseHelper: databaseHelper);
      final reminderRepo = ReminderRepository(databaseHelper: databaseHelper);
      final subscriptionRepo = SubscriptionRepository(
        databaseHelper: databaseHelper,
      );
      final shoppingRepo = ShoppingListRepository(
        databaseHelper: databaseHelper,
      );
      final now = DateTime.now();

      final noteId = await noteRepo.insert(
        Note(
          title: 'یادداشت با یادآور امروز',
          content: '',
          tag: '',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await reminderRepo.insert(
        Reminder(noteId: noteId, title: 'یادآوری امروز', dateTime: now),
      );

      await subscriptionRepo.insert(
        Subscription(
          title: 'قبض برق خانه',
          amount: 500000,
          dueDate: now.subtract(const Duration(days: 3)),
          repeatType: SubscriptionRepeatType.monthly,
          category: 'برق',
        ),
      );

      final listId = await shoppingRepo.insert(
        ShoppingList(name: 'خرید هفتگی', createdAt: now),
      );
      await shoppingRepo.insertItem(
        ShoppingItem(
          shoppingListId: listId,
          name: 'نان',
          category: 'نان و غلات',
        ),
      );

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => ThemeController(),
          child: MaterialApp(
            theme: AppTheme.light,
            home: DashboardScreen(
              onNavigateToTab: (_) {},
              noteRepository: noteRepo,
              reminderRepository: reminderRepo,
              subscriptionRepository: subscriptionRepo,
              shoppingRepository: shoppingRepo,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      // خلاصه بالای صفحه: ۱ یادآور امروز، ۱ قبض معوق و ۱ آیتم خرید باقی‌مانده.
      expect(find.text('۱'), findsNWidgets(3));

      // میان‌برها و کارت مالی بالای بخش‌ها هستند؛ برای دیدن هر بخش اسکرول می‌کنیم.
      await tester.dragUntilVisible(
        find.text('یادداشت با یادآور امروز'),
        find.byType(ListView).first,
        const Offset(0, -200),
      );
      expect(find.text('یادداشت با یادآور امروز'), findsOneWidget);
      await tester.dragUntilVisible(
        find.text('قبض برق خانه'),
        find.byType(ListView).first,
        const Offset(0, -200),
      );
      expect(find.text('قبض برق خانه'), findsOneWidget);

      // بخش خرید در انتهای صفحه است؛ محتوای بیشتر بالای آن (سرآمد
      // خوش‌آمدگویی، کارت‌های بزرگ‌تر) ممکن است آن را بیرون از ناحیه
      // realize پیش‌فرض sliver در ویوپورت تست قرار دهد، پس اسکرول می‌کنیم.
      await tester.dragUntilVisible(
        find.textContaining('خرید هفتگی'),
        find.byType(ListView),
        const Offset(0, -300),
      );
      expect(find.textContaining('خرید هفتگی'), findsOneWidget);
    },
  );

  testWidgets('support entry point in the app bar opens the support screen', (
    tester,
  ) async {
    final noteRepo = NoteRepository(databaseHelper: databaseHelper);
    final reminderRepo = ReminderRepository(databaseHelper: databaseHelper);
    final subscriptionRepo = SubscriptionRepository(
      databaseHelper: databaseHelper,
    );
    final shoppingRepo = ShoppingListRepository(databaseHelper: databaseHelper);

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ThemeController(),
        child: MaterialApp(
          theme: AppTheme.light,
          home: DashboardScreen(
            onNavigateToTab: (_) {},
            noteRepository: noteRepo,
            reminderRepository: reminderRepo,
            subscriptionRepository: subscriptionRepo,
            shoppingRepository: shoppingRepo,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('پشتیبان'), findsNothing);
    expect(find.text('برنامه‌ها'), findsNothing);
    expect(find.text('صدا'), findsNothing);
    await tester.tap(find.widgetWithIcon(IconButton, Icons.help_outline));
    await tester.pumpAndSettle();

    expect(find.byType(SupportScreen), findsOneWidget);
    expect(find.text('ارسال گزارش خطا'), findsWidgets);
    expect(find.text('درخواست تبلیغ'), findsWidgets);
    expect(find.text('پشتیبان‌گیری و بازیابی'), findsOneWidget);
    expect(find.text('سایر اپلیکیشن‌های کاربردی'), findsOneWidget);
  });

  testWidgets('shows quick actions, the finance card and pinned notes', (
    tester,
  ) async {
    final noteRepo = NoteRepository(databaseHelper: databaseHelper);
    final subscriptionRepo = SubscriptionRepository(
      databaseHelper: databaseHelper,
    );
    final now = DateTime.now();
    await noteRepo.insert(
      Note(
        title: 'رمز وای‌فای',
        content: 'یادداشت سنجاق‌شده',
        tag: '',
        isPinned: true,
        createdAt: now,
        updatedAt: now,
        colorValue: 0xFF42A5F5,
      ),
    );
    await subscriptionRepo.insert(
      Subscription(
        title: 'اینترنت',
        amount: 250000,
        dueDate: now,
        category: 'اینترنت',
      ),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => ThemeController(),
        child: MaterialApp(
          theme: AppTheme.light,
          home: DashboardScreen(
            onNavigateToTab: (_) {},
            noteRepository: noteRepo,
            reminderRepository: ReminderRepository(
              databaseHelper: databaseHelper,
            ),
            subscriptionRepository: subscriptionRepo,
            shoppingRepository: ShoppingListRepository(
              databaseHelper: databaseHelper,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final label in ['یادداشت', 'یادآور', 'قبض', 'لیست خرید']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.textContaining('وضعیت مالی'), findsOneWidget);
    expect(find.text('امروز ۱ قبض عقب‌افتاده دارید'), findsNothing);

    await tester.dragUntilVisible(
      find.text('رمز وای‌فای'),
      find.byType(ListView).first,
      const Offset(0, -200),
    );
    expect(find.text('رمز وای‌فای'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
