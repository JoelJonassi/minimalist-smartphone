import 'dart:math';
import 'package:flutter/material.dart';
import 'design_system.dart';
import 'time_cost_page.dart';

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
          .map(
            (e) => (
              id: ((e as Map)['id'] as String?) ?? '',
              name: (e['name'] as String?) ?? '',
              minutes: (e['minutes'] as num?)?.toInt() ?? 0,
            ),
          )
          .toList(),
      last7: raw7
          .map(
            (e) => (
              day: ((e as Map)['day'] as String?) ?? '',
              minutes: (e['minutes'] as num?)?.toInt() ?? 0,
            ),
          )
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
          .map(
            (e) => (
              day: ((e as Map)['day'] as String?) ?? '',
              metres: d(e['metres']),
            ),
          )
          .toList(),
      perApp: rawApps
          .map(
            (e) => (
              id: ((e as Map)['id'] as String?) ?? '',
              name: (e['name'] as String?) ?? '',
              metres: d(e['metres']),
            ),
          )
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
  String _chartTab = 'screen_time';

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: dText(title, size: 12, color: kMuted, weight: FontWeight.w700),
  );

  Widget _statCard(
    String label,
    String value, {
    Color? valueColor,
    String? sub,
  }) => dCard(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        dText(label, size: 12, color: kMuted),
        const SizedBox(height: 4),
        dText(
          value,
          size: 22,
          color: valueColor ?? Colors.white,
          weight: FontWeight.w800,
          height: 1.15,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        if (sub != null) ...[
          const SizedBox(height: 3),
          dText(
            sub,
            size: 11,
            color: kMuted,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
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
        subtitle =
            'Daily avg: ${formatMinutes(avg)} · Goal: ${formatMinutes(widget.dailyScreenLimitMin)}';
      }
    } else if (widget.metrics.prevWeek > 1.0) {
      final pct =
          ((widget.metrics.week - widget.metrics.prevWeek) /
                  widget.metrics.prevWeek *
                  100)
              .round();
      subtitle = pct < 0
          ? '↓ ${pct.abs()}% vs last week'
          : pct > 0
          ? '↑ $pct% vs last week'
          : 'Same as last week';
    }

    return dCard(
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
                backgroundColor: kSheet,
                labelStyle: TextStyle(
                  color: showScreenTime ? Colors.black : Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
                side: BorderSide.none,
                shape: const StadiumBorder(),
                showCheckmark: false,
              ),
              const SizedBox(width: 8),
              ChoiceChip(
                label: const Text('Scroll distance'),
                selected: !showScreenTime,
                onSelected: (_) => setState(() => _chartTab = 'scroll'),
                selectedColor: Colors.white,
                backgroundColor: kSheet,
                labelStyle: TextStyle(
                  color: !showScreenTime ? Colors.black : Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
                side: BorderSide.none,
                shape: const StadiumBorder(),
                showCheckmark: false,
              ),
            ],
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 10),
            dText(subtitle, size: 13, color: kMuted),
          ],
          const SizedBox(height: 14),
          if (values.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: dText(
                'Allow access to see your 7-day trend.',
                size: 13,
                color: kMuted,
              ),
            )
          else
            SizedBox(
              height: 112,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(values.length, (i) {
                  final isToday = i == values.length - 1;
                  final frac = (values[i] / maxVal).clamp(0.05, 1.0);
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
                                    color: isToday ? Colors.white : kActiveDay,
                                    borderRadius: BorderRadius.circular(7),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          dText(
                            labels[i],
                            size: 11,
                            color: isToday ? Colors.white : kMuted,
                            weight: isToday ? FontWeight.w700 : FontWeight.w500,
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
    );
  }

  Widget _barRow(String name, String valueLabel, double ratio) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: dText(
                name,
                size: 15,
                weight: FontWeight.w600,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
            const SizedBox(width: 12),
            dText(valueLabel, size: 14, color: kMuted, weight: FontWeight.w600),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: ratio.clamp(0.05, 1.0),
            minHeight: 5,
            backgroundColor: kSheet,
            valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final screenMin = widget.usageDetails.todayMinutes ?? widget.screenMinutes;
    final goalDiff = screenMin != null
        ? widget.dailyScreenLimitMin - screenMin
        : null;
    final goalNote = goalDiff == null
        ? 'Allow access below'
        : goalDiff >= 0
        ? '${formatMinutes(goalDiff)} under goal'
        : '${formatMinutes(-goalDiff)} over goal';

    final topScreenApps = widget.usageDetails.topApps;
    final maxScreenMin = topScreenApps.isEmpty
        ? 1
        : max(1, topScreenApps.first.minutes);
    final topScrollApps = widget.metrics.perApp;
    final maxScrollM = topScrollApps.isEmpty
        ? 1.0
        : max(1.0, topScrollApps.first.metres);

    return DesignScreen(
      title: 'Digital Wellbeing',
      children: [
        _section('TODAY AT A GLANCE'),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.55,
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
              sub:
                  'Limit: ${formatDistance(widget.dailyScrollLimitM.toDouble())}',
            ),
            _statCard(
              widget.nextAlarmLabel != null ? 'Next alarm' : 'Next event',
              widget.nextAlarmLabel ?? (widget.nextEventLabel ?? 'None'),
              sub: widget.nextAlarmLabel != null
                  ? (widget.nextEventLabel ?? 'All clear')
                  : 'Calendar',
            ),
          ],
        ),

        // Time Cost entry card (matching Time_cost.html)
        InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => TimeCostPage(dailyMinutes: screenMin),
            ),
          ),
          child: dCard(
            child: Row(
              children: [
                const Icon(Icons.euro_rounded, color: Colors.white, size: 22),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      dText(
                        'See your monthly time cost',
                        size: 15,
                        weight: FontWeight.w700,
                      ),
                      dText(
                        'Convert your daily screen time into real value.',
                        size: 13,
                        color: kMuted,
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.white),
              ],
            ),
          ),
        ),

        if (screenMin == null)
          OutlinedButton(
            onPressed: widget.onOpenUsageSettings,
            child: const Text('Allow screen time access'),
          ),

        _section('7-DAY TREND'),
        _buildTrendCard(),

        _section('TOP APPS BY SCREEN TIME'),
        dCard(
          child: topScreenApps.isEmpty
              ? dText(
                  'No app usage recorded yet today (or screen time access not granted).',
                  size: 13,
                  color: kMuted,
                )
              : Column(
                  children: [
                    for (final app in topScreenApps)
                      _barRow(
                        app.name,
                        formatMinutes(app.minutes),
                        app.minutes / maxScreenMin,
                      ),
                  ],
                ),
        ),

        _section('SCROLL DISTANCE'),
        if (!widget.metrics.enabled)
          dCard(
            outlined: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                dText(
                  'Enable scroll distance tracking',
                  size: 16,
                  weight: FontWeight.w700,
                ),
                const SizedBox(height: 4),
                dText(
                  'Listens only to scroll events to estimate metres scrolled. Never reads screen content; all data stays on your phone.',
                  size: 13,
                  color: kMuted,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: widget.onEnableScrollTracker,
                  child: const Text('Open settings'),
                ),
              ],
            ),
          ),
        dCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              dText(
                scrollComparison(widget.metrics.today),
                size: 15,
                weight: FontWeight.w600,
              ),
              const SizedBox(height: 14),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 2.0,
                children: [
                  _statCard('This week', formatDistance(widget.metrics.week)),
                  _statCard('This month', formatDistance(widget.metrics.month)),
                  _statCard('This year', formatDistance(widget.metrics.year)),
                  _statCard('All time', formatDistance(widget.metrics.allTime)),
                ],
              ),
            ],
          ),
        ),

        if (topScrollApps.isNotEmpty) ...[
          _section('MOST SCROLLED APPS TODAY'),
          dCard(
            child: Column(
              children: [
                for (final app in topScrollApps)
                  _barRow(
                    app.name,
                    formatDistance(app.metres),
                    app.metres / maxScrollM,
                  ),
              ],
            ),
          ),
        ],

        InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: widget.onOpenSupport,
          child: dCard(
            child: Row(
              children: [
                Icon(Icons.favorite_border, color: widget.accent, size: 20),
                const SizedBox(width: 14),
                Expanded(
                  child: dText(
                    'Enjoying Minimalist Smartphone? Support the project',
                    size: 14,
                    weight: FontWeight.w600,
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.white),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
