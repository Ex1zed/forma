import 'dart:math' as math;

import 'models.dart';

String workoutLabel(int index) => index.isEven ? 'A' : 'B';
int round10(num value) => (value / 10).round() * 10;
double mean(Iterable<num> values) =>
    values.fold<num>(0, (a, b) => a + b) / values.length;

class Catalog {
  Catalog(Iterable<Exercise> items)
    : _items = {for (final item in items) item.id: item};

  final Map<String, Exercise> _items;
  Exercise operator [](String id) => _items[id]!;
  bool contains(String id) => _items.containsKey(id);

  static const _fullBodyA = [
    ['legpress', 'goblet', 'chair'],
    ['barbell', 'chest', 'dbpress', 'wall'],
    ['cable', 'dbrow'],
    ['legcurl', 'dbrdl', 'bridge'],
  ];
  static const _fullBodyB = [
    ['legpress', 'goblet', 'chair'],
    ['chest', 'barbell', 'dbpress', 'wall'],
    ['lat', 'cable', 'dbrow'],
    ['dbrdl', 'legcurl', 'bridge'],
  ];

  bool _isAvailable(Exercise exercise, Profile profile) =>
      (exercise.gear == 'body' || profile.gear.contains(exercise.gear)) &&
      !profile.exclude.contains(exercise.movement);

  List<Exercise> plan(Profile profile, int index) {
    final variants = index.isEven ? _fullBodyA : _fullBodyB;
    return [
      for (final ids in variants)
        ...ids
            .map((id) => this[id])
            .where((exercise) => _isAvailable(exercise, profile))
            .take(1),
    ];
  }

  List<Exercise> alternatives(Profile profile, Exercise original) => [
    for (final item in _items.values)
      if (item.id != original.id &&
          item.movement == original.movement &&
          _isAvailable(item, profile))
        item,
  ];
}

class LoadAdvice {
  const LoadAdvice(this.weight, this.reps, this.reason, {this.blocked = false});
  final double? weight;
  final int reps;
  final String reason;
  final bool blocked;
}

List<({String day, ExerciseLog slot})> comparable(Diary diary, String id) {
  final history = <({String day, ExerciseLog slot})>[];
  for (final workout in diary.workouts) {
    final slots = workout.slots.where(
      (slot) => slot.id == id && (slot.pain || slot.sets.isNotEmpty),
    );
    if (slots.isEmpty) continue;
    final painful = slots.where((slot) => slot.pain).firstOrNull;
    history.add((day: workout.day, slot: painful ?? slots.last));
  }
  return history;
}

LoadAdvice loadAdvice(Diary diary, Exercise exercise, String day) {
  final history = comparable(diary, exercise.id);
  final last = history.firstOrNull;
  final low = exercise.low;
  final high = exercise.high;
  final initialWeight = exercise.step == 0 ? 0.0 : null;
  if (last?.slot.pain == true) {
    return LoadAdvice(
      initialWeight,
      low,
      'В прошлый раз была боль. Пропусти движение или выбери допустимую замену.',
      blocked: true,
    );
  }
  final planned = diary.plannedWeights[exercise.id];
  if (planned != null) {
    return LoadAdvice(
      planned,
      low,
      'Ты выбрал этот вес на ближайшее занятие с этим упражнением.',
    );
  }
  if (last == null) {
    return LoadAdvice(
      initialWeight,
      low,
      'Подбери лёгкий вес. Оставь 3–4 повторения в запасе.',
    );
  }
  final sets = last.slot.sets;
  final first = sets.first;
  final weight = first.weight;
  if (daysApart(last.day, day) >= 14) {
    return LoadAdvice(
      weight > 0 ? math.max(exercise.minimum, weight - exercise.step) : weight,
      low,
      'После паузы начни с лёгкого подхода и оцени запас.',
    );
  }
  if (first.reps < low && first.rir == Rir.low && weight > exercise.minimum) {
    return LoadAdvice(
      math.max(exercise.minimum, weight - exercise.step),
      low,
      'Первый подход был ниже минимума почти без запаса.',
    );
  }
  bool top(ExerciseLog? slot) =>
      slot != null &&
      !slot.pain &&
      slot.sets.length >= 2 &&
      slot.sets.every((set) => set.weight == weight && set.reps >= high) &&
      slot.sets.last.rir.hasReserve;
  final earlier = history.where((item) => item.day != last.day).firstOrNull;
  if (top(last.slot) && top(earlier?.slot)) {
    if (weight > 0 && exercise.step > 0 && exercise.step / weight <= 0.075) {
      return LoadAdvice(
        double.parse((weight + exercise.step).toStringAsFixed(2)),
        low,
        'Дважды выполнена верхняя граница во всех подходах. Попробуй следующий шаг.',
      );
    }
    return LoadAdvice(
      weight,
      math.min(sets.last.reps + 1, high + 2),
      'Добавь одно чистое повторение, если остаётся запас.',
    );
  }
  final repeat = first.reps.clamp(low, high);
  if (sets.last.rir.hasReserve &&
      sets.length >= 2 &&
      sets.every((set) => set.weight == weight) &&
      repeat < high) {
    return LoadAdvice(
      weight,
      repeat + 1,
      'Оставь вес и добавь одно повторение при достаточном запасе.',
    );
  }
  return LoadAdvice(
    weight,
    repeat,
    'Повтори последний уверенный вес и оцени запас повторений.',
  );
}

