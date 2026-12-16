const DAY = 86400000;

export const phases = { loss: 'Похудение', maintenance: 'Поддержание', gain: 'Набор мышц' };
export const activities = { walk: 'Быстрая ходьба', bike: 'Велотренажёр', elliptical: 'Эллипс', run: 'Бег', other: 'Другое кардио' };
export const intensities = { easy: 'Легко', moderate: 'Умеренно', hard: 'Тяжело' };
export const equipment = { machine: 'Тренажёры', dumbbell: 'Гантели', barbell: 'Штанга', body: 'Собственный вес' };
export const movements = { squat: 'Присед и жим ногами', press: 'Жим руками', pull: 'Тяга руками', hinge: 'Таз и задняя поверхность бедра' };

export const exercises = [
  { id: 'legpress', name: 'Жим ногами', group: 'Ноги', movement: 'squat', gear: 'machine', step: 5, min: 5, cues: ['Поставь стопы примерно на ширине плеч и прижми спину и таз к спинке.', 'Сгибай колени по направлению носков, пока таз остаётся на сиденье.', 'Вдыхай на опускании, выдыхай при жиме.'] },
  { id: 'goblet', name: 'Присед с гантелью', group: 'Ноги', movement: 'squat', gear: 'dumbbell', step: 2, min: 2, cues: ['Поставь стопы чуть шире таза и держи гантель у груди.', 'Опускайся на удобную глубину, удерживая пятки на полу и колени по направлению носков.', 'Вдыхай перед опусканием, выдыхай при подъёме.'] },
  { id: 'chair', name: 'Присед до скамьи', group: 'Ноги', movement: 'squat', gear: 'body', step: 0, min: 0, cues: ['Встань перед устойчивой скамьёй, стопы чуть шире таза.', 'Отведи таз назад, мягко коснись скамьи и поднимись, опираясь на всю стопу.', 'Вдох на опускании, выдох на подъёме.'] },
  { id: 'barbell', name: 'Жим штанги лёжа', group: 'Грудь', movement: 'press', gear: 'barbell', step: 2.5, min: 20, cues: ['Настрой страховочные упоры или попроси партнёра о страховке.', 'Поставь стопы целиком на пол. Голова, верх спины и ягодицы остаются на скамье.', 'На вдохе плавно опусти гриф к груди. На выдохе выжми вверх, удерживая гриф над запястьями.'] },
  { id: 'chest', name: 'Жим в тренажёре', group: 'Грудь', movement: 'press', gear: 'machine', step: 5, min: 5, cues: ['Отрегулируй сиденье так, чтобы ручки были примерно на уровне середины груди.', 'Поставь стопы на пол, прижми спину к спинке и держи запястья ровно.', 'Выдыхай на жиме, вдыхай при плавном возврате.'] },
  { id: 'dbpress', name: 'Жим гантелей лёжа', group: 'Грудь', movement: 'press', gear: 'dumbbell', step: 2, min: 2, cues: ['Поставь стопы на пол, опирайся верхом спины и ягодицами на скамью.', 'Держи запястья над локтями и плавно опускай гантели в комфортной амплитуде.', 'Вдох на опускании, выдох при жиме. Вес записывай за одну гантель.'] },
  { id: 'wall', name: 'Отжимания от опоры', group: 'Грудь', movement: 'press', gear: 'body', step: 0, min: 0, cues: ['Поставь ладони на устойчивую опору чуть шире плеч.', 'Удерживай корпус прямым и плавно приблизь грудь к опоре.', 'Вдох при сгибании рук, выдох при отжимании.'] },
  { id: 'cable', name: 'Горизонтальная тяга', group: 'Спина', movement: 'pull', gear: 'machine', step: 5, min: 5, cues: ['Надёжно поставь стопы на платформу и слегка согни колени.', 'Тяни локти назад, удерживая корпус устойчивым.', 'На тяге выдыхай, при плавном возврате вдыхай.'] },
  { id: 'lat', name: 'Тяга верхнего блока', group: 'Спина', movement: 'pull', gear: 'machine', step: 5, min: 5, cues: ['Настрой упор для бёдер и поставь стопы на пол.', 'Тяни рукоять к верхней части груди, направляя локти вниз.', 'Выдох на тяге, вдох на возврате.'] },
  { id: 'dbrow', name: 'Тяга гантели с опорой', group: 'Спина', movement: 'pull', gear: 'dumbbell', step: 2, min: 2, cues: ['Обопрись свободной рукой на устойчивую скамью и поставь стопы устойчиво.', 'Веди локоть к тазу, удерживая спину ровно и корпус без поворота.', 'Выдох на тяге, вдох на опускании. Записывай повторы на каждую сторону по меньшему результату.'] },
  { id: 'legcurl', name: 'Сгибание ног', group: 'Задняя поверхность бедра', movement: 'hinge', gear: 'machine', step: 5, min: 5, isolation: true, cues: ['Совмести колено с осью тренажёра и настрой валик над пяткой.', 'Сгибай колени плавно, сохраняя устойчивое положение таза.', 'Выдох при сгибании, вдох при возврате.'] },
  { id: 'dbrdl', name: 'Румынская тяга с гантелями', group: 'Ягодицы и бёдра', movement: 'hinge', gear: 'dumbbell', step: 2, min: 2, cues: ['Стопы на ширине таза, колени слегка согнуты.', 'Отводи таз назад, веди гантели вдоль ног и остановись до потери положения спины.', 'Вдох перед опусканием, выдох при подъёме. Вес записывай за одну гантель.'] },
  { id: 'bridge', name: 'Ягодичный мост', group: 'Ягодицы', movement: 'hinge', gear: 'body', step: 0, min: 0, isolation: true, cues: ['Ляг на спину, стопы плотно на полу на ширине таза.', 'Подними таз, удерживая рёбра над тазом и избегая переразгибания поясницы.', 'Выдох на подъёме, вдох на опускании.'] },
];

