import 'dart:convert';

import 'models.dart';
import 'rules.dart';

class DiaryBackup {
  const DiaryBackup._(this.diary, this.savedAt);

  static const _format = 'forma-diary';
  static const _version = 1;

  factory DiaryBackup.create(Diary diary, DateTime savedAt) {
    final timer = diary.timer;
    if (timer != null && timer.runningSince != null) {
      diary = diary.copyWith(timer: timer.toggle(savedAt));
    }
    return DiaryBackup._(diary, savedAt);
  }

  factory DiaryBackup.decode(String source, Catalog catalog) {
    final Object? document;
    try {
      document = jsonDecode(source);
    } on FormatException {
      throw const FormatException('Выбранный файл не похож на копию «Формы».');
    }
    if (document is! Json || document['format'] != _format) {
      throw const FormatException('Выбранный файл не похож на копию «Формы».');
    }
    if (document['version'] != _version) {
      throw const FormatException(
        'Эта версия резервной копии не поддерживается.',
      );
    }
    const invalid = FormatException(
      'В файле есть неполные или повреждённые записи.',
    );
    final time = document['savedAt'];
    final savedAt = time is String ? DateTime.tryParse(time) : null;
    final data = document['diary'];
    if (savedAt == null || data is! Json) throw invalid;
    final Diary diary;
    try {
      diary = Diary.fromJson(data);
    } catch (error) {
      if (error is FormatException ||
          error is TypeError ||
          error is ArgumentError ||
          error is UnsupportedError) {
        throw invalid;
      }
      rethrow;
    }
    if (!_canRestore(diary, catalog)) throw invalid;
    return DiaryBackup.create(diary, savedAt);
  }

  final Diary diary;
  final DateTime savedAt;

  String get filename => 'Forma-diary-${dayKey(savedAt)}.json';

  String encode() => const JsonEncoder.withIndent('  ').convert({
    'format': _format,
    'version': _version,
    'savedAt': savedAt.toUtc().toIso8601String(),
    'diary': diary.toJson(),
  });
}

bool _canRestore(Diary diary, Catalog catalog) {
  final profile = diary.profile;
  if (profile == null ||
      ![2, 3].contains(profile.days) ||
      !['m', 'f'].contains(profile.sex) ||
      ![1.4, 1.6, 1.8].contains(profile.activity) ||
      ![
        profile.height,
        profile.weight,
        profile.goal,
      ].every((value) => value.isFinite && value > 0) ||
      diary.nextWorkout < 0 ||
      diary.cardioExtra < 0) {
    return false;
  }

  final draft = diary.workout;
  final workouts = diary.workouts;
  if (draft != null &&
      (draft.cursor < 0 || draft.cursor >= draft.slots.length)) {
    return false;
  }
  final slots = [
    if (draft != null) ...draft.slots,
    for (final workout in workouts) ...workout.slots,
  ];
  if (!slots.every(
        (slot) =>
            catalog.contains(slot.id) &&
            slot.sets.every(
              (set) =>
                  _validLoad(set.weight) && set.reps >= 1 && set.reps <= 60,
            ),
      ) ||
      !diary.plannedWeights.entries.every(
        (entry) => catalog.contains(entry.key) && _validLoad(entry.value),
      )) {
    return false;
  }

  final timer = diary.timer;
  if (timer != null &&
      (!cardioModes.containsKey(timer.mode) ||
          timer.seconds < 0 ||
          timer.goal < 1)) {
    return false;
  }
  if (!diary.cardio.every(
    (entry) =>
        cardioModes.containsKey(entry.mode) &&
        intensities.containsKey(entry.intensity) &&
        entry.seconds >= 0,
  )) {
    return false;
  }

  final target = diary.target;
  if (target != null && target.kcal <= 0) return false;
  final dates = [
    diary.cardioSince,
    if (target != null) target.since,
    ...diary.entries.keys,
    ...workouts.map((workout) => workout.day),
    ...diary.cardio.map((entry) => entry.day),
  ];
  return dates.every(_validDay) &&
      diary.entries.values.every(
        (entry) => [
          entry.weight,
          entry.waist,
          entry.sleep,
        ].whereType<double>().every((value) => value.isFinite),
      );
}

bool _validDay(String day) {
  if (day.length != 10) return false;
  final date = DateTime.tryParse('${day}T00:00:00Z');
  return date != null && date.toIso8601String().substring(0, 10) == day;
}

bool _validLoad(double weight) =>
    weight.isFinite && weight >= 0 && weight <= 600;
