import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'design_system.dart';

const blockChannel = MethodChannel('launcher');
const unbreakablePackages = {
  'com.android.settings',
  'com.google.android.settings',
  'com.android.phone',
  'com.google.android.dialer',
};

/// Well-known social media & distracting video/feed package IDs for one-tap selection.
const kSocialMediaPackages = <String>{
  'com.instagram.android',
  'com.zhiliaoapp.musically', // TikTok
  'com.ss.android.ugc.trill', // TikTok (alternate)
  'com.twitter.android', // X / Twitter
  'com.facebook.katana',
  'com.facebook.lite',
  'com.facebook.orca', // Messenger
  'com.snapchat.android',
  'com.reddit.frontpage',
  'com.google.android.youtube',
  'com.instagram.barcelona', // Threads
  'com.pinterest',
  'com.linkedin.android',
  'tv.twitch.android.app',
  'com.discord',
  'com.tumblr',
  'org.telegram.messenger',
  'com.whatsapp',
};

class BlockedAppEntry {
  BlockedAppEntry({
    required this.untilMs,
    required this.strict,
    required this.initialRemainingMs,
  }) : _watch = Stopwatch()..start();
  final int untilMs;
  final bool strict;
  final int initialRemainingMs;
  final Stopwatch _watch;

  bool get isActive => remainingMs > 0;
  int get remainingMs =>
      (initialRemainingMs - _watch.elapsedMilliseconds).clamp(0, 1 << 50);
}

String formatRemainingMs(int ms) {
  if (ms <= 0) return '0s';
  final totalSec = (ms / 1000).ceil();
  final d = totalSec ~/ 86400;
  final h = (totalSec % 86400) ~/ 3600;
  final m = (totalSec % 3600) ~/ 60;
  final s = totalSec % 60;
  if (d > 0) return '${d}d ${h}h';
  if (h > 0) return '${h}h ${m}m';
  if (m > 0) return '${m}m ${s.toString().padLeft(2, '0')}s';
  return '${s}s';
}

String _formatShortMin(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '${m}m';
  return '${h}h ${m}m';
}

/// Redesign duration steps from `Block_now.html` / `improvements.dart`.
const List<({String label, int minutes})> kBlockDurationSteps = [
  (label: '1 hour', minutes: 60),
  (label: '2 hours', minutes: 120),
  (label: '4 hours', minutes: 240),
  (label: '8 hours', minutes: 480),
  (label: '12 hours', minutes: 720),
  (label: '24 hours', minutes: 1440),
  (label: '2 days', minutes: 2880),
  (label: '3 days', minutes: 4320),
  (label: '7 days', minutes: 10080),
  (label: '14 days', minutes: 20160),
  (label: '30 days', minutes: 43200),
];

/// Saved blocking schedule model (persisted locally via SharedPreferences).
class BlockSchedule {
  const BlockSchedule({
    required this.id,
    required this.title,
    required this.startHour,
    required this.startMinute,
    required this.endHour,
    required this.endMinute,
    required this.days,
    required this.remind,
    required this.enabled,
    required this.packages,
  });

  final String id;
  final String title;
  final int startHour;
  final int startMinute;
  final int endHour;
  final int endMinute;
  final List<bool> days; // Mon..Sun (length 7)
  final bool remind;
  final bool enabled;
  final List<String> packages;

  TimeOfDay get startTime => TimeOfDay(hour: startHour, minute: startMinute);
  TimeOfDay get endTime => TimeOfDay(hour: endHour, minute: endMinute);

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'startHour': startHour,
    'startMinute': startMinute,
    'endHour': endHour,
    'endMinute': endMinute,
    'days': days,
    'remind': remind,
    'enabled': enabled,
    'packages': packages,
  };

  static BlockSchedule fromJson(Map<String, dynamic> j) {
    final rawDays =
        (j['days'] as List?)?.map((e) => e == true).toList() ??
        List.filled(7, true);
    return BlockSchedule(
      id: (j['id'] as String?) ?? 'sched',
      title: (j['title'] as String?) ?? 'Schedule',
      startHour: (j['startHour'] as num?)?.toInt() ?? 21,
      startMinute: (j['startMinute'] as num?)?.toInt() ?? 45,
      endHour: (j['endHour'] as num?)?.toInt() ?? 0,
      endMinute: (j['endMinute'] as num?)?.toInt() ?? 30,
      days: rawDays.length == 7 ? rawDays : List.filled(7, true),
      remind: (j['remind'] as bool?) ?? false,
      enabled: (j['enabled'] as bool?) ?? true,
      packages:
          (j['packages'] as List?)?.whereType<String>().toList() ?? const [],
    );
  }

  BlockSchedule copyWith({
    String? title,
    int? startHour,
    int? startMinute,
    int? endHour,
    int? endMinute,
    List<bool>? days,
    bool? remind,
    bool? enabled,
    List<String>? packages,
  }) => BlockSchedule(
    id: id,
    title: title ?? this.title,
    startHour: startHour ?? this.startHour,
    startMinute: startMinute ?? this.startMinute,
    endHour: endHour ?? this.endHour,
    endMinute: endMinute ?? this.endMinute,
    days: days ?? this.days,
    remind: remind ?? this.remind,
    enabled: enabled ?? this.enabled,
    packages: packages ?? this.packages,
  );

  static Future<List<BlockSchedule>> loadAll(
    List<String> defaultSocialPkgs,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('focus_schedules_v1');
    if (raw != null && raw.isNotEmpty) {
      try {
        final list = (jsonDecode(raw) as List)
            .whereType<Map>()
            .map((e) => BlockSchedule.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        if (list.isNotEmpty) return list;
      } catch (_) {}
    }
    return [
      BlockSchedule(
        id: 'evening',
        title: 'No screen evening',
        startHour: 21,
        startMinute: 45,
        endHour: 0,
        endMinute: 30,
        days: List.filled(7, true),
        remind: false,
        enabled: true,
        packages: defaultSocialPkgs,
      ),
      BlockSchedule(
        id: 'morning',
        title: 'Mindful morning',
        startHour: 6,
        startMinute: 30,
        endHour: 9,
        endMinute: 0,
        days: List.filled(7, true),
        remind: false,
        enabled: false,
        packages: defaultSocialPkgs,
      ),
    ];
  }

  static Future<void> saveAll(List<BlockSchedule> list) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'focus_schedules_v1',
      jsonEncode(list.map((s) => s.toJson()).toList()),
    );
  }
}