export const exerciseById = Object.fromEntries(exercises.map(item => [item.id, item]));
export const defaultVisitMinutes = 90;
const warmUpMinutes = 7;
const coolDownMinutes = 5;
export const fmt = (value, digits = 1) => new Intl.NumberFormat('ru-RU', { maximumFractionDigits: digits }).format(value);
export const localeDay = date => [date.getFullYear(), date.getMonth() + 1, date.getDate()]
  .map((value, i) => String(value).padStart(i ? 2 : 4, '0')).join('-');
export const shiftDay = (day, offset) => new Date(Date.parse(day + 'T00:00:00Z') + offset * DAY).toISOString().slice(0, 10);
export const daysApart = (first, last) => Math.round((Date.parse(last) - Date.parse(first)) / DAY);
export const avg = values => values.reduce((total, value) => total + value, 0) / values.length;
const round10 = value => Math.round(value / 10) * 10;

export function estimateMaintenance(profile, weight) {
  return round10((10 * weight + 6.25 * profile.height - 5 * profile.age + (profile.sex === 'm' ? 5 : -161)) * profile.activity);
}

export function startState(profile = null, day = localeDay(new Date())) {
  return {
    version: 1, profile, demo: false, entries: profile ? { [day]: { weight: profile.weight } } : {},
    phase: profile?.nutrition ? { id: 'loss', kcal: round10(estimateMaintenance(profile, profile.weight) * 0.9), since: day } : null,
    phaseChanges: [], workout: null, workouts: [], plannedWeights: {}, nextWorkout: 0,
    cardio: [], timer: null, cardioExtra: 0, cardioSince: day, deloadSnoozedUntil: null,
  };
}

export function macros(kcal, weight) {
  const protein = Math.round(1.8 * weight);
  const fat = Math.round(kcal * 0.25 / 9);
  return { protein, fat, carbs: Math.round((kcal - 4 * protein - 9 * fat) / 4) };
}

export function plan(profile, index) {
  const variants = index % 2 === 0
    ? [['legpress', 'goblet', 'chair'], ['barbell', 'chest', 'dbpress', 'wall'], ['cable', 'dbrow'], ['legcurl', 'dbrdl', 'bridge']]
    : [['legpress', 'goblet', 'chair'], ['chest', 'barbell', 'dbpress', 'wall'], ['lat', 'cable', 'dbrow'], ['dbrdl', 'legcurl', 'bridge']];
  return variants.map(ids => ids.find(id => available(profile, exerciseById[id]))).filter(Boolean);
}

function available(profile, exercise) {
  return (exercise.gear === 'body' || profile.gear.includes(exercise.gear)) && !profile.exclude.includes(exercise.movement);
}

export function alternatives(profile, id) {
  return exercises.filter(exercise => exercise.id !== id && exercise.movement === exerciseById[id].movement && available(profile, exercise));
}

export function repRange(exercise) {
  return exercise.isolation ? [10, 15] : [8, 12];
}

