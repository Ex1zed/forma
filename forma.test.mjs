import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { test } from 'node:test';
import vm from 'node:vm';
import {
  cardioAdvice, deloadAdvice, demoState, elapsed, exerciseById, loadAdvice, localeDay, macros,
  nextCardioMinutes, nutritionAdvice, plan, shiftDay, startState, visitTiming, warmups,
} from './domain.mjs';
import { makeBackup, readBackup } from './backup.mjs';

const day = '2026-12-15';
const profile = {
  age: 28, height: 178, weight: 82, goal: 76, sex: 'm', activity: 1.4, days: 3,
  gear: ['machine', 'dumbbell', 'barbell'], exclude: [], nutrition: true,
};

test('exercise selection respects exclusions and equipment', () => {
  const available = plan({ ...profile, gear: ['dumbbell'], exclude: ['press'] }, 0)
    .map(id => exerciseById[id]);
  assert.ok(available.length >= 2);
  assert.ok(available.every(item => item.movement !== 'press' && ['dumbbell', 'body'].includes(item.gear)));
  assert.deepEqual(warmups(exerciseById.barbell, 40), [
    { load: 20, reps: 8 }, { load: 30, reps: 4 }, { load: 35, reps: 2 },
  ]);
  assert.deepEqual(warmups(exerciseById.barbell, 20), []);
});

test('increase requires separate workouts and at least two reps in reserve', () => {
  const sample = demoState(day);
  assert.equal(loadAdvice(sample, 'barbell', day).weight, 42.5);
  sample.workouts[2].day = sample.workouts[0].day;
  assert.equal(loadAdvice(sample, 'barbell', day).weight, 40);
  sample.workouts[0].slots.find(slot => slot.id === 'barbell').pain = true;
  assert.equal(loadAdvice(sample, 'barbell', day).blocked, true);
});

test('nutrition decisions use two complete weeks, elapsed time and goal boundaries', () => {
  const sample = startState(profile, shiftDay(day, -14));
  assert.equal(nutritionAdvice(sample, day).next, undefined);
  for (let i = 1; i <= 14; i++) sample.entries[shiftDay(day, -i)] = { weight: 82, kcal: sample.phase.kcal };
  assert.equal(nutritionAdvice(sample, day).next.kcal, sample.phase.kcal - 100);
  sample.entries[shiftDay(day, -1)].waist = 85;
  sample.entries[shiftDay(day, -8)].waist = 87;
  assert.equal(nutritionAdvice(sample, day).next, undefined);
  for (const entry of Object.values(sample.entries)) entry.weight = 76.3;
  const maintenance = nutritionAdvice(sample, day).next;
  assert.equal(maintenance.id, 'maintenance');
  sample.phase = { ...maintenance, since: day };
  assert.equal(nutritionAdvice(sample, day).next, undefined);
  sample.phase.since = shiftDay(day, -14);
  for (const entry of Object.values(sample.entries)) entry.kcal = maintenance.kcal;
  assert.equal(nutritionAdvice(sample, day).next.id, 'gain');
  const { protein, fat, carbs } = macros(2000, 75);
  assert.ok(Math.abs(4 * protein + 9 * fat + 4 * carbs - 2000) <= 2);
});

test('cardio clock and workload advancement are derived from persisted state', () => {
  assert.equal(elapsed({ seconds: 25, runningSince: 10000 }, 17000), 32);
  assert.equal(elapsed({ seconds: 25, runningSince: null }, 63000), 25);
  const state = demoState(day);
  state.cardio = [3, 5, 9, 12].map(offset => ({
    day: shiftDay(day, -offset), seconds: 20 * 60, mode: 'walk', intensity: 'moderate',
  }));
  assert.ok(cardioAdvice(state, day));
  state.cardioExtra = 5;
  assert.equal(cardioAdvice(state, day), null);
  state.cardio.shift();
  assert.equal(nextCardioMinutes(state, day), 25);
});

