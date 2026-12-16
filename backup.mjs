import { activities, elapsed, equipment, exerciseById, intensities, movements, phases } from './domain.mjs';

const backupFormat = 'forma-diary';
const backupVersion = 1;
export const maxBackupBytes = 32 * 1024 * 1024;
const isRecord = value => value !== null && typeof value === 'object' && !Array.isArray(value);
const isKnown = (map, key) => typeof key === 'string' && Object.hasOwn(map, key);
const integer = (value, min = 0, max = Number.MAX_SAFE_INTEGER) =>
  Number.isSafeInteger(value) && value >= min && value <= max;
const isLoad = value => Number.isFinite(value) && value >= 0 && value <= 600;

function isDay(value) {
  if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value)) return false;
  const date = new Date(value + 'T00:00:00Z');
  return Number.isFinite(date.getTime()) && date.toISOString().slice(0, 10) === value;
}

function validProfile(profile) {
  return isRecord(profile) && integer(profile.age, 18, 100) &&
    [profile.height, profile.weight, profile.goal].every(value => Number.isFinite(value) && value > 0) &&
    ['m', 'f'].includes(profile.sex) && [1.4, 1.6, 1.8].includes(profile.activity) &&
    [2, 3].includes(profile.days) && typeof profile.nutrition === 'boolean' &&
    (profile.visitMinutes == null || integer(profile.visitMinutes, 20, 180)) &&
    Array.isArray(profile.gear) && profile.gear.every(id => isKnown(equipment, id)) &&
    Array.isArray(profile.exclude) && profile.exclude.every(id => isKnown(movements, id));
}

function validWorkout(workout) {
  return isRecord(workout) && ['A', 'B'].includes(workout.label) &&
    Array.isArray(workout.slots) && workout.slots.every(slot =>
      isRecord(slot) && isKnown(exerciseById, slot.id) &&
      Array.isArray(slot.sets) && slot.sets.every(set =>
        isRecord(set) && isLoad(set.weight) && integer(set.reps, 1, 60) &&
        ['unknown', 'easy', 'mid', 'low'].includes(set.rir)) &&
      (slot.pain == null || typeof slot.pain === 'boolean') &&
      (slot.unblocked == null || typeof slot.unblocked === 'boolean'));
}

function validDiary(diary) {
  if (!isRecord(diary) || diary.version !== 1 || !validProfile(diary.profile)) return false;
  if (!integer(diary.nextWorkout) || !integer(diary.cardioExtra) || !isDay(diary.cardioSince)) return false;
  if (diary.deloadSnoozedUntil != null && !isDay(diary.deloadSnoozedUntil)) return false;
  if (!isRecord(diary.entries) || !Object.entries(diary.entries).every(([day, entry]) =>
    isDay(day) && isRecord(entry) && Object.values(entry).every(value => value === null || Number.isFinite(value)))) return false;
  const { phase, workout, timer, plannedWeights = {} } = diary;
  if (phase !== null && !(isRecord(phase) && isKnown(phases, phase.id) && integer(phase.kcal, 1) && isDay(phase.since))) return false;
  if (!Array.isArray(diary.phaseChanges) || !diary.phaseChanges.every(isRecord)) return false;
  if (workout !== null && !(validWorkout(workout) &&
    integer(workout.cursor, 0, workout.slots.length - 1) &&
    (workout.restUntil === null || integer(workout.restUntil)))) return false;
  if (!Array.isArray(diary.workouts) || !diary.workouts.every(item => validWorkout(item) && isDay(item.day))) return false;
  if (!isRecord(plannedWeights) || !Object.entries(plannedWeights).every(([id, weight]) =>
    isKnown(exerciseById, id) && isLoad(weight))) return false;
  if (timer !== null && !(isRecord(timer) && isKnown(activities, timer.mode) &&
    integer(timer.goal, 1) && integer(timer.seconds) &&
    (timer.intensity == null || isKnown(intensities, timer.intensity)) &&
    (timer.runningSince === null || integer(timer.runningSince)))) return false;
  return Array.isArray(diary.cardio) && diary.cardio.every(entry =>
    isRecord(entry) && isKnown(activities, entry.mode) && isKnown(intensities, entry.intensity) &&
    isDay(entry.day) && integer(entry.seconds));
}

function pauseBackupTimer(diary, now) {
  if (diary.timer?.runningSince == null) return diary;
  const timer = { ...diary.timer, seconds: elapsed(diary.timer, now), runningSince: null };
  return { ...diary, timer };
}

export function makeBackup(diary, now = new Date()) {
  return {
    format: backupFormat, version: backupVersion, savedAt: now.toISOString(),
    diary: pauseBackupTimer(diary, now.getTime()),
  };
}

export function readBackup(source) {
  let document;
  try { document = JSON.parse(source); } catch { /* Report the format below. */ }
  if (!isRecord(document) || document.format !== backupFormat) {
    throw new Error('Выбранный файл не похож на копию «Формы».');
  }
  if (document.version !== backupVersion) {
    throw new Error('Эта версия резервной копии не поддерживается.');
  }
  const savedAt = typeof document.savedAt === 'string' ? Date.parse(document.savedAt) : NaN;
  if (!Number.isFinite(savedAt) || !validDiary(document.diary)) {
    throw new Error('В файле есть неполные или повреждённые записи.');
  }
  return { savedAt, diary: pauseBackupTimer(document.diary, savedAt) };
}