export function comparable(state, id) {
  return state.workouts.flatMap(item => {
    const matches = item.slots.filter(slot => slot.id === id && (slot.sets.length || slot.pain));
    const slot = matches.find(slot => slot.pain) ?? matches.at(-1);
    return slot ? [{ ...slot, day: item.day }] : [];
  });
}

export function loadAdvice(state, id, today) {
  const exercise = exerciseById[id];
  const [low, high] = repRange(exercise);
  const history = comparable(state, id);
  const last = history[0];
  const earlier = last && history.find(item => item.day !== last.day);
  const basic = { reps: low, weight: exercise.step ? null : 0 };
  if (last?.pain) return { ...basic, blocked: true, text: 'В прошлый раз была боль. Пропусти движение или выбери допустимую замену. Возвращайся к упражнению, когда оно снова доступно без боли.' };
  const planned = state.plannedWeights?.[id];
  if (planned != null) return { reps: low, weight: planned, text: 'Ты выбрал этот вес на ближайшее занятие с этим упражнением.' };
  if (!last) return { ...basic, text: 'Подбери лёгкий вес. Оставь 3–4 повторения в запасе.' };
  const sets = last.sets;
  const lastSet = sets.at(-1);
  const firstSet = sets[0];
  const weight = firstSet.weight;
  if (daysApart(last.day, today) >= 14) {
    return { weight: weight > 0 ? Math.max(exercise.min, weight - exercise.step) : weight, reps: low, text: 'После паузы начни с лёгкого подхода и оцени запас.' };
  }
  if (firstSet.reps < low && firstSet.rir === 'low' && weight > exercise.min) {
    return { weight: Math.max(exercise.min, weight - exercise.step), reps: low, text: 'Первый подход был ниже минимума почти без запаса.' };
  }
  const done = slot => slot && !slot.pain && slot.sets.length >= 2 &&
    slot.sets.every(set => set.weight === weight && set.reps >= high) &&
    ['mid', 'easy'].includes(slot.sets.at(-1).rir);
  if (done(last) && done(earlier)) {
    if (weight > 0 && exercise.step > 0 && exercise.step / weight <= 0.075) {
      return { weight: Number((weight + exercise.step).toFixed(2)), reps: low, text: 'Дважды выполнена верхняя граница во всех подходах. Попробуй следующий шаг.' };
    }
    return { weight, reps: Math.min(lastSet.reps + 1, high + 2), text: 'Добавь одно чистое повторение, если остаётся запас.' };
  }
  const repeat = Math.max(low, Math.min(high, firstSet.reps));
  if (['mid', 'easy'].includes(lastSet.rir) && sets.length >= 2 && sets.every(set => set.weight === weight) && repeat < high) {
    return { weight, reps: repeat + 1, text: 'Оставь вес и добавь одно повторение при достаточном запасе.' };
  }
  return { weight, reps: repeat, text: 'Повтори последний уверенный вес и оцени запас повторений.' };
}

export function bestSet(sets) {
  return sets.reduce((best, set) => !best || set.weight > best.weight ||
    (set.weight === best.weight && set.reps > best.reps) ? set : best, null);
}

export function deloadAdvice(state, today) {
  if (state.deloadSnoozedUntil > today) return null;

  const history = state.workouts
    .filter(workout => workout.slots.some(slot => slot.pain || slot.sets.length))
    .map(workout => ({
      day: workout.day,
      age: daysApart(workout.day, today),
      slots: workout.slots.filter(slot => !slot.pain && !slot.unblocked && slot.sets.length),
    }))
    .filter(workout => workout.age >= 0 && workout.age < 42)
    .sort((a, b) => a.age - b.age);
  const recentDays = [...new Set(history.filter(workout => workout.age < 14).map(workout => workout.day))]
    .slice(0, 3);
  if (recentDays.length < 2) return null;

  const signals = [];
  for (const workout of history.filter(item => recentDays.includes(item.day))) {
    const earlierSlots = history.filter(item => item.age > workout.age && item.age - workout.age <= 28)
      .flatMap(item => item.slots);
    for (const slot of workout.slots) {
      for (const [index, set] of slot.sets.entries()) {
        if (set.rir !== 'low') continue;
        const earlier = earlierSlots.find(item => {
          const previous = item.sets[index];
          return item.id === slot.id && previous?.weight === set.weight &&
            ['mid', 'easy'].includes(previous.rir);
        })?.sets[index];
        if (!earlier || earlier.reps - set.reps < 2) continue;

        signals.push({
          day: workout.day, id: slot.id, weight: set.weight,
          before: earlier.reps, after: set.reps,
        });
        break;
      }
    }
  }
  const days = new Set(signals.map(signal => signal.day));
  const exercises = new Set(signals.map(signal => signal.id));
  return days.size >= 2 && days.has(recentDays[0]) && exercises.size >= 2
    ? { days: days.size, compared: recentDays.length, signals }
    : null;
}

