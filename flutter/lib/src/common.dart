import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'models.dart';

const paper = Color(0xfff7f7f0);
const canvas = Color(0xfffffefa);
const ink = Color(0xff1c2721);
const forest = Color(0xff172e24);
const muted = Color(0xff59665b);
const lime = Color(0xffd7f45a);
const divider = Color(0xffdce4d8);
const pale = Color(0xffeaf0e2);

ThemeData formaTheme() {
  final base = ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: forest,
      surface: paper,
      primary: forest,
    ),
    scaffoldBackgroundColor: paper,
    useMaterial3: true,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink),
    appBarTheme: const AppBarTheme(
      backgroundColor: paper,
      foregroundColor: ink,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: canvas,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: divider),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: divider),
      ),
      floatingLabelBehavior: FloatingLabelBehavior.always,
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: canvas,
      indicatorColor: pale,
      surfaceTintColor: Colors.transparent,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(44, 46),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(44, 44),
        side: const BorderSide(color: divider),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: forest),
  );
}

String shortDate(String day) => DateFormat('d MMM', 'ru').format(parseDay(day));
String fullDate(DateTime now) =>
    DateFormat('EEEE, d MMMM', 'ru').format(now.toLocal());

String durationText(int seconds) {
  final remaining = seconds < 0 ? 0 : seconds;
  final minutes = (remaining ~/ 60).toString().padLeft(2, '0');
  return '$minutes:${(remaining % 60).toString().padLeft(2, '0')}';
}

double? parseNumber(String? value) =>
    double.tryParse((value ?? '').trim().replaceAll(',', '.'));

class Section extends StatelessWidget {
  const Section(this.title, this.child, {super.key, this.trailing});
  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Material(
    color: canvas,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: divider),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Padding(
      padding: const EdgeInsets.all(17),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.45,
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          child,
        ],
      ),
    ),
  );
}

class LabelPill extends StatelessWidget {
  const LabelPill(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: pale,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      child: Text(
        text,
        style: const TextStyle(
          color: forest,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
  );
}

class PageHeading extends StatelessWidget {
  const PageHeading(this.title, {super.key, this.label, this.caption});
  final String title;
  final String? label;
  final String? caption;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 5,
    children: [
      if (label != null)
        Text(
          label!.toUpperCase(),
          style: const TextStyle(
            color: muted,
            fontSize: 11,
            letterSpacing: 1.1,
            fontWeight: FontWeight.w700,
          ),
        ),
      Text(
        title,
        style: const TextStyle(
          fontSize: 41,
          height: 1,
          letterSpacing: -2.2,
          fontWeight: FontWeight.w800,
        ),
      ),
      if (caption != null)
        Text(caption!, style: const TextStyle(color: muted, height: 1.4)),
    ],
  );
}

class HeroBlock extends StatelessWidget {
  const HeroBlock({
    super.key,
    required this.label,
    required this.title,
    required this.caption,
    required this.action,
    this.secondary,
    this.large = false,
  });
  final String label;
  final String title;
  final String caption;
  final Widget action;
  final Widget? secondary;
  final bool large;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(25),
    child: ColoredBox(
      color: forest,
      child: Stack(
        children: [
          Positioned(
            top: large ? -45 : 13,
            right: -40,
            child: CustomPaint(
              size: Size.square(large ? 224 : 169),
              painter: const _Rings(),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              19,
              large ? 83 : 22,
              large ? 30 : 39,
              20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  style: const TextStyle(
                    color: lime,
                    fontSize: 10,
                    letterSpacing: 1,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  title,
                  style: TextStyle(
                    color: canvas,
                    fontSize: large ? 59 : 32,
                    height: 1,
                    letterSpacing: large ? -3.2 : -1.35,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 9),
                Text(
                  caption,
                  style: const TextStyle(color: Color(0xffd5e0d1), height: 1.4),
                ),
                const SizedBox(height: 17),
                action,
                ?secondary,
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _Rings extends CustomPainter {
  const _Rings();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final color = const Color(0xffd7f45a);
    final stroke = Paint()
      ..color = color.withValues(alpha: .44)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    for (final ratio in [.49, .40, .31, .22]) {
      canvas.drawCircle(center, size.width * ratio, stroke);
    }
    canvas.drawCircle(center, size.width * .14, Paint()..color = color);
    final arrow = Paint()
      ..color = forest
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    final side = size.width * .055;
    final upper = center + Offset(side, -side);
    canvas.drawLine(center + Offset(-side, side), upper, arrow);
    canvas.drawLine(upper, upper + Offset(0, side * 1.35), arrow);
    canvas.drawLine(upper, upper.translate(-side * 1.35, 0), arrow);
  }

  @override
  bool shouldRepaint(_Rings oldDelegate) => false;
}

class Metric extends StatelessWidget {
  const Metric(this.value, this.label, {super.key});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 3,
    children: [
      Text(
        value,
        style: const TextStyle(
          fontSize: 24,
          height: 1.12,
          letterSpacing: -.9,
          fontWeight: FontWeight.w800,
        ),
      ),
      Text(label, style: const TextStyle(color: muted, fontSize: 12)),
    ],
  );
}

class LiveClock extends StatefulWidget {
  const LiveClock(this.remaining, {super.key, this.ticking = true});
  final int Function() remaining;
  final bool ticking;

  @override
  State<LiveClock> createState() => _LiveClockState();
}

class _LiveClockState extends State<LiveClock> {
  Timer? _timer;
  late int _last = widget.remaining();

  void _updateTimer() {
    _timer?.cancel();
    if (widget.ticking) {
      _timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
        final seconds = widget.remaining();
        if (seconds != _last && mounted) setState(() => _last = seconds);
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _updateTimer();
  }

  @override
  void didUpdateWidget(LiveClock oldWidget) {
    super.didUpdateWidget(oldWidget);
    _last = widget.remaining();
    if (oldWidget.ticking != widget.ticking) _updateTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(
    durationText(_last),
    style: const TextStyle(
      fontSize: 48,
      height: 1,
      letterSpacing: -1.9,
      fontWeight: FontWeight.w800,
      fontFeatures: [FontFeature.tabularFigures()],
    ),
  );
}

Future<bool> perform(
  BuildContext context,
  Future<void> Function() action, [
  String? success,
]) async {
  try {
    await action();
    if (context.mounted && success != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(success)));
    }
    return true;
  } catch (error) {
    if (context.mounted) {
      final message = error is StateError
          ? error.message
          : 'Не удалось сохранить запись. Попробуй ещё раз.';
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
    return false;
  }
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String detail, {
  String action = 'Подтвердить',
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(detail),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

Widget formColumn(List<Widget> children) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  spacing: 12,
  children: children,
);

String? validateNumber(
  String? value,
  num min,
  num max, {
  bool required = false,
  bool integer = false,
}) {
  if ((value ?? '').trim().isEmpty && !required) return null;
  final number = parseNumber(value);
  if (number == null ||
      !number.isFinite ||
      number < min ||
      number > max ||
      (integer && number != number.roundToDouble())) {
    return 'Введи число от $min до $max';
  }
  return null;
}

Widget numberInput({
  Key? key,
  required String label,
  required TextEditingController controller,
  required num min,
  required num max,
  bool integer = false,
  bool required = false,
  ValueChanged<String>? onChanged,
}) => TextFormField(
  key: key,
  controller: controller,
  decoration: InputDecoration(labelText: label),
  keyboardType: TextInputType.numberWithOptions(decimal: !integer),
  validator: (value) =>
      validateNumber(value, min, max, integer: integer, required: required),
  onChanged: onChanged,
);
