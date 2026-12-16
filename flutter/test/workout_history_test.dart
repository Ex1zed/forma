import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forma/main.dart';
import 'package:forma/src/diary_store.dart';
import 'package:forma/src/models.dart';
import 'package:forma/src/rules.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('history edits update the record, next workout and SQLite', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final temp = Directory.systemTemp.createTempSync('forma-history-test-');
    final file = File('${temp.path}/history.sqlite');
    var database = DiaryDatabase(file);
    addTearDown(() async {
      await database.close();
      await temp.delete(recursive: true);
    });
    final clock = DateTime(2026, 12, 16, 12);
    final day = dayKey(clock);
    final catalog = (await tester.runAsync(() async {
      await initializeDateFormatting('ru');
      final catalog = await loadCatalog();
      await database.save(demoDiary(catalog, day));
      return catalog;
    }))!;

    await tester.pumpWidget(formaApp(database, catalog, clock: () => clock));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    await tester.runAsync(() => container.read(diaryProvider.future));
    await tester.pumpAndSettle();

    final suggestion = find.byKey(const Key('next-load-barbell'));
    final benchRow = find.byKey(const Key('weights-barbell'));
    const editBench = ValueKey(('edit-recorded-set', 1, 0));
    expect(
      find.descendant(of: suggestion, matching: find.text('42,5 кг × 8 повт.')),
      findsOneWidget,
    );

    await _tap(tester, find.text('Прогресс'));
    await _tap(tester, find.byKey(const ValueKey(('workout-history', 0))));
    await _tap(tester, find.byKey(editBench));
    await tester.enterText(find.byKey(const Key('recorded-set-weight')), '45');
    await tester.enterText(find.byKey(const Key('recorded-set-reps')), '9');
    await _tap(tester, find.byKey(const Key('save-recorded-set')));
    expect(find.text('45 кг × 9'), findsOneWidget);

    await _tap(tester, find.byType(BackButton));
    await _tap(tester, find.text('Сегодня'));
    expect(
      find.descendant(of: suggestion, matching: find.text('45 кг × 9 повт.')),
      findsOneWidget,
    );
    await _tap(tester, find.byKey(const Key('open-weights')));
    expect(
      find.descendant(of: benchRow, matching: find.text('45 кг × 9')),
      findsOneWidget,
    );

    await _tap(tester, benchRow);
    await _tap(tester, find.byKey(editBench).first);
    await tester.enterText(
      find.byKey(const Key('recorded-set-weight')),
      '38,5',
    );
    await _tap(tester, find.byKey(const Key('save-recorded-set')));
    await _tap(tester, find.byType(BackButton));
    expect(
      find.descendant(of: benchRow, matching: find.text('40 кг × 12')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: benchRow, matching: find.text('38,5 кг × 9 повт.')),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await database.close();
      database = DiaryDatabase(file);
      final saved = (await database.load())!;
      final benchSets = saved.workouts.first.slots[1].sets;
      expect(benchSets.first.toJson(), const SetLog(38.5, 9, Rir.mid).toJson());
      expect(benchSets.last.toJson(), const SetLog(40, 12, Rir.mid).toJson());
      expect(saved.workouts.length, 3);
    });
  });
}
