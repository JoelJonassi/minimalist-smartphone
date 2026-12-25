import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Shared design tokens from `Minimalist phone redesign.html` & `improvements.dart`.
const Color kCard = Color(0xFF2A2A2A);
const Color kSheet = Color(0xFF1C1C1C);
const Color kTrack = Color(0xFF161616);
const Color kFill = Color(0xFF3A3A3A);
const Color kMuted = Color(0xFFA6A6A6);
const Color kActiveDay = Color(0xFF555555);

void showMinimalToast(
  BuildContext context,
  String message, {
  IconData icon = Icons.check_circle_outline,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 1800),
        backgroundColor: const Color(0xff242424),
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 22),
        shape: const StadiumBorder(),
        content: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18),
            const SizedBox(width: 9),
            Flexible(
              child: Text(
                message,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
}

ThemeData buildMinimalistTheme() => ThemeData(
  brightness: Brightness.dark,
  scaffoldBackgroundColor: Colors.black,
  colorScheme: const ColorScheme.dark(
    primary: Colors.white,
    onPrimary: Colors.black,
    surface: Colors.black,
    onSurface: Colors.white,
    secondary: Colors.white,
    onSecondary: Colors.black,
  ),
  appBarTheme: const AppBarTheme(
    backgroundColor: Colors.black,
    foregroundColor: Colors.white,
    elevation: 0,
    scrolledUnderElevation: 0,
    centerTitle: true,
    titleTextStyle: TextStyle(
      color: Colors.white,
      fontSize: 20,
      fontWeight: FontWeight.w700,
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      backgroundColor: Colors.white,
      foregroundColor: Colors.black,
      disabledBackgroundColor: kCard,
      disabledForegroundColor: kMuted,
      minimumSize: const Size.fromHeight(54),
      shape: const StadiumBorder(),
      textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: Colors.white,
      minimumSize: const Size.fromHeight(50),
      shape: const StadiumBorder(),
      side: const BorderSide(color: Colors.white, width: 1),
      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
    ),
  ),
  sliderTheme: const SliderThemeData(
    activeTrackColor: Colors.white,
    inactiveTrackColor: kCard,
    thumbColor: Colors.white,
    overlayColor: Color(0x26FFFFFF),
    trackHeight: 4,
  ),
  switchTheme: SwitchThemeData(
    thumbColor: WidgetStateProperty.resolveWith(
      (states) =>
          states.contains(WidgetState.selected) ? Colors.black : Colors.white,
    ),
    trackColor: WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.selected)
          ? Colors.white
          : const Color(0xFF666666),
    ),
    trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
  ),
);

Text dText(
  String s, {
  double size = 15,
  Color color = Colors.white,
  FontWeight weight = FontWeight.w500,
  double height = 1.4,
  TextAlign? align,
  int? maxLines,
  TextOverflow? overflow,
}) => Text(
  s,
  textAlign: align,
  maxLines: maxLines,
  overflow: overflow,
  style: TextStyle(
    fontSize: size,
    color: color,
    fontWeight: weight,
    height: height,
  ),
);

/// Rounded `#2A2A2A` card with optional crisp white border for high-priority prompts.
Widget dCard({
  required Widget child,
  Color color = kCard,
  bool outlined = false,
  EdgeInsetsGeometry padding = const EdgeInsets.all(16),
  double radius = 20,
}) => Container(
  padding: padding,
  decoration: BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(radius),
    border: outlined ? Border.all(color: Colors.white, width: 1) : null,
  ),
  child: child,
);

/// Circular `44x44` back button matching the redesign header bar.
class DesignBackButton extends StatelessWidget {
  const DesignBackButton({super.key, this.onPressed, this.surface = true});
  final VoidCallback? onPressed;
  final bool surface;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Back',
    child: Material(
      color: surface ? kCard : Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed ?? () => Navigator.of(context).maybePop(),
        child: const SizedBox(
          width: 44,
          height: 44,
          child: Icon(Icons.arrow_back, color: Colors.white, size: 20),
        ),
      ),
    ),
  );
}

