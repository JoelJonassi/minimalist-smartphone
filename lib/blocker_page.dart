import 'dart:async';
import 'package:flutter/material.dart';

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
  const BlockedAppEntry({required this.untilMs, required this.strict});
  final int untilMs;
  final bool strict;

  bool get isActive => untilMs > DateTime.now().millisecondsSinceEpoch;
  int get remainingMs => (untilMs - DateTime.now().millisecondsSinceEpoch).clamp(0, 1 << 50);
}

String formatRemainingMs(int ms) {
  if (ms <= 0) return '0s';
  final totalSec = (ms / 1000).ceil();
  final h = totalSec ~/ 3600;
  final m = (totalSec % 3600) ~/ 60;
  final s = totalSec % 60;
  if (h > 0) return '${h}h ${m}m';
  if (m > 0) return '${m}m ${s.toString().padLeft(2, '0')}s';
  return '${s}s';
}

class BlockerPage extends StatefulWidget {
  const BlockerPage({
    super.key,
    required this.apps,
    required this.activeBlocks,
    required this.serviceEnabled,
    required this.accent,
    required this.onStartBlock,
    required this.onUnblock,
    required this.onClearAll,
    required this.onOpenAccessibility,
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
  ) onStartBlock;
  final Future<Map<String, BlockedAppEntry>> Function(String pkg) onUnblock;
  final Future<Map<String, BlockedAppEntry>> Function() onClearAll;
  final VoidCallback onOpenAccessibility;

  @override
  State<BlockerPage> createState() => _BlockerPageState();
}

class _BlockerPageState extends State<BlockerPage> {
  late Map<String, BlockedAppEntry> _blocks = Map.of(widget.activeBlocks);
  final Set<String> _selected = {};
  int _durationMin = 30;
  bool _untilMidnight = false;
  bool _strictMode = false;
  String _search = '';
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    // Pre-select installed social media apps so users can start a session in 1 tap.
    for (final app in widget.apps) {
      if (kSocialMediaPackages.contains(app['id'])) {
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
    if (_selected.isEmpty) return;
    final updated = await widget.onStartBlock(
      _selected.toList(),
      _durationMin,
      _strictMode,
      _untilMidnight,
    );
    if (!mounted) return;
    setState(() => _blocks = updated);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _untilMidnight
              ? 'Blocked ${_selected.length} app(s) until midnight'
              : 'Blocked ${_selected.length} app(s) for ${_durationMin >= 60 ? '${_durationMin ~/ 60}h' : '${_durationMin}m'}',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 22, 24, 8),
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

  @override
  Widget build(BuildContext context) {
    final activeEntries = _blocks.entries.where((e) => e.value.isActive).toList()
      ..sort((a, b) => a.value.untilMs.compareTo(b.value.untilMs));
    final hasUnblockable = activeEntries.any((e) => !e.value.strict);
    final socialApps = _installedSocial;
    final filteredApps = _search.trim().isEmpty
        ? widget.apps
        : widget.apps
            .where((a) => a['name']!.toLowerCase().contains(_search.trim().toLowerCase()))
            .toList();

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        title: const Text('Focus Blocker', style: TextStyle(fontWeight: FontWeight.w300, fontSize: 22)),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 10, 24, 4),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xff121212),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: widget.serviceEnabled ? widget.accent.withAlpha(110) : Colors.white24,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    widget.serviceEnabled ? Icons.verified_user_outlined : Icons.shield_outlined,
                    color: widget.serviceEnabled ? widget.accent : Colors.white70,
                    size: 22,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.serviceEnabled
                              ? 'System-wide protection active'
                              : 'Enable system-wide blocking',
                          style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w400),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.serviceEnabled
                              ? 'Blocks apps even from notifications and recent apps.'
                              : 'Currently blocks inside launcher only. Enable Accessibility for full protection.',
                          style: const TextStyle(color: Colors.white60, fontSize: 12, height: 1.35),
                        ),
                      ],
                    ),
                  ),
                  if (!widget.serviceEnabled)
                    TextButton(
                      onPressed: widget.onOpenAccessibility,
                      child: Text('Enable', style: TextStyle(color: widget.accent)),
                    ),
                ],
              ),
            ),
          ),
          if (activeEntries.isNotEmpty) ...[
            _section('CURRENTLY BLOCKED (${activeEntries.length})'),
            ...activeEntries.map((entry) {
              final pkg = entry.key;
              final b = entry.value;
              return ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                leading: Icon(
                  b.strict ? Icons.lock : Icons.lock_clock,
                  color: widget.accent,
                  size: 20,
                ),
                title: Text(
                  _appName(pkg),
                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w300),
                ),
                subtitle: Text(
                  '${formatRemainingMs(b.remainingMs)} remaining${b.strict ? ' · Strict' : ''}',
                  style: const TextStyle(color: Colors.white60, fontSize: 12),
                ),
                trailing: b.strict
                    ? const Text('Locked', style: TextStyle(color: Colors.white38, fontSize: 12))
                    : TextButton(
                        onPressed: () async {
                          final updated = await widget.onUnblock(pkg);
                          if (mounted) setState(() => _blocks = updated);
                        },
                        child: const Text('Unblock', style: TextStyle(color: Colors.white70)),
                      ),
              );
            }),
            if (hasUnblockable)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () async {
                      final updated = await widget.onClearAll();
                      if (mounted) setState(() => _blocks = updated);
                    },
                    child: const Text('End non-strict blocks', style: TextStyle(color: Colors.white60)),
                  ),
                ),
              ),
          ],
          _section('DURATION'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: const [
                (15, false, '15 min'),
                (30, false, '30 min'),
                (60, false, '1 hour'),
                (120, false, '2 hours'),
                (0, true, 'Until midnight'),
              ].map((opt) {
                final selected = opt.$2 ? _untilMidnight : (!_untilMidnight && _durationMin == opt.$1);
                return ChoiceChip(
                  label: Text(opt.$3),
                  selected: selected,
                  onSelected: (_) => setState(() {
                    _untilMidnight = opt.$2;
                    if (!opt.$2) _durationMin = opt.$1;
                  }),
                  selectedColor: Colors.white,
                  backgroundColor: const Color(0xff181818),
                  labelStyle: TextStyle(
                    color: selected ? Colors.black : Colors.white70,
                    fontWeight: selected ? FontWeight.w500 : FontWeight.w300,
                  ),
                  side: BorderSide(color: selected ? Colors.white : Colors.white24),
                  showCheckmark: false,
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
            title: const Text('Strict mode', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w300)),
            subtitle: const Text('Cannot cancel early until the timer ends', style: TextStyle(color: Colors.white60, fontSize: 12)),
            value: _strictMode,
            activeThumbColor: Colors.black,
            activeTrackColor: Colors.white,
            inactiveThumbColor: Colors.white60,
            inactiveTrackColor: const Color(0xff1e1e1e),
            onChanged: (v) => setState(() => _strictMode = v),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 6),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _selected.isEmpty ? null : _startSession,
                icon: const Icon(Icons.block, size: 18),
                label: Text(
                  _selected.isEmpty
                      ? 'Select apps below'
                      : 'Block ${_selected.length} app${_selected.length == 1 ? '' : 's'} now',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black,
                  disabledBackgroundColor: Colors.white12,
                  disabledForegroundColor: Colors.white38,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
          ),
          if (socialApps.isNotEmpty) ...[
            _section('QUICK PRESETS'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(
                    label: Text('Select all social media (${socialApps.length})'),
                    backgroundColor: const Color(0xff181818),
                    labelStyle: TextStyle(color: widget.accent, fontSize: 13),
                    side: BorderSide(color: widget.accent.withAlpha(120)),
                    onPressed: () {
                      setState(() {
                        for (final a in socialApps) {
                          _selected.add(a['id']!);
                        }
                      });
                    },
                  ),
                  if (_selected.isNotEmpty)
                    ActionChip(
                      label: const Text('Clear selection'),
                      backgroundColor: const Color(0xff181818),
                      labelStyle: const TextStyle(color: Colors.white70, fontSize: 13),
                      side: const BorderSide(color: Colors.white24),
                      onPressed: () => setState(() => _selected.clear()),
                    ),
                ],
              ),
            ),
          ],
          _section('CHOOSE APPS TO BLOCK'),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: TextField(
              style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w300),
              decoration: const InputDecoration(
                hintText: 'Filter installed apps...',
                hintStyle: TextStyle(color: Colors.white38),
                prefixIcon: Icon(Icons.search, color: Colors.white54, size: 20),
                enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white24)),
                focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.white70)),
              ),
              onChanged: (v) => setState(() => _search = v),
            ),
          ),
          ...filteredApps.map((app) {
            final id = app['id']!;
            final checked = _selected.contains(id);
            final isSocial = kSocialMediaPackages.contains(id);
            return CheckboxListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              value: checked,
              activeColor: Colors.white,
              checkColor: Colors.black,
              side: const BorderSide(color: Colors.white38),
              title: Text(
                app['name']!,
                style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w300),
              ),
              subtitle: isSocial
                  ? Text('Social media', style: TextStyle(color: widget.accent.withAlpha(200), fontSize: 12))
                  : null,
              onChanged: (v) {
                setState(() {
                  if (v == true) {
                    _selected.add(id);
                  } else {
                    _selected.remove(id);
                  }
                });
              },
            );
          }),
        ],
      ),
    );
  }
}

