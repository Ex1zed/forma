import { phases, activities, intensities, equipment, movements, exerciseById, defaultVisitMinutes, visitTiming, fmt, localeDay, shiftDay, daysApart, startState, macros, plan, alternatives, repRange, comparable, loadAdvice, bestSet, deloadAdvice, warmups, dateWindow, weightStats, latestWeight, nutritionAdvice, elapsed, nextCardioMinutes, cardioAdvice, demoState } from './domain.mjs';
import { makeBackup, maxBackupBytes, readBackup } from './backup.mjs';

const key = 'forma-fitness-v1';
const root = document.querySelector('#app');
const dialog = document.querySelector('#modal');
const toast = document.querySelector('#toast');
const today = () => localeDay(new Date());
const workerAvailable = window.isSecureContext && location.protocol !== 'file:' && 'serviceWorker' in navigator;
const esc = value => String(value ?? '').replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');
const dateKey = day => new Date(day + 'T12:00:00');
const shortDate = day => dateKey(day).toLocaleDateString('ru-RU', { day: 'numeric', month: 'short' });
const sectionDate = () => new Date().toLocaleDateString('ru-RU', { weekday: 'long', day: 'numeric', month: 'long' });
const labelOf = index => index % 2 ? 'B' : 'A';
let page = 'today';
let dismissToast;
let storageError = '';
let saved;
let pendingBackup;
let offlineStatus = workerAvailable ? 'Готовим офлайн-доступ' : '';
let offlineReady = false;
let updateReady = false;
let state = startState();
try {
  saved = localStorage.getItem(key);
  if (saved) {
    const data = JSON.parse(saved);
    if (data.version !== 1) throw new Error('version');
    state = data;
  }
} catch {
  storageError = 'Не удалось прочитать локальный дневник. Открой файл в обычном окне браузера.';
}

function notify(message) {
  clearTimeout(dismissToast);
  toast.textContent = message;
  toast.hidden = false;
  dismissToast = setTimeout(() => { toast.hidden = true; }, 4800);
}

function saveState(build, message) {
  try {
    if (localStorage.getItem(key) !== (saved ?? null)) {
      notify('Дневник изменился в другой вкладке. Перезагрузи страницу.');
      return false;
    }
    const next = build();
    const serialized = JSON.stringify(next);
    localStorage.setItem(key, serialized);
    saved = serialized;
    state = next;
    storageError = '';
    if (dialog.open) dialog.close();
    render();
    if (message) notify(message);
    return true;
  } catch {
    notify('Данные не сохранились. Проверь доступ браузера к локальному хранилищу.');
    return false;
  }
}

function commit(update, message) {
  return saveState(() => {
    const next = structuredClone(state);
    update(next);
    return next;
  }, message);
}

function button(label, action, style = 'quiet', attrs = '') {
  return `<button type="button" class="button ${style}" data-action="${action}" ${attrs}>${label}</button>`;
}

function go(target) {
  page = target;
  render();
  window.scrollTo({ top: 0 });
}

function panel(title, content, subtitle = '') {
  return `<section class="panel"><div class="panel-head"><h2>${title}</h2>${subtitle ? `<span>${subtitle}</span>` : ''}</div>${content}</section>`;
}
const pill = text => `<span class="pill">${text}</span>`;
const navItems = { today: ['▦', 'Сегодня'], plan: ['≡', 'План'], progress: ['↗', 'Прогресс'] };
function appShell(content) {
  const links = Object.entries(navItems).map(([id, [icon, label]]) => {
    const selected = id === page || (id === 'today' && page === 'workout') ||
      (id === 'progress' && page === 'weights');
    return `<button type="button" data-action="nav" data-id="${id}" ${selected ? 'aria-current="page"' : ''}><span aria-hidden="true">${icon}</span>${label}</button>`;
  }).join('');
  return `<header class="topbar"><div class="top-inner">
    <button class="wordmark" data-action="nav" data-id="today"><span aria-hidden="true">F</span>Форма</button>
    ${state.profile ? `<nav aria-label="Разделы">${links}</nav>` : ''}
    <div class="top-right">${state.demo ? '<span class="demo">Демо</span>' : '<span class="local"><i></i>Локальный дневник</span>'}
    ${state.profile ? button('Настройки', 'settings', 'outline') : ''}</div>
    </div></header>
    <main id="content">${storageError ? `<p class="warning">${storageError}</p>` : ''}
    ${workerAvailable ? `<div class="offline-bar">
      <p class="offline-status" role="status" data-offline-ready="${offlineReady}">${offlineStatus}</p>
      ${button('Открыть обновление', 'reload-release', 'outline', updateReady ? '' : 'hidden')}
    </div>` : ''}
    ${content}</main>`;
}

function title(heading, desc, kicker = '') {
  return `<div class="page-heading">${kicker ? `<div class="kicker">${kicker}</div>` : ''}<h1>${heading}</h1><p>${desc}</p></div>`;
}

function rings() {
  return '<div class="rings" aria-hidden="true"><i></i><i></i><i></i><i></i><span>↗</span></div>';
}

function intro() {
  return `<section class="welcome hero">
    <div class="hero-content"><div class="kicker">Твой тренировочный дневник</div><h1>В хорошей<br>форме.</h1>
    <p>План силовых и кардио, дневник подходов и понятный переход от похудения к набору мышц.</p>
    <div class="actions">${button('Настроить свой план <b>↗</b>', 'settings', 'lime')}${button('Восстановить из файла', 'backup', 'ghost')}${button('Посмотреть демо', 'demo', 'ghost')}</div></div>
    ${rings()}
  </section>
  <div class="feature-row">
    <article><span aria-hidden="true">↗</span><h2>Силовые</h2><p>Прошлый результат, подсказка по весу и таймер отдыха между подходами.</p></article>
    <article><span aria-hidden="true">◷</span><h2>Кардио</h2><p>Быстрая ходьба, велосипед или другая привычная активность.</p></article>
    <article><span aria-hidden="true">◎</span><h2>Питание</h2><p>Стартовая цель КБЖУ и пересмотр по недельным замерам.</p></article>
  </div>`;
}

function adviceText(advice) {
  if (advice.blocked) return 'Приостановлено';
  if (advice.weight == null) return 'Лёгкий пробный вес';
  return `${advice.weight === 0 ? 'Свой вес' : fmt(advice.weight, 2) + ' кг'} × ${advice.reps} повт.`;
}