/// Redesign header bar: circular back button, title, optional trailing actions.
class DesignHeader extends StatelessWidget {
  const DesignHeader({
    super.key,
    required this.title,
    this.centered = false,
    this.surfaceBack = true,
    this.trailing,
  });

  final String title;
  final bool centered;
  final bool surfaceBack;
  final List<Widget>? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
    child: Row(
      children: [
        DesignBackButton(surface: surfaceBack),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            textAlign: centered ? TextAlign.center : TextAlign.left,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white,
              fontSize: centered ? 20 : 22,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (trailing != null)
          ...trailing!
        else if (centered)
          const SizedBox(width: 44),
      ],
    ),
  );
}

/// Staggered fade-up screen shell from `improvements.dart` & HTML redesign.
class DesignScreen extends StatelessWidget {
  const DesignScreen({
    super.key,
    this.title,
    this.centeredTitle = false,
    this.surfaceBack = true,
    this.trailing,
    required this.children,
    this.bottom,
    this.padding = const EdgeInsets.fromLTRB(20, 10, 20, 16),
    this.gap = 14,
  });

  final String? title;
  final bool centeredTitle;
  final bool surfaceBack;
  final List<Widget>? trailing;
  final List<Widget> children;
  final Widget? bottom;
  final EdgeInsetsGeometry padding;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            if (title != null)
              DesignHeader(
                title: title!,
                centered: centeredTitle,
                surfaceBack: surfaceBack,
                trailing: trailing,
              ),
            Expanded(
              child: ListView(
                padding: padding,
                children: [
                  for (var i = 0; i < children.length; i++)
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: still ? 1 : 0, end: 1),
                      duration: const Duration(milliseconds: 520),
                      curve: Interval(
                        math.min(i * 0.06, 0.36),
                        1,
                        curve: Curves.easeOut,
                      ),
                      builder: (_, v, child) => Opacity(
                        opacity: v,
                        child: Transform.translate(
                          offset: Offset(0, 16 * (1 - v)),
                          child: child,
                        ),
                      ),
                      child: Padding(
                        padding: EdgeInsets.only(
                          bottom: i == children.length - 1 ? 0 : gap,
                        ),
                        child: children[i],
                      ),
                    ),
                ],
              ),
            ),
            if (bottom != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: bottom,
              ),
          ],
        ),
      ),
    );
  }
}

/// Two-column white pill app chip grid matching `Block_now.html` & `No_screen_evening.html`.
class AppPillGrid extends StatelessWidget {
  const AppPillGrid({
    super.key,
    required this.items,
    required this.onRemove,
    this.emptyText = 'No apps selected.',
  });