export function warmups(exercise, weight) {
  if (exercise.isolation || !weight || !exercise.step) return [];
  const loads = [exercise.min, ...[0.75, 0.875].map(factor =>
    exercise.min + Math.floor((weight * factor - exercise.min) / exercise.step) * exercise.step)];
  return loads.map((load, index) => ({ load, reps: [8, 4, 2][index] }))
    .filter((item, index) => item.load >= exercise.min && item.load < weight && loads.indexOf(item.load) === index);
}

export function dateWindow(entries, end, size = 7) {
  return Array.from({ length: size }, (_, i) => {
    const day = shiftDay(end, i - size + 1);
    return { day, ...entries[day] };
  });
}

export function weightStats(entries, today) {
  const recent = dateWindow(entries, shiftDay(today, -1)).filter(item => item.weight != null).map(item => item.weight);
  const prior = dateWindow(entries, shiftDay(today, -8)).filter(item => item.weight != null).map(item => item.weight);
  const current = recent.length ? avg(recent) : null;
  const previous = prior.length ? avg(prior) : null;
  return { recent: recent.length, prior: prior.length, current, previous,
    rate: recent.length >= 4 && prior.length >= 4 ? (current / previous - 1) * 100 : null };
}

export function latestWeight(state) {
  return Object.entries(state.entries).sort(([a], [b]) => b.localeCompare(a))
    .find(([, item]) => item.weight != null)?.[1].weight ?? state.profile?.weight;
}

export function nutritionAdvice(state, day) {
  const { phase, profile, entries } = state;
  if (!phase) return null;
  if (daysApart(phase.since, day) < 14) return {
    title: 'Первый пересмотр ' + shiftDay(phase.since, 14).split('-').reverse().slice(0, 2).join('.'),
    reason: 'Записывай утренний вес и итог питания. Для решения нужны две полные недели на одной цели.',
  };
  const stats = weightStats(entries, day);
  if (stats.rate == null) return { title: 'Нужно больше взвешиваний', reason: 'Нужны хотя бы 4 утренних взвешивания в каждой из двух последних недель.' };
  const { current, previous, rate } = stats;
  if (phase.id === 'loss' && current <= profile.goal + 0.5 && previous <= profile.goal + 0.5) {
    return { title: 'Пора рассмотреть поддержание', reason: 'Средний вес две недели подряд близок к цели или ниже. Перейти на поддержание?',
      next: { id: 'maintenance', kcal: estimateMaintenance(profile, current) } };
  }
  const weeks = [dateWindow(entries, shiftDay(day, -8)), dateWindow(entries, shiftDay(day, -1))];
  const days = weeks.map(week => week.filter(item => item.kcal != null));
  if (days.some(week => week.length < 5)) return { title: 'Добавь итоги питания', reason: 'Нужно хотя бы 5 записей калорий за каждую из двух недель.' };
  if (days.some(week => Math.abs(avg(week.map(item => item.kcal)) / phase.kcal - 1) > 0.05)) {
    return { title: 'Ещё период наблюдения', reason: 'Фактические калории отличаются от цели больше чем на 5%. Сначала собери период на действующей цели.' };
  }
  if (phase.id === 'maintenance' && Math.abs(rate) <= 0.25) {
    return { title: 'Вес стабилен', reason: 'Можно продолжить поддержание или начать постепенный набор.',
      next: { id: 'gain', kcal: round10(phase.kcal * 1.05) } };
  }
  const [low, high] = { loss: [-0.5, -0.25], maintenance: [-0.25, 0.25], gain: [0.1, 0.25] }[phase.id];
  const delta = rate > high + 0.05 ? -100 : rate < low - 0.05 ? 100 : 0;
  const waist = weeks.map(week => week.filter(item => item.waist != null).at(-1)?.waist);
  if (phase.id === 'loss' && delta < 0 && waist.every(value => value != null) && waist[0] - waist[1] >= 1) {
    return { title: 'Талия уменьшается', reason: 'Сохрани текущую цель и перепроверь тренд веса на следующей неделе.' };
  }
  const trend = `Недельные средние: ${fmt(previous, 2)} → ${fmt(current, 2)} кг (${rate > 0 ? '+' : ''}${fmt(rate, 2)}%).`;
  if (!delta) return { title: 'Цель подходит', reason: trend };
  const minimum = round10(estimateMaintenance(profile, current) * 0.8);
  if (phase.kcal + delta < minimum) return { title: 'Проверь текущую цель', reason: 'Достигнута нижняя граница автоматической коррекции для этой оценки поддержания.' };
  return { title: `Предложение ${delta > 0 ? '+' : '−'}100 ккал`, reason: trend,
    next: { id: phase.id, kcal: phase.kcal + delta } };
}

