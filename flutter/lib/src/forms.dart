import 'package:material_ui/material_ui.dart';

import 'common.dart';
import 'models.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage(this.profile, {super.key, this.demo = false});
  final Profile? profile;
  final bool demo;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _form = GlobalKey<FormState>();
  late final _age = TextEditingController(text: widget.profile?.age.toString());
  late final _height = TextEditingController(
    text: widget.profile?.height.toString(),
  );
  late final _weight = TextEditingController(
    text: widget.profile?.weight.toString(),
  );
  late final _goal = TextEditingController(
    text: widget.profile?.goal.toString(),
  );
  late String _sex = widget.profile?.sex ?? 'm';
  late double _activity = widget.profile?.activity ?? 1.4;
  late int _days = widget.profile?.days ?? 3;
  late final Set<String> _gear = {
    ...(widget.profile?.gear ?? ['machine', 'dumbbell']),
  };
  late final Set<String> _excluded = {...?widget.profile?.exclude};
  late bool _nutrition = widget.profile?.nutrition ?? true;
  String? _error;

  @override
  void dispose() {
    for (final controller in [_age, _height, _weight, _goal]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final height = parseNumber(_height.text)!;
    final weight = parseNumber(_weight.text)!;
    final goal = parseNumber(_goal.text)!;
    if (goal > weight) {
      setState(
        () => _error =
            'Для этапа похудения целевой вес должен быть не выше текущего.',
      );
      return;
    }
    if (_nutrition && goal / ((height / 100) * (height / 100)) < 18.5) {
      setState(
        () => _error = 'Для такой цели доступен режим дневника. Отключи автоматический расчёт КБЖУ.',
      );
      return;
    }
    Navigator.pop(
      context,
      Profile(
        age: parseNumber(_age.text)!.toInt(),
        height: height,
        weight: weight,
        goal: goal,
        sex: _sex,
        activity: _activity,
        days: _days,
        gear: _gear.toList(),
        exclude: _excluded.toList(),
        nutrition: _nutrition,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.profile == null ? 'Новый план' : 'Настройки плана'),
    ),
    body: SafeArea(
      minimum: const EdgeInsets.all(16),
      child: Form(
        key: _form,
        child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            formColumn([
              if (widget.demo)
                const Text(
                  'При создании личного плана демонстрационные записи будут удалены.',
                ),
              const PageHeading(
                'Твой старт',
                caption: 'Цель, оборудование и доступные дни.',
              ),
              const SizedBox(height: 1),
              Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: numberInput(
                      key: const Key('profile-age'),
                      label: 'Возраст',
                      controller: _age,
                      min: 18,
                      max: 100,
                      integer: true,
                      required: true,
                    ),
                  ),
                  Expanded(
                    child: numberInput(
                      key: const Key('profile-height'),
                      label: 'Рост, см',
                      controller: _height,
                      min: 120,
                      max: 230,
                      required: true,
                    ),
                  ),
                ],
              ),
              Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: numberInput(
                      key: const Key('profile-weight'),
                      label: 'Вес сейчас, кг',
                      controller: _weight,
                      min: 35,
                      max: 300,
                      required: true,
                    ),
                  ),
                  Expanded(
                    child: numberInput(
                      key: const Key('profile-goal'),
                      label: 'Целевой вес, кг',
                      controller: _goal,
                      min: 35,
                      max: 300,
                      required: true,
                    ),
                  ),
                ],
              ),
              DropdownButtonFormField<String>(
                initialValue: _sex,
                decoration: const InputDecoration(labelText: 'Пол для расчёта'),
                items: const [
                  DropdownMenuItem(value: 'm', child: Text('Мужской')),
                  DropdownMenuItem(value: 'f', child: Text('Женский')),
                ],
                onChanged: (value) => _sex = value!,
              ),
              DropdownButtonFormField<double>(
                initialValue: _activity,
                decoration: const InputDecoration(
                  labelText: 'Бытовая активность',
                ),
                items: const [
                  DropdownMenuItem(value: 1.4, child: Text('Мало движения')),
                  DropdownMenuItem(value: 1.6, child: Text('Умеренная')),
                  DropdownMenuItem(value: 1.8, child: Text('Много движения')),
                ],
                onChanged: (value) => _activity = value!,
              ),
              DropdownButtonFormField<int>(
                initialValue: _days,
                decoration: const InputDecoration(
                  labelText: 'Дней силовых в неделю',
                ),
                items: const [
                  DropdownMenuItem(value: 2, child: Text('2 дня')),
                  DropdownMenuItem(value: 3, child: Text('3 дня')),
                ],
                onChanged: (value) => _days = value!,
              ),
              Section(
                'Оборудование',
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final item in equipment.entries)
                      FilterChip(
                        label: Text(item.value),
                        selected: _gear.contains(item.key),
                        onSelected: (selected) => setState(() {
                          if (selected) {
                            _gear.add(item.key);
                          } else {
                            _gear.remove(item.key);
                          }
                        }),
                      ),
                  ],
                ),
              ),
              Section(
                'Исключить движения',
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final item in movementGroups.entries)
                      FilterChip(
                        label: Text(item.value),
                        selected: _excluded.contains(item.key),
                        onSelected: (selected) => setState(() {
                          if (selected) {
                            _excluded.add(item.key);
                          } else {
                            _excluded.remove(item.key);
                          }
                        }),
                      ),
                  ],
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Рассчитать КБЖУ для похудения'),
                value: _nutrition,
                onChanged: (value) => setState(() => _nutrition = value),
              ),
              const Text(
                'При беременности, кормлении, РПП или лечебной диете выбери обычный дневник.',
                style: TextStyle(color: muted),
              ),
              if (_error != null)
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              FilledButton(
                key: const Key('save-profile'),
                onPressed: _save,
                child: Text(
                  widget.profile == null
                      ? 'Создать план'
                      : 'Сохранить настройки',
                ),
              ),
            ]),
          ],
        ),
      ),
    ),
  );
}