test('a visit fits a full A/B session and builds the third cardio session at an easy pace', () => {
  const diary = startState(profile, day);
  assert.deepEqual(visitTiming(diary, day, 4), {
    warmup: 7, strength: 32, cardio: 20, cooldown: 5, intensity: 'moderate', total: 64, limit: 90,
  });
  diary.cardioExtra = 5;
  diary.cardio.push({ day, intensity: 'easy', seconds: 1200, mode: 'walk' });
  assert.equal(visitTiming(diary, day, 4).cardio, 20);
  diary.cardio.push({ day: shiftDay(day, -2), intensity: 'moderate', seconds: 1200, mode: 'bike' });
  assert.equal(visitTiming(diary, day, 4).total, 69);
  diary.cardio.push({ day: shiftDay(day, -4), intensity: 'moderate', seconds: 1500, mode: 'walk' });
  assert.equal(visitTiming(diary, day, 4).intensity, 'easy');
  assert.equal(visitTiming(diary, day, 4).total, 64);
  diary.profile = { ...diary.profile, visitMinutes: 60 };
  assert.equal(visitTiming(diary, day, 4).total, 60);
  assert.equal(visitTiming(diary, day, 4).cardio, 16);
  diary.profile = { ...diary.profile, days: 2 };
  assert.equal(visitTiming(diary, day, 4).intensity, 'moderate');
});

function fatigueSample(end = day) {
  const observed = (offset, id, weight, reps, rir) => ({
    day: shiftDay(end, offset), label: offset % 2 ? 'A' : 'B',
    slots: [{ id, sets: [{ weight, reps, rir }] }],
  });
  const diary = startState(profile, shiftDay(end, -8));
  diary.workouts = [
    observed(-1, 'legpress', 80, 8, 'low'),
    observed(-3, 'barbell', 40, 9, 'low'),
    observed(-6, 'legpress', 80, 11, 'mid'),
    observed(-8, 'barbell', 40, 11, 'easy'),
  ];
  return diary;
}

test('deload asks for sustained loss of repetitions at the same weight and small reserve', () => {
  const source = fatigueSample();
  const advice = deloadAdvice(source, day);
  assert.equal(advice.days, 2);
  assert.equal(advice.compared, 3);
  assert.deepEqual(advice.signals.map(({ id, before, after }) => [id, before, after]), [
    ['legpress', 11, 8], ['barbell', 11, 9],
  ]);
  const variants = [
    sample => { sample.workouts.splice(1, 1); },
    sample => { sample.workouts[0].slots[0].sets[0].rir = 'unknown'; },
    sample => { sample.workouts[0].slots[0].sets[0].weight = 85; },
    sample => { sample.workouts[0].slots[0].sets[0].reps = 10; },
    sample => { sample.workouts[0].slots[0].pain = true; },
    sample => { sample.workouts[1].day = sample.workouts[0].day; },
    sample => { sample.workouts[1].slots[0].id = 'legpress'; sample.workouts[1].slots[0].sets[0].weight = 80; },
  ];
  for (const change of variants) {
    const sample = structuredClone(source);
    change(sample);
    assert.equal(deloadAdvice(sample, day), null);
  }
  assert.equal(deloadAdvice(source, shiftDay(day, 13)), null);
});

async function artifactHarness(cache = new Map()) {
  const artifact = await readFile(process.env.FORMA_HTML ?? new URL('./Forma.html', import.meta.url), 'utf8');
  assert.doesNotMatch(artifact, /<script[^>]+src=|<link[^>]+stylesheet/i);
  const source = artifact.match(/<script type="module">([\s\S]+)<\/script>/)[1];
  const handlers = {};
  let downloaded;
  const formError = {};
  const elements = {
    '#app': { innerHTML: '' },
    '#toast': { hidden: true },
    '#modal': {
      innerHTML: '', className: '', open: false,
      showModal() { this.open = true; },
      close() { this.open = false; },
    },
  };
  const ctx = vm.createContext({
    document: {
      querySelector: key => elements[key],
      addEventListener(type, handler) { handlers[type] = handler; },
      createElement: () => ({ click() { downloaded.name = this.download; }, remove() {} }),
      body: { append() {} },
    },
    localStorage: { getItem: key => cache.get(key) ?? null, setItem: (key, value) => cache.set(key, value) },
    structuredClone, setInterval() {}, setTimeout() {}, clearTimeout() {},
    window: { scrollTo() {} }, Blob,
    URL: { createObjectURL(blob) { downloaded = { blob }; return 'blob:forma'; }, revokeObjectURL() {} },
    FormData: class {
      constructor(form) { this.data = form.testData; }
      get(key) { const value = this.data[key]; return Array.isArray(value) ? value[0] ?? null : value ?? null; }
      getAll(key) { const value = this.data[key]; return Array.isArray(value) ? value : value == null ? [] : [value]; }
      has(key) { return Object.hasOwn(this.data, key); }
    },
  });
  vm.runInContext(source, ctx);
  return {
    cache, elements, formError,
    download: () => downloaded,
    model: () => JSON.parse(cache.get('forma-fitness-v1')),
    click(action, id) { handlers.click({ target: { closest: () => ({ dataset: { action, id } }) } }); },
    submit(form, values, id) {
      const submit = {};
      return handlers.submit({
        preventDefault() {},
        target: { closest: () => ({
          dataset: { form, id }, isConnected: true, testData: values,
          querySelector: selector => selector === '.form-error' ? formError : submit,
        }) },
      });
    },
  };
}

