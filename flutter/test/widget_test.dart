import 'package:flutter_test/flutter_test.dart';
import 'package:forma/main.dart';
import 'package:forma/src/models.dart';
import 'package:forma/src/rules.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const day = '2026-12-15';
  late Catalog catalog;

  setUpAll(() async {
    catalog = await loadCatalog();
  });

  test('two comparable sessions qualify for load increase', () {
    final demo = demoDiary(catalog, day);
    final exercise = catalog['barbell'];
    final advice = loadAdvice(demo, exercise, day);
    expect(advice.weight, 42.5);
    expect(advice.reps, 8);
    expect(warmups(exercise, 40).map((step) => step.weight), [20, 30, 35]);
    final unconfirmed = demo.copyWith(workouts: demo.workouts.take(2).toList());
    expect(loadAdvice(unconfirmed, exercise, day).weight, 40);
    final stopped = WorkoutLog(day, 'A', const [
      ExerciseLog('barbell', pain: true),
    ]);
    expect(
      loadAdvice(
        demo.copyWith(workouts: [stopped, ...demo.workouts]),
        exercise,
        day,
      ).blocked,
      true,
    );
  });

  test('a planned weight is separate from the record and survives reopening the diary', () {
    final oldDiary = demoDiary(catalog, day);
    final saved = oldDiary.copyWith(plannedWeights: {'barbell': 42.25});
    final reopened = Diary.decode(saved.encode());
    final pastSets = comparable(
      reopened,
      'barbell',
    ).expand((entry) => entry.slot.sets);
    final record = bestSet([
      ...pastSets,
      const SetLog(40, 14, Rir.mid),
      const SetLog(35, 18, Rir.mid),
    ])!;
    expect(record.weight, 40);
    expect(record.reps, 14);
    expect(loadAdvice(reopened, catalog['barbell'], day).weight, 42.25);
    expect(Diary.decode(oldDiary.encode()).plannedWeights, isEmpty);
    final injured = reopened.copyWith(
      workouts: [
        const WorkoutLog(day, 'A', [ExerciseLog('barbell', pain: true)]),
        ...reopened.workouts,
      ],
    );
    expect(loadAdvice(injured, catalog['barbell'], day).blocked, true);
  });

  test(
    'calorie review requires data, then supports both phase transitions',
    () {
      final example = demoDiary(catalog, day);
      final profile = example.profile!;
      final previous = shiftDay(day, -14);
      final initial = newDiary(profile, previous);
      expect(nutritionAdvice(initial, day)?.next, isNull);
      final plateau = initial.copyWith(
        entries: {
          for (var index = 1; index <= 14; index++)
            shiftDay(day, -index): DayLog(
              weight: 82,
              kcal: initial.target!.kcal,
            ),
        },
      );
      final cut = nutritionAdvice(plateau, day)?.next;
      expect(cut?.phase, Phase.loss);
      expect(cut?.kcal, initial.target!.kcal - 100);

      final close = plateau.copyWith(
        entries: {
          for (final entry in plateau.entries.entries)
            entry.key: DayLog(weight: 76.2, kcal: entry.value.kcal),
        },
      );
      final hold = nutritionAdvice(close, day)?.next;
      expect(hold?.phase, Phase.maintenance);
      final stable = close.copyWith(
        target: CalorieTarget(Phase.maintenance, hold!.kcal, previous),
        entries: {
          for (final entry in close.entries.entries)
            entry.key: DayLog(weight: 76.2, kcal: hold.kcal),
        },
      );
      expect(nutritionAdvice(stable, day)?.next?.phase, Phase.gain);
      expect(nutritionAdvice(stable.copyWith(target: hold), day)?.next, isNull);
    },
  );

  test(
    'versioned diary persists working sets, cardio time and calorie history',
    () {
      final demo = demoDiary(catalog, day).copyWith(
        workout: const DraftWorkout('A', [
          ExerciseLog('barbell', sets: [SetLog(40, 12, Rir.mid)]),
        ], restUntil: 100000),
        timer: const CardioTimer('bike', 20, 25, 100000),
        phaseChanges: [
          {
            'from': {'id': 'loss', 'kcal': 2150, 'since': day},
            'reason': 'Тренд',
          },
        ],
      );
      final decoded = Diary.decode(demo.encode());
      expect(decoded.encode(), demo.encode());
      expect(decoded.workout?.current.sets.single.weight, 40);
      expect(
        decoded.timer?.elapsed(DateTime.fromMillisecondsSinceEpoch(107000)),
        32,
      );
    },
  );
}