const setText = set => `${fmt(set.weight, 2)} кг × ${set.reps}`;

function nextWeights(ids) {
  const exercises = state.workout?.slots.map(slot => slot.id) ?? ids;
  return panel('Вес на следующую тренировку', `<ol class="exercise-list">${[...new Set(exercises)].map(id => {
    const advice = loadAdvice(state, id, today());
    return `<li><b>${exerciseById[id].name}</b><span>${adviceText(advice)}</span></li>`;
  }).join('')}</ol>${button('Веса и рекорды', 'nav', 'outline wide', 'data-id="weights"')}`);
}

function deloadCard() {
  const advice = deloadAdvice(state, today());
  if (!advice) return '';
  return panel('Попробуй разгрузочную неделю', `<div class="deload">
    <p>На ${advice.days} из ${advice.compared} последних тренировок при том же весе повторений стало меньше, а запас был 0–1.</p>
    <p>На ближайшие 7 дней оставь по одному рабочему подходу вместо двух. Выбери вес, с которым остаётся 3–4 повтора в запасе. Визиты на этой неделе могут быть короче.</p>
    <details><summary>Какие подходы повлияли</summary><ul class="exercise-list">
    ${advice.signals.slice(0, 4).map(({ day, id, weight, before, after }) => `<li><div><b>${exerciseById[id].name}</b>
    <p>${shortDate(day)} · ${weight ? fmt(weight, 2) + ' кг' : 'свой вес'}</p></div><b>${before} → ${after} повт.</b></li>`).join('')}
    </ul></details>
    ${button('Отложить на неделю', 'deload-snooze', 'outline')}</div>`);
}

function visitSteps(visit) {
  const steps = [
    ['Разминка', visit.warmup],
    ['Силовая', visit.strength],
    ['Кардио', visit.cardio],
    ['Заминка', visit.cooldown],
  ];
  return `<dl class="visit-steps">${steps.filter(([, minutes]) => minutes > 0).map(([label, minutes]) =>
    `<div><dt>${label}</dt><dd>${minutes} мин</dd></div>`).join('')}</dl>`;
}

function dashboard() {
  const { phase, profile } = state;
  const day = today();
  const entry = state.entries[day] ?? {};
  const ids = plan(profile, state.nextWorkout);
  const exerciseCount = state.workout?.slots.length ?? ids.length;
  const visit = visitTiming(state, day, exerciseCount);
  const label = labelOf(state.nextWorkout);
  const lastWeek = state.cardio.filter(item => daysApart(item.day, day) >= 0 && daysApart(item.day, day) < 7);
  const minutes = Math.round(lastWeek.reduce((sum, item) => sum + item.seconds, 0) / 60);
  const afterStrength = state.workouts.some(item => item.day === day && item.slots.some(slot => slot.sets.length)) &&
    !state.cardio.some(item => item.day === day);
  const cardioButton = state.timer ? 'Открыть таймер' : afterStrength ? 'Кардио после силовой' : 'Начать кардио';
  const macro = phase ? macros(phase.kcal, latestWeight(state)) : null;
  const action = state.workout
    ? button('Продолжить тренировку <b>↗</b>', 'resume', 'lime')
    : ids.length ? button('Начать тренировку <b>↗</b>', 'start', 'lime') : button('Настроить упражнения', 'settings', 'lime');
  return `${title('Сегодня', 'Ближайшая тренировка и данные за день.', sectionDate())}
    <div class="dashboard-grid"><div class="stack">
    ${deloadCard()}
    <section class="hero dashboard-hero"><div class="hero-content">
      <div class="kicker">Следующая силовая</div><h2>Тренировка ${state.workout?.label ?? label}</h2>
      <p>${exerciseCount ? `Около ${visit.total} мин за визит · Full Body · ${exerciseCount} упр.` : 'Проверь оборудование и ограничения в настройках.'}</p>
      ${exerciseCount ? visitSteps(visit) : ''}
      ${action}</div>${rings()}
    </section>
    ${ids.length || state.workout ? nextWeights(ids) : ''}
    ${panel('Кардио', `<div class="metric-row"><div><strong>${minutes} <small>мин</small></strong><p>За последние 7 дней</p></div><div class="metric-aside">
      <b>${visit.cardio || nextCardioMinutes(state, day)} мин</b><p>Дальше · ${visit.intensity === 'easy' ? 'лёгкий темп' : 'умеренный темп'}</p></div></div>
      <div class="actions">${button(cardioButton, 'cardio', 'solid')}${button('Внести вручную', 'cardio-manual', 'outline')}</div>`)}
    </div><div class="stack">
    ${panel('Питание', phase ? `<div class="metric-row"><div><strong>${fmt(phase.kcal)} <small>ккал</small></strong><p>${entry.kcal != null ? 'Записано: ' + fmt(entry.kcal) + ' ккал' : 'Дневная цель'}</p></div></div>
      <div class="macros"><div><b>${macro.protein} г</b><span>Белки</span></div><div><b>${macro.fat} г</b><span>Жиры</span></div><div><b>${macro.carbs} г</b><span>Углеводы</span></div></div>
      ${button('Записать КБЖУ', 'food', 'outline wide')}` : `<p class="muted">В настройках выбран режим дневника.</p>${button('Записать КБЖУ', 'food', 'outline')}`, phase ? phases[phase.id] : '')}
    ${panel('Вес и замеры', `<div class="metric-row small"><div><strong>${fmt(latestWeight(state), 2)} <small>кг</small></strong><p>Последняя запись</p></div><div class="metric-aside"><b>${fmt(profile.goal)} кг</b><p>Цель похудения</p></div></div>${button('Записать замеры', 'body', 'outline wide')}`)}
    </div></div>
    ${panel('Восстановление', `<div class="habit-row"><div><b>${entry.sleep == null ? '—' : fmt(entry.sleep) + ' ч'}</b><span>Сон</span></div><div><b>${entry.water == null ? '—' : fmt(entry.water) + ' мл'}</b><span>Вода</span></div><div><b>${entry.steps == null ? '—' : fmt(entry.steps)}</b><span>Шаги</span></div>${button('Заполнить', 'habits', 'outline')}</div>`) }`;
}

