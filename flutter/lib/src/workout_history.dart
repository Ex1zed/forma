import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'common.dart';
import 'diary_store.dart';
import 'models.dart';
import 'sessions.dart';

class WorkoutHistoryPage extends ConsumerWidget {
  const WorkoutHistoryPage({super.key, required this.indexFromOldest});

  // New workouts are prepended to the diary.
  final int indexFromOldest;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workouts = ref.watch(diaryProvider).value?.workouts;
    final workout = workouts?.reversed.elementAtOrNull(indexFromOldest);
    final catalog = ref.read(catalogProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          workout == null ? 'История' : 'Тренировка ${workout.label}',
        ),
      ),
      body: workout == null
          ? const Center(child: Text('Тренировка недоступна.'))
          : SafeArea(
              minimum: const EdgeInsets.all(16),
              child: ListView(
                children: [
                  formColumn([
                    Text(
                      shortDate(workout.day),
                      style: const TextStyle(color: muted),
                    ),
                    for (final (index, slot) in workout.slots.indexed)
                      Section(
                        catalog[slot.id].name,
                        RecordedSets(workout, index),
                      ),
                  ]),
                ],
              ),
            ),
    );
  }
}

class RecordedSets extends ConsumerWidget {
  const RecordedSets(this.workout, this.exerciseIndex, {super.key});

  final WorkoutLog workout;
  final int exerciseIndex;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final slot = workout.slots[exerciseIndex];
    if (slot.sets.isEmpty) {
      return Text(
        slot.pain ? 'Отмечена боль' : 'Пропущено',
        style: const TextStyle(color: muted),
      );
    }
    final controller = ref.read(diaryProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, set) in slot.sets.indexed)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('Подход ${index + 1}'),
            subtitle: Text(setLabel(set)),
            trailing: IconButton(
              key: ValueKey(('edit-recorded-set', exerciseIndex, index)),
              tooltip: 'Изменить подход ${index + 1}',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () async {
                final saved = await showDialog<bool>(
                  context: context,
                  barrierDismissible: false,
                  builder: (_) => _RecordedSetDialog(
                    set,
                    onSave: (weight, reps) => controller.editRecordedSet(
                      workout,
                      exerciseIndex,
                      index,
                      weight: weight,
                      reps: reps,
                    ),
                  ),
                );
                if (context.mounted && saved == true) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Подход исправлен')),
                  );
                }
              },
            ),
          ),
        if (slot.pain)
          const Text('Отмечена боль', style: TextStyle(color: muted)),
      ],
    );
  }
}

class _RecordedSetDialog extends StatefulWidget {
  const _RecordedSetDialog(this.set, {required this.onSave});

  final SetLog set;
  final Future<void> Function(double weight, int reps) onSave;

  @override
  State<_RecordedSetDialog> createState() => _RecordedSetDialogState();
}

class _RecordedSetDialogState extends State<_RecordedSetDialog> {
  final _form = GlobalKey<FormState>();
  late final _weight = TextEditingController(
    text: widget.set.weight
        .toString()
        .replaceFirst(RegExp(r'\.0$'), '')
        .replaceFirst('.', ','),
  );
  late final _reps = TextEditingController(text: widget.set.reps.toString());
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _weight.dispose();
    _reps.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(
        parseNumber(_weight.text)!,
        parseNumber(_reps.text)!.toInt(),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error is StateError
            ? error.message
            : 'Не удалось сохранить подход. Попробуй ещё раз.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Изменить подход'),
    scrollable: true,
    content: Form(
      key: _form,
      child: formColumn([
        numberInput(
          key: const Key('recorded-set-weight'),
          label: 'Вес, кг',
          controller: _weight,
          min: 0,
          max: 600,
          required: true,
        ),
        numberInput(
          key: const Key('recorded-set-reps'),
          label: 'Повторения',
          controller: _reps,
          min: 1,
          max: 60,
          integer: true,
          required: true,
        ),
        if (_error case final error?)
          Text(
            error,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ]),
    ),
    actions: [
      TextButton(
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: const Text('Отмена'),
      ),
      FilledButton(
        key: const Key('save-recorded-set'),
        onPressed: _saving ? null : _save,
        child: const Text('Сохранить'),
      ),
    ],
  );
}
