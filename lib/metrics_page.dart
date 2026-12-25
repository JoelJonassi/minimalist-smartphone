import 'dart:math';
import 'package:flutter/material.dart';

String formatDistance(double metres) {
  if (metres >= 1000) {
    return '${(metres / 1000).toStringAsFixed(2)} km';
  }
  if (metres >= 10) {
    return '${metres.round()} m';
  }
  return '${metres.toStringAsFixed(1)} m';
}

String formatMinutes(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '${m}m';
  return '${h}h ${m}m';
}

String scrollComparison(double metres) {
  if (metres < 5) return 'Calm start — barely scrolled today.';
  if (metres < 100) {
    final pct = (metres / 100 * 100).round();
    return 'Today you scrolled $pct% of a football pitch (100 m).';
  }
  if (metres < 280) {
    final pitches = (metres / 100).toStringAsFixed(1);
    return 'Today you scrolled $pitches football pitches.';
  }
  if (metres < 380) {
    return 'Today you scrolled one Eiffel Tower (330 m).';
  }
  if (metres < 828) {
    final towers = (metres / 330).toStringAsFixed(1);
    return 'Today you scrolled $towers Eiffel Towers.';
  }
  final burj = (metres / 828).toStringAsFixed(1);
  return 'Today you scrolled $burj Burj Khalifas (828 m each).';
}

class UsageDetailsData {
  const UsageDetailsData({
    this.todayMinutes,
    this.topApps = const [],
    this.last7 = const [],
  });

  final int? todayMinutes;
  final List<({String id, String name, int minutes})> topApps;
  final List<({String day, int minutes})> last7;

  static UsageDetailsData fromMap(Map? m) {
    if (m == null) return const UsageDetailsData();
    final rawApps = (m['topApps'] as List?) ?? const [];
    final raw7 = (m['last7'] as List?) ?? const [];
    return UsageDetailsData(
      todayMinutes: (m['todayMinutes'] as num?)?.toInt(),
      topApps: rawApps
          .map((e) => (
                id: ((e as Map)['id'] as String?) ?? '',
                name: (e['name'] as String?) ?? '',
                minutes: (e['minutes'] as num?)?.toInt() ?? 0,
              ))
          .toList(),
      last7: raw7
          .map((e) => (
                day: ((e as Map)['day'] as String?) ?? '',
                minutes: (e['minutes'] as num?)?.toInt() ?? 0,
              ))
          .toList(),
    );
  }
}

class ScrollMetricsData {
  const ScrollMetricsData({
    this.enabled = false,
    this.today = 0,
    this.week = 0,
    this.prevWeek = 0,
    this.month = 0,
    this.year = 0,
    this.allTime = 0,
    this.last7 = const [],
    this.perApp = const [],
  });

  final bool enabled;
  final double today;
  final double week;
  final double prevWeek;
  final double month;
  final double year;
  final double allTime;
  final List<({String day, double metres})> last7;
  final List<({String id, String name, double metres})> perApp;

  static ScrollMetricsData fromMap(Map? m) {
    if (m == null) return const ScrollMetricsData();
    double d(dynamic v) => (v as num?)?.toDouble() ?? 0.0;
    final raw7 = (m['last7'] as List?) ?? const [];
    final rawApps = (m['perApp'] as List?) ?? const [];
    return ScrollMetricsData(
      enabled: (m['enabled'] as bool?) ?? false,
      today: d(m['today']),
      week: d(m['week']),
      prevWeek: d(m['prevWeek']),
      month: d(m['month']),
      year: d(m['year']),
      allTime: d(m['allTime']),
      last7: raw7
          .map((e) => (
                day: ((e as Map)['day'] as String?) ?? '',
                metres: d(e['metres']),
              ))
          .toList(),
      perApp: rawApps
          .map((e) => (
                id: ((e as Map)['id'] as String?) ?? '',
                name: (e['name'] as String?) ?? '',
                metres: d(e['metres']),
              ))
          .toList(),
    );
  }
}

class MetricsPage extends StatefulWidget {
  const MetricsPage({
    super.key,
    required this.metrics,
    required this.usageDetails,
    required this.accent,
    required this.screenMinutes,
    required this.unlocks,
    required this.nextAlarmLabel,
    required this.nextEventLabel,
    required this.dailyScrollLimitM,
    required this.dailyScreenLimitMin,
    required this.onEnableScrollTracker,
    required this.onOpenUsageSettings,
    required this.onOpenSupport,
  });

