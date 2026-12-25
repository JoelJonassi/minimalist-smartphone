import 'dart:math' as math;
import 'package:flutter/material.dart';

void main() => runApp(const App());

const card = Color(0xFF2A2A2A), sheet = Color(0xFF1C1C1C), muted = Color(0xFFA6A6A6);
const apps = ['YouTube', 'Block Blast!', 'Candy Crush Saga', 'Checkers', 'Clash Royale',
  'Imposter', 'MONOPOLY GO', 'Pinterest', 'Play Magnus', 'Snapchat'];

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: Colors.black,
          colorScheme: const ColorScheme.dark(primary: Colors.white, onPrimary: Colors.black, surface: Colors.black),
          appBarTheme: const AppBarTheme(backgroundColor: Colors.black, centerTitle: true),
          filledButtonTheme: FilledButtonThemeData(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54))),
          outlinedButtonTheme: OutlinedButtonThemeData(
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(54), side: const BorderSide(color: Colors.white))),
        ),
        home: const HomeScreen(),
      );
}

void go(BuildContext c, Widget w) => Navigator.push(c, MaterialPageRoute(builder: (_) => w));

Widget text(String s, {double size = 15, Color color = Colors.white, FontWeight weight = FontWeight.w500}) =>
    Text(s, style: TextStyle(fontSize: size, color: color, fontWeight: weight, height: 1.4));

Widget box(Widget child, {Color color = card}) => Material(
    color: color,
    borderRadius: BorderRadius.circular(20),
    child: Padding(padding: const EdgeInsets.all(16), child: child));

/// Page with staggered fade-up content and an optional pinned bottom area.
class Screen extends StatelessWidget {
  const Screen({super.key, this.title, required this.children, this.bottom, this.actions});
  final String? title;
  final List<Widget> children;
  final Widget? bottom;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      appBar: title == null ? null : AppBar(title: Text(title!), actions: actions),
      body: SafeArea(
        child: Column(children: [
          Expanded(
            child: ListView(padding: const EdgeInsets.all(20), children: [
              for (var i = 0; i < children.length; i++)
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: still ? 1 : 0, end: 1),
                  duration: const Duration(milliseconds: 800),
                  curve: Interval(math.min(i * 0.07, 0.4), 1, curve: Curves.easeOut),
                  builder: (_, v, child) => Opacity(
                      opacity: v, child: Transform.translate(offset: Offset(0, 16 * (1 - v)), child: child)),
                  child: Padding(padding: const EdgeInsets.only(bottom: 14), child: children[i]),
                ),
            ]),
          ),
          if (bottom != null) Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 16), child: bottom),
        ]),
      ),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final screens = <String, Widget>{
      'Time cost': const CostScreen(),
      'Precision mode': const PrecisionScreen(),
      'Notifications': const NotificationsScreen(),
      'Block now': const BlockScreen(title: 'Block now', initial: 5),
      '7-day detox': const BlockScreen(title: '7-day detox', initial: 8),
      'No screen evening': const ScheduleScreen(
          title: 'No screen evening', start: TimeOfDay(hour: 21, minute: 45), end: TimeOfDay(hour: 0, minute: 30)),
      'Mindful morning': const ScheduleScreen(
          title: 'Mindful morning', start: TimeOfDay(hour: 6, minute: 30), end: TimeOfDay(hour: 9, minute: 0)),
    };
    return Screen(children: [
      const TextField(
          decoration: InputDecoration(hintText: 'Search apps', suffixIcon: Icon(Icons.search), filled: true, fillColor: card)),
      box(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        text('Allow background running', size: 17, weight: FontWeight.w700),
        text('Android 15 and later needs this to keep features working.', color: muted),
        const SizedBox(height: 12),
        FilledButton(onPressed: () {/* TODO: request permission */}, child: const Text('Allow')),
      ])),
      text('Screens', size: 13, color: muted),
      for (final e in screens.entries)
        ListTile(
            contentPadding: EdgeInsets.zero,
            title: text(e.key, size: 24),
            onTap: () => go(context, e.value)),
    ]);
  }
}

class CostScreen extends StatelessWidget {
  const CostScreen({super.key});
  Widget line(String a, String b) => Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [text(a), text(b, size: 18, weight: FontWeight.w700)]);
  @override
  Widget build(BuildContext context) => Screen(
        bottom: FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Next')),
        children: [
          const SizedBox(height: 40),
          text('Without minimalist phone', color: muted),
          text('You could lose up to 7 hours a day to your phone.', size: 34, weight: FontWeight.w800),
          box(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            line('Time per day', '7 h'),
            line('Hourly wage', '€10'),
            line('Days', '30'),
            text('€2,100', size: 52, weight: FontWeight.w800),
            text('worth of time per month', color: muted),
          ])),
        ],
      );
}

