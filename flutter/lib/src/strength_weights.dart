import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'common.dart';
import 'diary_store.dart';
import 'models.dart';
import 'rules.dart';
import 'sessions.dart';
import 'workout_history.dart';

typedef _SavedExercise = ({
  String day,
  WorkoutLog? workout,
  int exerciseIndex,
  ExerciseLog slot,
});

Map<String, List<_SavedExercise>> _exerciseHistory(Diary diary, String day) {
  final history = <String, List<_SavedExercise>>{};
  void add(String day, List<ExerciseLog> slots, {WorkoutLog? workout}) {
    for (final (index, slot) in slots.indexed) {
      if (slot.sets.isEmpty && !slot.pain) continue;
      (history[slot.id] ??= []).add((
        day: day,
        workout: workout,
        exerciseIndex: index,
        slot: slot,
      ));
    }
  }

  final draft = diary.workout;
  if (draft != null) add(day, draft.slots);
  for (final workout in diary.workouts) {
    add(workout.day, workout.slots, workout: workout);
  }
  return history;
}

String _recordText(SetLog record) =>
    record.weight == 0 ? '${record.reps} повт.' : setLabel(record);

class StrengthWeightsPage extends ConsumerWidget {
  const StrengthWeightsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final diary = ref.watch(diaryProvider).value;
    final catalog = ref.read(catalogProvider);
    final day = dayKey(ref.read(clockProvider)());
    final profile = diary?.profile;
    return Scaffold(
      appBar: AppBar(title: const Text('Веса и рекорды')),
      body: diary == null || profile == null
          ? const Center(child: Text('Создай тренировочный план.'))
          : _table(context, diary, profile, catalog, day),
    );
  }

  Widget _table(
    BuildContext context,
    Diary diary,
    Profile profile,
    Catalog catalog,
    String day,
  ) {
    final history = _exerciseHistory(diary, day);
    final exerciseIds = {
      for (final exercise in catalog.plan(profile, diary.nextWorkout))
        exercise.id,
      for (final exercise in catalog.plan(profile, diary.nextWorkout + 1))
        exercise.id,
      ...history.keys,
    };
    Widget exerciseRow(String id) {
      final exercise = catalog[id];
      final entries = history[id] ?? const <_SavedExercise>[];
      final record = bestSet(entries.expand((entry) => entry.slot.sets));
      final last = entries
          .expand((entry) => entry.slot.sets.reversed)
          .firstOrNull;
      final advice = loadAdvice(diary, exercise, day);
      return InkWell(
        key: ValueKey('weights-$id'),
        onTap: () => Navigator.of(context).push<void>(
          MaterialPageRoute(builder: (_) => _ExerciseWeightsPage(exercise)),
        ),
        child: _WeightRow([
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 3,
            children: [
              Text(
                exercise.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              if (last != null)
                Text(
                  last.weight == 0
                      ? 'Было: свой вес'
                      : 'Было: ${nice(last.weight, 2)} кг',
                  style: const TextStyle(color: muted, fontSize: 11),
                ),
            ],
          ),
          Text(adviceLabel(advice)),
          Text(record == null ? '—' : _recordText(record)),
        ]),
      );
    }

    return SafeArea(
      minimum: const EdgeInsets.all(16),
      child: ListView(
        children: [
          if (exerciseIds.isEmpty)
            const Text('Добавь упражнения в план или запиши рабочий подход.')
          else
            Material(
              color: canvas,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: divider),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  const ColoredBox(
                    color: pale,
                    child: _WeightRow([
                      Text('Упражнение'),
                      Text('На след. раз'),
                      Text('Рекорд'),
                    ], header: true),
                  ),
                  for (final id in exerciseIds) ...[
                    const Divider(height: 1, color: divider),
                    exerciseRow(id),
                  ],
                ],
              ),
            ),
          const Padding(
            padding: EdgeInsets.fromLTRB(2, 13, 2, 0),
            child: Text(
              'Открой строку, чтобы увидеть подходы или изменить запланированный вес.',
              style: TextStyle(color: muted),
            ),
          ),
        ],
      ),
    );
  }
}

class _WeightRow extends StatelessWidget {
  const _WeightRow(this.cells, {this.header = false});
  final List<Widget> cells;
  final bool header;

  @override
  Widget build(BuildContext context) => DefaultTextStyle.merge(
    style: TextStyle(
      fontSize: header ? 11 : 13,
      color: header ? muted : ink,
      height: 1.25,
      fontWeight: header ? FontWeight.w700 : FontWeight.normal,
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
      child: Row(
        spacing: 8,
        children: [
          Expanded(flex: 4, child: cells[0]),
          Expanded(flex: 3, child: cells[1]),
          Expanded(flex: 3, child: cells[2]),
          SizedBox(
            width: 14,
            child: header
                ? null
                : const Icon(Icons.chevron_right, size: 15, color: muted),
          ),
        ],
      ),
    ),
  );
}

