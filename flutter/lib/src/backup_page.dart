import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'common.dart';
import 'diary_backup.dart';
import 'diary_store.dart';
import 'models.dart';

const diaryFiles = MethodChannel('app.formadiary.forma/diary-files');

class BackupPage extends ConsumerStatefulWidget {
  const BackupPage({super.key});

  @override
  ConsumerState<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends ConsumerState<BackupPage> {
  bool _busy = false;

  Future<void> _export() => _run(() async {
    final diary = await ref.read(diaryProvider.future);
    final backup = DiaryBackup.create(diary, ref.read(clockProvider)());
    final saved = await diaryFiles.invokeMethod<bool>('export', {
      'filename': backup.filename,
      'contents': backup.encode(),
    });
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Резервная копия сохранена')),
      );
    }
  });

  Future<void> _import() => _run(() async {
    final file = await diaryFiles.invokeMethod<Uint8List>('import');
    if (file == null || !mounted) return;
    final backup = DiaryBackup.decode(
      utf8.decode(file),
      ref.read(catalogProvider),
    );
    final current = await ref.read(diaryProvider.future);
    if (!mounted) return;
    if (current.profile != null) {
      final summary =
          'Дата копии ${shortDate(dayKey(backup.savedAt))}. '
          'Тренировок в копии ${backup.diary.workouts.length}. '
          'Текущий дневник будет заменён. При необходимости сначала сохрани его копию.';
      final accepted = await confirm(
        context,
        'Заменить текущий дневник?',
        summary,
        action: 'Восстановить',
      );
      if (!accepted || !mounted) return;
    }
    await ref
        .read(diaryProvider.notifier)
        .restoreBackup(backup.diary, expectedCurrent: current);
    if (mounted) Navigator.pop(context, true);
  });

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      final message = switch (error) {
        StateError(:final message) => message,
        FormatException(:final message) => message,
        PlatformException(code: 'file-too-large') =>
          'Файл копии больше 32 МиБ.',
        _ => 'Не удалось открыть или сохранить файл. Попробуй ещё раз.',
      };
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final diary = ref.watch(diaryProvider).value;
    return Scaffold(
      appBar: AppBar(title: const Text('Резервная копия')),
      body: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: ListView(
          children: [
            formColumn([
              if (diary?.profile != null)
                Section(
                  'Сохранить копию',
                  formColumn([
                    const Text(
                      'В копию войдут тренировки, кардио, питание, замеры и настройки плана.',
                    ),
                    FilledButton.icon(
                      key: const Key('export-diary'),
                      onPressed: _busy ? null : _export,
                      icon: const Icon(Icons.file_upload_outlined),
                      label: const Text('Сохранить в «Файлы»'),
                    ),
                  ]),
                ),
              Section(
                'Восстановить дневник',
                formColumn([
                  const Text(
                    'Выбери файл резервной копии «Формы» в приложении «Файлы».',
                  ),
                  OutlinedButton.icon(
                    key: const Key('import-diary'),
                    onPressed: _busy || diary == null ? null : _import,
                    icon: const Icon(Icons.file_open_outlined),
                    label: const Text('Выбрать файл копии'),
                  ),
                ]),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
