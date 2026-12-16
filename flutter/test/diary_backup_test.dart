import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:forma/main.dart';
import 'package:forma/src/backup_page.dart';
import 'package:forma/src/diary_backup.dart';
import 'package:forma/src/diary_store.dart';
import 'package:forma/src/models.dart';
import 'package:forma/src/rules.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final clock = DateTime(2026, 12, 16, 12);
  final day = dayKey(clock);

  test(
    'backup pauses a running cardio timer and rejects incompatible files',
    () async {
      final catalog = await loadCatalog();
      final start = clock.subtract(const Duration(minutes: 2));
      final source = demoDiary(catalog, day).copyWith(
        timer: CardioTimer('walk', 900, 45, start.millisecondsSinceEpoch),
      );
      final backup = DiaryBackup.create(source, clock);
      final restored = DiaryBackup.decode(backup.encode(), catalog).diary;
      expect(source.timer!.runningSince, start.millisecondsSinceEpoch);
      expect(restored.timer!.runningSince, isNull);
      expect(restored.timer!.seconds, 165);
      expect(restored.toJson(), backup.diary.toJson());
      final document = jsonDecode(backup.encode()) as Json;
      expect(
        () => DiaryBackup.decode(
          jsonEncode({...document, 'version': 2}),
          catalog,
        ),
        throwsFormatException,
      );
      expect(
        () => DiaryBackup.decode(
          jsonEncode({
            ...document,
            'diary': {
              ...source.toJson(),
              'plannedWeights': {'unknown-exercise': 20},
            },
          }),
          catalog,
        ),
        throwsFormatException,
      );
    },
  );

  testWidgets('a first-launch restore keeps workout A and queues B', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final temp = Directory.systemTemp.createTempSync('forma-backup-test-');
    final file = File('${temp.path}/diary.sqlite');
    var database = DiaryDatabase(file);
    addTearDown(() async {
      await database.close();
      await temp.delete(recursive: true);
    });
    final catalog = (await tester.runAsync(() async {
      await initializeDateFormatting('ru');
      return loadCatalog();
    }))!;
    final demo = demoDiary(catalog, day);
    final source = newDiary(demo.profile!, day).copyWith(
      workouts: [demo.workouts.first],
      nextWorkout: 1,
      entries: demo.entries,
      cardio: demo.cardio,
      plannedWeights: {'barbell': 42.5},
    );
    final backup = DiaryBackup.create(source, clock);
    var copyToImport = backup.encode();
    Json? exported;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(diaryFiles, (call) async {
      switch (call.method) {
        case 'import':
          return Uint8List.fromList(utf8.encode(copyToImport));
        case 'export':
          exported = Map<String, Object?>.from(call.arguments as Map);
          return true;
      }
      fail('Unexpected file operation ${call.method}');
    });
    addTearDown(() => messenger.setMockMethodCallHandler(diaryFiles, null));

    await tester.pumpWidget(formaApp(database, catalog, clock: () => clock));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    await tester.runAsync(() => container.read(diaryProvider.future));
    await tester.pumpAndSettle();

    await _tap(tester, find.byKey(const Key('backup-from-welcome')));
    final import = find.byKey(const Key('import-diary'));
    await _tap(tester, import);
    expect(find.text('Тренировка B'), findsOneWidget);
    final restored = await tester.runAsync(database.load);
    expect(restored?.toJson(), source.toJson());

    await _tap(tester, find.text('План'));
    await _tap(tester, find.byKey(const Key('backup-from-plan')));
    await _tap(tester, find.byKey(const Key('export-diary')));
    expect(exported?['filename'], backup.filename);
    expect(
      DiaryBackup.decode(
        exported!['contents'] as String,
        catalog,
      ).diary.toJson(),
      source.toJson(),
    );
    ScaffoldMessenger.of(tester.element(import)).clearSnackBars();
    await tester.pumpAndSettle();

    copyToImport = '{"format":"forma-diary","version":2}';
    await _tap(tester, import);
    expect(
      find.text('Эта версия резервной копии не поддерживается.'),
      findsOneWidget,
    );

    copyToImport = DiaryBackup.create(demo, clock).encode();
    await _tap(tester, import);
    expect(find.text('Заменить текущий дневник?'), findsOneWidget);
    await _tap(tester, find.text('Отмена'));
    expect(find.byKey(const Key('export-diary')), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await database.close();
      database = DiaryDatabase(file);
      expect((await database.load())?.toJson(), source.toJson());
    });
  });
}
