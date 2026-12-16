import 'dart:convert';

typedef Json = Map<String, dynamic>;

enum Phase {
  loss('Похудение'),
  maintenance('Поддержание'),
  gain('Набор мышц');

  const Phase(this.label);
  final String label;
}

enum Rir {
  unknown('Не знаю'),
  easy('4 и больше'),
  mid('2–3'),
  low('0–1');

  const Rir(this.label);
  final String label;
  bool get hasReserve => this == easy || this == mid;
}

const cardioModes = {
  'walk': 'Быстрая ходьба',
  'bike': 'Велотренажёр',
  'elliptical': 'Эллипс',
  'run': 'Бег',
  'other': 'Другое кардио',
};
const intensities = {'easy': 'Легко', 'moderate': 'Умеренно', 'hard': 'Тяжело'};
const equipment = {
  'machine': 'Тренажёры',
  'dumbbell': 'Гантели',
  'barbell': 'Штанга',
};
const movementGroups = {
  'squat': 'Присед и жим ногами',
  'press': 'Жим руками',
  'pull': 'Тяга руками',
  'hinge': 'Таз и задняя поверхность бедра',
};

String dayKey(DateTime now) {
  final date = now.toLocal();
  return DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).toIso8601String().substring(0, 10);
}

DateTime parseDay(String date) => DateTime.parse('${date}T00:00:00Z');

String shiftDay(String date, int days) =>
    parseDay(date).add(Duration(days: days)).toIso8601String().substring(0, 10);

int daysApart(String a, String b) => parseDay(b).difference(parseDay(a)).inDays;

double? decimal(Object? value) => (value as num?)?.toDouble();
int? whole(Object? value) => (value as num?)?.toInt();
List<Json> objects(Object? value) => (value as List? ?? const []).cast<Json>();
List<String> strings(Object? value) =>
    (value as List? ?? const []).cast<String>();

class Profile {
  const Profile({
    required this.age,
    required this.height,
    required this.weight,
    required this.goal,
    required this.sex,
    required this.activity,
    required this.days,
    required this.gear,
    required this.exclude,
    required this.nutrition,
  });

  factory Profile.fromJson(Json json) => Profile(
    age: whole(json['age'])!,
    height: decimal(json['height'])!,
    weight: decimal(json['weight'])!,
    goal: decimal(json['goal'])!,
    sex: json['sex'] as String,
    activity: decimal(json['activity'])!,
    days: whole(json['days'])!,
    gear: strings(json['gear']),
    exclude: strings(json['exclude']),
    nutrition: json['nutrition'] as bool,
  );

  final int age;
  final double height;
  final double weight;
  final double goal;
  final String sex;
  final double activity;
  final int days;
  final List<String> gear;
  final List<String> exclude;
  final bool nutrition;

  Json toJson() => {
    'age': age,
    'height': height,
    'weight': weight,
    'goal': goal,
    'sex': sex,
    'activity': activity,
    'days': days,
    'gear': gear,
    'exclude': exclude,
    'nutrition': nutrition,
  };
}

class CalorieTarget {
  const CalorieTarget(this.phase, this.kcal, this.since);
  factory CalorieTarget.fromJson(Json json) => CalorieTarget(
    Phase.values.byName(json['id'] as String),
    whole(json['kcal'])!,
    json['since'] as String,
  );
  final Phase phase;
  final int kcal;
  final String since;
  Json toJson() => {'id': phase.name, 'kcal': kcal, 'since': since};
}

class DayLog {
  const DayLog({
    this.weight,
    this.waist,
    this.kcal,
    this.protein,
    this.fat,
    this.carbs,
    this.sleep,
    this.water,
    this.steps,
  });

  factory DayLog.fromJson(Json json) => DayLog(
    weight: decimal(json['weight']),
    waist: decimal(json['waist']),
    kcal: whole(json['kcal']),
    protein: whole(json['protein']),
    fat: whole(json['fat']),
    carbs: whole(json['carbs']),
    sleep: decimal(json['sleep']),
    water: whole(json['water']),
    steps: whole(json['steps']),
  );

  final double? weight;
  final double? waist;
  final int? kcal;
  final int? protein;
  final int? fat;
  final int? carbs;
  final double? sleep;
  final int? water;
  final int? steps;

  Json toJson() => {
    if (weight != null) 'weight': weight,
    if (waist != null) 'waist': waist,
    if (kcal != null) 'kcal': kcal,
    if (protein != null) 'protein': protein,
    if (fat != null) 'fat': fat,
    if (carbs != null) 'carbs': carbs,
    if (sleep != null) 'sleep': sleep,
    if (water != null) 'water': water,
    if (steps != null) 'steps': steps,
  };
}

class Exercise {
  const Exercise({
    required this.id,
    required this.name,
    required this.group,
    required this.movement,
    required this.gear,
    required this.step,
    required this.minimum,
    required this.cues,
    required this.isolation,
  });