SetLog? bestSet(Iterable<SetLog> sets) {
  SetLog? best;
  for (final set in sets) {
    if (best == null ||
        set.weight > best.weight ||
        (set.weight == best.weight && set.reps > best.reps)) {
      best = set;
    }
  }
  return best;
}

List<({double weight, int reps})> warmups(Exercise exercise, double? weight) {
  if (exercise.isolation ||
      weight == null ||
      weight <= exercise.minimum ||
      exercise.step <= 0) {
    return [];
  }
  final minimum = exercise.minimum;
  final used = <double>{};
  final candidates = [
    minimum,
    for (final factor in [0.75, 0.875])
      minimum +
          ((weight * factor - minimum) / exercise.step).floor() * exercise.step,
  ];
  return [
    for (final (index, load) in candidates.indexed)
      if (load >= minimum && load < weight && used.add(load))
        (weight: load, reps: [8, 4, 2][index]),
  ];
}

int maintenance(Profile profile, double weight) => round10(
  (10 * weight +
          6.25 * profile.height -
          5 * profile.age +
          (profile.sex == 'm' ? 5 : -161)) *
      profile.activity,
);

CalorieTarget initialTarget(Profile profile, String day) => CalorieTarget(
  Phase.loss,
  round10(maintenance(profile, profile.weight) * 0.9),
  day,
);

({int protein, int fat, int carbs}) macros(int kcal, double weight) {
  final protein = (weight * 1.8).round();
  final fat = (kcal * 0.25 / 9).round();
  return (
    protein: protein,
    fat: fat,
    carbs: ((kcal - 4 * protein - 9 * fat) / 4).round(),
  );
}

Diary newDiary(Profile profile, String day) => Diary(
  profile: profile,
  entries: {day: DayLog(weight: profile.weight)},
  target: profile.nutrition ? initialTarget(profile, day) : null,
  cardioSince: day,
);

List<({String day, DayLog log})> days(
  Diary diary,
  String end, [
  int count = 7,
]) => [
  for (var offset = -count + 1; offset <= 0; offset++)
    (
      day: shiftDay(end, offset),
      log: diary.entries[shiftDay(end, offset)] ?? const DayLog(),
    ),
];

double? latestWeight(Diary diary) {
  final entries = diary.entries.keys.toList()..sort((a, b) => b.compareTo(a));
  for (final day in entries) {
    final weight = diary.entries[day]?.weight;
    if (weight != null) return weight;
  }
  return diary.profile?.weight;
}

