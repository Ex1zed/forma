import 'dart:io';
import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'models.dart';
import 'rules.dart';

class DiaryDatabase extends GeneratedDatabase {
  DiaryDatabase(File file) : super(NativeDatabase(file));

  @override
  int get schemaVersion => 1;

  @override
  Iterable<TableInfo> get allTables => const [];

  // The domain serializes the same versioned document used by the browser app.
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (_) => customStatement(
      'CREATE TABLE diary (id INTEGER PRIMARY KEY CHECK (id = 1), payload TEXT NOT NULL)',
    ),
  );

  Future<Diary?> load() async {
    final row = await customSelect('SELECT payload FROM diary WHERE id = 1')
        .getSingleOrNull();
    return row == null ? null : Diary.decode(row.read<String>('payload'));
  }

  Future<void> save(Diary diary) => customStatement(
    'INSERT INTO diary (id, payload) VALUES (1, ?) ON CONFLICT(id) DO UPDATE SET payload = excluded.payload',
    [diary.encode()],
  );
}

final databaseProvider = Provider<DiaryDatabase>(
  (_) => throw StateError('Set a database'),
);
final catalogProvider = Provider<Catalog>(
  (_) => throw StateError('Load a catalog'),
);
final clockProvider = Provider<DateTime Function()>((_) => DateTime.now);
final diaryProvider = AsyncNotifierProvider<DiaryController, Diary>(
  DiaryController.new,
);

class DiaryController extends AsyncNotifier<Diary> {
  Future<void> _pending = Future.value();

  @override
  Future<Diary> build() async {
    final database = ref.watch(databaseProvider);
    final now = ref.watch(clockProvider);
    return await database.load() ?? Diary(cardioSince: dayKey(now()));
  }

  Future<void> _change(Diary Function(Diary diary, DateTime now) mutate) {
    final operation = _pending.then((_) async {
      final current = await future;
      final next = mutate(current, ref.read(clockProvider)());
      if (identical(current, next)) return;
      await ref.read(databaseProvider).save(next);
      if (ref.mounted) state = AsyncData(next);
    });
    _pending = operation.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return operation;
  }

  Future<void> demo() {
    final catalog = ref.read(catalogProvider);
    return _change(
      (diary, now) =>
          diary.profile == null ? demoDiary(catalog, dayKey(now)) : diary,
    );
  }

  Future<void> restoreBackup(Diary backup, {required Diary expectedCurrent}) =>
      _change((diary, _) {
        if (!identical(diary, expectedCurrent)) {
          throw StateError('Дневник изменился. Открой файл копии заново.');
        }
        return backup;
      });

  Future<void> saveProfile(Profile profile) => _change((diary, now) {
    final day = dayKey(now);
    if (diary.profile == null || diary.demo) return newDiary(profile, day);
    return diary.copyWith(
      profile: profile,
      clearTarget: !profile.nutrition,
      target: profile.nutrition && diary.target == null
          ? initialTarget(profile, day)
          : null,
    );
  });

  Future<void> saveDay(String day, Json fields) => _change((diary, now) {
    if (day.compareTo(dayKey(now)) > 0) {
      throw StateError('Выбрана будущая дата');
    }
    final json = {...?diary.entries[day]?.toJson(), ...fields}
      ..removeWhere((_, value) => value == null);
    final entries = {...diary.entries};
    if (json.isEmpty) {
      entries.remove(day);
    } else {
      entries[day] = DayLog.fromJson(json);
    }
    return diary.copyWith(entries: entries);
  });

  Future<void> startWorkout() {
    final catalog = ref.read(catalogProvider);
    return _change((diary, _) {
      final profile = diary.profile;
      if (diary.workout != null || profile == null) return diary;
      final items = catalog.plan(profile, diary.nextWorkout);
      if (items.isEmpty) {
        throw StateError('Добавь доступное упражнение в настройках');
      }
      return diary.copyWith(
        workout: DraftWorkout(
          workoutLabel(diary.nextWorkout),
          items.map((item) => ExerciseLog(item.id)).toList(),
        ),
      );
    });
  }