  final ScrollMetricsData metrics;
  final UsageDetailsData usageDetails;
  final Color accent;
  final int? screenMinutes;
  final int unlocks;
  final String? nextAlarmLabel;
  final String? nextEventLabel;
  final int dailyScrollLimitM;
  final int dailyScreenLimitMin;
  final VoidCallback onEnableScrollTracker;
  final VoidCallback onOpenUsageSettings;
  final VoidCallback onOpenSupport;

  @override
  State<MetricsPage> createState() => _MetricsPageState();
}

class _MetricsPageState extends State<MetricsPage> {
  String _chartTab = 'screen_time'; // 'screen_time' or 'scroll'

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 10),
        child: Text(
          title,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 12,
            letterSpacing: 1.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      );

  Widget _statCard(String label, String value, {Color? valueColor, String? sub}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xff121212),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
            const SizedBox(height: 4),
            Text(
              value,
              style: TextStyle(
                color: valueColor ?? Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.w300,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (sub != null) ...[
              const SizedBox(height: 2),
              Text(sub, style: const TextStyle(color: Colors.white54, fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ],
        ),
      );

  Widget _buildTrendCard() {
    final showScreenTime = _chartTab == 'screen_time';
    final screenDays = widget.usageDetails.last7;
    final scrollDays = widget.metrics.last7;

    final labels = showScreenTime
        ? screenDays.map((e) => e.day).toList()
        : scrollDays.map((e) => e.day).toList();
    final values = showScreenTime
        ? screenDays.map((e) => e.minutes.toDouble()).toList()
        : scrollDays.map((e) => e.metres).toList();
    final maxVal = max(showScreenTime ? 30.0 : 10.0, values.fold(0.0, max));

    String? subtitle;
    if (showScreenTime) {
      if (values.isNotEmpty) {
        final avg = (values.fold(0.0, (a, b) => a + b) / values.length).round();
        subtitle = 'Daily average: ${formatMinutes(avg)} · Goal: ${formatMinutes(widget.dailyScreenLimitMin)}';
      }
    } else if (widget.metrics.prevWeek > 1.0) {
      final pct = ((widget.metrics.week - widget.metrics.prevWeek) / widget.metrics.prevWeek * 100).round();
      subtitle = pct < 0
          ? '↓ ${pct.abs()}% vs last week'
          : pct > 0
              ? '↑ $pct% vs last week'
              : 'Same as last week';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xff121212),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ChoiceChip(
                  label: const Text('Screen time'),
                  selected: showScreenTime,
                  onSelected: (_) => setState(() => _chartTab = 'screen_time'),
                  selectedColor: Colors.white,
                  backgroundColor: const Color(0xff1c1c1c),
                  labelStyle: TextStyle(
                    color: showScreenTime ? Colors.black : Colors.white70,
                    fontSize: 12,
                    fontWeight: showScreenTime ? FontWeight.w500 : FontWeight.w300,
                  ),
                  showCheckmark: false,
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Scroll distance'),
                  selected: !showScreenTime,
                  onSelected: (_) => setState(() => _chartTab = 'scroll'),
                  selectedColor: Colors.white,
                  backgroundColor: const Color(0xff1c1c1c),
                  labelStyle: TextStyle(
                    color: !showScreenTime ? Colors.black : Colors.white70,
                    fontSize: 12,
                    fontWeight: !showScreenTime ? FontWeight.w500 : FontWeight.w300,
                  ),
                  showCheckmark: false,
                ),
              ],
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 10),
              Text(subtitle, style: TextStyle(color: widget.accent, fontSize: 12)),
            ],
            const SizedBox(height: 14),
            if (values.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Text('Allow access to see your 7-day trend.', style: TextStyle(color: Colors.white60, fontSize: 13)),
              )
            else
              SizedBox(
                height: 112,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: List.generate(values.length, (i) {
                    final isToday = i == values.length - 1;
                    final frac = (values[i] / maxVal).clamp(0.04, 1.0);
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: FractionallySizedBox(
                                  heightFactor: frac,
                                  child: Container(
                                    width: 14,
                                    decoration: BoxDecoration(
                                      color: isToday ? widget.accent : Colors.white38,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              labels[i],
                              style: TextStyle(
                                fontSize: 11,
                                color: isToday ? Colors.white : Colors.white60,
                                fontWeight: isToday ? FontWeight.w500 : FontWeight.w300,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _barRow(String name, String valueLabel, double ratio) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 7),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    name,
                    style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w300),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 12),
                Text(valueLabel, style: const TextStyle(color: Colors.white70, fontSize: 14)),
              ],
            ),
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: ratio.clamp(0.05, 1.0),
                minHeight: 4,
                backgroundColor: Colors.white12,
                valueColor: AlwaysStoppedAnimation<Color>(widget.accent),
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final screenMin = widget.usageDetails.todayMinutes ?? widget.screenMinutes;
    final goalDiff = screenMin != null ? widget.dailyScreenLimitMin - screenMin : null;
    final goalNote = goalDiff == null
        ? 'Tap below to allow access'
        : goalDiff >= 0
            ? '${formatMinutes(goalDiff)} under daily goal'
            : '${formatMinutes(-goalDiff)} over daily goal';

    final topScreenApps = widget.usageDetails.topApps;
    final maxScreenMin = topScreenApps.isEmpty ? 1 : max(1, topScreenApps.first.minutes);
    final topScrollApps = widget.metrics.perApp;
    final maxScrollM = topScrollApps.isEmpty ? 1.0 : max(1.0, topScrollApps.first.metres);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        title: const Text('Digital Wellbeing', style: TextStyle(fontWeight: FontWeight.w300, fontSize: 22)),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          _section('TODAY AT A GLANCE'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.75,
              children: [
                _statCard(
                  'Screen time',
                  screenMin == null ? '--' : formatMinutes(screenMin),
                  valueColor: widget.accent,
                  sub: goalNote,
                ),
                _statCard(
                  'Phone unlocks',
                  '${widget.unlocks}',
                  sub: 'Times unlocked today',
                ),
                _statCard(
                  'Scroll distance',
                  '↕ ${formatDistance(widget.metrics.today)}',
                  sub: 'Limit: ${formatDistance(widget.dailyScrollLimitM.toDouble())}',
                ),
                _statCard(
                  widget.nextAlarmLabel != null ? 'Next alarm' : 'Next event',
                  widget.nextAlarmLabel ?? (widget.nextEventLabel ?? 'None'),
                  sub: widget.nextAlarmLabel != null ? (widget.nextEventLabel ?? 'All clear') : 'Calendar',
                ),
              ],
            ),
          ),
          if (screenMin == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
              child: OutlinedButton(
                onPressed: widget.onOpenUsageSettings,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white38),
                  shape: const StadiumBorder(),
                ),
                child: const Text('Allow screen time access'),
              ),
            ),
          _section('7-DAY TREND'),
          _buildTrendCard(),
          _section('TOP APPS BY SCREEN TIME'),
          if (topScreenApps.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24, vertical: 6),
              child: Text(
                'No app usage recorded yet today (or screen time access not granted).',
                style: TextStyle(color: Colors.white60, fontSize: 13),
              ),
            )
          else
            ...topScreenApps.map((app) => _barRow(app.name, formatMinutes(app.minutes), app.minutes / maxScreenMin)),
          _section('SCROLL DISTANCE'),
          if (!widget.metrics.enabled)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xff141414),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Enable scroll distance tracking',
                      style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w400),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Listens only to scroll events to estimate metres scrolled. Never reads screen content; all data stays on your phone.',
                      style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.4),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: widget.onEnableScrollTracker,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white54),
                        shape: const StadiumBorder(),
                      ),
                      child: const Text('Open Accessibility settings'),
                    ),
                  ],
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
            child: Text(
              scrollComparison(widget.metrics.today),
              style: const TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w300),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 2.2,
              children: [
                _statCard('This week', formatDistance(widget.metrics.week)),
                _statCard('This month', formatDistance(widget.metrics.month)),
                _statCard('This year', formatDistance(widget.metrics.year)),
                _statCard('All time', formatDistance(widget.metrics.allTime)),
              ],
            ),
          ),
          if (topScrollApps.isNotEmpty) ...[
            _section('MOST SCROLLED APPS TODAY'),
            ...topScrollApps.map((app) => _barRow(app.name, formatDistance(app.metres), app.metres / maxScrollM)),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 0),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: widget.onOpenSupport,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                decoration: BoxDecoration(
                  color: const Color(0xff121212),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: widget.accent.withAlpha(100)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.favorite_border, color: widget.accent, size: 20),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Text(
                        'Enjoying Season Launcher? Support the project',
                        style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w300),
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: Colors.white60, size: 20),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