  factory Exercise.fromJson(Json json) => Exercise(
    id: json['id'] as String,
    name: json['name'] as String,
    group: json['group'] as String,
    movement: json['movement'] as String,
    gear: json['gear'] as String,
    step: decimal(json['step'])!,
    minimum: decimal(json['min'])!,
    cues: strings(json['cues']),
    isolation: json['isolation'] == true,
  );

  final String id;
  final String name;
  final String group;
  final String movement;
  final String gear;
  final double step;
  final double minimum;
  final List<String> cues;
  final bool isolation;

  int get low => isolation ? 10 : 8;
  int get high => isolation ? 15 : 12;
}

class SetLog {
  const SetLog(this.weight, this.reps, this.rir);
  factory SetLog.fromJson(Json json) => SetLog(
    decimal(json['weight'])!,
    whole(json['reps'])!,
    Rir.values.byName(json['rir'] as String),
  );
  final double weight;
  final int reps;
  final Rir rir;
  Json toJson() => {'weight': weight, 'reps': reps, 'rir': rir.name};
}

class ExerciseLog {
  const ExerciseLog(
    this.id, {
    this.sets = const [],
    this.pain = false,
    this.unblocked = false,
  });
  factory ExerciseLog.fromJson(Json json) => ExerciseLog(
    json['id'] as String,
    sets: objects(json['sets']).map(SetLog.fromJson).toList(),
    pain: json['pain'] == true,
    unblocked: json['unblocked'] == true,
  );
  final String id;
  final List<SetLog> sets;
  final bool pain;
  final bool unblocked;

  ExerciseLog copyWith({List<SetLog>? sets, bool? pain, bool? unblocked}) =>
      ExerciseLog(
        id,
        sets: sets ?? this.sets,
        pain: pain ?? this.pain,
        unblocked: unblocked ?? this.unblocked,
      );
  Json toJson() => {
    'id': id,
    'sets': sets.map((set) => set.toJson()).toList(),
    'pain': pain,
    'unblocked': unblocked,
  };
}

class DraftWorkout {
  const DraftWorkout(this.label, this.slots, {this.cursor = 0, this.restUntil});
  factory DraftWorkout.fromJson(Json json) => DraftWorkout(
    json['label'] as String,
    objects(json['slots']).map(ExerciseLog.fromJson).toList(),
    cursor: whole(json['cursor'])!,
    restUntil: whole(json['restUntil']),
  );
  final String label;
  final List<ExerciseLog> slots;
  final int cursor;
  final int? restUntil;
  ExerciseLog get current => slots[cursor];
  bool get isLast => cursor == slots.length - 1;

  DraftWorkout copyWith({
    List<ExerciseLog>? slots,
    int? cursor,
    int? restUntil,
    bool clearRest = false,
  }) => DraftWorkout(
    label,
    slots ?? this.slots,
    cursor: cursor ?? this.cursor,
    restUntil: clearRest ? null : restUntil ?? this.restUntil,
  );

  DraftWorkout updateSlot(
    ExerciseLog slot, {
    int? restUntil,
    bool clearRest = false,
  }) {
    final updated = [...slots]..[cursor] = slot;
    return copyWith(slots: updated, restUntil: restUntil, clearRest: clearRest);
  }

  Json toJson() => {
    'label': label,
    'slots': slots.map((slot) => slot.toJson()).toList(),
    'cursor': cursor,
    'restUntil': restUntil,
  };
}

class WorkoutLog {
  const WorkoutLog(this.day, this.label, this.slots);
  factory WorkoutLog.fromJson(Json json) => WorkoutLog(
    json['day'] as String,
    json['label'] as String,
    objects(json['slots']).map(ExerciseLog.fromJson).toList(),
  );
  final String day;
  final String label;
  final List<ExerciseLog> slots;
  int get setCount => slots.fold(0, (total, slot) => total + slot.sets.length);

  Json toJson() => {
    'day': day,
    'label': label,
    'slots': slots.map((slot) => slot.toJson()).toList(),
  };
}

class CardioLog {
  const CardioLog(this.day, this.mode, this.intensity, this.seconds);
  factory CardioLog.fromJson(Json json) => CardioLog(
    json['day'] as String,
    json['mode'] as String,
    json['intensity'] as String,
    whole(json['seconds'])!,
  );
  final String day;
  final String mode;
  final String intensity;
  final int seconds;

  Json toJson() => {
    'day': day,
    'mode': mode,
    'intensity': intensity,
    'seconds': seconds,
  };
}

class CardioTimer {
  const CardioTimer(this.mode, this.goal, this.seconds, this.runningSince);
  factory CardioTimer.fromJson(Json json) => CardioTimer(
    json['mode'] as String,
    whole(json['goal'])!,
    whole(json['seconds'])!,
    whole(json['runningSince']),
  );
  final String mode;
  final int goal;
  final int seconds;
  final int? runningSince;