class JournalField {
  const JournalField(
    this.id,
    this.label,
    this.min,
    this.max, {
    this.integer = true,
  });
  final String id;
  final String label;
  final num min;
  final num max;
  final bool integer;
}

enum JournalKind {
  food('Итог питания', [
    JournalField('kcal', 'Калории, ккал', 100, 10000),
    JournalField('protein', 'Белки, г', 0, 1000),
    JournalField('fat', 'Жиры, г', 0, 1000),
    JournalField('carbs', 'Углеводы, г', 0, 1500),
  ]),
  body('Вес и талия', [
    JournalField('weight', 'Вес, кг', 35, 300, integer: false),
    JournalField('waist', 'Талия, см', 40, 250, integer: false),
  ]),
  recovery('Восстановление', [
    JournalField('sleep', 'Сон, ч', 0, 24, integer: false),
    JournalField('water', 'Вода, мл', 0, 12000),
    JournalField('steps', 'Шаги', 0, 100000),
  ]);

  const JournalKind(this.label, this.fields);
  final String label;
  final List<JournalField> fields;
}

typedef JournalInput = ({String day, Json fields});

class JournalPage extends StatefulWidget {
  const JournalPage(this.kind, this.diary, this.today, {super.key});
  final JournalKind kind;
  final Diary diary;
  final String today;

  @override
  State<JournalPage> createState() => _JournalPageState();
}

class _JournalPageState extends State<JournalPage> {
  final _form = GlobalKey<FormState>();
  late String _day = widget.today;

  late final _values = {
    for (final item in widget.kind.fields)
      item.id: TextEditingController(text: _fieldValue(item.id)),
  };

  String _fieldValue(String id) =>
      widget.diary.entries[_day]?.toJson()[id]?.toString() ?? '';

  @override
  void dispose() {
    for (final controller in _values.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final date = parseDay(_day);
    final limit = parseDay(widget.today);
    final selected = await showDatePicker(
      context: context,
      initialDate: DateTime(date.year, date.month, date.day),
      firstDate: DateTime(2020),
      lastDate: DateTime(limit.year, limit.month, limit.day),
    );
    if (selected == null || !mounted) return;
    setState(() {
      _day = dayKey(selected);
      for (final item in _values.entries) {
        item.value.text = _fieldValue(item.key);
      }
    });
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop<JournalInput>(context, (
      day: _day,
      fields: {
        for (final field in widget.kind.fields)
          field.id: field.integer
              ? parseNumber(_values[field.id]!.text)?.toInt()
              : parseNumber(_values[field.id]!.text),
      },
    ));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.kind.label)),
    body: SafeArea(
      minimum: const EdgeInsets.all(16),
      child: Form(
        key: _form,
        child: ListView(
          children: [
            formColumn([
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(
                  _day == widget.today
                      ? 'Сегодня, ${shortDate(_day)}'
                      : shortDate(_day),
                ),
              ),
              for (final item in widget.kind.fields)
                numberInput(
                  key: Key('journal-${item.id}'),
                  label: item.label,
                  controller: _values[item.id]!,
                  min: item.min,
                  max: item.max,
                  integer: item.integer,
                ),
              if (widget.kind == JournalKind.food)
                const Text(
                  'Для пересмотра цели учитываются дни с записанным итогом калорий.',
                  style: TextStyle(color: muted),
                ),
              FilledButton(
                key: const Key('save-entry'),
                onPressed: _save,
                child: const Text('Сохранить запись'),
              ),
            ]),
          ],
        ),
      ),
    ),
  );
}

Future<void> showTechnique(BuildContext context, Exercise exercise) =>
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      backgroundColor: canvas,
      useSafeArea: true,
      builder: (context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(19, 0, 19, 22 + 12),
        child: formColumn([
          Text(
            exercise.name,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
          ),
          for (final (index, cue) in exercise.cues.indexed)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 9,
              children: [
                LabelPill('${index + 1}'),
                Expanded(child: Text(cue)),
              ],
            ),
        ]),
      ),
    );
