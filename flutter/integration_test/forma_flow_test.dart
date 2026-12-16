import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forma/main.dart';
import 'package:forma/src/diary_store.dart';
import 'package:forma/src/models.dart';
import 'package:forma/src/rules.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';

Future<void> tap(WidgetTester tester, Finder target) async {
  if (target.evaluate().isEmpty) {
    final scroll = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      target,
      320,
      scrollable: scroll,
      maxScrolls: 15,
    );
  } else {
    await tester.ensureVisible(target);
  }
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> enter(WidgetTester tester, String key, String value) async {
  final field = find.byKey(Key(key));
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Силовые, кардио и питание сквозь интерфейс и SQLite', (
    tester,
  ) async {
    await initializeDateFormatting('ru');
    final workdir = await Directory.systemTemp.createTemp('forma-ios-test-');
    final file = File('${workdir.path}/test.sqlite');
    var database = DiaryDatabase(file);
    addTearDown(() async {
      await database.close();
      await workdir.delete(recursive: true);
    });
    final catalog = await loadCatalog();
    var now = DateTime(2026, 12, 15, 20);
    final day = dayKey(now);
    final example = demoDiary(catalog, day);
    final history = example.entries.map(
      (date, entry) => MapEntry(date, DayLog(weight: 82, kcal: entry.kcal)),
    );
    await database.save(example.copyWith(entries: history));

    await tester.pumpWidget(formaApp(database, catalog, clock: () => now));
    await tester.pumpAndSettle();
    expect(find.text('Тренировка A'), findsOneWidget);
    expect(find.text('Вес на следующую тренировку'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('next-load-barbell')),
        matching: find.text('42,5 кг × 8 повт.'),
      ),
      findsOneWidget,
    );
    await tap(tester, find.byKey(const Key('open-weights')));
    final legPressRow = find.byKey(const Key('weights-legpress'));
    expect(
      find.descendant(of: legPressRow, matching: find.text('55 кг × 10')),
      findsOneWidget,
    );
    await tap(tester, legPressRow);
    await tap(tester, find.byKey(const Key('edit-working-weight')));
    await enter(tester, 'planned-weight-input', '57.5');
    await tap(tester, find.byKey(const Key('save-planned-weight')));
    expect(find.text('57,5 кг × 8 повт.'), findsOneWidget);
    expect((await database.load())!.plannedWeights['legpress'], 57.5);
    await tap(tester, find.byType(BackButton));
    await tap(tester, find.byType(BackButton));
    await tap(tester, find.byKey(const Key('open-workout')));
    expect(find.text('Жим ногами'), findsOneWidget);
    expect(find.text('Сегодня 57,5 кг × 8 повт.'), findsOneWidget);

    await enter(tester, 'set-weight', '55');
    await enter(tester, 'set-reps', '10');
    await tap(tester, find.byKey(const Key('set-rir')));
    await tap(tester, find.text('2–3').last);
    await tap(tester, find.byKey(const Key('log-set')));
    expect(find.text('02:30'), findsOneWidget);
    final draft = (await database.load())!.workout!;
    expect(draft.current.sets.single.reps, 10);
    final deadline = draft.restUntil;

    // Close the widget tree and reopen the same on-device SQLite file.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await database.close();
    database = DiaryDatabase(file);
    await tester.pumpWidget(formaApp(database, catalog, clock: () => now));
    await tester.pumpAndSettle();
    expect(find.text('Продолжить тренировку'), findsOneWidget);
    await tap(tester, find.byKey(const Key('open-workout')));
    expect(find.text('02:30'), findsOneWidget);
    expect((await database.load())!.workout?.restUntil, deadline);
    await tap(tester, find.byKey(const Key('advance-exercise')));
    expect(find.text('Жим штанги лёжа'), findsOneWidget);
    expect(find.text('Сегодня 42,5 кг × 8 повт.'), findsOneWidget);
    for (var slot = 1; slot < 4; slot++) {
      await tap(tester, find.byKey(const Key('advance-exercise')));
    }
    expect((await database.load())!.workouts.first.setCount, 1);
    expect((await database.load())!.plannedWeights, isEmpty);
    expect(find.text('Тренировка B'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('next-load-legpress')),
        matching: find.text('55 кг × 10 повт.'),
      ),
      findsOneWidget,
    );

    await tap(tester, find.byKey(const Key('open-cardio')));
    await tap(tester, find.byKey(const Key('start-cardio')));
    now = now.add(const Duration(minutes: 11));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('11:00'), findsOneWidget);
    await tap(tester, find.byKey(const Key('pause-cardio')));
    now = now.add(const Duration(minutes: 3));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('11:00'), findsOneWidget);
    await tap(tester, find.byKey(const Key('pause-cardio')));
    now = now.add(const Duration(minutes: 9));
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('20:00'), findsOneWidget);
    await tap(tester, find.byKey(const Key('finish-cardio')));
    expect((await database.load())!.cardio.first.seconds, 1200);
    expect(find.text('61 мин'), findsOneWidget);

    await tap(tester, find.byKey(const Key('open-food')));
    await enter(tester, 'journal-kcal', '2140');
    await enter(tester, 'journal-protein', '155');
    await enter(tester, 'journal-fat', '60');
    await enter(tester, 'journal-carbs', '245');
    await tap(tester, find.byKey(const Key('save-entry')));
    expect((await database.load())!.entries[day]?.protein, 155);
    expect((await database.load())!.entries[day]?.kcal, 2140);

    await tap(tester, find.text('Прогресс'));
    expect(find.text('Предложение −100 ккал'), findsOneWidget);
    await tap(tester, find.byKey(const Key('apply-target')));
    await tap(tester, find.text('Подтвердить'));
    final saved = (await database.load())!;
    expect(saved.target?.kcal, example.target!.kcal - 100);
    expect(saved.phaseChanges, hasLength(1));
    expect(find.textContaining('Первый пересмотр'), findsOneWidget);
  });
}
