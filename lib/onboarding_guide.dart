import 'package:flutter/material.dart';

class OnboardingGuide extends StatefulWidget {
  const OnboardingGuide({
    super.key,
    required this.accent,
    required this.isDefaultLauncher,
    required this.onSetDefaultLauncher,
    required this.onOpenUsageSettings,
    required this.onOpenAccessibilitySettings,
    required this.onFinish,
  });

  final Color accent;
  final bool isDefaultLauncher;
  final VoidCallback onSetDefaultLauncher;
  final VoidCallback onOpenUsageSettings;
  final VoidCallback onOpenAccessibilitySettings;
  final VoidCallback onFinish;

  @override
  State<OnboardingGuide> createState() => _OnboardingGuideState();
}

class _OnboardingGuideState extends State<OnboardingGuide> {
  final _pages = PageController();
  int _index = 0;
  static const _total = 5;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _next() {
    if (_index < _total - 1) {
      _pages.nextPage(duration: const Duration(milliseconds: 240), curve: Curves.easeOut);
    } else {
      widget.onFinish();
    }
  }

  Widget _tipRow(IconData icon, String title, String desc) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: widget.accent, size: 20),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w400)),
                  const SizedBox(height: 2),
                  Text(desc, style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.35)),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _slide({
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? extra,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: const Color(0xff141414),
              shape: BoxShape.circle,
              border: Border.all(color: widget.accent.withAlpha(140)),
            ),
            child: Icon(icon, color: widget.accent, size: 28),
          ),
          const SizedBox(height: 24),
          Text(title, style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w300)),
          const SizedBox(height: 12),
          Text(
            subtitle,
            style: const TextStyle(color: Colors.white70, fontSize: 15, height: 1.5, fontWeight: FontWeight.w300),
          ),
          if (extra != null) ...[
            const SizedBox(height: 24),
            extra,
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _index == _total - 1;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 12, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${_index + 1} / $_total',
                    style: const TextStyle(color: Colors.white60, fontSize: 13),
                  ),
                  TextButton(
                    onPressed: widget.onFinish,
                    child: const Text('Skip', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w300)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (i) => setState(() => _index = i),
                children: [
                  _slide(
                    icon: Icons.ac_unit,
                    title: 'Welcome to\nSeason Launcher',
                    subtitle:
                        'A quiet, one-handed home screen designed to reduce distractions and move gently with the weather and seasons.',
                  ),
                  _slide(
                    icon: Icons.sort_by_alpha,
                    title: 'One-handed A–Z wave',
                    subtitle:
                        'Slide your thumb along the A–Z edge rail to jump straight to any letter, then scroll freely through neighboring letters.',
                    extra: Column(
                      children: [
                        _tipRow(Icons.star_border, 'Pin favorites', 'Long-press any app to pin it to your home list, add a mindful pause, or hide it.'),
                        _tipRow(Icons.keyboard_return, 'Back to favorites', 'Slide up to ☆, tap Favorites, or press Home.'),
                      ],
                    ),
                  ),
                  _slide(
                    icon: Icons.touch_app_outlined,
                    title: 'Gestures & quick taps',
                    subtitle: 'Everything on the home screen is built for effortless one-handed reach:',
                    extra: Column(
                      children: [
                        _tipRow(Icons.south, 'Swipe down', 'Instant app search & built-in calculator.'),
                        _tipRow(Icons.west, 'Swipe left', 'Open scroll distance & screen time metrics.'),
                        _tipRow(Icons.east, 'Swipe right', 'Open Preferences & clock/weather styles.'),
                        _tipRow(Icons.ads_click, 'Tap header items', 'Clock → Alarms · Date → Calendar · Temp → Forecast.'),
                      ],
                    ),
                  ),
                  _slide(
                    icon: Icons.bar_chart_rounded,
                    title: 'Mindful metrics',
                    subtitle:
                        'See how far you scroll in metres and how long you spend on your phone. All data stays strictly on your device.',
                    extra: Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        OutlinedButton(
                          onPressed: widget.onOpenUsageSettings,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white38),
                            shape: const StadiumBorder(),
                          ),
                          child: const Text('Allow screen time'),
                        ),
                        OutlinedButton(
                          onPressed: widget.onOpenAccessibilitySettings,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white38),
                            shape: const StadiumBorder(),
                          ),
                          child: const Text('Enable scroll tracker'),
                        ),
                      ],
                    ),
                  ),
                  _slide(
                    icon: Icons.home_outlined,
                    title: 'You’re all set',
                    subtitle:
                        'Customize your clock style, snowfall/freeze/cold/sun/hot animations, lock screen, and scroll limit anytime in Preferences.',
                    extra: !widget.isDefaultLauncher
                        ? OutlinedButton.icon(
                            onPressed: widget.onSetDefaultLauncher,
                            icon: const Icon(Icons.check_circle_outline, size: 18),
                            label: const Text('Set as default home screen'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: BorderSide(color: widget.accent),
                              shape: const StadiumBorder(),
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                            ),
                          )
                        : null,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 12, 28, 28),
              child: Row(
                children: [
                  Row(
                    children: List.generate(_total, (i) {
                      final active = i == _index;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        margin: const EdgeInsets.only(right: 6),
                        width: active ? 20 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: active ? widget.accent : Colors.white24,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      );
                    }),
                  ),
                  const Spacer(),
                  ElevatedButton(
                    onPressed: _next,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.black,
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
                    ),
                    child: Text(isLast ? 'Get started' : 'Next'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