/// Redesign `Block now` / `7-day detox` screen (`Block_now.html`, `7-day_detox.html`, `improvements.dart`).
class BlockerPage extends StatefulWidget {
  const BlockerPage({
    super.key,
    required this.apps,
    required this.activeBlocks,
    required this.serviceEnabled,
    required this.accent,
    required this.onStartBlock,
    required this.onUnblock,
    required this.onOpenAccessibility,
    this.initialStepIndex = 5, // 24 hours (matches Block_now.html)
    this.title = 'Block now',
    this.todayUsageByApp = const {},
  });

  final List<Map<String, String>> apps;
  final Map<String, BlockedAppEntry> activeBlocks;
  final bool serviceEnabled;
  final Color accent;
  final Future<Map<String, BlockedAppEntry>> Function(
    List<String> packages,
    int durationMinutes,
    bool strict,
    bool untilMidnight,
  )
  onStartBlock;
  final Future<Map<String, BlockedAppEntry>> Function(String pkg) onUnblock;
  final VoidCallback onOpenAccessibility;
  final int initialStepIndex;
  final String title;
  final Map<String, int> todayUsageByApp;

  @override
  State<BlockerPage> createState() => _BlockerPageState();
}

class _BlockerPageState extends State<BlockerPage> {
  late Map<String, BlockedAppEntry> _blocks = Map.of(widget.activeBlocks);
  final Set<String> _selected = {};
  late int _stepIndex = widget.initialStepIndex.clamp(
    0,
    kBlockDurationSteps.length - 1,
  );
  bool _strictMode = false;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    for (final app in widget.apps) {
      if (kSocialMediaPackages.contains(app['id']) &&
          !unbreakablePackages.contains(app['id']) &&
          widget.activeBlocks[app['id']]?.isActive != true) {
        _selected.add(app['id']!);
      }
    }
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _blocks.isNotEmpty) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  List<Map<String, String>> get _installedSocial =>
      widget.apps.where((a) => kSocialMediaPackages.contains(a['id'])).toList();

  String _appName(String pkg) {
    for (final a in widget.apps) {
      if (a['id'] == pkg) return a['name']!;
    }
    return pkg;
  }

  Future<void> _startSession() async {
    if (!_hasActionableSelection) return;
    final step = kBlockDurationSteps[_stepIndex];
    final updated = await widget.onStartBlock(
      _selected.toList(),
      step.minutes,
      _strictMode,
      false,
    );
    if (!mounted) return;
    setState(() => _blocks = updated);
    showMinimalToast(
      context,
      'Blocked ${_selected.length} app${_selected.length == 1 ? '' : 's'} for ${step.label}',
      icon: Icons.lock_outline,
    );
  }

  bool _canExtend(String id) {
    final block = _blocks[id];
    if (block == null || !block.isActive) return false;
    return kBlockDurationSteps[_stepIndex].minutes * 60 * 1000 >
        block.remainingMs;
  }

  bool get _hasActionableSelection => _selected.any((id) {
    final block = _blocks[id];
    return block == null || !block.isActive || _canExtend(id);
  });

  Future<void> _openAppPicker() async {
    final chosen = await showModalBottomSheet<Set<String>>(
      context: context,
      backgroundColor: kSheet,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _AppPickerSheet(apps: widget.apps, initial: _selected),
    );
    if (chosen != null && mounted) {
      setState(() {
        _selected
          ..clear()
          ..addAll(chosen);
      });
    }
  }

  void _openPrecisionMode() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PrecisionModePage(
          serviceEnabled: widget.serviceEnabled,
          onOpenSettings: widget.onOpenAccessibility,
        ),
      ),
    );
  }

  void _openSchedules() {
    final socialIds = _installedSocial.map((a) => a['id']!).toList();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BlockingSchedulesPage(
          apps: widget.apps,
          defaultSocialPackages: socialIds,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeEntries =
        _blocks.entries.where((e) => e.value.isActive).toList()
          ..sort((a, b) => a.value.untilMs.compareTo(b.value.untilMs));
    final step = kBlockDurationSteps[_stepIndex];

    final selectedItems =
        _selected.map((id) => (id: id, name: _appName(id))).toList()..sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );

    // Compute selected apps' combined usage today
    var usedMin = 0;
    String? topUsedName;
    var topUsedMin = 0;
    for (final id in _selected) {
      final m = widget.todayUsageByApp[id] ?? 0;
      usedMin += m;
      if (m > topUsedMin) {
        topUsedMin = m;
        topUsedName = _appName(id);
      }
    }

    return DesignScreen(
      title: widget.title,
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_hasActionableSelection) ...[
            SlideToBlock(
              enabled: true,
              label: _selected.any(_canExtend)
                  ? 'SLIDE TO BLOCK / EXTEND'
                  : 'SLIDE TO BLOCK',
              onDone: _startSession,
            ),
            const SizedBox(height: 10),
          ],
          OutlinedButton(
            onPressed: _openSchedules,
            child: const Text('Blocking schedules'),
          ),
        ],
      ),
      children: [
        // Usage summary card (matches Block_now.html)
        dCard(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    dText(
                      'Used today by selected apps',
                      size: 14,
                      color: kMuted,
                    ),
                    dText(
                      topUsedName != null
                          ? 'Mostly $topUsedName (${_formatShortMin(topUsedMin)})'
                          : 'No recorded usage yet today',
                      size: 13,
                      color: kMuted,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              dText(
                _formatShortMin(usedMin),
                size: 26,
                weight: FontWeight.w800,
              ),
            ],
          ),
        ),

        // Precision mode / system-wide protection banner
        if (!widget.serviceEnabled)
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: _openPrecisionMode,
            child: dCard(
              outlined: true,
              child: Row(
                children: [
                  const Icon(
                    Icons.shield_outlined,
                    color: Colors.white,
                    size: 22,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        dText(
                          'Enable Precision mode',
                          size: 15,
                          weight: FontWeight.w700,
                        ),
                        dText(
                          'Block apps even from notifications and recents.',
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
          )
        else
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: _openPrecisionMode,
            child: dCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  const Icon(
                    Icons.verified_user_outlined,
                    color: Colors.white,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: dText(
                      'Precision mode active',
                      size: 14,
                      weight: FontWeight.w600,
                    ),
                  ),
                  dText('Manage', size: 13, color: kMuted),
                ],
              ),
            ),
          ),

        // Duration slider (matches Block_now.html / 7-day_detox.html)
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                dText('Block for', size: 14, color: kMuted),
                const SizedBox(width: 8),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: dText(step.label, size: 26, weight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            Slider(
              value: _stepIndex.toDouble(),
              min: 0,
              max: (kBlockDurationSteps.length - 1).toDouble(),
              divisions: kBlockDurationSteps.length - 1,
              label: step.label,
              onChanged: (v) => setState(() => _stepIndex = v.round()),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                dText('1 hour', size: 12, color: kMuted),
                dText('30 days', size: 12, color: kMuted),
              ],
            ),
          ],
        ),

        // Strict mode card
        dCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: dText('Strict mode', size: 15, weight: FontWeight.w600),
            subtitle: dText(
              'You can only extend a strict block. Disabling Accessibility, uninstalling the app or using safe mode can bypass it.',
              size: 13,
              color: kMuted,
            ),
            value: _strictMode,
            onChanged: (v) => setState(() => _strictMode = v),
          ),
        ),

        // Quick preset pills
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ActionChip(
              label: const Text('Add / edit apps'),
              avatar: const Icon(Icons.add, size: 16, color: Colors.white),
              backgroundColor: kCard,
              labelStyle: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              side: const BorderSide(color: Color(0xFF4A4A4A)),
              shape: const StadiumBorder(),
              onPressed: _openAppPicker,
            ),
            if (_installedSocial.isNotEmpty)
              ActionChip(
                label: Text('Social media (${_installedSocial.length})'),
                backgroundColor: kCard,
                labelStyle: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
                side: BorderSide.none,
                shape: const StadiumBorder(),
                onPressed: () {
                  setState(() {
                    for (final a in _installedSocial) {
                      if (!unbreakablePackages.contains(a['id'])) {
                        _selected.add(a['id']!);
                      }
                    }
                  });
                },
              ),
            ActionChip(
              label: const Text('7-day detox'),
              backgroundColor: kCard,
              labelStyle: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              side: BorderSide.none,
              shape: const StadiumBorder(),
              onPressed: () => setState(() => _stepIndex = 8),
            ),
          ],
        ),

        // App count + 2-column white pill grid
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            dText(
              '${selectedItems.length} app${selectedItems.length == 1 ? '' : 's'}',
              size: 15,
              weight: FontWeight.w700,
            ),
            dText('Tap to remove', size: 12, color: kMuted),
          ],
        ),
        AppPillGrid(
          items: selectedItems,
          emptyText: 'Tap "Add / edit apps" above to choose apps to block.',
          onRemove: (id) => setState(() => _selected.remove(id)),
        ),

        // Active blocks
        if (activeEntries.isNotEmpty) ...[
          const SizedBox(height: 6),
          dText(
            'Currently blocked (${activeEntries.length})',
            size: 14,
            weight: FontWeight.w700,
            color: kMuted,
          ),
          for (final entry in activeEntries)
            dCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  Icon(
                    entry.value.strict ? Icons.lock : Icons.lock_clock,
                    color: Colors.white,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        setState(() {
                          _selected
                            ..clear()
                            ..add(entry.key);
                        });
                        showMinimalToast(
                          context,
                          'Selected for extension. Slide to extend.',
                          icon: Icons.update,
                        );
                      },
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          dText(
                            _appName(entry.key),
                            size: 16,
                            weight: FontWeight.w600,
                          ),
                          dText(
                            '${formatRemainingMs(entry.value.remainingMs)} left${entry.value.strict ? ' · Strict' : ''}',
                            size: 13,
                            color: kMuted,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (entry.value.strict)
                    dText('Locked', size: 12, color: kMuted)
                  else
                    TextButton(
                      onPressed: () async {
                        final done = await Navigator.of(context).push<bool>(
                          MaterialPageRoute(
                            builder: (_) => NormalUnblockScreen(
                              pkg: entry.key,
                              appName: _appName(entry.key),
                            ),
                          ),
                        );
                        if (done == true && mounted) {
                          final updated = await widget.onUnblock(entry.key);
                          if (mounted) setState(() => _blocks = updated);
                        }
                      },
                      child: const Text(
                        'Unblock',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

/// Searchable multi-select sheet for picking apps to block.
class _AppPickerSheet extends StatefulWidget {
  const _AppPickerSheet({required this.apps, required this.initial});
  final List<Map<String, String>> apps;
  final Set<String> initial;

  @override
  State<_AppPickerSheet> createState() => _AppPickerSheetState();
}

class _AppPickerSheetState extends State<_AppPickerSheet> {
  late final Set<String> _picked = Set.of(widget.initial);
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final list = q.isEmpty
        ? widget.apps
        : widget.apps
              .where((a) => a['name']!.toLowerCase().contains(q))
              .toList();

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.72,
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 48,
                height: 4,
                decoration: BoxDecoration(
                  color: kMuted,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                child: TextField(
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                  decoration: InputDecoration(
                    hintText: 'Search apps',
                    hintStyle: const TextStyle(color: kMuted),
                    filled: true,
                    fillColor: kCard,
                    prefixIcon: const Icon(Icons.search, color: kMuted),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final app = list[i];
                    final id = app['id']!;
                    final disabled = unbreakablePackages.contains(id);
                    final isSocial = kSocialMediaPackages.contains(id);
                    return CheckboxListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                      ),
                      value: _picked.contains(id),
                      activeColor: Colors.white,
                      checkColor: Colors.black,
                      side: const BorderSide(color: kMuted),
                      title: dText(
                        app['name']!,
                        size: 16,
                        weight: FontWeight.w500,
                      ),
                      subtitle: isSocial
                          ? dText('Social media', size: 12, color: kMuted)
                          : null,
                      onChanged: disabled
                          ? null
                          : (v) => setState(() {
                              if (v == true) {
                                _picked.add(id);
                              } else {
                                _picked.remove(id);
                              }
                            }),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(_picked),
                  child: Text('Done (${_picked.length})'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Redesign `Precision mode` screen matching `Precision_mode.html` & `PrecisionScreen`.
class PrecisionModePage extends StatefulWidget {
  const PrecisionModePage({
    super.key,
    required this.serviceEnabled,
    required this.onOpenSettings,
  });

  final bool serviceEnabled;
  final VoidCallback onOpenSettings;

  @override
  State<PrecisionModePage> createState() => _PrecisionModePageState();
}

class _PrecisionModePageState extends State<PrecisionModePage>
    with WidgetsBindingObserver {
  late bool _active = widget.serviceEnabled;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    final res = await blockChannel.invokeMethod<Map>('getBlockedApps');
    if (!mounted) return;
    setState(() => _active = (res?['serviceEnabled'] as bool?) ?? _active);
  }

  Widget _stepCard(String number, Widget content) => dCard(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        dText(number, size: 15, weight: FontWeight.w800),
        const SizedBox(width: 14),
        Expanded(child: content),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return DesignScreen(
      title: 'Precision mode',
      bottom: FilledButton(
        onPressed: widget.onOpenSettings,
        child: const Text('Open settings'),
      ),
      children: [
        dText(
          'Allow accessibility access',
          size: 26,
          weight: FontWeight.w800,
          height: 1.25,
        ),
        dText(
          'Precision mode needs this permission to enforce app blocks system-wide and estimate scroll distance. Screen content is never read.',
          size: 14,
          color: kMuted,
        ),
        _stepCard(
          '1',
          RichText(
            text: const TextSpan(
              style: TextStyle(color: Colors.white, fontSize: 15, height: 1.4),
              children: [
                TextSpan(text: 'Tap '),
                TextSpan(
                  text: 'Open settings',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: ' below.'),
              ],
            ),
          ),
        ),
        _stepCard(
          '2',
          RichText(
            text: const TextSpan(
              style: TextStyle(color: Colors.white, fontSize: 15, height: 1.4),
              children: [
                TextSpan(text: 'Tap '),
                TextSpan(
                  text: 'Installed apps',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: ' or '),
                TextSpan(
                  text: 'Downloaded services',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: ', then '),
                TextSpan(
                  text: 'Minimalist Smartphone Focus & Scroll',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: '.'),
              ],
            ),
          ),
        ),
        _stepCard(
          '3',
          dText('Turn its switch on. Keep the shortcut off.', size: 15),
        ),
        dCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: dText(
              'Precision mode active',
              size: 15,
              weight: FontWeight.w500,
            ),
            subtitle: dText(
              _active
                  ? 'System-wide protection is enabled'
                  : 'Tap to open Accessibility settings',
              size: 13,
              color: kMuted,
            ),
            value: _active,
            onChanged: (_) => widget.onOpenSettings(),
          ),
        ),
      ],
    );
  }
}

/// Lists saved blocking schedules (`No screen evening`, `Mindful morning`, etc.).
class BlockingSchedulesPage extends StatefulWidget {
  const BlockingSchedulesPage({
    super.key,
    required this.apps,
    required this.defaultSocialPackages,
  });

  final List<Map<String, String>> apps;
  final List<String> defaultSocialPackages;

  @override
  State<BlockingSchedulesPage> createState() => _BlockingSchedulesPageState();
}

class _BlockingSchedulesPageState extends State<BlockingSchedulesPage> {
  List<BlockSchedule> _schedules = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final loaded = await BlockSchedule.loadAll(widget.defaultSocialPackages);
    if (mounted) setState(() => _schedules = loaded);
  }

  String _fmt(int h, int m) =>
      '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';

  Future<void> _edit(BlockSchedule schedule) async {
    final updated = await Navigator.of(context).push<BlockSchedule>(
      MaterialPageRoute(
        builder: (_) =>
            ScheduleEditorPage(schedule: schedule, apps: widget.apps),
      ),
    );
    if (updated != null) {
      final next = _schedules
          .map((s) => s.id == updated.id ? updated : s)
          .toList();
      await BlockSchedule.saveAll(next);
      if (mounted) setState(() => _schedules = next);
    }
  }

  Future<void> _createNew() async {
    final fresh = BlockSchedule(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: 'Focus window',
      startHour: 9,
      startMinute: 0,
      endHour: 12,
      endMinute: 0,
      days: [true, true, true, true, true, false, false],
      remind: false,
      enabled: true,
      packages: widget.defaultSocialPackages,
    );
    final saved = await Navigator.of(context).push<BlockSchedule>(
      MaterialPageRoute(
        builder: (_) => ScheduleEditorPage(schedule: fresh, apps: widget.apps),
      ),
    );
    if (saved != null) {
      final next = [..._schedules, saved];
      await BlockSchedule.saveAll(next);
      if (mounted) setState(() => _schedules = next);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DesignScreen(
      title: 'Blocking schedules',
      bottom: FilledButton(
        onPressed: _createNew,
        child: const Text('New schedule'),
      ),
      children: [
        dText(
          'Schedules are saved as plans. Automatic blocking and reminders are not active yet.',
          size: 14,
          color: kMuted,
        ),
        for (final s in _schedules)
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => _edit(s),
            child: dCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        dText(s.title, size: 17, weight: FontWeight.w700),
                        const SizedBox(height: 4),
                        dText(
                          '${_fmt(s.startHour, s.startMinute)} – ${_fmt(s.endHour, s.endMinute)} · ${s.packages.length} apps',
                          size: 14,
                          color: kMuted,
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: s.enabled,
                    onChanged: (v) async {
                      final next = _schedules
                          .map(
                            (item) => item.id == s.id
                                ? item.copyWith(enabled: v)
                                : item,
                          )
                          .toList();
                      await BlockSchedule.saveAll(next);
                      if (mounted) setState(() => _schedules = next);
                    },
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Redesign schedule editor matching `No_screen_evening.html`, `Mindful_morning.html` & `ScheduleScreen`.
class ScheduleEditorPage extends StatefulWidget {
  const ScheduleEditorPage({
    super.key,
    required this.schedule,
    required this.apps,
  });

  final BlockSchedule schedule;
  final List<Map<String, String>> apps;

  @override
  State<ScheduleEditorPage> createState() => _ScheduleEditorPageState();
}

class _ScheduleEditorPageState extends State<ScheduleEditorPage> {
  late String _title = widget.schedule.title;
  late TimeOfDay _start = widget.schedule.startTime;
  late TimeOfDay _end = widget.schedule.endTime;
  late final List<bool> _days = List.of(widget.schedule.days);
  late bool _remind = widget.schedule.remind;
  late final Set<String> _packages = Set.of(widget.schedule.packages);

  String _fmt(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  bool get _crossesMidnight =>
      (_end.hour * 60 + _end.minute) <= (_start.hour * 60 + _start.minute);

  String _appName(String pkg) {
    for (final a in widget.apps) {
      if (a['id'] == pkg) return a['name']!;
    }
    return pkg;
  }

  Future<void> _pick(bool isStart) async {
    final t = await showTimePicker(
      context: context,
      initialTime: isStart ? _start : _end,
    );
    if (t != null && mounted) {
      setState(() {
        if (isStart) {
          _start = t;
        } else {
          _end = t;
        }
      });
    }
  }

  Future<void> _rename() async {
    final ctrl = TextEditingController(text: _title);
    final result = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: kSheet,
        title: const Text('Rename schedule'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Schedule name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Cancel', style: TextStyle(color: kMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, ctrl.text.trim()),
            child: const Text('Save', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (result != null && result.isNotEmpty && mounted) {
      setState(() => _title = result);
    }
  }

  Future<void> _pickApps() async {
    final chosen = await showModalBottomSheet<Set<String>>(
      context: context,
      backgroundColor: kSheet,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _AppPickerSheet(apps: widget.apps, initial: _packages),
    );
    if (chosen != null && mounted) {
      setState(() {
        _packages
          ..clear()
          ..addAll(chosen);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final pillItems =
        _packages.map((id) => (id: id, name: _appName(id))).toList()..sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: ListView(
          children: [
            DesignHeader(
              title: _title,
              centered: true,
              surfaceBack: false,
              trailing: [
                IconButton(
                  onPressed: _rename,
                  tooltip: 'Rename',
                  icon: const Icon(
                    Icons.edit_outlined,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            // Animated 12-hour circular Dial (matching No_screen_evening.html & Mindful_morning.html)
            Center(
              child: SizedBox.square(
                dimension: 272,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: still ? 1 : 0, end: 1),
                      duration: const Duration(milliseconds: 900),
                      curve: Curves.easeOut,
                      builder: (_, v, _) => CustomPaint(
                        size: const Size.square(272),
                        painter: _ScheduleDialPainter(_start, _end, v),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _pick(true),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 2,
                            ),
                            child: Column(
                              children: [
                                dText(
                                  'Start',
                                  size: 12,
                                  color: kMuted,
                                  weight: FontWeight.w700,
                                  height: 1.1,
                                ),
                                dText(
                                  _fmt(_start),
                                  size: 30,
                                  weight: FontWeight.w700,
                                  height: 1.15,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _pick(false),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 2,
                            ),
                            child: Column(
                              children: [
                                dText(
                                  'End',
                                  size: 12,
                                  color: kMuted,
                                  weight: FontWeight.w700,
                                  height: 1.1,
                                ),
                                dText(
                                  _fmt(_end),
                                  size: 30,
                                  weight: FontWeight.w700,
                                  height: 1.15,
                                ),
                                if (_crossesMidnight)
                                  dText(
                                    '(next day)',
                                    size: 11,
                                    color: kMuted,
                                    weight: FontWeight.w700,
                                    height: 1.1,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Elevated `#1C1C1C` bottom panel with drag handle
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: kSheet,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 48,
                      height: 4,
                      decoration: BoxDecoration(
                        color: kMuted,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // M T W T F S S circular toggles
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate(7, (i) {
                      const labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
                      final selected = _days[i];
                      return GestureDetector(
                        onTap: () => setState(() => _days[i] = !_days[i]),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: math.min(
                            42.0,
                            (MediaQuery.sizeOf(context).width - 44) / 7,
                          ),
                          height: 42,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: selected ? kActiveDay : Colors.transparent,
                            border: Border.all(
                              color: selected ? Colors.transparent : kMuted,
                            ),
                          ),
                          child: dText(
                            labels[i],
                            size: 14,
                            weight: FontWeight.w800,
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: dText('Remind me 10 min before', size: 15),
                    value: _remind,
                    onChanged: (v) => setState(() => _remind = v),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: dText(
                          'Block these apps · ${pillItems.length} selected',
                          size: 14,
                          color: kMuted,
                        ),
                      ),
                      TextButton(
                        onPressed: _pickApps,
                        child: const Text(
                          'Edit',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 112),
                    child: SingleChildScrollView(
                      child: AppPillGrid(
                        items: pillItems,
                        emptyText: 'Tap Edit to choose apps for this schedule.',
                        onRemove: (id) => setState(() => _packages.remove(id)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => Navigator.of(context).pop(
                            widget.schedule.copyWith(
                              title: _title,
                              startHour: _start.hour,
                              startMinute: _start.minute,
                              endHour: _end.hour,
                              endMinute: _end.minute,
                              days: _days,
                              remind: _remind,
                              packages: _packages.toList(),
                            ),
                          ),
                          child: const Text('Save'),
                        ),
                      ),
                    ],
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

class _ScheduleDialPainter extends CustomPainter {
  _ScheduleDialPainter(this.start, this.end, this.progress);
  final TimeOfDay start;
  final TimeOfDay end;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 22;

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 30
      ..color = kCard;
    canvas.drawCircle(c, r, trackPaint);

    final a = start.hour * 60 + start.minute;
    final b = end.hour * 60 + end.minute;
    final from = (a % 720) / 720 * 2 * math.pi - math.pi / 2;
    var rawDiff = (b - a) % 720;
    if (rawDiff == 0) rawDiff = 720;
    final sweep = rawDiff / 720 * 2 * math.pi * progress;

    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 30
      ..color = Colors.white;
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      from,
      sweep,
      false,
      arcPaint,
    );

    // 12, 3, 6, 9 numerals inside the dial ring
    const marks = [(0, '12'), (1, '3'), (2, '6'), (3, '9')];
    for (final (q, label) in marks) {
      final angle = q * math.pi / 2 - math.pi / 2;
      final pos = c + Offset(math.cos(angle), math.sin(angle)) * (r - 36);
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
    }

    // Start (play) and End (pause) knobs
    final startPos = c + Offset(math.cos(from), math.sin(from)) * r;
    final endPos =
        c + Offset(math.cos(from + sweep), math.sin(from + sweep)) * r;
    final knobFill = Paint()..color = Colors.white;
    final knobStroke = Paint()
      ..color = Colors.black
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final glyph = Paint()..color = Colors.black;

    canvas.drawCircle(startPos, 17, knobFill);
    canvas.drawCircle(startPos, 17, knobStroke);
    final playPath = Path()
      ..moveTo(startPos.dx - 4, startPos.dy - 6)
      ..lineTo(startPos.dx + 6, startPos.dy)
      ..lineTo(startPos.dx - 4, startPos.dy + 6)
      ..close();
    canvas.drawPath(playPath, glyph);

    canvas.drawCircle(endPos, 17, knobFill);
    canvas.drawCircle(endPos, 17, knobStroke);
    canvas.drawRect(
      Rect.fromCenter(
        center: endPos + const Offset(-3.5, 0),
        width: 3.5,
        height: 12,
      ),
      glyph,
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: endPos + const Offset(3.5, 0),
        width: 3.5,
        height: 12,
      ),
      glyph,
    );
  }

  @override
  bool shouldRepaint(_ScheduleDialPainter old) =>
      old.start != start || old.end != end || old.progress != progress;
}

/// Calm full-screen shield shown whenever the user attempts to open a blocked app.
class BlockedAppShieldScreen extends StatefulWidget {
  const BlockedAppShieldScreen({
    super.key,
    required this.appName,
    required this.pkg,
    required this.untilMs,
    required this.strict,
    required this.accent,
    required this.onUnblockEarly,
  });

  final String appName;
  final String pkg;
  final int untilMs;
  final bool strict;
  final Color accent;
  final Future<void> Function() onUnblockEarly;

  @override
  State<BlockedAppShieldScreen> createState() => _BlockedAppShieldScreenState();
}

class _BlockedAppShieldScreenState extends State<BlockedAppShieldScreen> {
  Timer? _timer;
  int _remaining = 0;

  @override
  void initState() {
    super.initState();
    _remaining = (widget.untilMs - DateTime.now().millisecondsSinceEpoch).clamp(
      0,
      1 << 50,
    );
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _refresh());
  }

  Future<void> _refresh() async {
    final data = await blockChannel.invokeMethod<Map>('getBlockedApps');
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    final blocks = data?['blocks'] as Map?;
    final entry = blocks?[widget.pkg] as Map?;
    if (entry == null) {
      Navigator.of(context).pop();
    } else {
      setState(() => _remaining = (entry['remainingMs'] as num).toInt());
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rem = _remaining;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          child: Column(
            children: [
              const Spacer(flex: 2),
              OrbitMark(
                child: Icon(
                  widget.strict ? Icons.lock : Icons.lock_clock,
                  color: Colors.white,
                  size: 36,
                ),
              ),
              const SizedBox(height: 28),
              dText(
                widget.appName,
                size: 30,
                weight: FontWeight.w800,
                align: TextAlign.center,
              ),
              const SizedBox(height: 10),
              dText(
                'Blocked for ${formatRemainingMs(rem)}',
                size: 18,
                weight: FontWeight.w700,
                color: widget.accent,
                align: TextAlign.center,
              ),
              const SizedBox(height: 10),
              dText(
                widget.strict
                    ? 'Strict focus mode is active. Stay present.'
                    : 'Focus session active. Take a breath and stay on track.',
                size: 14,
                color: kMuted,
                align: TextAlign.center,
              ),
              const Spacer(flex: 3),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Back to home'),
              ),
              if (!widget.strict) ...[
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () async {
                    final done = await Navigator.of(context).push<bool>(
                      MaterialPageRoute(
                        builder: (_) => NormalUnblockScreen(
                          pkg: widget.pkg,
                          appName: widget.appName,
                        ),
                      ),
                    );
                    if (done == true) {
                      await widget.onUnblockEarly();
                      if (context.mounted) Navigator.of(context).pop();
                    }
                  },
                  child: const Text(
                    'Unblock early',
                    style: TextStyle(
                      color: kMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class NormalUnblockScreen extends StatefulWidget {
  const NormalUnblockScreen({
    super.key,
    required this.pkg,
    required this.appName,
  });
  final String pkg;
  final String appName;

  @override
  State<NormalUnblockScreen> createState() => _NormalUnblockScreenState();
}

class _NormalUnblockScreenState extends State<NormalUnblockScreen>
    with WidgetsBindingObserver {
  final _sentence = TextEditingController();
  Timer? _timer;
  int _remaining = 60 * 1000;
  bool _ready = false;
  bool _working = false;
  String? _error;
  late final String _challengeQuestion;
  late final int _challengeExpected;
  bool _showChallenge = false;
  final _challengeAnswer = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final seed = widget.pkg.codeUnits.fold<int>(0, (sum, code) => sum + code);
    final mode = seed % 3;
    if (mode == 0) {
      final a = 12 + seed % 9;
      final b = 7 + seed % 8;
      _challengeQuestion = '$a × $b = ?';
      _challengeExpected = a * b;
    } else if (mode == 1) {
      final divisor = 3 + seed % 8;
      final quotient = 8 + seed % 9;
      _challengeQuestion = '${divisor * quotient} ÷ $divisor = ?';
      _challengeExpected = quotient;
    } else {
      final multiplier = 3 + seed % 4;
      final answer = 7 + seed % 9;
      final offset = 5 + seed % 10;
      _challengeQuestion =
          'Solve for x: $multiplier × x + $offset = ${multiplier * answer + offset}';
      _challengeExpected = answer;
    }
    _begin();
  }

  Future<void> _begin() async {
    final ms =
        await blockChannel.invokeMethod<int>('beginUnblock', widget.pkg) ?? 0;
    if (!mounted) return;
    if (ms == 0) {
      Navigator.of(context).pop(false);
      return;
    }
    setState(() => _remaining = ms);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  Future<void> _tick() async {
    final ms = await blockChannel.invokeMethod<int>(
      'unblockWaitRemaining',
      widget.pkg,
    );
    if (!mounted) return;
    setState(() {
      _remaining = ms ?? 60 * 1000;
      _ready = _remaining == 0;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.inactive) {
      blockChannel.invokeMethod('cancelUnblock', widget.pkg);
      _timer?.cancel();
      _ready = false;
      if (mounted) Navigator.of(context).pop(false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    blockChannel.invokeMethod('cancelUnblock', widget.pkg);
    _sentence.dispose();
    _challengeAnswer.dispose();
    super.dispose();
  }

  Future<void> _finish({bool challenge = false}) async {
    if ((!_ready && !challenge) || _working) return;
    if (challenge &&
        int.tryParse(_challengeAnswer.text.trim()) != _challengeExpected) {
      setState(() => _error = 'That answer is not correct. Try again.');
      return;
    }
    setState(() {
      _working = true;
      _error = null;
    });
    final result = await blockChannel.invokeMethod<Map>('finishUnblock', {
      'package': widget.pkg,
      'sentence': _sentence.text,
      'challenge': challenge,
    });
    if (!mounted) return;
    if (result?['success'] == true) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _working = false;
        _error =
            'Type a complete sentence of at least five words, ending with punctuation.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return DesignScreen(
      title: 'Unblock ${widget.appName}',
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep blocked'),
          ),
          if (_ready) ...[
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: _working ? null : _finish,
              child: const Text('Unblock'),
            ),
          ],
          if (!_ready) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _working
                  ? null
                  : () => setState(() {
                      _showChallenge = true;
                      _error = null;
                    }),
              icon: const Icon(Icons.psychology_outlined),
              label: const Text('Complete a challenge to unblock early'),
            ),
          ],
        ],
      ),
      children: [
        const SizedBox(height: 28),
        dText(
          _ready ? 'Pause and choose' : 'Wait ${formatRemainingMs(_remaining)}',
          size: 32,
          weight: FontWeight.w800,
        ),
        dCard(
          child: dText(
            'Each unblock today adds another minute. Leaving this screen restarts the wait.',
            size: 14,
            color: kMuted,
          ),
        ),
        if (_ready) ...[
          dCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                dText(
                  'Why do you need to unblock?',
                  size: 14,
                  weight: FontWeight.w700,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _sentence,
                  maxLines: 3,
                  autocorrect: false,
                  enableSuggestions: false,
                  autofillHints: const [],
                  contextMenuBuilder: (_, _) => const SizedBox.shrink(),
                  inputFormatters: [
                    TextInputFormatter.withFunction((oldValue, newValue) {
                      if (newValue.text.length - oldValue.text.length > 1)
                        return oldValue;
                      return newValue;
                    }),
                  ],
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                  decoration: const InputDecoration(
                    hintText: 'Type a full sentence ending with punctuation.',
                    hintStyle: TextStyle(color: kMuted),
                    border: InputBorder.none,
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 6),
                  dText(_error!, size: 13, color: Colors.redAccent),
                ],
              ],
            ),
          ),
        ],
        if (_showChallenge && !_ready)
          dCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                dText(
                  'Early-unblock challenge',
                  size: 15,
                  weight: FontWeight.w700,
                ),
                const SizedBox(height: 8),
                dText('Solve this without pasting:', size: 13, color: kMuted),
                const SizedBox(height: 8),
                dText(_challengeQuestion, size: 26, weight: FontWeight.w800),
                TextField(
                  controller: _challengeAnswer,
                  keyboardType: TextInputType.number,
                  autocorrect: false,
                  enableSuggestions: false,
                  contextMenuBuilder: (_, _) => const SizedBox.shrink(),
                  inputFormatters: [
                    TextInputFormatter.withFunction((oldValue, newValue) {
                      if (newValue.text.length - oldValue.text.length > 1)
                        return oldValue;
                      return newValue;
                    }),
                  ],
                  style: const TextStyle(color: Colors.white, fontSize: 18),
                  decoration: const InputDecoration(
                    hintText: 'Your answer',
                    hintStyle: TextStyle(color: kMuted),
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _working ? null : () => _finish(challenge: true),
                  child: const Text('Submit challenge'),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 6),
                  dText(_error!, size: 13, color: Colors.redAccent),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