export function elapsed(timer, now) {
  return timer.seconds + (timer.runningSince == null ? 0 : Math.max(0, Math.floor((now - timer.runningSince) / 1000)));
}

function recentCardioDays(state, today) {
  return new Set(state.cardio.filter(item => {
    const age = daysApart(item.day, today);
    return age >= 0 && age < 7 && item.seconds >= 19 * 60 && item.intensity !== 'easy';
  }).map(item => item.day)).size;
}

export function nextCardioMinutes(state, today) {
  return recentCardioDays(state, today) === 1 ? 20 + state.cardioExtra : 20;
}

export function visitTiming(state, today, exerciseCount) {
  const strength = exerciseCount * 8;
  const limit = state.profile?.visitMinutes ?? defaultVisitMinutes;
  const base = warmUpMinutes + strength + coolDownMinutes;
  const intensity = state.profile?.days === 3 && recentCardioDays(state, today) >= 2 ? 'easy' : 'moderate';
  const cardio = Math.max(0, Math.min(nextCardioMinutes(state, today), limit - base));
  return { warmup: warmUpMinutes, strength, cardio, cooldown: coolDownMinutes, intensity, total: base + cardio, limit };
}

export function cardioAdvice(state, today) {
  if (state.cardioExtra >= 20 || daysApart(state.cardioSince, today) < 14) return null;
  const complete = [14, 7].map(offset => {
    const sessions = state.cardio.filter(item => {
      const age = daysApart(item.day, today);
      return age <= offset && age > offset - 7 && item.seconds >= 19 * 60 && item.intensity === 'moderate';
    });
    return new Set(sessions.map(item => item.day)).size >= 2 &&
      sessions.some(item => item.seconds >= (19 + state.cardioExtra) * 60);
  });
  const strengthCount = state.workouts.filter(item => daysApart(item.day, today) <= 14).length;
  return complete.every(Boolean) && strengthCount >= 2
    ? 'Четыре умеренные кардиосессии прошли по плану. Если ноги успевают восстановиться, добавь 5 минут к одному занятию.'
    : null;
}

export function demoState(day) {
  const profile = { age: 28, height: 178, weight: 82, goal: 76, sex: 'm', activity: 1.4, days: 3, gear: ['machine', 'dumbbell', 'barbell'], exclude: [], nutrition: true };
  const state = startState(profile, shiftDay(day, -20));
  state.demo = true;
  const weights = [82.5, 82.4, 82.5, 82.3, 82.35, 82.2, 82.3, 82.13, 82.15, 82.0, 82.1, 81.9, 82.0, 81.8];
  weights.forEach((weight, i) => {
    state.entries[shiftDay(day, i - 14)] = { weight, kcal: state.phase.kcal + (i % 3 - 1) * 35, ...(i % 7 === 0 ? { waist: Math.round(90 - i / 7) } : {}) };
  });
  const workout = (offset, template) => ({
    day: shiftDay(day, offset), label: template ? 'B' : 'A',
    slots: plan(profile, template).map((id, i) => ({
      id, sets: [0, 1].map(() => ({ weight: i === 1 ? 40 : [55, 40, 35, 20][i], reps: i === 1 ? 12 : 10, rir: 'mid' })),
    })),
  });
  state.workouts = [workout(-2, 0), workout(-4, 1), workout(-8, 0)];
  state.cardio = [
    { day: shiftDay(day, -3), mode: 'walk', intensity: 'moderate', seconds: 20 * 60 },
    { day: shiftDay(day, -6), mode: 'bike', intensity: 'easy', seconds: 21 * 60 },
  ];
  return state;
}