class PrecisionScreen extends StatefulWidget {
  const PrecisionScreen({super.key});
  @override
  State<PrecisionScreen> createState() => _PrecisionState();
}

class _PrecisionState extends State<PrecisionScreen> {
  bool active = true;
  @override
  Widget build(BuildContext context) => Screen(
        title: 'Precision mode',
        bottom: FilledButton(onPressed: () {/* TODO: open accessibility settings */}, child: const Text('Open settings')),
        children: [
          text('Allow accessibility access', size: 26, weight: FontWeight.w800),
          text('Precision mode needs this permission to work.', color: muted),
          for (final s in [
            '1.  Tap Open settings below.',
            '2.  Tap Installed apps or Downloaded services, then minimalist phone.',
            '3.  Turn its switch on. Keep the shortcut off.',
          ])
            box(text(s)),
          SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Precision mode active'),
              value: active,
              onChanged: (v) => setState(() => active = v)),
        ],
      );
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsState();
}

class _NotificationsState extends State<NotificationsScreen> {
  // Sample data. Replace with your notification listener.
  final items = [
    ('Google', '04:17', 'The Hacker News', 'Attacker uses AI to hijack five download sites to spread Windows malware'),
    ('LinkedIn', '10:19', 'New post', 'Christmas morning kernel check…'),
  ];
  @override
  Widget build(BuildContext context) => Screen(
        title: 'Notifications',
        bottom: OutlinedButton(onPressed: () => setState(items.clear), child: const Text('Clear all')),
        children: [
          if (items.isEmpty) text('No filtered notifications.', color: muted),
          for (final (app, time, head, body) in items)
            box(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              text('$app, $time', size: 12, color: muted),
              text(head, size: 17, weight: FontWeight.w700),
              text(body, color: muted),
            ])),
        ],
      );
}

class AppPills extends StatefulWidget {
  const AppPills({super.key});
  @override
  State<AppPills> createState() => _AppPillsState();
}

class _AppPillsState extends State<AppPills> {
  final selected = [...apps];
  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 4, children: [
        for (final a in selected)
          InputChip(
            label: Text(a, style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w600)),
            backgroundColor: Colors.white,
            deleteIconColor: Colors.black,
            shape: const StadiumBorder(),
            onDeleted: () => setState(() => selected.remove(a)),
          ),
      ]);
}

class BlockScreen extends StatefulWidget {
  const BlockScreen({super.key, required this.title, required this.initial});
  final String title;
  final int initial;
  @override
  State<BlockScreen> createState() => _BlockState();
}

class _BlockState extends State<BlockScreen> {
  static const steps = ['1 hour', '2 hours', '4 hours', '8 hours', '12 hours', '24 hours',
    '2 days', '3 days', '7 days', '14 days', '30 days'];
  late int index = widget.initial;
  @override
  Widget build(BuildContext context) => Screen(
        title: widget.title,
        bottom: SlideToBlock(onDone: () {/* TODO: start blocking */}),
        children: [
          box(text('YouTube: 3 h 51 min in the last 7 days', size: 17)),
          Center(child: text(steps[index], size: 32, weight: FontWeight.w800)),
          Slider(
              value: index.toDouble(),
              max: 10,
              divisions: 10,
              label: steps[index],
              onChanged: (v) => setState(() => index = v.round())),
          const AppPills(),
        ],
      );
}

class SlideToBlock extends StatefulWidget {
  const SlideToBlock({super.key, required this.onDone});
  final VoidCallback onDone;
  @override
  State<SlideToBlock> createState() => _SlideState();
}