test('standalone app lets a new user create a plan, log sets, resume, and record cardio and weight', async () => {
  let app = await artifactHarness();
  assert.match(app.elements['#app'].innerHTML, /Настроить свой план/);
  app.click('settings');
  assert.match(app.elements['#modal'].innerHTML, /Целевой вес/);
  app.submit('profile', {
    age: '28', height: '178', weight: '82', goal: '76', sex: 'm', days: '3',
    activity: '1.4', gear: ['machine', 'barbell'], nutrition: 'on',
  });
  assert.match(app.elements['#app'].innerHTML, /Начать тренировку/);
  assert.match(app.elements['#app'].innerHTML, /Около 64 мин за визит/);
  app.click('start');
  app.submit('set', { weight: '40', reps: '10', rir: 'mid' });
  assert.equal(app.model().workout.slots[0].sets[0].weight, 40);
  const restUntil = app.model().workout.restUntil;
  assert.ok(restUntil > Date.now());
  app = await artifactHarness(app.cache);
  assert.match(app.elements['#app'].innerHTML, /Продолжить тренировку/);
  app.click('resume');
  assert.match(app.elements['#app'].innerHTML, /Подход 2 из 2/);
  assert.equal(app.model().workout.restUntil, restUntil);
  for (let i = 0; i < 4; i++) app.click('advance');
  assert.equal(app.model().workouts[0].slots[0].sets.length, 1);
  assert.equal(app.model().nextWorkout, 1);
  assert.match(app.elements['#app'].innerHTML, /Кардио после силовой/);
  app.click('cardio-manual');
  app.submit('cardio-manual', { mode: 'bike', minutes: '20', intensity: 'moderate' });
  assert.equal(app.model().cardio[0].seconds, 1200);
  app.click('cardio');
  app.submit('cardio-start', { mode: 'walk', minutes: '20' });
  assert.ok(app.model().timer.runningSince);
  app = await artifactHarness(app.cache);
  app.click('cardio');
  app.click('cardio-pause');
  assert.equal(app.model().timer.runningSince, null);
  app.click('close');
  app.click('body');
  app.submit('journal', { day: localeDay(new Date()), weight: '81.8', waist: '92' }, 'body');
  assert.match(app.elements['#app'].innerHTML, /81,8/);
  app.click('nav', 'progress');
  assert.match(app.elements['#app'].innerHTML, /Пересмотр КБЖУ/);
  assert.match(app.elements['#app'].innerHTML, /Велотренажёр/);
});

const fileInput = copy => ({ size: copy.length, text: async () => copy });

test('today explains the deload, saves the snooze and shows visits within the time budget', async () => {
  const now = new Date();
  const end = localeDay(now);
  const source = fatigueSample(end);
  const cache = new Map([['forma-fitness-v1', JSON.stringify(source)]]);
  let app = await artifactHarness(cache);
  assert.match(app.elements['#app'].innerHTML, /Попробуй разгрузочную неделю/);
  assert.match(app.elements['#app'].innerHTML, /Жим ногами[^]*11 → 8 повт\./);
  app.click('nav', 'plan');
  assert.match(app.elements['#app'].innerHTML, /3<\/b><span>Силовых/);
  assert.match(app.elements['#app'].innerHTML, /До 90 мин за визит/);
  assert.match(app.elements['#app'].innerHTML, /Ближайший визит — около <b>64 мин/);
  app.click('nav', 'progress');
  app.click('history', '0');
  app.click('edit-recorded-set', '0,0,0');
  app.submit('recorded-set', { weight: '80', reps: '10' }, '0,0,0');
  app.click('close');
  app.click('nav', 'today');
  assert.doesNotMatch(app.elements['#app'].innerHTML, /Попробуй разгрузочную неделю/);
  cache.set('forma-fitness-v1', JSON.stringify(source));
  app = await artifactHarness(cache);
  app.click('nav', 'today');
  app.click('deload-snooze');
  assert.equal(app.model().deloadSnoozedUntil, shiftDay(end, 7));
  app = await artifactHarness(cache);
  assert.doesNotMatch(app.elements['#app'].innerHTML, /Попробуй разгрузочную неделю/);
  assert.deepEqual(readBackup(JSON.stringify(makeBackup(app.model(), now))).diary, app.model());
  assert.ok(deloadAdvice(app.model(), shiftDay(end, 7)));
});