  int elapsed(DateTime now) {
    final since = runningSince;
    if (since == null) return seconds;
    final delta = now.millisecondsSinceEpoch - since;
    return seconds + (delta < 0 ? 0 : delta ~/ 1000);
  }

  CardioTimer toggle(DateTime now) => runningSince == null
      ? CardioTimer(mode, goal, seconds, now.millisecondsSinceEpoch)
      : CardioTimer(mode, goal, elapsed(now), null);

  Json toJson() => {
    'mode': mode,
    'goal': goal,
    'seconds': seconds,
    'runningSince': runningSince,
  };
}

class Diary {
  const Diary({
    this.profile,
    this.demo = false,
    this.entries = const {},
    this.target,
    this.phaseChanges = const [],
    this.workout,
    this.workouts = const [],
    this.plannedWeights = const {},
    this.nextWorkout = 0,
    this.cardio = const [],
    this.timer,
    this.cardioExtra = 0,
    required this.cardioSince,
  });

  factory Diary.decode(String input) =>
      Diary.fromJson(jsonDecode(input) as Json);

  factory Diary.fromJson(Json json) {
    if (json['version'] != 1) {
      throw const FormatException('Unknown diary version');
    }
    return Diary(
      profile: json['profile'] == null
          ? null
          : Profile.fromJson(json['profile'] as Json),
      demo: json['demo'] == true,
      entries: (json['entries'] as Json).map(
        (day, value) => MapEntry(day, DayLog.fromJson(value as Json)),
      ),
      target: json['phase'] == null
          ? null
          : CalorieTarget.fromJson(json['phase'] as Json),
      phaseChanges: objects(json['phaseChanges']),
      workout: json['workout'] == null
          ? null
          : DraftWorkout.fromJson(json['workout'] as Json),
      workouts: objects(json['workouts']).map(WorkoutLog.fromJson).toList(),
      plannedWeights: (json['plannedWeights'] as Json? ?? const {}).map(
        (id, value) => MapEntry(id, decimal(value)!),
      ),
      nextWorkout: whole(json['nextWorkout'])!,
      cardio: objects(json['cardio']).map(CardioLog.fromJson).toList(),
      timer: json['timer'] == null
          ? null
          : CardioTimer.fromJson(json['timer'] as Json),
      cardioExtra: whole(json['cardioExtra'])!,
      cardioSince: json['cardioSince'] as String,
    );
  }

  final Profile? profile;
  final bool demo;
  final Map<String, DayLog> entries;
  final CalorieTarget? target;
  final List<Json> phaseChanges;
  final DraftWorkout? workout;
  final List<WorkoutLog> workouts;
  final Map<String, double> plannedWeights;
  final int nextWorkout;
  final List<CardioLog> cardio;
  final CardioTimer? timer;
  final int cardioExtra;
  final String cardioSince;

  Diary copyWith({
    Profile? profile,
    Map<String, DayLog>? entries,
    CalorieTarget? target,
    bool clearTarget = false,
    List<Json>? phaseChanges,
    DraftWorkout? workout,
    bool clearWorkout = false,
    List<WorkoutLog>? workouts,
    Map<String, double>? plannedWeights,
    int? nextWorkout,
    List<CardioLog>? cardio,
    CardioTimer? timer,
    bool clearTimer = false,
    int? cardioExtra,
    String? cardioSince,
  }) => Diary(
    profile: profile ?? this.profile,
    demo: demo,
    entries: entries ?? this.entries,
    target: clearTarget ? null : target ?? this.target,
    phaseChanges: phaseChanges ?? this.phaseChanges,
    workout: clearWorkout ? null : workout ?? this.workout,
    workouts: workouts ?? this.workouts,
    plannedWeights: plannedWeights ?? this.plannedWeights,
    nextWorkout: nextWorkout ?? this.nextWorkout,
    cardio: cardio ?? this.cardio,
    timer: clearTimer ? null : timer ?? this.timer,
    cardioExtra: cardioExtra ?? this.cardioExtra,
    cardioSince: cardioSince ?? this.cardioSince,
  );

  String encode() => jsonEncode(toJson());

  Json toJson() => {
    'version': 1,
    'profile': profile?.toJson(),
    'demo': demo,
    'entries': entries.map((day, log) => MapEntry(day, log.toJson())),
    'phase': target?.toJson(),
    'phaseChanges': phaseChanges,
    'workout': workout?.toJson(),
    'workouts': workouts.map((workout) => workout.toJson()).toList(),
    if (plannedWeights.isNotEmpty) 'plannedWeights': plannedWeights,
    'nextWorkout': nextWorkout,
    'cardio': cardio.map((item) => item.toJson()).toList(),
    'timer': timer?.toJson(),
    'cardioExtra': cardioExtra,
    'cardioSince': cardioSince,
  };
}