({double? current, double? previous, double? rate}) weightStats(
  Diary diary,
  String today,
) {
  final latest = days(
    diary,
    shiftDay(today, -1),
  ).map((item) => item.log.weight).whereType<double>().toList();
  final earlier = days(
    diary,
    shiftDay(today, -8),
  ).map((item) => item.log.weight).whereType<double>().toList();
  final current = latest.isEmpty ? null : mean(latest);
  final previous = earlier.isEmpty ? null : mean(earlier);
  final rate = latest.length >= 4 && earlier.length >= 4
      ? (current! / previous! - 1) * 100
      : null;
  return (current: current, previous: previous, rate: rate);
}

class NutritionAdvice {
  const NutritionAdvice(this.title, this.reason, [this.next]);
  final String title;
  final String reason;
  final CalorieTarget? next;
}

String nice(num value, [int precision = 1]) {
  final parts = value.toStringAsFixed(precision).split('.');
  final integer = parts.first.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ' ',
  );
  final decimals = parts.length > 1
      ? parts[1].replaceFirst(RegExp(r'0+$'), '')
      : '';
  return decimals.isEmpty ? integer : '$integer,$decimals';
}

NutritionAdvice? nutritionAdvice(Diary diary, String day) {
  final target = diary.target;
  final profile = diary.profile;
  if (target == null || profile == null) return null;
  if (daysApart(target.since, day) < 14) {
    final date = parseDay(shiftDay(target.since, 14));
    return NutritionAdvice(
      'Первый пересмотр ${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}',
      'Записывай утренний вес и итог питания. Для решения нужны две полные недели на одной цели.',
    );
  }
  final stats = weightStats(diary, day);
  final rate = stats.rate;
  if (rate == null) {
    return const NutritionAdvice(
      'Нужно больше взвешиваний',
      'Нужны хотя бы 4 утренних взвешивания в каждой из двух последних недель.',
    );
  }
  final current = stats.current!;
  final previous = stats.previous!;
  if (target.phase == Phase.loss &&
      current <= profile.goal + 0.5 &&
      previous <= profile.goal + 0.5) {
    return NutritionAdvice(
      'Пора рассмотреть поддержание',
      'Средний вес две недели подряд близок к цели или ниже.',
      CalorieTarget(Phase.maintenance, maintenance(profile, current), day),
    );
  }
  final weeks = [
    days(diary, shiftDay(day, -8)),
    days(diary, shiftDay(day, -1)),
  ];
  final intake = weeks
      .map(
        (week) => week.map((item) => item.log.kcal).whereType<int>().toList(),
      )
      .toList();
  if (intake.any((week) => week.length < 5)) {
    return const NutritionAdvice(
      'Добавь итоги питания',
      'Нужно хотя бы 5 записей калорий в каждую из двух недель.',
    );
  }
  if (intake.any((week) => (mean(week) / target.kcal - 1).abs() > 0.05)) {
    return const NutritionAdvice(
      'Ещё период наблюдения',
      'Фактические калории отличаются от цели больше чем на 5%. Сначала собери период на действующей цели.',
    );
  }
  if (target.phase == Phase.maintenance && rate.abs() <= 0.25) {
    return NutritionAdvice(
      'Вес стабилен',
      'Можно продолжить поддержание или начать постепенный набор.',
      CalorieTarget(Phase.gain, round10(target.kcal * 1.05), day),
    );
  }
  final (low, high) = switch (target.phase) {
    Phase.loss => (-0.5, -0.25),
    Phase.maintenance => (-0.25, 0.25),
    Phase.gain => (0.1, 0.25),
  };
  final delta = rate > high + 0.05
      ? -100
      : rate < low - 0.05
      ? 100
      : 0;
  final previousWaist = weeks.first
      .map((item) => item.log.waist)
      .whereType<double>()
      .lastOrNull;
  final recentWaist = weeks.last
      .map((item) => item.log.waist)
      .whereType<double>()
      .lastOrNull;
  if (target.phase == Phase.loss &&
      delta < 0 &&
      previousWaist != null &&
      recentWaist != null &&
      previousWaist - recentWaist >= 1) {
    return const NutritionAdvice(
      'Талия уменьшается',
      'Сохрани текущую цель и перепроверь тренд веса на следующей неделе.',
    );
  }
  final trend =
      'Недельные средние: ${nice(previous, 2)} → ${nice(current, 2)} кг (${rate > 0 ? '+' : ''}${nice(rate, 2)}%).';
  if (delta == 0) return NutritionAdvice('Цель подходит', trend);
  final minimum = round10(maintenance(profile, current) * 0.8);
  if (target.kcal + delta < minimum) {
    return const NutritionAdvice(
      'Проверь текущую цель',
      'Достигнута нижняя граница автоматической коррекции для этой оценки поддержания.',
    );
  }
  return NutritionAdvice(
    'Предложение ${delta > 0 ? '+' : '−'}100 ккал',
    trend,
    CalorieTarget(target.phase, target.kcal + delta, day),
  );
}

