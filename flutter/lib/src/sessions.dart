import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'common.dart';
import 'diary_store.dart';
import 'forms.dart';
import 'models.dart';
import 'rules.dart';

class WorkoutPage extends ConsumerWidget {
  const WorkoutPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final diary = ref.watch(diaryProvider).value;
    final workout = diary?.workout;
    if (diary == null || workout == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Тренировка завершена')),
      );
    }
    final controller = ref.read(diaryProvider.notifier);
    final catalog = ref.read(catalogProvider);
    final now = ref.read(clockProvider);
    final slot = workout.current;
    final exercise = catalog[slot.id];
    final advice = slot.unblocked
        ? LoadAdvice(
            exercise.step == 0 ? 0 : null,
            exercise.low,
            'Проверь движение в лёгком подходе и оцени самочувствие.',
          )
        : loadAdvice(diary, exercise, dayKey(now()));
    final previous = comparable(diary, exercise.id).firstOrNull;
    final restUntil = workout.restUntil;
    return Scaffold(
      appBar: AppBar(title: Text('Тренировка ${workout.label}')),
      body: SafeArea(
        minimum: const EdgeInsets.symmetric(horizontal: 16),
        child: ListView(
          padding: const EdgeInsets.only(top: 5, bottom: 20),
          children: [
            formColumn([
              PageHeading(
                exercise.name,
                label:
                    'Упражнение ${workout.cursor + 1} из ${workout.slots.length}',
                caption:
                    '2 × ${exercise.low}–${exercise.high}${exercise.gear == 'dumbbell' ? ' · вес одной гантели' : ''}',
              ),
              Section(
                'Рекомендация',
                formColumn([
                  Text(
                    adviceLabel(advice, duringWorkout: true),
                    key: const Key('load-advice'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 17,
                    ),
                  ),
                  Text(advice.reason, style: const TextStyle(color: muted)),
                  if (previous != null && previous.slot.sets.isNotEmpty)
                    Text(
                      'Прошлый раз · ${previous.slot.sets.map(setLabel).join(' / ')}',
                      style: const TextStyle(color: muted, fontSize: 12),
                    ),
                ]),
                trailing: LabelPill(exercise.group),
              ),
              if (restUntil != null)
                Section(
                  'Отдых между подходами',
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: LiveClock(
                          () => math.max(
                            0,
                            ((restUntil - now().millisecondsSinceEpoch) / 1000)
                                .ceil(),
                          ),
                          key: const Key('rest-clock'),
                        ),
                      ),
                      OutlinedButton(
                        onPressed: () => perform(context, controller.addRest),
                        child: const Text('+30 сек'),
                      ),
                      IconButton(
                        onPressed: () => perform(context, controller.clearRest),
                        tooltip: 'Сбросить отдых',
                        icon: const Icon(Icons.restart_alt),
                      ),
                    ],
                  ),
                ),
              if (slot.sets.isNotEmpty)
                Wrap(
                  spacing: 5,
                  runSpacing: 4,
                  children: [
                    for (final (index, set) in slot.sets.indexed)
                      LabelPill('${index + 1} · ${setLabel(set)}'),
                  ],
                ),
              if (!slot.pain && !advice.blocked && slot.sets.length < 2)
                _SetEditor(
                  key: ValueKey((slot.id, workout.cursor, slot.sets.length)),
                  exercise: exercise,
                  slot: slot,
                  advice: advice,
                ),
              if (advice.blocked && !slot.pain)
                OutlinedButton(
                  onPressed: () => perform(context, controller.unblock),
                  child: const Text('Движение снова доступно без боли'),
                ),
              if (slot.pain)
                const Text(
                  'Подходы остановлены. Можно заменить или пропустить упражнение.',
                  style: TextStyle(color: Color(0xff823a26)),
                ),
              Wrap(
                spacing: 8,
                runSpacing: 3,
                children: [
                  OutlinedButton(
                    onPressed: () async {
                      final replacement = await showModalBottomSheet<Exercise>(
                        context: context,
                        useSafeArea: true,
                        showDragHandle: true,
                        backgroundColor: canvas,
                        builder: (context) {
                          final options = catalog.alternatives(
                            diary.profile!,
                            exercise,
                          );
                          return SafeArea(
                            child: ListView(
                              shrinkWrap: true,
                              padding: const EdgeInsets.all(16),
                              children: [
                                const Text(
                                  'Замена упражнения',
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                if (options.isEmpty)
                                  const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 12),
                                    child: Text(
                                      'С текущим оборудованием и ограничениями нет замены. Можно пропустить упражнение.',
                                    ),
                                  ),
                                for (final item in options)
                                  ListTile(
                                    title: Text(item.name),
                                    onTap: () => Navigator.pop(context, item),
                                  ),
                              ],
                            ),
                          );
                        },
                      );
                      if (context.mounted && replacement != null) {
                        await perform(
                          context,
                          () => controller.replaceExercise(replacement),
                        );
                      }
                    },
                    child: const Text('Заменить'),
                  ),
                  OutlinedButton(
                    onPressed: () => showTechnique(context, exercise),
                    child: const Text('Техника'),
                  ),
                  if (!slot.pain)
                    OutlinedButton(
                      onPressed: () => perform(context, controller.markPain),
                      child: const Text('Есть боль'),
                    ),
                ],
              ),
              FilledButton(
                key: const Key('advance-exercise'),
                onPressed: () async {
                  final saved = await perform(
                    context,
                    () => controller.advance(workout.cursor),
                  );
                  if (context.mounted && workout.isLast && saved) {
                    Navigator.pop(context);
                  }
                },
                child: Text(
                  workout.isLast
                      ? 'Завершить тренировку'
                      : slot.sets.isEmpty
                      ? 'Пропустить упражнение'
                      : 'Следующее упражнение',
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

String setLabel(SetLog set) => '${nice(set.weight, 2)} кг × ${set.reps}';

String adviceLabel(LoadAdvice advice, {bool duringWorkout = false}) {
  if (advice.blocked) return 'Прогрессия приостановлена';
  final weight = advice.weight;
  if (weight == null) return 'Лёгкий пробный вес';
  final load = weight == 0 ? 'свой вес' : '${nice(weight, 2)} кг';
  final prefix = duringWorkout ? 'Сегодня ' : '';
  return '$prefix$load × ${advice.reps} повт.';
}

class _SetEditor extends ConsumerStatefulWidget {
  const _SetEditor({
    super.key,
    required this.exercise,
    required this.slot,
    required this.advice,
  });
  final Exercise exercise;
  final ExerciseLog slot;
  final LoadAdvice advice;

  @override
  ConsumerState<_SetEditor> createState() => _SetEditorState();
}

class _SetEditorState extends ConsumerState<_SetEditor> {
  final _form = GlobalKey<FormState>();
  late double? _load =
      widget.slot.sets.lastOrNull?.weight ?? widget.advice.weight;
  late final _weight = TextEditingController(
    text: _load == null ? '' : nice(_load!, 2).replaceAll(' ', ''),
  );
  late final _reps = TextEditingController(
    text: (widget.slot.sets.firstOrNull?.reps ?? widget.advice.reps).toString(),
  );
  Rir _rir = Rir.unknown;
  bool _saving = false;

  @override
  void dispose() {
    _weight.dispose();
    _reps.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final controller = ref.read(diaryProvider.notifier);
    final set = SetLog(
      parseNumber(_weight.text)!,
      parseNumber(_reps.text)!.toInt(),
      _rir,
    );
    await perform(
      context,
      () =>
          controller.saveSet(widget.exercise.id, widget.slot.sets.length, set),
    );
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final warmup = warmups(widget.exercise, _load);
    return Section(
      'Подход ${widget.slot.sets.length + 1} из 2',
      Form(
        key: _form,
        child: formColumn([
          const Text('Разминка', style: TextStyle(fontWeight: FontWeight.w700)),
          if (warmup.isEmpty)
            const Text(
              'Сделай несколько лёгких пробных повторений.',
              style: TextStyle(color: muted),
            )
          else
            Wrap(
              spacing: 5,
              runSpacing: 4,
              children: [
                for (final set in warmup)
                  LabelPill('${nice(set.weight)} кг × ${set.reps}'),
              ],
            ),
          Row(
            spacing: 9,
            children: [
              Expanded(
                child: numberInput(
                  key: const Key('set-weight'),
                  label: 'Вес, кг',
                  controller: _weight,
                  min: 0,
                  max: 600,
                  required: true,
                  onChanged: (value) =>
                      setState(() => _load = parseNumber(value)),
                ),
              ),
              Expanded(
                child: numberInput(
                  key: const Key('set-reps'),
                  label: 'Повторения',
                  controller: _reps,
                  min: 1,
                  max: 60,
                  required: true,
                  integer: true,
                ),
              ),
            ],
          ),
          DropdownButtonFormField<Rir>(
            key: const Key('set-rir'),
            initialValue: _rir,
            decoration: const InputDecoration(labelText: 'Повторений в запасе'),
            items: [
              for (final value in Rir.values)
                DropdownMenuItem(value: value, child: Text(value.label)),
            ],
            onChanged: (value) => _rir = value!,
          ),
          FilledButton(
            key: const Key('log-set'),
            onPressed: _saving ? null : _save,
            child: const Text('Сохранить подход'),
          ),
        ]),
      ),
    );
  }
}

class CardioPage extends ConsumerStatefulWidget {
  const CardioPage({super.key, this.manual = false});
  final bool manual;

  @override
  ConsumerState<CardioPage> createState() => _CardioPageState();
}

class _CardioPageState extends ConsumerState<CardioPage> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _minutes;
  String _mode = 'walk';
  String _intensity = 'moderate';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final diary = ref.read(diaryProvider).value!;
    _minutes = TextEditingController(
      text: cardioMinutes(diary, dayKey(ref.read(clockProvider)())).toString(),
    );
  }

  @override
  void dispose() {
    _minutes.dispose();
    super.dispose();
  }

  Future<void> _run(
    Future<void> Function() action, {
    bool close = false,
  }) async {
    if (_saving) return;
    setState(() => _saving = true);
    final saved = await perform(context, action);
    if (!mounted) return;
    setState(() => _saving = false);
    if (saved && close) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final timer = widget.manual ? null : ref.watch(diaryProvider).value?.timer;
    final controller = ref.read(diaryProvider.notifier);
    final now = ref.read(clockProvider);
    final intensity = DropdownButtonFormField<String>(
      initialValue: _intensity,
      key: const Key('cardio-intensity'),
      decoration: const InputDecoration(labelText: 'Интенсивность'),
      items: [
        for (final item in intensities.entries)
          DropdownMenuItem(value: item.key, child: Text(item.value)),
      ],
      onChanged: (value) => _intensity = value!,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Кардио')),
      body: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: ListView(
          children: [
            formColumn([
              PageHeading(
                widget.manual
                    ? 'Запись кардио'
                    : timer == null
                    ? 'Начать кардио'
                    : cardioModes[timer.mode]!,
                caption: timer == null
                    ? 'При умеренном темпе можно говорить целыми фразами.'
                    : 'Цель · ${timer.goal} мин',
              ),
              if (timer == null)
                Form(
                  key: _form,
                  child: formColumn([
                    DropdownButtonFormField<String>(
                      key: const Key('cardio-mode'),
                      initialValue: _mode,
                      decoration: const InputDecoration(
                        labelText: 'Активность',
                      ),
                      items: [
                        for (final item in cardioModes.entries)
                          DropdownMenuItem(
                            value: item.key,
                            child: Text(item.value),
                          ),
                      ],
                      onChanged: (value) => _mode = value!,
                    ),
                    numberInput(
                      key: const Key('cardio-minutes'),
                      label: widget.manual ? 'Длительность, мин' : 'Цель, мин',
                      controller: _minutes,
                      min: 1,
                      max: 300,
                      integer: true,
                      required: true,
                    ),
                    if (widget.manual) intensity,
                    FilledButton(
                      key: const Key('start-cardio'),
                      onPressed: _saving
                          ? null
                          : () {
                              if (!_form.currentState!.validate()) return;
                              final minutes = parseNumber(_minutes.text)!
                                  .toInt();
                              if (widget.manual) {
                                _run(
                                  () => controller.logCardio(
                                    _mode,
                                    _intensity,
                                    minutes,
                                  ),
                                  close: true,
                                );
                              } else {
                                _run(
                                  () => controller.startCardio(_mode, minutes),
                                );
                              }
                            },
                      child: Text(
                        widget.manual ? 'Записать кардио' : 'Запустить таймер',
                      ),
                    ),
                  ]),
                )
              else ...[
                Section(
                  'Прошло',
                  formColumn([
                    LiveClock(
                      () => timer.elapsed(now()),
                      key: const Key('cardio-clock'),
                      ticking: timer.runningSince != null,
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        OutlinedButton(
                          key: const Key('pause-cardio'),
                          onPressed: _saving
                              ? null
                              : () => _run(controller.toggleCardio),
                          child: Text(
                            timer.runningSince != null ? 'Пауза' : 'Продолжить',
                          ),
                        ),
                        OutlinedButton(
                          onPressed: _saving
                              ? null
                              : () async {
                                  if (await confirm(
                                        context,
                                        'Отменить кардио?',
                                        'Это время не попадёт в дневник.',
                                        action: 'Отменить сессию',
                                      ) &&
                                      mounted) {
                                    await _run(controller.discardCardio);
                                  }
                                },
                          child: const Text('Отменить сессию'),
                        ),
                      ],
                    ),
                  ]),
                ),
                intensity,
                FilledButton(
                  key: const Key('finish-cardio'),
                  onPressed: _saving
                      ? null
                      : () => _run(
                          () => controller.finishCardio(_intensity),
                          close: true,
                        ),
                  child: const Text('Завершить и записать'),
                ),
              ],
            ]),
          ],
        ),
      ),
    );
  }
}