/// Calm full-screen shield shown whenever the user attempts to open a blocked app.
class BlockedAppShieldScreen extends StatefulWidget {
  const BlockedAppShieldScreen({
    super.key,
    required this.appName,
    required this.untilMs,
    required this.strict,
    required this.accent,
    required this.onUnblockEarly,
  });

  final String appName;
  final int untilMs;
  final bool strict;
  final Color accent;
  final Future<void> Function() onUnblockEarly;

  @override
  State<BlockedAppShieldScreen> createState() => _BlockedAppShieldScreenState();
}

class _BlockedAppShieldScreenState extends State<BlockedAppShieldScreen> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (DateTime.now().millisecondsSinceEpoch >= widget.untilMs) {
        Navigator.of(context).pop();
      } else {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rem = (widget.untilMs - DateTime.now().millisecondsSinceEpoch).clamp(0, 1 << 50);
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 36),
          child: Column(
            children: [
              const Spacer(flex: 2),
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: widget.accent.withAlpha(160), width: 1.6),
                ),
                child: Icon(
                  widget.strict ? Icons.lock : Icons.lock_clock,
                  color: widget.accent,
                  size: 36,
                ),
              ),
              const SizedBox(height: 28),
              Text(
                widget.appName,
                style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w300),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                'Blocked for ${formatRemainingMs(rem)}',
                style: TextStyle(color: widget.accent, fontSize: 18, fontWeight: FontWeight.w400),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                widget.strict
                    ? 'Strict focus mode is active. Stay present.'
                    : 'Focus session active. Take a breath and stay on track.',
                style: const TextStyle(color: Colors.white70, fontSize: 14, height: 1.45),
                textAlign: TextAlign.center,
              ),
              const Spacer(flex: 3),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text('Back to home'),
                ),
              ),
              if (!widget.strict) ...[
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () async {
                    await widget.onUnblockEarly();
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  child: const Text('Unblock early', style: TextStyle(color: Colors.white54)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