Iterable<CardioLog> recentCardio(Diary diary, String today) =>
    diary.cardio.where((item) {
      final age = daysApart(item.day, today);
      return age >= 0 && age < 7;
    });

int cardioMinutes(Diary diary, String day) =>
    recentCardio(diary, day).length == 1 ? 20 + diary.cardioExtra : 20;

String? cardioAdvice(Diary diary, String today) {
  if (diary.cardioExtra >= 20 || daysApart(diary.cardioSince, today) < 14) {
    return null;
  }
  for (final offset in [14, 7]) {
    final sessions = diary.cardio.where((item) {
      final age = daysApart(item.day, today);
      return age <= offset &&
          age > offset - 7 &&
          item.seconds >= 19 * 60 &&
          item.intensity != 'hard';
    });
    if (sessions.length < 2 ||
        !sessions.any(
          (item) => item.seconds >= (19 + diary.cardioExtra) * 60,
        )) {
      return null;
    }
  }
  final recent = diary.workouts.where(
    (item) => item.setCount > 0 && daysApart(item.day, today) <= 14,
  );
  if (recent.length < 2) return null;
  return 'Четыре кардиосессии прошли в комфортном темпе. Если ноги успевают восстановиться, добавь 5 минут к одному занятию.';
}

Diary demoDiary(Catalog catalog, String day) {
  const profile = Profile(
    age: 28,
    height: 178,
    weight: 82,
    goal: 76,
    sex: 'm',
    activity: 1.4,
    days: 3,
    gear: ['machine', 'dumbbell', 'barbell'],
    exclude: [],
    nutrition: true,
  );
  final since = shiftDay(day, -20);
  final target = initialTarget(profile, since);
  const weights = [
    82.5,
    82.4,
    82.5,
    82.3,
    82.35,
    82.2,
    82.3,
    82.13,
    82.15,
    82.0,
    82.1,
    81.9,
    82.0,
    81.8,
  ];
  WorkoutLog workout(int offset, int index) =>
      WorkoutLog(shiftDay(day, offset), workoutLabel(index), [
        for (final (slot, exercise) in catalog.plan(profile, index).indexed)
          ExerciseLog(
            exercise.id,
            sets: List.filled(
              2,
              SetLog(
                [55.0, 40.0, 35.0, 20.0][slot],
                slot == 1 ? 12 : 10,
                Rir.mid,
              ),
            ),
          ),
      ]);
  return Diary(
    profile: profile,
    demo: true,
    target: target,
    cardioSince: since,
    entries: {
      for (final (i, weight) in weights.indexed)
        shiftDay(day, i - 14): DayLog(
          weight: weight,
          kcal: target.kcal + (i % 3 - 1) * 35,
          waist: i % 7 == 0 ? 90.0 - i / 7 : null,
        ),
    },
    workouts: [workout(-2, 0), workout(-4, 1), workout(-8, 0)],
    cardio: [
      CardioLog(shiftDay(day, -3), 'walk', 'moderate', 1200),
      CardioLog(shiftDay(day, -6), 'bike', 'easy', 1260),
    ],
  );
}