function planView() {
  const stage = state.phase?.id ?? 'loss';
  const step = Object.keys(phases).indexOf(stage);
  const variants = [plan(state.profile, 0), plan(state.profile, 1)];
  const visits = state.profile.days;
  const next = variants[state.nextWorkout % variants.length];
  const visit = visitTiming(state, today(), next.length);
  const weeklyCardio = 40 + state.cardioExtra + (visits === 3 ? 20 : 0);
  return `${title('Твой план', 'Силовые и кардио на неделю.')}
    <div class="phase-track">${Object.values(phases).map((text, index) =>
      `<div class="${index === step ? 'current' : ''}"><i>${index + 1}</i><span>${text}</span></div>`).join('')}</div>
    <div class="two-col">${variants.map((ids, index) => panel('Тренировка ' + labelOf(index), `<ol class="exercise-list">${ids.map(id => {
      const exercise = exerciseById[id];
      const range = repRange(exercise);
      return `<li><div><b>${exercise.name}</b><p>${exercise.group} · 2 × ${range[0]}–${range[1]}</p></div>
        ${button('Техника', 'technique', 'outline', `data-id="${id}"`)}</li>`;
    }).join('') || '<li>Добавь доступное оборудование или уточни ограничения.</li>'}</ol>`, 'Full Body')).join('')}</div>
    ${panel('Нагрузка на неделю', `<div class="habit-row"><div><b>${visits}</b><span>Силовых</span></div><div><b>${visits}</b><span>Кардиосессий</span></div><div><b>${weeklyCardio} мин</b><span>Кардио суммарно</span></div></div>
      <p class="muted">Две кардиосессии в умеренном темпе${visits === 3 ? ', третья — в лёгком' : ''}.</p>`)}
    ${panel('Время в зале', `<p><b>До ${visit.limit} мин за визит</b></p>
      ${next.length ? `<p>Ближайший визит — около <b>${visit.total} мин</b>.</p>${visitSteps(visit)}` : ''}
      ${next.length && visit.total > visit.limit ? '<p class="muted">Силовая с разминкой и заминкой выходит за лимит.</p>' : ''}
      ${next.length && !visit.cardio ? '<p class="muted">Кардио можно провести отдельно.</p>' : ''}`)}
    <p class="muted">Тренировки идут по очереди A → B. Если пропустишь день, в очереди останется ближайшая тренировка.</p>
    ${panel('Резервная копия', button('Сохранить или восстановить', 'backup', 'outline'))}`;
}

function weightChart(weights) {
  if (weights.length < 2) return '<div class="empty-chart">Добавь два замера, чтобы увидеть график.</div>';
  const labels = weights.map(item => shortDate(item.day));
  const values = weights.map(item => item.weight);
  const low = Math.min(...values) - 0.1;
  const span = Math.max(...values) - low + 0.1;
  return `<div class="chart" role="img" aria-label="Вес с ${labels[0]} по ${labels.at(-1)}: ${fmt(values[0])} → ${fmt(values.at(-1))} кг.">
    <div class="chart-bars">${values.map((value, i) => `<div tabindex="0" aria-label="${labels[i]}, ${fmt(value, 2)} кг" title="${labels[i]} · ${fmt(value, 2)} кг"><i style="height:${24 + 70 * (value - low) / span}%"></i></div>`).join('')}</div>
    <div class="chart-labels"><span>${labels[0]}</span><span>${labels.at(-1)}</span></div></div>`;
}

function progress() {
  const weights = dateWindow(state.entries, today(), 28).filter(entry => entry.weight != null);
  const stats = weightStats(state.entries, today());
  const advice = nutritionAdvice(state, today());
  const cardio = cardioAdvice(state, today());
  return `${title('Прогресс', 'Замеры, тренировки и пересмотр цели.')}
    <div class="actions section-actions">${button('Веса и рекорды', 'nav', 'outline', 'data-id="weights"')}</div>
    <div class="two-col">
    ${panel('Динамика веса', `<div class="metric-row small"><div><strong>${fmt(latestWeight(state), 2)} <small>кг</small></strong><p>Последний замер</p></div>
      <div class="metric-aside"><b>${stats.current == null ? '—' : fmt(stats.current, 2) + ' кг'}</b><p>Среднее за неделю</p></div></div>${weightChart(weights)}${button('Новый замер', 'body', 'outline')}`, '28 дней')}
    ${panel('Пересмотр КБЖУ', advice ? `<div class="review"><h3>${advice.title}</h3><p>${advice.reason}</p>
      ${advice.next ? `<p class="change">${fmt(state.phase.kcal)} → <b>${fmt(advice.next.kcal)} ккал</b></p>${button('Применить цель', 'nutrition-apply', 'solid')}` : ''}</div>` : '<p class="muted">Активен режим дневника.</p>', state.phase ? phases[state.phase.id] : '')}
    </div>
    ${cardio ? panel('Прогресс кардио', `<p class="muted">${cardio}</p>${button('Добавить 5 минут', 'cardio-increase', 'solid')}`) : ''}
    <div class="two-col">
    ${panel('Силовые', state.workouts.length ? `<ol class="history">${state.workouts.slice(0, 12).map((item, index) => `<li><div><b>Тренировка ${item.label}</b><p>${shortDate(item.day)} · ${item.slots.reduce((sum, slot) => sum + slot.sets.length, 0)} подх.</p></div>${button('Подходы', 'history', 'outline', `data-id="${index}"`)}</li>`).join('')}</ol>` : '<p class="muted">Здесь появятся завершённые тренировки.</p>')}
    ${panel('Кардио', state.cardio.length ? `<ol class="history">${state.cardio.slice(0, 12).map(item => `<li><div><b>${activities[item.mode]}</b><p>${shortDate(item.day)} · ${intensities[item.intensity]}</p></div><b>${fmt(item.seconds / 60)} мин</b></li>`).join('')}</ol>` : '<p class="muted">Запусти таймер или внеси тренировку вручную.</p>')}
    </div>`;
}

function setsForExercise(id) {
  return [state.workout, ...state.workouts].filter(Boolean).flatMap(workout =>
    workout.slots.filter(slot => slot.id === id).toReversed().flatMap(slot => slot.sets.toReversed()));
}