class _ExerciseWeightsPage extends ConsumerWidget {
  const _ExerciseWeightsPage(this.exercise);
  final Exercise exercise;

  Future<void> _edit(
    BuildContext context,
    DiaryController controller,
    double? current,
  ) async {
    final value = await showDialog<double>(
      context: context,
      builder: (context) => _WeightDialog(current),
    );
    if (context.mounted && value != null) {
      await perform(
        context,
        () => controller.setPlannedWeight(exercise, value),
        'Вес на следующий раз сохранён',
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final diary = ref.watch(diaryProvider).value;
    final controller = ref.read(diaryProvider.notifier);
    final day = dayKey(ref.read(clockProvider)());
    return Scaffold(
      appBar: AppBar(title: Text(exercise.name)),
      body: diary == null
          ? const SizedBox.shrink()
          : SafeArea(
              minimum: const EdgeInsets.all(16),
              child: ListView(
                children: [_details(context, diary, controller, day)],
              ),
            ),
    );
  }

  Widget _details(
    BuildContext context,
    Diary diary,
    DiaryController controller,
    String day,
  ) {
    final history =
        _exerciseHistory(diary, day)[exercise.id] ?? const <_SavedExercise>[];
    final record = bestSet(history.expand((entry) => entry.slot.sets));
    final last = history
        .expand((entry) => entry.slot.sets.reversed)
        .firstOrNull;
    final advice = loadAdvice(diary, exercise, day);
    final drafted =
        diary.workout?.slots.any(
          (slot) =>
              slot.id == exercise.id && (slot.pain || slot.sets.isNotEmpty),
        ) ==
        true;
    return formColumn([
      Section(
        'На следующий раз',
        formColumn([
          Text(
            adviceLabel(advice),
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
          ),
          Text(advice.reason, style: const TextStyle(color: muted)),
          if (exercise.gear == 'dumbbell')
            const Text(
              'Указывай вес одной гантели.',
              style: TextStyle(color: muted),
            ),
          if (!advice.blocked && !drafted)
            FilledButton(
              key: const Key('edit-working-weight'),
              onPressed: () => _edit(context, controller, advice.weight),
              child: const Text('Изменить вес'),
            ),
          if (drafted)
            const Text(
              'Вес текущего подхода меняется внутри тренировки.',
              style: TextStyle(color: muted),
            ),
          if (diary.plannedWeights.containsKey(exercise.id))
            OutlinedButton(
              onPressed: () => perform(
                context,
                () => controller.setPlannedWeight(exercise, null),
              ),
              child: const Text('Вернуть автоматическую рекомендацию'),
            ),
        ]),
      ),
      Section(
        'Личный рекорд',
        formColumn([
          Text(
            record == null
                ? 'Появится после первого подхода'
                : _recordText(record),
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
          ),
          if (record != null)
            const Text(
              'Самый большой записанный вес. При равном весе учитывается большее число повторов.',
              style: TextStyle(color: muted),
            ),
          if (last != null) Text('Последний подход · ${setLabel(last)}'),
        ]),
      ),
      Section(
        'История подходов',
        history.isEmpty
            ? const Text('Здесь будут записанные рабочие подходы.')
            : Column(
                children: [
                  for (final (index, entry) in history.indexed) ...[
                    if (index > 0) const Divider(height: 20),
                    if (entry.workout case final workout?) ...[
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          shortDate(entry.day),
                          style: const TextStyle(color: muted),
                        ),
                      ),
                      RecordedSets(workout, entry.exerciseIndex),
                    ] else
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Текущая тренировка'),
                        subtitle: Text(
                          [
                            for (final set in entry.slot.sets) setLabel(set),
                            if (entry.slot.pain) 'отмечена боль',
                          ].join(' · '),
                        ),
                      ),
                  ],
                ],
              ),
      ),
    ]);
  }
}

class _WeightDialog extends StatefulWidget {
  const _WeightDialog(this.current);
  final double? current;

  @override
  State<_WeightDialog> createState() => _WeightDialogState();
}

class _WeightDialogState extends State<_WeightDialog> {
  final _form = GlobalKey<FormState>();
  late final _weight = TextEditingController(
    text: widget.current == null
        ? ''
        : nice(widget.current!, 2).replaceAll(' ', ''),
  );

  @override
  void dispose() {
    _weight.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Вес на следующее занятие'),
    content: Form(
      key: _form,
      child: numberInput(
        key: const Key('planned-weight-input'),
        label: 'Вес, кг',
        controller: _weight,
        min: 0,
        max: 600,
        required: true,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Отмена'),
      ),
      FilledButton(
        key: const Key('save-planned-weight'),
        onPressed: () {
          if (_form.currentState!.validate()) {
            Navigator.pop(context, parseNumber(_weight.text));
          }
        },
        child: const Text('Сохранить вес'),
      ),
    ],
  );
}