test('a Flutter-format backup restores workout A, queues B and keeps the diary across reloads', async () => {
  const when = new Date();
  const date = localeDay(when);
  const source = startState(profile, date);
  source.workouts = [{ day: date, label: 'A', slots: [{ id: 'legpress', sets: [
    { weight: 80, reps: 10, rir: 'mid' }, { weight: 80, reps: 10, rir: 'mid' },
  ], pain: false, unblocked: false }] }];
  source.nextWorkout = 1;
  source.plannedWeights = { chest: 24 };
  source.entries[date].kcal = 2150;
  source.cardio = [{ day: date, seconds: 900, mode: 'walk', intensity: 'moderate' }];
  const file = fileInput(JSON.stringify(makeBackup(source, when)));
  let app = await artifactHarness();
  assert.match(app.elements['#app'].innerHTML, /Восстановить из файла/);
  app.click('backup');
  await app.submit('backup-import', { backup: file });
  assert.match(app.elements['#app'].innerHTML, /Тренировка B/);
  assert.match(app.elements['#app'].innerHTML, /24 кг × 8 повт\./);
  assert.deepEqual(app.model(), source);

  app = await artifactHarness(app.cache);
  app.click('nav', 'progress');
  assert.match(app.elements['#app'].innerHTML, /Тренировка A/);
  app.click('history', '0');
  app.click('edit-recorded-set', '0,0,0');
  app.submit('recorded-set', { weight: '85', reps: '9' }, '0,0,0');
  assert.match(app.elements['#modal'].innerHTML, /85 кг × 9/);
  app.click('close');
  app.click('nav', 'weights');
  assert.match(app.elements['#app'].innerHTML, /85 кг × 9 повт\./);
  assert.match(app.elements['#app'].innerHTML, /85 кг × 9/);

  app.click('backup');
  app.click('backup-export');
  const { name, blob } = app.download();
  assert.match(name, /^Forma-diary-\d{4}-\d{2}-\d{2}\.json$/);
  assert.deepEqual(readBackup(await blob.text()).diary, app.model());

  await app.submit('backup-import', { backup: fileInput('{"format":"forma-diary","version":2}') });
  assert.equal(app.formError.hidden, false);
  assert.match(app.formError.textContent, /не поддерживается/);
  await app.submit('backup-import', { backup: file });
  assert.match(app.elements['#modal'].innerHTML, /Заменить текущий дневник/);
  app.click('backup');
  assert.equal(app.model().workouts[0].slots[0].sets[0].weight, 85);
  await app.submit('backup-import', { backup: file });
  app.click('backup-confirm');
  assert.deepEqual(app.model(), source);
});

test('a backup preserves elapsed cardio without restarting the timer and rejects unknown exercises', () => {
  const now = new Date();
  const source = startState(profile, day);
  source.timer = { mode: 'walk', goal: 20, seconds: 45, runningSince: now.getTime() - 120000, intensity: 'easy' };
  const document = makeBackup(source, now);
  const restored = readBackup(JSON.stringify(document)).diary;
  assert.equal(restored.timer.seconds, 165);
  assert.equal(restored.timer.runningSince, null);
  assert.equal(restored.timer.intensity, 'easy');
  assert.ok(source.timer.runningSince);
  document.diary.plannedWeights = JSON.parse('{"__proto__":42}');
  assert.throws(() => readBackup(JSON.stringify(document)), /повреждённые записи/);
});

test('the simulator backup keeps completed workout A and places B next', { skip: !process.env.FORMA_BACKUP }, async () => {
  const text = await readFile(process.env.FORMA_BACKUP, 'utf8');
  const app = await artifactHarness();
  app.click('backup');
  await app.submit('backup-import', { backup: fileInput(text) });
  assert.match(app.elements['#app'].innerHTML, /Тренировка B/);
  assert.doesNotMatch(app.elements['#app'].innerHTML, /Попробуй разгрузочную неделю/);
  app.click('nav', 'progress');
  assert.match(app.elements['#app'].innerHTML, /Тренировка A/);
  assert.ok(app.model().workouts[0].slots.some(slot => slot.sets.length > 0));
});
