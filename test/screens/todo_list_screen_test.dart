import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:yadyar_app/database/database_helper.dart';
import 'package:yadyar_app/models/todo_task.dart';
import 'package:yadyar_app/repositories/todo_repository.dart';
import 'package:yadyar_app/screens/todos/todo_list_screen.dart';
import 'package:yadyar_app/theme/app_theme.dart';

void main() {
  setUpAll(() => databaseFactory = databaseFactoryFfiNoIsolate);

  testWidgets('manages a saved task from creation to deletion', (tester) async {
    final database = DatabaseHelper(path: inMemoryDatabasePath);
    addTearDown(database.close);
    final repository = TodoRepository(databaseHelper: database);
    tester.view.physicalSize = const Size(393, 810);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: TodoListScreen(repository: repository),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('کار جدید'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'عنوان کار'),
      'تماس کاری',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'توضیحات (اختیاری)'),
      'پیگیری سفارش ۱۲',
    );
    final colors = AppTheme.light.extension<AppStatusColors>()!;
    for (final (label, color) in [
      ('زیاد', colors.error),
      ('معمولی', colors.warning),
      ('کم', colors.success),
    ]) {
      final chip = tester.widget<ChoiceChip>(
        find.widgetWithText(ChoiceChip, label),
      );
      expect(chip.labelStyle?.color, color);
    }
    await tester.tap(find.text('زیاد'));
    await tester.tap(find.text('ذخیره کار'));
    await tester.pumpAndSettle();
    expect((await repository.getAll()).single.priority, TodoPriority.high);
    expect(find.text('تماس کاری'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('اولویت زیاد')).style?.color,
      colors.error,
    );

    await tester.enterText(find.byType(TextField), 'سفارش 12');
    await tester.pumpAndSettle();
    expect(find.text('تماس کاری'), findsOneWidget);
    await tester.tap(find.byTooltip('پاک کردن جست‌وجو'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect((await repository.getAll()).single.isCompleted, isTrue);
    expect(find.text('تماس کاری'), findsNothing);
    await tester.tap(find.text('انجام‌شده'));
    await tester.pumpAndSettle();
    expect(find.text('تماس کاری'), findsOneWidget);

    await tester.tap(find.text('تماس کاری'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'عنوان کار'),
      'تماس با مشتری',
    );
    await tester.tap(find.text('ذخیره کار'));
    await tester.pumpAndSettle();
    expect((await repository.getAll()).single.isCompleted, isTrue);
    expect(find.text('تماس با مشتری'), findsOneWidget);

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect((await repository.getAll()).single.isCompleted, isFalse);
    await tester.tap(find.text('باز'));
    await tester.pumpAndSettle();
    expect(find.text('تماس با مشتری'), findsOneWidget);

    await tester.tap(find.text('تماس با مشتری'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('حذف کار'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حذف'));
    await tester.pumpAndSettle();
    expect(await repository.getAll(), isEmpty);
  });

  testWidgets('today filter includes due tasks and supports large text', (
    tester,
  ) async {
    final database = DatabaseHelper(path: inMemoryDatabasePath);
    addTearDown(database.close);
    final repository = TodoRepository(databaseHelper: database);
    final today = DateUtils.dateOnly(DateTime.now());
    await repository.save(TodoTask(title: 'کار امروز', dueDate: today));
    await repository.save(
      TodoTask(
        title: 'کار دیروز',
        dueDate: DateTime(today.year, today.month, today.day - 1),
      ),
    );
    tester.view.physicalSize = const Size(320, 810);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: child!,
          ),
        ),
        home: TodoListScreen(repository: repository),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('امروز'));
    await tester.pumpAndSettle();
    expect(find.text('کار امروز'), findsOneWidget);
    expect(find.text('کار دیروز'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