function weightsView() {
  const ids = new Set([
    ...plan(state.profile, state.nextWorkout), ...plan(state.profile, state.nextWorkout + 1),
    ...[state.workout, ...state.workouts].filter(Boolean).flatMap(workout =>
      workout.slots.filter(slot => slot.sets.length || slot.pain).map(slot => slot.id)),
  ]);
  return `${title('Веса и рекорды', 'Последний подход, рекомендация и лучший результат.')}
    <section class="panel"><div class="weights-table"><table>
    <thead><tr><th scope="col">Упражнение</th><th scope="col">На следующий раз</th><th scope="col">Рекорд</th></tr></thead>
    <tbody>${[...ids].map(id => {
      const sets = setsForExercise(id);
      const record = bestSet(sets);
      const last = sets[0];
      return `<tr><th scope="row">${button(exerciseById[id].name, 'planned-weight', 'quiet', `data-id="${id}"`)}
      ${last ? `<small>Было ${setText(last)}</small>` : ''}</th>
      <td>${adviceText(loadAdvice(state, id, today()))}</td><td>${record ? setText(record) : '—'}</td></tr>`;
    }).join('')}</tbody></table></div></section>`;
}

const clock = seconds => [Math.floor(Math.max(0, seconds) / 60), Math.max(0, seconds) % 60].map(int => String(int).padStart(2, '0')).join(':');

function workoutView() {
  const workout = state.workout;
  const slot = workout.slots[workout.cursor];
  const exercise = exerciseById[slot.id];
  const [low, high] = repRange(exercise);
  const previous = comparable(state, exercise.id)[0];
  const advice = slot.unblocked ? { weight: null, reps: low, text: 'Начни с лёгкой пробной нагрузки, если упражнение доступно без боли.' } :
    loadAdvice(state, exercise.id, today());
  const sets = slot.sets.length;
  const first = sets === 0;
  const suggested = slot.sets.at(-1)?.weight ?? advice.weight;
  const pauses = workout.restUntil ? Math.max(0, Math.ceil((workout.restUntil - Date.now()) / 1000)) : 0;
  return `${title('Тренировка ' + workout.label, 'Подходы сохраняются после каждого ввода.')}
    <div class="workout-grid"><div class="stack">
    <section class="panel workout-main"><div class="panel-head"><span class="eyebrow">Упражнение ${workout.cursor + 1} из ${workout.slots.length}</span>${pill(exercise.group)}</div>
      <h2>${exercise.name}</h2><p class="muted">Рабочие подходы · 2 × ${low}–${high}${exercise.gear === 'dumbbell' ? ' · вес одной гантели' : ''}</p>
      <div class="recommend"><b>${advice.blocked ? 'Прогрессия приостановлена' : advice.weight == null ? 'Лёгкий пробный вес' : `Сегодня ${advice.weight === 0 ? 'свой вес' : fmt(advice.weight) + ' кг'} × ${advice.reps} повт.`}</b>
      <p>${advice.text}</p>${previous?.sets.length ? `<small>Прошлый раз · ${previous.sets.map(set => fmt(set.weight) + ' кг × ' + set.reps).join(' / ')}</small>` : ''}</div>
      ${!advice.blocked ? `<div class="warmup"><b>Разминка</b><div id="warmup-list">${warmupLine(exercise, suggested)}</div></div>` : ''}
      ${sets ? `<div class="logged">${slot.sets.map((set, i) => pill(`${i + 1} · ${fmt(set.weight)} кг × ${set.reps}`)).join('')}</div>` : ''}
      ${!slot.pain && sets < 2 && !advice.blocked ? `<form data-form="set" id="set-form">
        <h3>Подход ${sets + 1} из 2</h3><div class="fields">
        ${field('Вес, кг', 'weight', suggested, { min: 0, max: 600, step: 0.01, required: true })}
        ${field('Повторения', 'reps', first ? advice.reps : slot.sets[0].reps, { min: 1, max: 60, required: true })}
        </div><label class="input-label">Повторений в запасе<select name="rir"><option value="unknown">Не знаю</option><option value="easy">4 и больше</option><option value="mid">2–3</option><option value="low">0–1</option></select></label>
        <button class="button solid wide">Сохранить подход</button></form>` : ''}
      ${advice.blocked && !slot.pain ? button('Движение снова доступно без боли', 'unblock', 'outline') : ''}
      ${slot.pain ? '<p class="warning">Подходы остановлены. Выбери другое упражнение или продолжи тренировку.</p>' : ''}
      <div class="actions workout-actions">${button(workout.cursor === workout.slots.length - 1 ? 'Завершить тренировку →' : sets ? 'Следующее упражнение →' : 'Пропустить →', 'advance', 'solid')}
      ${button('Заменить', 'replace', 'outline', `data-id="${slot.id}"`)}
      ${!slot.pain ? button('Есть боль', 'pain', 'outline') : ''}</div>
    </section></div><div class="stack">
    ${panel('Отдых', `<div class="rest-clock" data-clock="rest">${clock(pauses)}</div><p class="muted">Таймер запускается после подхода.</p>
      <div class="actions">${button('+30 сек', 'rest-add', 'outline')}${button('Сбросить', 'rest-clear', 'outline')}</div>`)}
    ${panel('Техника', `<ol class="technique">${exercise.cues.map(cue => `<li>${cue}</li>`).join('')}</ol>`)}
    </div></div>`;
}

function warmupLine(exercise, weight) {
  const items = warmups(exercise, weight);
  return items.length ? items.map(item => pill(`${fmt(item.load)} кг × ${item.reps}`)).join('') : '<span class="muted">Сделай несколько лёгких пробных повторений в удобной амплитуде.</span>';
}

function render() {
  if (page === 'workout' && !state.workout) page = 'today';
  const view = !state.profile ? intro() : { today: dashboard, plan: planView, progress, workout: workoutView, weights: weightsView }[page]();
  root.innerHTML = appShell(view);
}

function showDialog(titleText, body, opts = '') {
  dialog.innerHTML = `<div class="dialog-inner"><div class="dialog-head"><h2 id="modal-title">${titleText}</h2><button class="close" type="button" aria-label="Закрыть" data-action="close">×</button></div>${body}</div>`;
  dialog.className = opts;
  if (!dialog.open) dialog.showModal();
}

