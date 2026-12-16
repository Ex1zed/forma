import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'backup_page.dart';
import 'common.dart';
import 'diary_store.dart';
import 'forms.dart';
import 'models.dart';
import 'rules.dart';
import 'sessions.dart';
import 'strength_weights.dart';
import 'workout_history.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  int _tab = 0;
  bool _openingWorkout = false;

  DiaryController get controller => ref.read(diaryProvider.notifier);
  DateTime get now => ref.read(clockProvider)();

  Future<void> _profile(Diary diary) async {
    final result = await Navigator.of(context).push<Profile>(
      MaterialPageRoute(
        builder: (context) =>
            ProfilePage(diary.demo ? null : diary.profile, demo: diary.demo),
      ),
    );
    if (result != null && mounted) {
      final saved = await perform(
        context,
        () => controller.saveProfile(result),
        'План сохранён',
      );
      if (saved && mounted) setState(() => _tab = 0);
    }
  }

  Future<void> _workout() async {
    if (_openingWorkout) return;
    _openingWorkout = true;
    try {
      final ready = await perform(context, controller.startWorkout);
      if (mounted && ready) {
        await Navigator.of(context).push<void>(
          MaterialPageRoute(builder: (context) => const WorkoutPage()),
        );
      }
    } finally {
      _openingWorkout = false;
    }
  }

  Future<void> _journal(JournalKind kind, Diary diary) async {
    final result = await Navigator.of(context).push<JournalInput>(
      MaterialPageRoute(
        builder: (context) => JournalPage(kind, diary, dayKey(now)),
      ),
    );
    if (result != null && mounted) {
      await perform(
        context,
        () => controller.saveDay(result.day, result.fields),
        'Запись сохранена',
      );
    }
  }

  void _cardio({bool manual = false}) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (context) => CardioPage(manual: manual)),
    );
  }

  void _weights() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => const StrengthWeightsPage()),
    );
  }

  Future<void> _backup() async {
    final restored = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const BackupPage()));
    if (restored == true && mounted) {
      setState(() => _tab = 0);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Дневник восстановлен')));
    }
  }

  @override
  Widget build(BuildContext context) => ref
      .watch(diaryProvider)
      .when(
        loading: () =>
            const Scaffold(body: Center(child: CircularProgressIndicator())),
        error: (_, _) => Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: formColumn([
                const Text('Дневник не открылся.'),
                OutlinedButton(
                  onPressed: () => ref.invalidate(diaryProvider),
                  child: const Text('Повторить'),
                ),
              ]),
            ),
          ),
        ),
        data: _content,
      );

  Widget _content(Diary diary) {
    final profile = diary.profile;
    final catalog = ref.read(catalogProvider);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: const Row(
          spacing: 8,
          children: [
            _FormaMark(),
            Text(
              'Форма',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                letterSpacing: -.65,
              ),
            ),
          ],
        ),
        actions: [
          if (diary.demo)
            const Padding(
              padding: EdgeInsets.only(right: 4),
              child: LabelPill('Демо'),
            ),
          if (profile != null)
            IconButton(
              onPressed: () => _profile(diary),
              tooltip: 'Настройки плана',
              icon: const Icon(Icons.tune),
            ),
          const SizedBox(width: 8),
        ],
      ),
      bottomNavigationBar: profile == null
          ? null
          : NavigationBar(
              selectedIndex: _tab,
              height: 65,
              onDestinationSelected: (tab) => setState(() => _tab = tab),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.grid_view_outlined),
                  selectedIcon: Icon(Icons.grid_view_rounded),
                  label: 'Сегодня',
                ),
                NavigationDestination(
                  icon: Icon(Icons.list_alt_outlined),
                  selectedIcon: Icon(Icons.list_alt_rounded),
                  label: 'План',
                ),
                NavigationDestination(
                  icon: Icon(Icons.show_chart_rounded),
                  label: 'Прогресс',
                ),
              ],
            ),
      body: SafeArea(
        top: false,
        bottom: profile == null,
        child: ListView(
          key: ValueKey(profile == null ? 'intro' : _tab),
          padding: const EdgeInsets.fromLTRB(16, 11, 16, 21),
          children: [
            profile == null
                ? _intro(diary)
                : switch (_tab) {
                    0 => _today(diary, profile, catalog),
                    1 => _plan(diary, profile, catalog),
                    _ => _progress(diary),
                  },
          ],
        ),
      ),
    );
  }

  Widget _intro(Diary diary) => formColumn([
    HeroBlock(
      label: 'Твой тренировочный дневник',
      title: 'В хорошей\nформе.',
      caption: 'Силовые, кардио и питание на одном экране. Начни с понятного плана на неделю.',
      large: true,
      action: FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: lime,
          foregroundColor: forest,
        ),
        key: const Key('onboard'),
        onPressed: () => _profile(diary),
        icon: const Icon(Icons.north_east),
        label: const Text('Настроить свой план'),
      ),
      secondary: TextButton(
        key: const Key('demo'),
        style: TextButton.styleFrom(foregroundColor: canvas),
        onPressed: () => perform(context, controller.demo),
        child: const Text('Посмотреть демо'),
      ),
    ),
    OutlinedButton.icon(
      key: const Key('backup-from-welcome'),
      onPressed: _backup,
      icon: const Icon(Icons.file_open_outlined),
      label: const Text('Восстановить из файла'),
    ),
    const Section(
      'Силовые',
      Text('Дневник подходов, техника и подсказка по следующему весу.'),
    ),
    const Section(
      'Кардио',
      Text('Отдельный таймер и удобный недельный объём.'),
    ),
    const Section(
      'Питание',
      Text('Похудение до цели, поддержание и постепенный набор.'),
    ),
  ]);

  Widget _today(Diary diary, Profile profile, Catalog catalog) {
    final current = now;
    final day = dayKey(current);
    final entry = diary.entries[day] ?? const DayLog();
    final exercises = catalog.plan(profile, diary.nextWorkout);
    final count = exercises.length;
    final target = diary.target;
    final weight = latestWeight(diary) ?? profile.weight;
    final cardio = recentCardio(
      diary,
      day,
    ).fold<int>(0, (total, item) => total + item.seconds);
    final goals = target == null ? null : macros(target.kcal, weight);

    return formColumn([
      PageHeading('Сегодня', label: fullDate(current)),
      HeroBlock(
        label: 'Силовая',
        title:
            'Тренировка ${diary.workout?.label ?? workoutLabel(diary.nextWorkout)}',
        caption: count == 0
            ? 'Проверь оборудование и ограничения в настройках.'
            : 'Full Body · $count упр. · ${count * 8 + 5} мин',
        action: FilledButton.icon(
          key: const Key('open-workout'),
          style: FilledButton.styleFrom(
            backgroundColor: lime,
            foregroundColor: forest,
          ),
          onPressed: count == 0 && diary.workout == null
              ? () => _profile(diary)
              : _workout,
          icon: const Icon(Icons.arrow_forward_rounded),
          label: Text(
            diary.workout != null
                ? 'Продолжить тренировку'
                : count == 0
                ? 'Настроить план'
                : 'Начать тренировку',
          ),
        ),
        secondary: TextButton.icon(
          key: const Key('open-weights'),
          style: TextButton.styleFrom(foregroundColor: canvas),
          onPressed: _weights,
          icon: const Icon(Icons.table_rows_outlined),
          label: const Text('Веса и рекорды'),
        ),
      ),
      if (diary.workout == null && exercises.isNotEmpty)
        Section(
          'Вес на следующую тренировку',
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 9,
            children: [
              for (final exercise in exercises)
                Column(
                  key: ValueKey('next-load-${exercise.id}'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    Text(
                      exercise.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      adviceLabel(loadAdvice(diary, exercise, day)),
                      style: const TextStyle(color: muted),
                    ),
                  ],
                ),
            ],
          ),
        ),
      Section(
        'Кардио',
        formColumn([
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              Expanded(
                child: Metric(
                  '${nice(cardio / 60)} мин',
                  'За последние 7 дней',
                ),
              ),
              Expanded(
                child: Metric(
                  '${40 + diary.cardioExtra} мин',
                  'План на 2 занятия',
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              FilledButton(
                key: const Key('open-cardio'),
                onPressed: () => _cardio(),
                child: Text(
                  diary.timer == null ? 'Начать кардио' : 'Открыть таймер',
                ),
              ),
              OutlinedButton(
                onPressed: () => _cardio(manual: true),
                child: const Text('Внести вручную'),
              ),
            ],
          ),
        ]),
      ),
      Section(
        'Питание',
        formColumn([
          if (target != null)
            Metric('${nice(target.kcal, 0)} ккал', 'Дневная цель'),
          if (goals != null)
            Row(
              children: [
                Expanded(child: Metric('${goals.protein} г', 'Белки')),
                Expanded(child: Metric('${goals.fat} г', 'Жиры')),
                Expanded(child: Metric('${goals.carbs} г', 'Углеводы')),
              ],
            ),
          if (entry.kcal != null)
            Text(
              'Записано сегодня: ${nice(entry.kcal!, 0)} ккал',
              key: const Key('saved-intake'),
            ),
          OutlinedButton(
            key: const Key('open-food'),
            onPressed: () => _journal(JournalKind.food, diary),
            child: const Text('Записать КБЖУ'),
          ),
        ]),
        trailing: target == null ? null : LabelPill(target.phase.label),
      ),
      Section(
        'Вес и замеры',
        formColumn([
          Row(
            children: [
              Expanded(child: Metric('${nice(weight, 2)} кг', 'Последний вес')),
              Expanded(
                child: Metric('${nice(profile.goal, 2)} кг', 'Цель похудения'),
              ),
            ],
          ),
          OutlinedButton(
            onPressed: () => _journal(JournalKind.body, diary),
            child: const Text('Записать замеры'),
          ),
        ]),
      ),
      Section(
        'Восстановление',
        formColumn([
          Row(
            children: [
              Expanded(
                child: Metric(
                  entry.sleep == null ? '—' : '${nice(entry.sleep!)} ч',
                  'Сон',
                ),
              ),
              Expanded(
                child: Metric(
                  entry.water == null ? '—' : '${nice(entry.water!, 0)} мл',
                  'Вода',
                ),
              ),
              Expanded(
                child: Metric(
                  entry.steps == null ? '—' : nice(entry.steps!, 0),
                  'Шаги',
                ),
              ),
            ],
          ),
          OutlinedButton(
            onPressed: () => _journal(JournalKind.recovery, diary),
            child: const Text('Заполнить'),
          ),
        ]),
      ),
    ]);
  }

  Widget _plan(Diary diary, Profile profile, Catalog catalog) => formColumn([
    const PageHeading('Твой план', caption: 'Силовые и кардио на неделю.'),
    OutlinedButton.icon(
      onPressed: () => _profile(diary),
      icon: const Icon(Icons.tune),
      label: const Text('Изменить план'),
    ),
    OutlinedButton.icon(
      key: const Key('backup-from-plan'),
      onPressed: _backup,
      icon: const Icon(Icons.folder_copy_outlined),
      label: const Text('Резервная копия'),
    ),
    Wrap(
      spacing: 7,
      runSpacing: 5,
      children: [
        for (final (index, phase) in Phase.values.indexed)
          if (phase == diary.target?.phase)
            LabelPill('${index + 1} · ${phase.label}')
          else
            Chip(
              label: Text('${index + 1} · ${phase.label}'),
              visualDensity: VisualDensity.compact,
            ),
      ],
    ),
    for (final index in [0, 1])
      Section(
        'Тренировка ${workoutLabel(index)}',
        Column(
          children: [
            if (catalog.plan(profile, index).isEmpty)
              const Text('Проверь оборудование и ограничения.'),
            for (final item in catalog.plan(profile, index))
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(item.name),
                subtitle: Text('${item.group} · 2 × ${item.low}–${item.high}'),
                trailing: TextButton(
                  onPressed: () => showTechnique(context, item),
                  child: const Text('Техника'),
                ),
              ),
          ],
        ),
        trailing: const LabelPill('Full Body'),
      ),
    Section(
      'Нагрузка на неделю',
      Row(
        children: [
          Expanded(child: Metric('${profile.days}', 'Силовых')),
          Expanded(child: Metric('2', 'Кардио')),
          Expanded(
            child: Metric('${40 + diary.cardioExtra} мин', 'Кардио всего'),
          ),
        ],
      ),
    ),
    const Text(
      'Тренировки идут по очереди A → B. После пропуска в очереди остаётся ближайшая.',
      style: TextStyle(color: muted),
    ),
  ]);

  Widget _progress(Diary diary) {
    final today = dayKey(now);
    final weights = days(
      diary,
      today,
      28,
    ).where((item) => item.log.weight != null).toList();
    final stats = weightStats(diary, today);
    final review = nutritionAdvice(diary, today);
    final cardio = cardioAdvice(diary, today);
    final target = diary.target;
    return formColumn([
      const PageHeading(
        'Прогресс',
        caption: 'Замеры, тренировки и пересмотр цели.',
      ),
      OutlinedButton.icon(
        onPressed: _weights,
        icon: const Icon(Icons.table_rows_outlined),
        label: const Text('Веса и рекорды'),
      ),
      Section(
        'Пересмотр КБЖУ',
        formColumn([
          if (review == null)
            const Text('Активен режим дневника.')
          else ...[
            Text(
              review.title,
              key: const Key('review-title'),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            Text(review.reason, style: const TextStyle(color: muted)),
            if (review.next != null && target != null) ...[
              Text(
                '${nice(target.kcal, 0)} → ${nice(review.next!.kcal, 0)} ккал',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              FilledButton(
                key: const Key('apply-target'),
                onPressed: () async {
                  final updated = review.next!;
                  if (await confirm(
                        context,
                        'Применить цель?',
                        '${updated.phase.label} · ${nice(updated.kcal, 0)} ккал/сутки',
                      ) &&
                      mounted) {
                    await perform(
                      context,
                      () => controller.applyTarget(updated),
                      'Новая цель сохранена',
                    );
                  }
                },
                child: const Text('Применить цель'),
              ),
            ],
          ],
        ]),
        trailing: target == null ? null : LabelPill(target.phase.label),
      ),
      Section(
        'Динамика веса',
        formColumn([
          Row(
            children: [
              Expanded(
                child: Metric(
                  '${nice(latestWeight(diary)!, 2)} кг',
                  'Последний замер',
                ),
              ),
              Expanded(
                child: Metric(
                  stats.current == null ? '—' : '${nice(stats.current!, 2)} кг',
                  'Среднее за неделю',
                ),
              ),
            ],
          ),
          if (weights.length >= 2) ...[
            Semantics(
              label:
                  'Вес с ${shortDate(weights.first.day)} по ${shortDate(weights.last.day)}',
              child: SizedBox(
                height: 75,
                child: CustomPaint(
                  painter: _WeightBars(
                    weights.map((item) => item.log.weight!).toList(),
                  ),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(shortDate(weights.first.day)),
                Text(shortDate(weights.last.day)),
              ],
            ),
          ] else
            const Text(
              'Два замера покажут динамику.',
              style: TextStyle(color: muted),
            ),
          OutlinedButton(
            onPressed: () => _journal(JournalKind.body, diary),
            child: const Text('Новый замер'),
          ),
        ]),
        trailing: const LabelPill('28 дней'),
      ),
      if (cardio != null)
        Section(
          'Прогресс кардио',
          formColumn([
            Text(cardio),
            FilledButton(
              onPressed: () => perform(context, controller.increaseCardio),
              child: const Text('Добавить 5 минут'),
            ),
          ]),
        ),
      Section(
        'Силовые',
        diary.workouts.isEmpty
            ? const Text('Здесь появятся завершённые тренировки.')
            : Column(
                children: [
                  for (final (index, item) in diary.workouts.take(12).indexed)
                    ListTile(
                      key: ValueKey(('workout-history', index)),
                      contentPadding: EdgeInsets.zero,
                      title: Text('Тренировка ${item.label}'),
                      subtitle: Text(
                        '${shortDate(item.day)} · ${item.setCount} подх.',
                      ),
                      onTap: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => WorkoutHistoryPage(
                            indexFromOldest: diary.workouts.length - 1 - index,
                          ),
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                    ),
                ],
              ),
      ),
      Section(
        'Кардио',
        diary.cardio.isEmpty
            ? const Text('Запусти таймер или внеси тренировку вручную.')
            : Column(
                children: [
                  for (final item in diary.cardio.take(12))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(cardioModes[item.mode]!),
                      subtitle: Text(
                        '${shortDate(item.day)} · ${intensities[item.intensity]}',
                      ),
                      trailing: Text('${nice(item.seconds / 60)} мин'),
                    ),
                ],
              ),
      ),
    ]);
  }
}

class _FormaMark extends StatelessWidget {
  const _FormaMark();
  @override
  Widget build(BuildContext context) => Container(
    width: 32,
    height: 32,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: lime,
      borderRadius: BorderRadius.circular(9),
    ),
    child: const Text(
      'F',
      style: TextStyle(
        fontSize: 22,
        height: 1,
        fontWeight: FontWeight.w800,
        fontStyle: FontStyle.italic,
      ),
    ),
  );
}

class _WeightBars extends CustomPainter {
  const _WeightBars(this.weights);
  final List<double> weights;

  @override
  void paint(Canvas canvas, Size size) {
    final low = weights.reduce(math.min) - .1;
    final span = weights.reduce(math.max) - low + .1;
    final slot = size.width / weights.length;
    for (final (index, value) in weights.indexed) {
      final height = size.height * (.20 + .72 * (value - low) / span);
      final rect = Rect.fromLTWH(
        index * slot,
        size.height - height,
        math.max(1, slot - 4),
        height,
      );
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          rect,
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
        ),
        Paint()
          ..color = index == weights.length - 1
              ? forest
              : const Color(0xffb7cf83),
      );
    }
  }

  @override
  bool shouldRepaint(_WeightBars oldDelegate) => oldDelegate.weights != weights;
}