  Future<void> saveSet(String id, int expectedCount, SetLog set) {
    final catalog = ref.read(catalogProvider);
    return _change((diary, now) {
      final workout = diary.workout;
      if (workout == null) return diary;
      final slot = workout.current;
      if (slot.id != id ||
          slot.sets.length != expectedCount ||
          slot.sets.length >= 2 ||
          slot.pain) {
        return diary;
      }
      final advice = loadAdvice(diary, catalog[id], dayKey(now));
      if (advice.blocked && !slot.unblocked) return diary;
      final rest =
          (catalog[id].isolation ? 90 : 150) + (set.rir == Rir.low ? 30 : 0);
      return diary.copyWith(
        workout: workout.updateSlot(
          slot.copyWith(sets: [...slot.sets, set]),
          restUntil: now.millisecondsSinceEpoch + rest * 1000,
        ),
      );
    });
  }

  Future<void> editRecordedSet(
    WorkoutLog workout,
    int exerciseIndex,
    int setIndex, {
    required double weight,
    required int reps,
  }) => _change((diary, _) {
    if (!weight.isFinite || weight < 0 || weight > 600) {
      throw StateError('Введи вес от 0 до 600 кг.');
    }
    if (reps < 1 || reps > 60) {
      throw StateError('Введи от 1 до 60 повторений.');
    }
    final workoutIndex = diary.workouts.indexOf(workout);
    final slot = workout.slots.elementAtOrNull(exerciseIndex);
    final set = slot?.sets.elementAtOrNull(setIndex);
    if (workoutIndex < 0 || slot == null || set == null) {
      throw StateError('Тренировка изменилась. Открой подход заново.');
    }
    if (set.weight == weight && set.reps == reps) return diary;

    final sets = [...slot.sets]..[setIndex] = SetLog(weight, reps, set.rir);
    final slots = [...workout.slots]
      ..[exerciseIndex] = slot.copyWith(sets: sets);
    final workouts = [...diary.workouts]
      ..[workoutIndex] = WorkoutLog(workout.day, workout.label, slots);
    return diary.copyWith(workouts: workouts);
  });

  Future<void> addRest() => _change((diary, now) {
    final workout = diary.workout;
    if (workout == null) return diary;
    final start = math.max(now.millisecondsSinceEpoch, workout.restUntil ?? 0);
    return diary.copyWith(workout: workout.copyWith(restUntil: start + 30000));
  });

  Future<void> clearRest() => _change((diary, _) {
    final workout = diary.workout;
    return workout == null
        ? diary
        : diary.copyWith(workout: workout.copyWith(clearRest: true));
  });

  Future<void> markPain() => _change((diary, _) {
    final workout = diary.workout;
    if (workout == null) return diary;
    return diary.copyWith(
      workout: workout.updateSlot(
        workout.current.copyWith(pain: true),
        clearRest: true,
      ),
    );
  });

  Future<void> unblock() => _change((diary, _) {
    final workout = diary.workout;
    if (workout == null || workout.current.pain) return diary;
    return diary.copyWith(
      workout: workout.updateSlot(workout.current.copyWith(unblocked: true)),
    );
  });

  Future<void> replaceExercise(Exercise replacement) {
    final catalog = ref.read(catalogProvider);
    return _change((diary, _) {
      final workout = diary.workout;
      final profile = diary.profile;
      if (workout == null ||
          profile == null ||
          !catalog
              .alternatives(profile, catalog[workout.current.id])
              .contains(replacement)) {
        return diary;
      }
      final items = [...workout.slots];
      var cursor = workout.cursor;
      if (workout.current.pain || workout.current.sets.isNotEmpty) {
        items.insert(++cursor, ExerciseLog(replacement.id));
      } else {
        items[cursor] = ExerciseLog(replacement.id);
      }
      return diary.copyWith(
        workout: workout.copyWith(
          slots: items,
          cursor: cursor,
          clearRest: true,
        ),
      );
    });
  }