function field(titleText, name, value, options = {}) {
  const { min, max, step = 1, required = false } = options;
  return `<label class="input-label">${titleText}<input type="number" inputmode="${step === 1 ? 'numeric' : 'decimal'}" name="${name}" value="${esc(value)}"
    step="${step}" ${min != null ? `min="${min}"` : ''} ${max != null ? `max="${max}"` : ''} ${required ? 'required' : ''}></label>`;
}
function select(label, name, values, value) {
  return `<label class="input-label">${label}<select name="${name}">${Object.entries(values).map(([id, text]) =>
    `<option value="${id}" ${String(value) === id ? 'selected' : ''}>${text}</option>`).join('')}</select></label>`;
}
function checks(label, name, values, selected) {
  return `<fieldset><legend>${label}</legend><div class="choices">${Object.entries(values).map(([id, value]) =>
    `<label><input type="checkbox" name="${name}" value="${id}" ${selected.includes(id) ? 'checked' : ''}><span>${value}</span></label>`).join('')}</div></fieldset>`;
}
const saveButton = text => `<button type="submit" class="button solid wide">${text}</button>`;

function backupDialog() {
  pendingBackup = null;
  showDialog('Резервная копия', `<form data-form="backup-import">
    <p class="muted">Выбери JSON из «Файлов». Копия перенесёт тренировки, кардио, питание, замеры и настройки плана.</p>
    <label class="input-label">Файл резервной копии<input name="backup" type="file" accept=".json,application/json" required></label>
    <p class="form-error" hidden role="alert"></p>
    ${saveButton('Восстановить дневник')}
    </form>${state.profile ? `<div class="backup-export">${button('Скачать копию JSON', 'backup-export', 'outline wide')}</div>` : ''}`);
}

