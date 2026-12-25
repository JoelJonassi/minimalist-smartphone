import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Niagara-inspired vertical alphabet rail with a smooth wave bulge and haptic ticks.
class WaveAlphabetRail extends StatefulWidget {
  const WaveAlphabetRail({
    super.key,
    required this.letters,
    required this.activeLetter,
    required this.accentColor,
    required this.onLeft,
    required this.onSelectLetter,
    required this.onScrubStateChanged,
  });

  final List<String> letters;
  final String? activeLetter;
  final Color accentColor;
  final bool onLeft;
  final ValueChanged<String> onSelectLetter;
  final ValueChanged<bool> onScrubStateChanged;

  @override
  State<WaveAlphabetRail> createState() => _WaveAlphabetRailState();
}

class _WaveAlphabetRailState extends State<WaveAlphabetRail> {
  double? _touchY;
  String? _lastHapticLetter;

  void _handleTouch(double localY, double height) {
    if (widget.letters.isEmpty || height <= 0) return;
    final clampedY = localY.clamp(0.0, height);
    final index = ((clampedY / height) * widget.letters.length)
        .floor()
        .clamp(0, widget.letters.length - 1);
    final letter = widget.letters[index];
    setState(() => _touchY = clampedY);
    if (letter != _lastHapticLetter) {
      _lastHapticLetter = letter;
      HapticFeedback.selectionClick();
      widget.onSelectLetter(letter);
    }
  }

  void _endTouch() {
    setState(() => _touchY = null);
    _lastHapticLetter = null;
    widget.onScrubStateChanged(false);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.letters.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.maxHeight;
        final itemHeight = height / widget.letters.length;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) {
            widget.onScrubStateChanged(true);
            _handleTouch(d.localPosition.dy, height);
          },
          onTapUp: (_) => _endTouch(),
          onTapCancel: _endTouch,
          onVerticalDragStart: (d) {
            widget.onScrubStateChanged(true);
            _handleTouch(d.localPosition.dy, height);
          },
          onVerticalDragUpdate: (d) => _handleTouch(d.localPosition.dy, height),
          onVerticalDragEnd: (_) => _endTouch(),
          onVerticalDragCancel: _endTouch,
          child: SizedBox(
            width: 44,
            height: height,
            child: Stack(
              clipBehavior: Clip.none,
              children: List.generate(widget.letters.length, (i) {
                final letter = widget.letters[i];
                final centerY = (i + 0.5) * itemHeight;
                double wave = 0.0;
                if (_touchY != null) {
                  final dist = (centerY - _touchY!).abs();
                  const sigma = 46.0;
                  wave = exp(-(dist * dist) / (2 * sigma * sigma));
                }
                final isActive = widget.activeLetter == letter;
                final dx = (widget.onLeft ? 1.0 : -1.0) * (28.0 * wave);
                final scale = 1.0 + 0.85 * wave + (isActive && _touchY == null ? 0.25 : 0.0);
                final color = wave > 0.55 || isActive
                    ? widget.accentColor
                    : Color.lerp(Colors.white60, Colors.white, wave)!;

                return Positioned(
                  top: i * itemHeight,
                  left: 0,
                  right: 0,
                  height: itemHeight,
                  child: Transform.translate(
                    offset: Offset(dx, 0),
                    child: Transform.scale(
                      scale: scale,
                      child: Center(
                        child: Text(
                          letter,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: (wave > 0.5 || isActive) ? FontWeight.w600 : FontWeight.w400,
                            color: color,
                            height: 1.0,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        );
      },
    );
  }
}
