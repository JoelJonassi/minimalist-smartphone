import 'package:flutter/material.dart';
import 'design_system.dart';

/// Time Cost screen inspired by `Time_cost.html` & `CostScreen` in `improvements.dart`.
class TimeCostPage extends StatefulWidget {
  const TimeCostPage({super.key, required this.dailyMinutes});

  final int? dailyMinutes;

  @override
  State<TimeCostPage> createState() => _TimeCostPageState();
}

class _TimeCostPageState extends State<TimeCostPage> {
  int _hourlyWage = 10;

  String _formatHours(double hours) {
    if (hours >= 10) return '${hours.round()} h';
    if (hours == hours.roundToDouble()) return '${hours.round()} h';
    return '${hours.toStringAsFixed(1)} h';
  }

  String _formatCurrency(int amount) {
    final s = amount.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return '€$buf';
  }

  Widget _row(String label, String value) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Expanded(child: dText(label, size: 16, color: kMuted)),
      dText(value, size: 18, weight: FontWeight.w700),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final hasReal = widget.dailyMinutes != null && widget.dailyMinutes! > 0;
    final hoursPerDay = hasReal ? widget.dailyMinutes! / 60.0 : 7.0;
    final monthlyCost = (hoursPerDay * _hourlyWage * 30).round();

    return DesignScreen(
      title: 'Time cost',
      bottom: FilledButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Next'),
      ),
      children: [
        const SizedBox(height: 18),
        dText(
          hasReal ? 'At today’s pace' : 'Without Minimalist Smartphone',
          size: 14,
          weight: FontWeight.w700,
        ),
        Text(
          hasReal
              ? 'You’re on track for ${_formatHours(hoursPerDay)} a day on your phone.'
              : 'You could lose up to 7 hours a day to your phone.',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 34,
            fontWeight: FontWeight.w800,
            height: 1.18,
          ),
        ),
        dCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _row('Time per day', _formatHours(hoursPerDay)),
              const SizedBox(height: 12),
              _row('Hourly wage', '€$_hourlyWage'),
              const SizedBox(height: 12),
              _row('Days', '30'),
              const SizedBox(height: 18),
              dText(
                _formatCurrency(monthlyCost),
                size: 52,
                weight: FontWeight.w800,
                height: 1.05,
              ),
              const SizedBox(height: 4),
              dText('worth of time per month', size: 14, color: kMuted),
            ],
          ),
        ),
        dText('Adjust hourly value', size: 13, color: kMuted),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [5, 10, 15, 25, 40].map((w) {
            final selected = _hourlyWage == w;
            return ChoiceChip(
              label: Text('€$w/h'),
              selected: selected,
              onSelected: (_) => setState(() => _hourlyWage = w),
              selectedColor: Colors.white,
              backgroundColor: kCard,
              labelStyle: TextStyle(
                color: selected ? Colors.black : Colors.white,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
              side: BorderSide(
                color: selected ? Colors.white : Colors.transparent,
              ),
              shape: const StadiumBorder(),
              showCheckmark: false,
            );
          }).toList(),
        ),
      ],
    );
  }
}