function exportBackup() {
  if (!state.profile) return;
  const now = new Date();
  const copy = JSON.stringify(makeBackup(state, now), null, 2);
  const url = URL.createObjectURL(new Blob([copy], { type: 'application/json' }));
  const link = document.createElement('a');
  link.href = url;
  link.download = `Forma-diary-${localeDay(now)}.json`;
  document.body.append(link);
  link.click();
  link.remove();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

function restoreBackup(backup) {
  if (!saveState(() => backup.diary, 'Дневник восстановлен')) return false;
  pendingBackup = null;
  go('today');
  return true;
}

async function importBackup(form, file) {
  const error = form.querySelector('.form-error');
  const submit = form.querySelector('[type="submit"]');
  submit.disabled = true;
  error.hidden = true;
  try {
    if (!file?.size) throw new Error('Выбери файл резервной копии.');
    if (file.size > maxBackupBytes) throw new Error('Файл копии больше 32 МиБ.');
    const backup = readBackup(await file.text());
    if (!dialog.open || !form.isConnected) return;
    if (state.profile) {
      pendingBackup = backup;
      const date = new Date(backup.savedAt).toLocaleDateString('ru-RU');
      showDialog('Заменить текущий дневник?', `<p>Копия от ${date}, тренировок ${backup.diary.workouts.length}.</p>
        <p>Текущие записи будут заменены. Если хочешь сохранить их, сначала скачай копию.</p>
        <p class="form-error" hidden role="alert"></p>
        <div class="actions">${button('Восстановить', 'backup-confirm', 'solid')}${button('Отмена', 'backup', 'outline')}</div>`);
    } else if (!restoreBackup(backup)) {
      throw new Error('Не удалось сохранить дневник. Проверь доступ к хранилищу браузера.');
    }
  } catch (problem) {
    error.textContent = problem.message;
    error.hidden = false;
  } finally {
    submit.disabled = false;
  }
}

function showWorkoutHistory(index) {
  const workout = state.workouts[index];
  if (!workout) return;
  showDialog('Тренировка ' + workout.label, `<p class="muted">${shortDate(workout.day)}</p>
    <ul class="history workout-history">${workout.slots.map((slot, slotIndex) =>
    `<li><div><b>${exerciseById[slot.id].name}</b>
    ${slot.pain ? '<p>Есть отметка о боли</p>' : ''}
    ${slot.sets.length ? slot.sets.map((set, setIndex) => `<div class="history-set"><p>${setIndex + 1}. ${setText(set)}</p>
      ${button('Изменить', 'edit-recorded-set', 'outline', `data-id="${index},${slotIndex},${setIndex}" aria-label="Изменить подход ${setIndex + 1}"`)}</div>`).join('')
    : '<p>Пропущено</p>'}</div></li>`).join('')}</ul>`);
}

function editRecordedSet(selection) {
  const [index, slotIndex, setIndex] = selection.split(',').map(Number);
  const slot = state.workouts[index]?.slots[slotIndex];
  const set = slot?.sets[setIndex];
  if (!set) return;
  showDialog('Изменить подход', `<p class="muted">${exerciseById[slot.id].name} · подход ${setIndex + 1}</p>
    <form data-form="recorded-set" data-id="${index},${slotIndex},${setIndex}"><div class="fields">
    ${field('Вес, кг', 'weight', set.weight, { min: 0, max: 600, step: 0.01, required: true })}
    ${field('Повторения', 'reps', set.reps, { min: 1, max: 60, required: true })}
    </div>${saveButton('Сохранить подход')}</form>`);
}

function plannedWeightDialog(id) {
  const exercise = exerciseById[id];
  const advice = loadAdvice(state, id, today());
  const planned = state.plannedWeights?.[id];
  showDialog(exercise.name, `<p><b>${adviceText(advice)}</b></p><p class="muted">${advice.text}</p>
    <form data-form="planned-weight" data-id="${id}">
    ${field('Вес на следующее занятие, кг', 'weight', planned ?? advice.weight, { min: 0, max: 600, step: 0.01, required: true })}
    ${saveButton('Сохранить вес')}</form>${planned != null ? `<div class="backup-export">
    ${button('Вернуть автоматический вес', 'clear-planned-weight', 'outline wide', `data-id="${id}"`)}</div>` : ''}`);
}

function settings() {
  const p = state.profile && !state.demo ? state.profile : {};
  showDialog(state.profile && !state.demo ? 'Настройки плана' : 'Настроить свой план', `<form data-form="profile">
    <p class="muted">${state.demo ? 'При создании личного плана демонстрационные записи будут удалены.' : 'Выбери дни тренировок, доступное время, оборудование и цель.'}</p>
    <div class="fields">${field('Возраст', 'age', p.age, { min: 18, max: 100, required: true })}
    ${field('Рост, см', 'height', p.height, { min: 120, max: 230, required: true })}
    ${field('Вес сейчас, кг', 'weight', p.weight, { min: 35, max: 300, step: 0.1, required: true })}
    ${field('Целевой вес, кг', 'goal', p.goal, { min: 35, max: 300, step: 0.1, required: true })}
    ${select('Пол для расчёта', 'sex', { m: 'Мужской', f: 'Женский' }, p.sex ?? 'm')}
    ${select('Дней силовых в неделю', 'days', { 2: '2 дня', 3: '3 дня' }, p.days ?? 3)}
    ${field('Максимум за визит, мин', 'visitMinutes', p.visitMinutes ?? defaultVisitMinutes, { min: 20, max: 180, required: true })}</div>
    ${select('Бытовая активность', 'activity', { 1.4: 'Мало движения', 1.6: 'Умеренная', 1.8: 'Много движения' }, p.activity ?? 1.4)}
    ${checks('Оборудование', 'gear', { machine: equipment.machine, dumbbell: equipment.dumbbell, barbell: equipment.barbell }, p.gear ?? ['machine', 'dumbbell'])}
    ${checks('Движения, которые нужно исключить', 'exclude', movements, p.exclude ?? [])}
    <label class="toggle"><input type="checkbox" name="nutrition" ${p.nutrition ?? true ? 'checked' : ''}>Рассчитать КБЖУ для похудения</label>
    <p class="form-help">Для взрослых. При беременности, кормлении, РПП или лечебной диете выбери обычный дневник. Если движение причиняет боль, исключи его из плана.</p>
    <p class="form-error" hidden role="alert"></p>${saveButton(state.profile && !state.demo ? 'Сохранить настройки' : 'Создать план')}</form>`);
}

const journalData = {
  food: ['Итог питания', [
    ['Калории, ккал', 'kcal', { min: 100, max: 10000 }],
    ['Белки, г', 'protein', { min: 0, max: 1000 }],
    ['Жиры, г', 'fat', { min: 0, max: 1000 }],
    ['Углеводы, г', 'carbs', { min: 0, max: 1500 }],
  ]],
  body: ['Вес и талия', [
    ['Вес, кг', 'weight', { min: 35, max: 300, step: 0.01 }],
    ['Талия, см', 'waist', { min: 40, max: 250, step: 0.1 }],
  ]],
  habits: ['Восстановление', [
    ['Сон, ч', 'sleep', { min: 0, max: 24, step: 0.1 }],
    ['Вода, мл', 'water', { min: 0, max: 12000 }],
    ['Шаги', 'steps', { min: 0, max: 100000 }],
  ]],
};

function journal(kind, day = today()) {
  const [caption, fields] = journalData[kind];
  const values = state.entries[day] ?? {};
  showDialog(caption, `<form data-form="journal" data-id="${kind}">
    <label class="input-label">Дата<input type="date" name="day" required value="${day}" max="${today()}"></label>
    <div class="fields">${fields.map(([name, id, options]) => field(name, id, values[id], options)).join('')}</div>
    ${kind === 'food' ? '<p class="form-help">Внеси итог за весь день. Для пересмотра цели учитываются дни с записанными калориями.</p>' : ''}
    ${saveButton('Сохранить запись')}</form>`);
}

function cardioDialog(manual = false) {
  const timer = state.timer;
  const day = today();
  const exerciseCount = state.workout?.slots.length ?? plan(state.profile, state.nextWorkout).length;
  const visit = visitTiming(state, day, exerciseCount);
  const minutes = visit.cardio || nextCardioMinutes(state, day);
  showDialog('Кардио', manual ? `<form data-form="cardio-manual">
    ${select('Активность', 'mode', activities, 'walk')}
    ${field('Длительность, мин', 'minutes', minutes, { min: 1, max: 300, required: true })}
    ${select('Интенсивность', 'intensity', intensities, visit.intensity)}
    ${saveButton('Записать кардио')}</form>` : !timer ? `<form data-form="cardio-start">
    ${select('Активность', 'mode', activities, 'walk')}
    ${field('Цель, мин', 'minutes', minutes, { min: 1, max: 300, required: true })}
    ${select('Темп по плану', 'intensity', { easy: intensities.easy, moderate: intensities.moderate }, visit.intensity)}
    <p class="muted">В умеренном темпе можно говорить целыми фразами.</p>
    ${saveButton('Запустить таймер')}</form>` : `<form data-form="cardio-finish">
    <span class="eyebrow">${activities[timer.mode]} · цель ${timer.goal} мин</span>
    <div data-clock="cardio" class="rest-clock">${clock(elapsed(timer, Date.now()))}</div>
    <div class="actions">
      ${button(timer.runningSince != null ? 'Пауза' : 'Продолжить', 'cardio-pause', 'outline')}
      ${button('Отменить сессию', 'cardio-discard', 'outline')}
    </div>
    ${select('Интенсивность', 'intensity', intensities, timer.intensity ?? 'moderate')}${saveButton('Завершить и записать')}</form>`);
}

function technique(id) {
  const exercise = exerciseById[id];
  showDialog(exercise.name, `<ol class="technique">${exercise.cues.map(cue => `<li>${cue}</li>`).join('')}</ol>`);
}

function startWorkout() {
  const ids = plan(state.profile, state.nextWorkout);
  if (!ids.length) return;
  if (commit(next => {
    next.workout = { label: labelOf(next.nextWorkout), cursor: 0, restUntil: null, slots: ids.map(id => ({ id, sets: [] })) };
  })) go('workout');
}
const currentSlot = data => data.workout.slots[data.workout.cursor];

function advance() {
  const last = state.workout.cursor === state.workout.slots.length - 1;
  const touched = state.workout.slots.some(slot => slot.pain || slot.sets.length);
  const written = commit(next => {
    if (!last) {
      next.workout.cursor++;
      next.workout.restUntil = null;
      return;
    }
    if (touched) {
      next.workouts.unshift({ day: today(), label: next.workout.label, slots: next.workout.slots });
      if (next.workout.slots.some(slot => slot.sets.length)) next.nextWorkout++;
    }
    for (const slot of next.workout.slots) {
      if (slot.sets.length && next.plannedWeights) delete next.plannedWeights[slot.id];
    }
    next.workout = null;
  }, last && touched ? 'Тренировка сохранена' : '');
  if (last && written) go('today');
  else window.scrollTo({ top: 0 });
}

const actions = {
  nav: id => go(id),
  'reload-release': () => window.location.reload(),
  settings,
  close: () => { pendingBackup = null; dialog.close(); },
  backup: backupDialog,
  'deload-snooze'() {
    if (!deloadAdvice(state, today())) return;
    commit(next => { next.deloadSnoozedUntil = shiftDay(today(), 7); }, 'Подсказка отложена на неделю');
  },
  'backup-export': exportBackup,
  'backup-confirm'() {
    if (!pendingBackup || restoreBackup(pendingBackup)) return;
    const error = dialog.querySelector('.form-error');
    error.textContent = 'Не удалось сохранить копию. Проверь хранилище браузера или перезагрузи страницу.';
    error.hidden = false;
  },
  'planned-weight': plannedWeightDialog,
  'clear-planned-weight': id => commit(next => { delete next.plannedWeights[id]; }, 'Автоматический вес восстановлен'),
  'edit-recorded-set': editRecordedSet,
  demo: () => commit(next => Object.assign(next, demoState(today())), 'Открыт пример с тестовыми данными'),
  start: startWorkout,
  resume: () => go('workout'),
  advance,
  technique,
  food: () => journal('food'),
  body: () => journal('body'),
  habits: () => journal('habits'),
  cardio: () => cardioDialog(),
  'cardio-manual': () => cardioDialog(true),
  pain: () => commit(next => { currentSlot(next).pain = true; next.workout.restUntil = null; }, 'Упражнение остановлено'),
  unblock: () => commit(next => { currentSlot(next).unblocked = true; }),
  'rest-add': () => commit(next => { next.workout.restUntil = Math.max(Date.now(), next.workout.restUntil ?? 0) + 30000; }),
  'rest-clear': () => commit(next => { next.workout.restUntil = null; }),
  replace(id) {
    const list = alternatives(state.profile, id);
    showDialog('Заменить упражнение', list.length
      ? '<ol class="history">' + list.map(exercise => `<li><b>${exercise.name}</b>${button('Выбрать', 'replace-with', 'outline', `data-id="${exercise.id}"`)}</li>`).join('') + '</ol>'
      : '<p class="muted">С текущим оборудованием и ограничениями нет замены. Можно пропустить упражнение.</p>');
  },
  'replace-with'(id) {
    if (commit(next => {
      const slot = currentSlot(next);
      const replacement = { id, sets: [] };
      if (slot.sets.length || slot.pain) {
        next.workout.slots.splice(next.workout.cursor + 1, 0, replacement);
        next.workout.cursor++;
      } else next.workout.slots[next.workout.cursor] = replacement;
      next.workout.restUntil = null;
    })) window.scrollTo({ top: 0 });
  },
  'cardio-pause'() {
    if (commit(next => {
      const now = Date.now();
      if (next.timer.runningSince != null) {
        next.timer.seconds = elapsed(next.timer, now);
        next.timer.runningSince = null;
      } else next.timer.runningSince = now;
    })) cardioDialog();
  },
  'cardio-discard'() {
    showDialog('Отменить кардио?', `<p>Текущий таймер и его время будут удалены.</p>
      <div class="actions">${button('Вернуться к таймеру', 'cardio', 'outline')}
      ${button('Отменить сессию', 'cardio-discard-confirm', 'solid')}</div>`);
  },
  'cardio-discard-confirm': () => commit(next => { next.timer = null; }, 'Сессия отменена'),
  'cardio-increase': () => {
    if (cardioAdvice(state, today())) {
      commit(next => { next.cardioExtra += 5; next.cardioSince = today(); }, 'К одному занятию добавлено 5 минут');
    }
  },
  'nutrition-apply'() {
    const result = nutritionAdvice(state, today());
    if (!result?.next) return;
    showDialog('Применить цель?', `<p>${result.reason}</p><p class="change">${phases[result.next.id]} · <b>${fmt(result.next.kcal)} ккал/сутки</b></p>${button('Подтвердить', 'nutrition-confirm', 'solid')}`);
  },
  'nutrition-confirm'() {
    const result = nutritionAdvice(state, today());
    if (!result?.next) return;
    commit(next => {
      next.phaseChanges.unshift({ from: next.phase, reason: result.reason });
      next.phase = { ...result.next, since: today() };
    }, 'Новая цель сохранена');
  },
  history: id => showWorkoutHistory(Number(id)),
};

document.addEventListener('click', event => {
  const node = event.target.closest('button[data-action]');
  if (node) actions[node.dataset.action]?.(node.dataset.id);
});

function number(data, key) {
  const value = data.get(key);
  return value == null || value === '' ? null : Number(value);
}

function profileSubmit(form, data) {
  const profile = {
    age: number(data, 'age'), height: number(data, 'height'), weight: number(data, 'weight'),
    goal: number(data, 'goal'), sex: data.get('sex'), days: number(data, 'days'), activity: number(data, 'activity'),
    visitMinutes: number(data, 'visitMinutes') ?? defaultVisitMinutes,
    gear: data.getAll('gear'), exclude: data.getAll('exclude'), nutrition: data.has('nutrition'),
  };
  const error = form.querySelector('.form-error');
  if (!Number.isInteger(profile.visitMinutes) || profile.visitMinutes < 20 || profile.visitMinutes > 180) {
    error.hidden = false;
    error.textContent = 'Укажи от 20 до 180 минут за визит.';
    return;
  }
  if (profile.goal > profile.weight || (profile.nutrition && profile.goal / (profile.height / 100) ** 2 < 18.5)) {
    error.hidden = false;
    error.textContent = profile.goal > profile.weight ? 'Введи начальный целевой вес на этапе похудения.' : 'Этот целевой вес ниже диапазона автоматического расчёта. Уточни цель или выбери режим дневника.';
    return;
  }
  const first = !state.profile || state.demo;
  if (commit(next => {
    if (first) Object.assign(next, startState(profile, today()));
    else {
      next.profile = profile;
      if (!profile.nutrition) next.phase = null;
      if (profile.nutrition && !next.phase) next.phase = startState(profile, today()).phase;
    }
  }, first ? 'План готов' : 'Настройки сохранены') && first) go('today');
}

document.addEventListener('submit', event => {
  const form = event.target.closest('form[data-form]');
  if (!form) return;
  event.preventDefault();
  const data = new FormData(form);
  switch (form.dataset.form) {
    case 'profile': profileSubmit(form, data); break;
    case 'backup-import': return importBackup(form, data.get('backup'));
    case 'planned-weight': {
      const weight = number(data, 'weight');
      if (!Number.isFinite(weight) || weight < 0 || weight > 600) return;
      commit(next => { (next.plannedWeights ??= {})[form.dataset.id] = weight; }, 'Вес на следующее занятие сохранён');
      break;
    }
    case 'recorded-set': {
      const [index, slotIndex, setIndex] = form.dataset.id.split(',').map(Number);
      const weight = number(data, 'weight');
      const reps = number(data, 'reps');
      if (!Number.isFinite(weight) || weight < 0 || weight > 600 ||
          !Number.isInteger(reps) || reps < 1 || reps > 60) return;
      if (commit(next => {
        const set = next.workouts[index]?.slots[slotIndex]?.sets[setIndex];
        if (set) Object.assign(set, { weight, reps });
      }, 'Подход сохранён. Рекорд и рекомендация пересчитаны.')) showWorkoutHistory(index);
      break;
    }
    case 'journal': commit(next => {
      const day = data.get('day');
      const entry = { ...next.entries[day] };
      for (const [, id] of journalData[form.dataset.id][1]) {
        const value = number(data, id);
        if (value == null) delete entry[id];
        else entry[id] = value;
      }
      if (Object.keys(entry).length) next.entries[day] = entry;
      else delete next.entries[day];
    }, 'Запись сохранена'); break;
    case 'set': commit(next => {
      const slot = currentSlot(next);
      if (slot.sets.length >= 2 || slot.pain) return;
      const rir = data.get('rir');
      slot.sets.push({ weight: number(data, 'weight'), reps: number(data, 'reps'), rir });
      const base = exerciseById[slot.id].isolation ? 90 : 150;
      next.workout.restUntil = Date.now() + (base + (rir === 'low' ? 30 : 0)) * 1000;
    }, 'Подход сохранён'); break;
    case 'cardio-start':
      if (commit(next => {
        const intensity = data.get('intensity') === 'easy' ? 'easy' : 'moderate';
        next.timer = { mode: data.get('mode'), goal: number(data, 'minutes'), seconds: 0, runningSince: Date.now(), intensity };
      })) cardioDialog();
      break;
    case 'cardio-finish': {
      const seconds = elapsed(state.timer, Date.now());
      if (seconds < 10) { notify('Добавь короткую сессию вручную или продолжи таймер.'); return; }
      commit(next => {
        next.cardio.unshift({ day: today(), seconds, mode: next.timer.mode, intensity: data.get('intensity') });
        next.timer = null;
      }, 'Кардио сохранено');
      break;
    }
    case 'cardio-manual': commit(next => {
      next.cardio.unshift({ day: today(), seconds: number(data, 'minutes') * 60, mode: data.get('mode'), intensity: data.get('intensity') });
    }, 'Кардио сохранено'); break;
  }
});

document.addEventListener('change', event => {
  if (event.target.matches('form[data-form="journal"] input[name="day"]') && event.target.validity.valid) {
    journal(event.target.form.dataset.id, event.target.value);
  }
});
document.addEventListener('input', event => {
  if (event.target.matches('#set-form input[name="weight"]')) {
    document.getElementById('warmup-list').innerHTML = warmupLine(exerciseById[currentSlot(state).id], event.target.valueAsNumber);
  }
});

setInterval(() => {
  const now = Date.now();
  const rest = document.querySelector('[data-clock="rest"]');
  if (rest && state.workout) rest.textContent = clock(Math.ceil(((state.workout.restUntil ?? now) - now) / 1000));
  const cardio = document.querySelector('[data-clock="cardio"]');
  if (cardio && state.timer) cardio.textContent = clock(elapsed(state.timer, now));
}, 250);
render();

function showOfflineStatus(ready) {
  offlineReady = ready;
  offlineStatus = ready ? 'Готово к работе без интернета' : 'Офлайн-доступ пока не подготовлен';
  const status = document.querySelector('[data-offline-ready]');
  if (!status) return;
  status.dataset.offlineReady = String(ready);
  status.textContent = offlineStatus;
}

function checkOffline() {
  const worker = navigator.serviceWorker.controller;
  if (!worker) return;
  const { port1, port2 } = new MessageChannel();
  const timeout = setTimeout(() => {
    port1.close();
    showOfflineStatus(false);
  }, 3000);
  port1.onmessage = event => {
    clearTimeout(timeout);
    port1.close();
    showOfflineStatus(event.data === true);
  };
  worker.postMessage('forma-offline-status', [port2]);
}

if (workerAvailable) {
  let activeWorker = navigator.serviceWorker.controller;
  navigator.serviceWorker.addEventListener('controllerchange', () => {
    const worker = navigator.serviceWorker.controller;
    if (activeWorker && worker && activeWorker !== worker) {
      updateReady = true;
      document.querySelector('[data-action="reload-release"]').hidden = false;
    }
    activeWorker = worker;
    checkOffline();
  });
  checkOffline();
  navigator.serviceWorker.register('./sw.js', { updateViaCache: 'none' }).then(registration => {
    if (registration.installing && !navigator.serviceWorker.controller) {
      const worker = registration.installing;
      worker.addEventListener('statechange', () => {
        if (worker.state === 'redundant' && !navigator.serviceWorker.controller) showOfflineStatus(false);
      });
    }
    let updateCheckedAt = Date.now();
    document.addEventListener('visibilitychange', () => {
      if (document.hidden || !navigator.onLine || Date.now() - updateCheckedAt < 30000) return;
      updateCheckedAt = Date.now();
      registration.update().catch(() => {
        // A failed check leaves the current offline release active.
      });
    });
    checkOffline();
  }).catch(() => {
    if (navigator.serviceWorker.controller) checkOffline();
    else showOfflineStatus(false);
  });
}