class _SlideState extends State<SlideToBlock> with SingleTickerProviderStateMixin {
  late final loop = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));
  double p = 0;
  bool dragging = false, done = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? loop.stop() : loop.repeat();
  }

  @override
  void dispose() {
    loop.dispose();
    super.dispose();
  }

  void complete() {
    if (done) return;
    setState(() {
      p = 1;
      done = true;
    });
    widget.onDone();
  }

  void release() {
    dragging = false;
    if (p > 0.9) {
      complete();
    } else {
      setState(() => p = 0);
    }
  }

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: done ? 'Blocked' : 'Slide to block',
        onTap: complete,
        excludeSemantics: true,
        child: LayoutBuilder(builder: (context, c) {
          final travel = c.maxWidth - 64;
          final speed = Duration(milliseconds: dragging ? 0 : 300);
          return GestureDetector(
            onHorizontalDragStart: (_) => setState(() => dragging = true),
            onHorizontalDragUpdate: (d) {
              if (!done) setState(() => p = (p + d.delta.dx / travel).clamp(0, 1));
            },
            onHorizontalDragEnd: (_) => release(),
            onHorizontalDragCancel: release,
            child: Container(
              height: 64,
              decoration: BoxDecoration(
                  color: sheet, borderRadius: BorderRadius.circular(32), border: Border.all(color: muted)),
              child: Stack(children: [
                AnimatedContainer(
                    duration: speed,
                    width: 62 + travel * p,
                    decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(32))),
                Center(
                  child: AnimatedBuilder(
                    animation: loop,
                    builder: (_, child) => ShaderMask(
                      shaderCallback: (r) {
                        final x = loop.value * 3 - 1.5;
                        return LinearGradient(
                                begin: Alignment(x - 0.6, 0),
                                end: Alignment(x + 0.6, 0),
                                colors: const [muted, Colors.white, muted])
                            .createShader(r);
                      },
                      child: child,
                    ),
                    child: text(done ? 'BLOCKED' : 'SLIDE TO BLOCK', weight: FontWeight.w800),
                  ),
                ),
                AnimatedPositioned(
                  duration: speed,
                  curve: Curves.easeOutBack,
                  left: 3 + travel * p,
                  top: 3,
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                    child: AnimatedBuilder(
                      animation: loop,
                      builder: (_, child) => Transform.translate(
                          offset: Offset(done ? 0 : 3 * math.sin(loop.value * 4 * math.pi), 0), child: child),
                      child: Icon(done ? Icons.check : Icons.arrow_forward, color: Colors.black),
                    ),
                  ),
                ),
              ]),
            ),
          );
        }),
      );
}

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key, required this.title, required this.start, required this.end});
  final String title;
  final TimeOfDay start, end;
  @override
  State<ScheduleScreen> createState() => _ScheduleState();
}

class _ScheduleState extends State<ScheduleScreen> {
  late TimeOfDay start = widget.start, end = widget.end;
  final days = List.filled(7, true);
  bool remind = false;

  String fmt(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  Future<void> pick(bool isStart) async {
    final t = await showTimePicker(context: context, initialTime: isStart ? start : end);
    if (t != null && mounted) setState(() => isStart ? start = t : end = t);
  }

  @override
  Widget build(BuildContext context) => Screen(
        title: widget.title,
        bottom: Row(children: [
          Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel'))),
          const SizedBox(width: 12),
          Expanded(child: FilledButton(onPressed: () {/* TODO: save */ Navigator.pop(context);}, child: const Text('Save'))),
        ]),
        children: [
          Center(
            child: SizedBox.square(
              dimension: 280,
              child: Stack(alignment: Alignment.center, children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: MediaQuery.disableAnimationsOf(context) ? 1 : 0, end: 1),
                  duration: const Duration(seconds: 1),
                  curve: Curves.easeOut,
                  builder: (_, v, __) => CustomPaint(size: const Size.square(280), painter: Dial(start, end, v)),
                ),
                Column(mainAxisSize: MainAxisSize.min, children: [
                  for (final isStart in [true, false])
                    TextButton(
                      onPressed: () => pick(isStart),
                      child: text('${isStart ? 'Start' : 'End'}  ${fmt(isStart ? start : end)}',
                          size: 24, weight: FontWeight.w700),
                    ),
                ]),
              ]),
            ),
          ),
          box(
            color: sheet,
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                for (var i = 0; i < 7; i++)
                  GestureDetector(
                    onTap: () => setState(() => days[i] = !days[i]),
                    child: Semantics(
                      button: true,
                      selected: days[i],
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 36,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: days[i] ? const Color(0xFF555555) : Colors.transparent,
                            border: Border.all(color: muted)),
                        child: text('MTWTFSS'[i], weight: FontWeight.w800),
                      ),
                    ),
                  ),
              ]),
              SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Notify me 10 min before start'),
                  value: remind,
                  onChanged: (v) => setState(() => remind = v)),
              text('Block these apps', color: muted),
              const AppPills(),
            ]),
          ),
        ],
      );
}

class Dial extends CustomPainter {
  Dial(this.start, this.end, this.progress);
  final TimeOfDay start, end;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 20;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 30
      ..color = card;
    canvas.drawCircle(c, r, paint);
    final a = start.hour * 60 + start.minute, b = end.hour * 60 + end.minute;
    // 12-hour face; assumes blocks shorter than 12 hours.
    final from = (a % 720) / 720 * 2 * math.pi - math.pi / 2;
    final sweep = ((b - a) % 720) / 720 * 2 * math.pi * progress;
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), from, sweep, false, paint..color = Colors.white);
    final knob = Paint()..color = Colors.white;
    for (final angle in [from, from + sweep]) {
      final o = c + Offset(math.cos(angle), math.sin(angle)) * r;
      canvas.drawCircle(o, 18, knob);
      canvas.drawCircle(o, 6, Paint()..color = Colors.black);
    }
  }

  @override
  bool shouldRepaint(Dial old) => old.start != start || old.end != end || old.progress != progress;
}
