import 'package:flutter/material.dart';
import 'design_system.dart';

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
      _pages.nextPage(
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      );
    } else {
      widget.onFinish();
    }
  }

  Widget _tipCard(IconData icon, String title, String desc) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: dCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: Colors.white, size: 20),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                dText(title, size: 15, weight: FontWeight.w700),
                const SizedBox(height: 2),
                dText(desc, size: 13, color: kMuted),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _slide({
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? extra,
  }) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      children: [
        const SizedBox(height: 28),
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: kCard,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 1.2),
            ),
            child: Icon(icon, color: Colors.white, size: 26),
          ),
        ),
        const SizedBox(height: 24),
        dText(title, size: 32, weight: FontWeight.w800, height: 1.18),
        const SizedBox(height: 12),
        dText(subtitle, size: 15, color: kMuted),
        if (extra != null) ...[const SizedBox(height: 24), extra],
      ],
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
              padding: const EdgeInsets.fromLTRB(24, 12, 16, 0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  dText(
                    '${_index + 1} / $_total',
                    size: 13,
                    color: kMuted,
                    weight: FontWeight.w700,
                  ),
                  TextButton(
                    onPressed: widget.onFinish,
                    child: const Text(
                      'Skip',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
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
                    title: 'Welcome to\nMinimalist Smartphone',
                    subtitle:
                        'A quiet, one-handed home screen designed to reduce distractions and move gently with the weather and seasons.',
                  ),
                  _slide(
                    icon: Icons.sort_by_alpha,
                    title: 'One-handed\nA–Z wave',
                    subtitle:
                        'Slide your thumb along the A–Z edge rail to jump straight to any letter, then scroll freely through neighboring letters.',
                    extra: Column(
                      children: [
                        _tipCard(
                          Icons.star_border,
                          'Pin favorites',
                          'Long-press any app to pin it, add a mindful pause, block, or hide it.',
                        ),
                        _tipCard(
                          Icons.keyboard_return,
                          'Back to favorites',
                          'Slide up to ☆, tap Favorites, or press Home.',
                        ),
                      ],
                    ),
                  ),
                  _slide(
                    icon: Icons.touch_app_outlined,
                    title: 'Gestures &\nquick taps',
                    subtitle:
                        'Everything on the home screen is built for effortless one-handed reach:',
                    extra: Column(
                      children: [
                        _tipCard(
                          Icons.south,
                          'Swipe down',
                          'Instant app search & built-in calculator.',
                        ),
                        _tipCard(
                          Icons.west,
                          'Swipe left',
                          'Digital Wellbeing, time cost & scroll metrics.',
                        ),
                        _tipCard(
                          Icons.east,
                          'Swipe right',
                          'Preferences, clock & weather atmospheres.',
                        ),
                        _tipCard(
                          Icons.ads_click,
                          'Tap header items',
                          'Clock → Alarms · Date → Calendar · Temp → Forecast.',
                        ),
                      ],
                    ),
                  ),
                  _slide(
                    icon: Icons.verified_user_outlined,
                    title: 'Focus & mindful\nmetrics',
                    subtitle:
                        'Block distracting apps system-wide with Precision mode, track screen time and scroll distance — all stored locally on your phone.',
                    extra: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        OutlinedButton(
                          onPressed: widget.onOpenUsageSettings,
                          child: const Text('Allow screen time'),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton(
                          onPressed: widget.onOpenAccessibilitySettings,
                          child: const Text('Enable Precision mode'),
                        ),
                      ],
                    ),
                  ),
                  _slide(
                    icon: Icons.home_outlined,
                    title: 'You’re all set',
                    subtitle:
                        'Customize your clock style, snowfall/freeze/cold/sun/hot animations, lock screen, and blocking schedules anytime in Preferences.',
                    extra: !widget.isDefaultLauncher
                        ? OutlinedButton.icon(
                            onPressed: widget.onSetDefaultLauncher,
                            icon: const Icon(
                              Icons.check_circle_outline,
                              size: 18,
                            ),
                            label: const Text('Set as default home screen'),
                          )
                        : null,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 10, 24, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(_total, (i) {
                      final active = i == _index;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: active ? 22 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: active ? Colors.white : kCard,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _next,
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