  final List<({String id, String name})> items;
  final ValueChanged<String> onRemove;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return dText(emptyText, size: 14, color: kMuted);
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final colWidth = (constraints.maxWidth - 8) / 2;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: items.map((item) {
            return Semantics(
              button: true,
              label: 'Remove ${item.name}',
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                child: InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () => onRemove(item.id),
                  child: Container(
                    width: colWidth,
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.black,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(Icons.close, color: Colors.black, size: 16),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }
}

/// Shimmering pill slider matching `.sl` in `Minimalist phone redesign.html` & `improvements.dart`.
class SlideToBlock extends StatefulWidget {
  const SlideToBlock({
    super.key,
    required this.onDone,
    this.enabled = true,
    this.label = 'SLIDE TO BLOCK',
    this.doneLabel = 'BLOCKED',
  });

  final Future<void> Function() onDone;
  final bool enabled;
  final String label;
  final String doneLabel;

  @override
  State<SlideToBlock> createState() => _SlideToBlockState();
}

class _SlideToBlockState extends State<SlideToBlock>
    with SingleTickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  double _p = 0;
  bool _dragging = false;
  bool _done = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) || !widget.enabled) {
      _loop.stop();
    } else if (!_loop.isAnimating) {
      _loop.repeat();
    }
  }

  @override
  void didUpdateWidget(SlideToBlock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled &&
        !MediaQuery.disableAnimationsOf(context) &&
        !_loop.isAnimating) {
      _loop.repeat();
    } else if (!widget.enabled && _loop.isAnimating) {
      _loop.stop();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  Future<void> _complete() async {
    if (_done || !widget.enabled) return;
    HapticFeedback.mediumImpact();
    setState(() {
      _p = 1;
      _done = true;
    });
    await widget.onDone();
    await Future.delayed(const Duration(milliseconds: 900));
    if (mounted) {
      setState(() {
        _p = 0;
        _done = false;
      });
    }
  }

  void _release() {
    _dragging = false;
    if (_p >= 0.9) {
      _complete();
    } else {
      setState(() => _p = 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.enabled;
    return Semantics(
      button: true,
      enabled: active,
      label: _done ? widget.doneLabel : widget.label,
      onTap: active ? _complete : null,
      excludeSemantics: true,
      child: Opacity(
        opacity: active ? 1.0 : 0.45,
        child: LayoutBuilder(
          builder: (context, c) {
            final travel = math.max(1.0, c.maxWidth - 64);
            final speed = Duration(milliseconds: _dragging ? 0 : 280);
            return GestureDetector(
              onHorizontalDragStart: active
                  ? (_) => setState(() => _dragging = true)
                  : null,
              onHorizontalDragUpdate: active
                  ? (d) {
                      if (!_done) {
                        setState(
                          () => _p = (_p + d.delta.dx / travel).clamp(0.0, 1.0),
                        );
                      }
                    }
                  : null,
              onHorizontalDragEnd: active ? (_) => _release() : null,
              onHorizontalDragCancel: active ? _release : null,
              child: Container(
                height: 64,
                decoration: BoxDecoration(
                  color: kTrack,
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(color: const Color(0xFF777777)),
                ),
                child: Stack(
                  children: [
                    AnimatedContainer(
                      duration: speed,
                      width: 62 + travel * _p,
                      decoration: BoxDecoration(
                        color: kFill,
                        borderRadius: BorderRadius.circular(32),
                      ),
                    ),
                    Center(
                      child: AnimatedBuilder(
                        animation: _loop,
                        builder: (_, child) => ShaderMask(
                          shaderCallback: (r) {
                            final x = _loop.value * 3 - 1.5;
                            return LinearGradient(
                              begin: Alignment(x - 0.6, 0),
                              end: Alignment(x + 0.6, 0),
                              colors: const [kMuted, Colors.white, kMuted],
                            ).createShader(r);
                          },
                          child: child,
                        ),
                        child: Text(
                          _done ? widget.doneLabel : widget.label,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ),
                    ),
                    AnimatedPositioned(
                      duration: speed,
                      curve: Curves.easeOutBack,
                      left: 3 + travel * _p,
                      top: 3,
                      child: Container(
                        width: 56,
                        height: 56,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Color(0x88000000),
                              blurRadius: 10,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: AnimatedBuilder(
                          animation: _loop,
                          builder: (_, child) => Transform.translate(
                            offset: Offset(
                              _done || !active
                                  ? 0
                                  : 3 * math.sin(_loop.value * 4 * math.pi),
                              0,
                            ),
                            child: child,
                          ),
                          child: Icon(
                            _done ? Icons.check : Icons.arrow_forward,
                            color: Colors.black,
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Keep the original artwork behind the content, including its soft outer glow.
class OrbitMark extends StatelessWidget {
  const OrbitMark({super.key, required this.child, this.size = 152});
  final Widget child;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: Image.asset(
            'assets/orbit.png',
            excludeFromSemantics: true,
            cacheWidth: 768,
          ),
        ),
        child,
      ],
    ),
  );
}