  Future<void> advance(int expectedCursor) => _change((diary, now) {
    final workout = diary.workout;
    if (workout == null || workout.cursor != expectedCursor) return diary;
    if (!workout.isLast) {
      return diary.copyWith(
        workout: workout.copyWith(cursor: workout.cursor + 1, clearRest: true),
      );
    }
    final result = WorkoutLog(dayKey(now), workout.label, workout.slots);
    final touched =
        result.setCount > 0 || result.slots.any((slot) => slot.pain);
    final remainingWeights = {...diary.plannedWeights};
    for (final slot in result.slots.where((slot) => slot.sets.isNotEmpty)) {
      remainingWeights.remove(slot.id);
    }
    return diary.copyWith(
      clearWorkout: true,
      workouts: touched ? [result, ...diary.workouts] : diary.workouts,
      plannedWeights: remainingWeights,
      nextWorkout: diary.nextWorkout + (result.setCount > 0 ? 1 : 0),
    );
  });

  Future<void> setPlannedWeight(Exercise exercise, double? weight) => _change((
    diary,
    now,
  ) {
    if (weight != null && (!weight.isFinite || weight < 0 || weight > 600)) {
      throw StateError('Введите вес от 0 до 600 кг');
    }
    if (weight != null &&
        (loadAdvice(diary, exercise, dayKey(now)).blocked ||
            diary.workout?.slots.any(
                  (slot) =>
                      slot.id == exercise.id &&
                      (slot.pain || slot.sets.isNotEmpty),
                ) ==
                true)) {
      throw StateError(
        'Вес можно запланировать после завершения подходов и проверки самочувствия.',
      );
    }
    final weights = {...diary.plannedWeights};
    if (weight == null) {
      weights.remove(exercise.id);
    } else {
      weights[exercise.id] = weight;
    }
    return diary.copyWith(plannedWeights: weights);
  });

  Future<void> startCardio(String mode, int goal) => _change(
    (diary, now) => diary.timer != null
        ? diary
        : diary.copyWith(
            timer: CardioTimer(mode, goal, 0, now.millisecondsSinceEpoch),
          ),
  );

  Future<void> toggleCardio() => _change((diary, now) {
    final running = diary.timer;
    return running == null ? diary : diary.copyWith(timer: running.toggle(now));
  });

  Future<void> discardCardio() =>
      _change((diary, _) => diary.copyWith(clearTimer: true));

  Future<void> finishCardio(String intensity) => _change((diary, now) {
    final timer = diary.timer;
    if (timer == null) return diary;
    final seconds = timer.elapsed(now);
    if (seconds < 10) throw StateError('Продолжи таймер, чтобы записать время');
    final record = CardioLog(dayKey(now), timer.mode, intensity, seconds);
    return diary.copyWith(clearTimer: true, cardio: [record, ...diary.cardio]);
  });

  Future<void> logCardio(String mode, String intensity, int minutes) => _change(
    (diary, now) => diary.copyWith(
      cardio: [
        CardioLog(dayKey(now), mode, intensity, minutes * 60),
        ...diary.cardio,
      ],
    ),
  );

  Future<void> increaseCardio() => _change((diary, now) {
    final day = dayKey(now);
    return cardioAdvice(diary, day) == null
        ? diary
        : diary.copyWith(cardioExtra: diary.cardioExtra + 5, cardioSince: day);
  });

  Future<void> applyTarget(CalorieTarget expected) => _change((diary, now) {
    final advice = nutritionAdvice(diary, dayKey(now));
    final next = advice?.next;
    final previous = diary.target;
    if (next == null ||
        previous == null ||
        next.phase != expected.phase ||
        next.kcal != expected.kcal) {
      throw StateError('Данные изменились. Открой актуальное предложение.');
    }
    return diary.copyWith(
      target: next,
      phaseChanges: [
        {'from': previous.toJson(), 'reason': advice!.reason},
        ...diary.phaseChanges,
      ],
    );
  });
}
