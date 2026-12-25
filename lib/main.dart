import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'blocker_page.dart';
import 'design_system.dart';
import 'metrics_page.dart';
import 'onboarding_guide.dart';
import 'settings_page.dart';
import 'support_page.dart';
import 'wave_alphabet.dart';

const native = MethodChannel('launcher');
const grey = TextStyle(color: Colors.white70, fontSize: 15);
TextStyle light(double s, [Color c = Colors.white]) =>
    TextStyle(fontSize: s, fontWeight: FontWeight.w300, color: c);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildMinimalistTheme(),
      home: const Launcher(),
    ),
  );
}

class Launcher extends StatefulWidget {
  const Launcher({super.key});
  @override
  State<Launcher> createState() => _LauncherState();
}

class _LauncherState extends State<Launcher>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final sky = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );
  late final balance = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
  );
  List<Map<String, String>> apps = [];
  final Map<String, Uint8List?> _iconCache = {};
  final Set<String> _loadingIcons = {};
  Set<String> pinned = {}, paused = {}, hidden = {};
  LauncherPrefs userPrefs = const LauncherPrefs();
  String? activeLetter;
  String? _pendingAlphabetLetter;
  bool browsingAllApps = false;
  bool scrubbingAlphabet = false;
  final ScrollController allAppsScroll = ScrollController();
  int? temp, minutes;
  int? tempMin, tempMax;
  List<({String hour, int temp})> hourlyForecast = [];
  ScrollMetricsData scrollMetrics = const ScrollMetricsData();
  UsageDetailsData usageDetails = const UsageDetailsData();
  Map<String, BlockedAppEntry> blockedApps = {};
  bool blockerServiceEnabled = false;
  bool _showingBlockShield = false;
  int unlocksToday = 0;
  int? nextAlarmMs;
  String? nextEventTitle;
  int? nextEventMs;
  int batteryLevel = 100;
  bool batteryCharging = false;
  bool isLocked = false;
  bool isDefaultLauncher = true;
  double latitude = 50;
  DateTime? fetched;
  DateTime? _lastUsageFetch;
  bool _isLoading = false;
  bool _isResumed = true;
  bool _guidePrompted = false;
  bool _showContextGuide = false;
  int _contextGuideStep = 0;
  bool _showAlphabetHint = true;
  bool _markingAlphabetHint = false;
  int _lastMinute = DateTime.now().minute;
  Timer? clock;
  String? lockBackgroundPath;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    native.setMethodCallHandler((call) async {
      if (call.method == 'homePressed') {
        goHome();
        load();
      } else if (call.method == 'appsChanged') {
        _iconCache.clear();
        load(forceApps: true);
      } else if (call.method == 'batteryChanged') {
        final map = call.arguments as Map?;
        if (map != null && mounted) {
          setState(() {
            batteryLevel = (map['level'] as int?) ?? batteryLevel;
            batteryCharging = (map['charging'] as bool?) ?? batteryCharging;
          });
        }
      } else if (call.method == 'screenStateChanged') {
        final on = (call.arguments as bool?) ?? true;
        if (mounted) {
          _isResumed = on;
          if (on) {
            _startClock();
            _syncSkyAnimation();
          } else {
            clock?.cancel();
            if (sky.isAnimating) sky.stop();
          }
        }
      } else if (call.method == 'lockStateChanged') {
        final locked = (call.arguments as bool?) ?? false;
        if (mounted && locked != isLocked) {
          setState(() => isLocked = locked);
        }
        if (mounted) _syncSkyAnimation();
      } else if (call.method == 'lockBackgroundChanged') {
        if (mounted)
          setState(() => lockBackgroundPath = call.arguments as String?);
      } else if (call.method == 'blockedAppIntercepted') {
        final map = call.arguments as Map?;
        if (map != null && mounted) {
          final id = (map['id'] as String?) ?? '';
          final untilMs = (map['untilMs'] as num?)?.toInt() ?? 0;
          final strict = (map['strict'] as bool?) ?? false;
          if (id.isNotEmpty) {
            _showBlockedShield(id, untilMs, strict);
          }
        }
      }
    });
    _startClock();
    _syncSkyAnimation();
    load(forceApps: true);
    native.invokeMethod<String>('getLockBackgroundPath').then((path) {
      if (mounted) setState(() => lockBackgroundPath = path);
    });
  }

  void _startClock() {
    clock?.cancel();
    clock = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!_isResumed || !mounted) return;
      final m = DateTime.now().minute;
      if (m != _lastMinute) {
        _lastMinute = m;
        setState(() {});
      }
    });
  }

  void _syncSkyAnimation() {
    final shouldRun =
        _isResumed && activeAtmosphere != 'still' && userPrefs.animations;
    if (shouldRun && !sky.isAnimating) {
      sky.repeat();
    } else if (!shouldRun && sky.isAnimating) {
      sky.stop();
    }
  }

  @override
  void dispose() {
    native.setMethodCallHandler(null);
    WidgetsBinding.instance.removeObserver(this);
    clock?.cancel();
    allAppsScroll.dispose();
    sky.dispose();
    balance.dispose();
    super.dispose();
  }

  void goHome() {
    FocusManager.instance.primaryFocus?.unfocus();
    if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    if (browsingAllApps || activeLetter != null || scrubbingAlphabet) {
      setState(() {
        browsingAllApps = false;
        activeLetter = null;
        _pendingAlphabetLetter = null;
        scrubbingAlphabet = false;
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      _isResumed = true;
      _startClock();
      goHome();
      _syncSkyAnimation();
      load();
    } else if (s == AppLifecycleState.paused || s == AppLifecycleState.hidden) {
      _isResumed = false;
      clock?.cancel();
      if (sky.isAnimating) sky.stop();
    }
  }

  Future<void> _ensureIcon(String pkg) async {
    if (_iconCache.containsKey(pkg) || _loadingIcons.contains(pkg)) return;
    _loadingIcons.add(pkg);
    try {
      final bytes = await native.invokeMethod<Uint8List>('icon', pkg);
      if (mounted) {
        _iconCache[pkg] = bytes;
        // Alphabet scrubbing can rebuild the app list many times per second.
        // Keep the native icon result cached, but defer the rebuild until the
        // gesture ends so it cannot starve the sky animation or touch events.
        if (!scrubbingAlphabet) {
          setState(() {});
        }
      }
    } catch (_) {
      _iconCache[pkg] = null;
    } finally {
      _loadingIcons.remove(pkg);
    }
  }

  Future<void> load({bool forceApps = false}) async {
    if (_isLoading && !forceApps) return;
    _isLoading = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final needApps = forceApps || apps.isEmpty;
      final needUsage =
          minutes == null ||
          _lastUsageFetch == null ||
          DateTime.now().difference(_lastUsageFetch!).inSeconds >= 60;

      final futures = await Future.wait<dynamic>([
        needApps ? native.invokeListMethod<Map>('apps') : Future.value(null),
        needUsage ? native.invokeMethod<int>('usage') : Future.value(minutes),
        native.invokeMethod<Map>('battery'),
        native.invokeMethod<bool>('isDefaultLauncher'),
        native.invokeMethod<bool>('isLocked'),
        native.invokeMethod<Map>('scrollMetrics'),
        native.invokeMethod<Map>('contextSummary'),
        needUsage
            ? native.invokeMethod<Map>('usageDetails')
            : Future.value(null),
        native.invokeMethod<Map>('getBlockedApps'),
      ]);

      if (!mounted) return;
      final rawApps = futures[0] as List<Map>?;
      final used = futures[1] as int?;
      final battery = futures[2] as Map?;
      final isDefault = (futures[3] as bool?) ?? true;
      final locked = (futures[4] as bool?) ?? false;
      final rawScroll = futures[5] as Map?;
      final rawCtx = futures[6] as Map?;
      final rawUsageDetails = futures[7] as Map?;
      final rawBlocked = futures[8] as Map?;
      if (needUsage) _lastUsageFetch = DateTime.now();

      final loadedPrefs = LauncherPrefs.fromSharedPreferences(prefs);
      final showAlphabetHint = !(prefs.getBool('seen_alphabet_hint') ?? false);
      setState(() {
        pinned = (prefs.getStringList('pinned') ?? []).toSet();
        paused = (prefs.getStringList('paused') ?? []).toSet();
        hidden = (prefs.getStringList('hidden') ?? []).toSet();
        userPrefs = loadedPrefs;
        if (rawApps != null) {
          apps = rawApps.map((m) => Map<String, String>.from(m)).toList()
            ..sort(
              (a, b) =>
                  a['name']!.toLowerCase().compareTo(b['name']!.toLowerCase()),
            );
        }
        minutes = used;
        if (rawUsageDetails != null) {
          usageDetails = UsageDetailsData.fromMap(rawUsageDetails);
        }
        if (rawBlocked != null) {
          blockerServiceEnabled =
              (rawBlocked['serviceEnabled'] as bool?) ?? false;
          blockedApps = _parseBlockedMap(rawBlocked['blocks'] as Map?);
        }
        if (battery != null) {
          batteryLevel = (battery['level'] as int?) ?? batteryLevel;
          batteryCharging = (battery['charging'] as bool?) ?? batteryCharging;
        }
        scrollMetrics = ScrollMetricsData.fromMap(rawScroll);
        if (rawCtx != null) {
          unlocksToday = (rawCtx['unlocks'] as int?) ?? unlocksToday;
          nextAlarmMs = (rawCtx['nextAlarmMs'] as num?)?.toInt();
          nextEventTitle = rawCtx['nextEventTitle'] as String?;
          nextEventMs = (rawCtx['nextEventMs'] as num?)?.toInt();
        }
        isDefaultLauncher = isDefault;
        isLocked = locked;
        _showAlphabetHint = showAlphabetHint;
      });
      native.invokeMethod('setShowWhenLocked', loadedPrefs.minimalLockScreen);
      native.invokeMethod('setDailyAppLimits', loadedPrefs.dailyAppLimits);
      _syncSkyAnimation();
      if (!_guidePrompted &&
          !(prefs.getBool('seen_onboarding_guide') ?? false) &&
          !locked) {
        _guidePrompted = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) openGuide(showContextGuide: true);
        });
      }
      weather();
    } finally {
      _isLoading = false;
    }
  }

  void _markAlphabetHintShown() {
    if (!_showAlphabetHint || _markingAlphabetHint) return;
    _markingAlphabetHint = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('seen_alphabet_hint', true);
      if (mounted) setState(() => _showAlphabetHint = false);
      _markingAlphabetHint = false;
    });
  }

  Future<void> weather() async {
    if (fetched != null && DateTime.now().difference(fetched!).inMinutes < 30)
      return;
    fetched = DateTime.now();
    try {
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied)
        p = await Geolocator.requestPermission();
      final pos = await Geolocator.getCurrentPosition().timeout(
        const Duration(seconds: 20),
      );
      final r = await http
          .get(
            Uri.https('api.open-meteo.com', '/v1/forecast', {
              'latitude': pos.latitude.toStringAsFixed(2),
              'longitude': pos.longitude.toStringAsFixed(2),
              'current': 'temperature_2m',
              'hourly': 'temperature_2m',
              'daily': 'temperature_2m_max,temperature_2m_min',
              'forecast_days': '1',
              'timezone': 'auto',
            }),
          )
          .timeout(const Duration(seconds: 10));
      final body = jsonDecode(r.body) as Map<String, dynamic>;
      final t = (body['current']['temperature_2m'] as num).round();
      int? minT, maxT;
      final daily = body['daily'] as Map<String, dynamic>?;
      if (daily != null) {
        final mins = daily['temperature_2m_min'] as List?;
        final maxs = daily['temperature_2m_max'] as List?;
        if (mins != null && mins.isNotEmpty) minT = (mins.first as num).round();
        if (maxs != null && maxs.isNotEmpty) maxT = (maxs.first as num).round();
      }
      final hours = <({String hour, int temp})>[];
      final hourly = body['hourly'] as Map<String, dynamic>?;
      if (hourly != null) {
        final times = (hourly['time'] as List?) ?? const [];
        final temps = (hourly['temperature_2m'] as List?) ?? const [];
        final curHour = DateTime.now().hour;
        for (var i = 0; i < min(times.length, temps.length); i++) {
          final ts = times[i].toString();
          final hh = ts.length >= 16 ? ts.substring(11, 16) : ts;
          final hNum = int.tryParse(hh.split(':').first) ?? 0;
          if (hNum >= curHour && hours.length < 8) {
            hours.add((hour: hh, temp: (temps[i] as num).round()));
          }
        }
      }
      if (mounted) {
        setState(() {
          temp = t;
          tempMin = minT;
          tempMax = maxT;
          hourlyForecast = hours;
          latitude = pos.latitude;
        });
        _syncSkyAnimation();
      }
    } catch (_) {
      fetched = null; // try again on the next resume
    }
  }

  /// Resolves `'snow'`, `'cold'`, `'freeze'`, `'sun'`, `'hot'`, or `'still'`.
  String get homeAtmosphere {
    if (userPrefs.seasonMode != 'auto') return userPrefs.seasonMode;
    if (temp != null) {
      if (temp! <= 0) return 'freeze';
      if (temp! <= 10) return 'cold';
      if (temp! >= 32) return 'hot';
    }
    var m = DateTime.now().month;
    if (latitude < 0) m = (m + 5) % 12 + 1;
    if (m == 12 || m <= 2) return 'snow';
    return m >= 6 && m <= 8 ? 'sun' : 'still';
  }

  String get activeAtmosphere {
    if (isLocked &&
        userPrefs.minimalLockScreen &&
        userPrefs.lockAtmosphere != 'same') {
      return userPrefs.lockAtmosphere;
    }
    return homeAtmosphere;
  }

  Color get seasonAccent {
    if (userPrefs.monochromeColors) return Colors.white;
    switch (activeAtmosphere) {
      case 'snow':
        return const Color(0xffa9d6ff);
      case 'cold':
        return const Color(0xff9cc3e6);
      case 'freeze':
        return const Color(0xff7dd3fc);
      case 'sun':
        return const Color(0xffffb43a);
      case 'hot':
        return const Color(0xffff7a33);
      default:
        return Colors.white;
    }
  }

  List<Map<String, String>> get visibleApps =>
      apps.where((a) => !hidden.contains(a['id'])).toList();

  String _bucketOf(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '#';
    final ch = trimmed[0].toUpperCase();
    return RegExp(r'[A-Z]').hasMatch(ch) ? ch : '#';
  }

  List<String> get availableLetters {
    final set = <String>{};
    for (final a in visibleApps) {
      set.add(_bucketOf(a['name']!));
    }
    final list = set.toList()
      ..sort((a, b) {
        if (a == '#') return 1;
        if (b == '#') return -1;
        return a.compareTo(b);
      });
    return ['☆', ...list];
  }

  Color _dotColor(String id) {
    const palette = [
      Color(0xff9ccaff),
      Color(0xffffc478),
      Color(0xffa8e6cf),
      Color(0xfff4a9c4),
      Color(0xffc9b8ff),
      Color(0xffffe082),
      Color(0xff80deea),
    ];
    return palette[id.hashCode.abs() % palette.length];
  }

  Future<void> _saveSet(String key, Set<String> set) async {
    (await SharedPreferences.getInstance()).setStringList(key, set.toList());
  }

  Future<void> openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SettingsPage(
          prefs: userPrefs,
          isDefaultLauncher: isDefaultLauncher,
          hiddenApps: apps.where((a) => hidden.contains(a['id'])).toList(),
          apps: apps,
          onChanged: (next) {
            setState(() => userPrefs = next);
            native.invokeMethod('setShowWhenLocked', next.minimalLockScreen);
            native.invokeMethod('setDailyAppLimits', next.dailyAppLimits);
            _syncSkyAnimation();
          },
          onUnhideApp: (id) {
            setState(() => hidden.remove(id));
            _saveSet('hidden', hidden);
          },
          onOpenHomeSettings: () => native.invokeMethod(
            isDefaultLauncher ? 'homeSettings' : 'setDefaultLauncher',
          ),
          onOpenUsageSettings: () => native.invokeMethod('usageSettings'),
          onOpenAccessibilitySettings: () =>
              native.invokeMethod('accessibilitySettings'),
          onOpenAppPermissions: () => native.invokeMethod('appPermissions'),
          onOpenNotificationSettings: () =>
              native.invokeMethod('notificationSettings'),
          onRequestCalendarPermission: () =>
              native.invokeMethod('requestCalendarPermission'),
          onOpenGuide: () => openGuide(),
          onOpenSupport: () => openSupport(),
          onOpenBlocker: () => openBlocker(),
          onOpenMetrics: () => openMetrics(),
          onPickLockBackground: () async {
            await native.invokeMethod('pickLockBackground');
          },
          onClearLockBackground: () async {
            await native.invokeMethod('clearLockBackground');
            if (mounted) setState(() => lockBackgroundPath = null);
          },
          hasCustomLockBackground: lockBackgroundPath != null,
        ),
      ),
    );
    load();
  }

  Map<String, BlockedAppEntry> _parseBlockedMap(Map? raw) {
    final result = <String, BlockedAppEntry>{};
    if (raw == null) return result;
    raw.forEach((k, v) {
      if (k is String && v is Map) {
        final until = (v['untilMs'] as num?)?.toInt() ?? 0;
        final remaining = (v['remainingMs'] as num?)?.toInt() ?? 0;
        final strict = (v['strict'] as bool?) ?? false;
        if (remaining > 0) {
          result[k] = BlockedAppEntry(
            untilMs: until,
            strict: strict,
            initialRemainingMs: remaining,
          );
        }
      }
    });
    return result;
  }

  String _appNameFor(String pkg) {
    for (final a in apps) {
      if (a['id'] == pkg) return a['name']!;
    }
    return pkg;
  }

  Future<void> _showBlockedShield(String pkg, int untilMs, bool strict) async {
    if (_showingBlockShield || !mounted) return;
    _showingBlockShield = true;
    try {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => BlockedAppShieldScreen(
            appName: _appNameFor(pkg),
            pkg: pkg,
            untilMs: untilMs,
            strict: strict,
            accent: seasonAccent,
            onUnblockEarly: () async {
              final res = await native.invokeMethod<Map>('getBlockedApps');
              if (mounted && res != null) {
                setState(
                  () => blockedApps = _parseBlockedMap(res['blocks'] as Map?),
                );
              }
            },
          ),
        ),
      );
    } finally {
      _showingBlockShield = false;
    }
  }

  Future<void> openBlocker() async {
    final todayByApp = {for (final a in usageDetails.topApps) a.id: a.minutes};
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BlockerPage(
          apps: apps.where((a) => a['protected'] != 'true').toList(),
          activeBlocks: blockedApps,
          serviceEnabled: blockerServiceEnabled,
          accent: seasonAccent,
          todayUsageByApp: todayByApp,
          onStartBlock: (pkgs, mins, strict, untilMidnight) async {
            final res = await native.invokeMethod<Map>('startFocusBlock', {
              'packages': pkgs,
              'durationMinutes': mins,
              'strict': strict,
              'untilMidnight': untilMidnight,
            });
            final parsed = _parseBlockedMap(res?['blocks'] as Map?);
            if (mounted) setState(() => blockedApps = parsed);
            return parsed;
          },
          onUnblock: (pkg) async {
            final res = await native.invokeMethod<Map>('getBlockedApps');
            final parsed = _parseBlockedMap(res?['blocks'] as Map?);
            if (mounted) setState(() => blockedApps = parsed);
            return parsed;
          },
          onOpenAccessibility: () =>
              native.invokeMethod('accessibilitySettings'),
        ),
      ),
    );
    load();
  }

  Future<void> openGuide({bool showContextGuide = false}) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (ctx) => OnboardingGuide(
          accent: seasonAccent,
          isDefaultLauncher: isDefaultLauncher,
          onSetDefaultLauncher: () => native.invokeMethod('setDefaultLauncher'),
          onOpenUsageSettings: () => native.invokeMethod('usageSettings'),
          onOpenAccessibilitySettings: () =>
              native.invokeMethod('accessibilitySettings'),
          onFinish: () async {
            final p = await SharedPreferences.getInstance();
            await p.setBool('seen_onboarding_guide', true);
            if (showContextGuide && mounted) {
              setState(() {
                _showContextGuide = true;
                _contextGuideStep = 0;
              });
            }
            if (ctx.mounted) Navigator.of(ctx).pop();
          },
        ),
      ),
    );
    load();
  }

  Future<void> openSupport() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SupportPage(
          accent: seasonAccent,
          onOpenUrl: (url) => native.invokeMethod('openUrl', url),
        ),
      ),
    );
  }

  String _formatClockMs(int ms) {
    final dt = DateTime.fromMillisecondsSinceEpoch(ms);
    return _formatTime(dt);
  }

  Future<void> openMetrics() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MetricsPage(
          metrics: scrollMetrics,
          usageDetails: usageDetails,
          accent: seasonAccent,
          screenMinutes: minutes,
          unlocks: unlocksToday,
          nextAlarmLabel: nextAlarmMs != null
              ? _formatClockMs(nextAlarmMs!)
              : null,
          nextEventLabel: (nextEventTitle != null && nextEventMs != null)
              ? '$nextEventTitle · ${_formatClockMs(nextEventMs!)}'
              : null,
          dailyScrollLimitM: userPrefs.dailyScrollLimitM,
          dailyScreenLimitMin: userPrefs.dailyScreenLimitMin,
          onEnableScrollTracker: () =>
              native.invokeMethod('accessibilitySettings'),
          onOpenUsageSettings: () => native.invokeMethod('usageSettings'),
          onOpenSupport: () => openSupport(),
        ),
      ),
    );
    load();
  }

  void openForecastSheet() {
    String fmtT(int? c) {
      if (c == null) return '--°';
      if (!userPrefs.useFahrenheit) return '$c°C';
      return '${(c * 9 / 5 + 32).round()}°F';
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xff101010),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(fmtT(temp), style: light(42, seasonAccent)),
                  if (tempMin != null && tempMax != null)
                    Text(
                      'H ${fmtT(tempMax)}  ·  L ${fmtT(tempMin)}',
                      style: grey,
                    ),
                ],
              ),
              const SizedBox(height: 18),
              if (hourlyForecast.isEmpty)
                const Text(
                  'Forecast will appear once location weather loads.',
                  style: grey,
                )
              else
                SizedBox(
                  height: 76,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: hourlyForecast.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 18),
                    itemBuilder: (_, i) {
                      final h = hourlyForecast[i];
                      return Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            h.hour,
                            style: const TextStyle(
                              color: Colors.white60,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(fmtT(h.temp), style: light(18)),
                        ],
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> openBalanceSheet() async {
    balance.repeat();
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.black,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.72,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Text('Gaining balance', style: light(28)),
                Expanded(
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: BalancePainter(
                      balance,
                      MediaQuery.disableAnimationsOf(context),
                    ),
                  ),
                ),
                const Text('Example figures, not your data', style: grey),
              ],
            ),
          ),
        ),
      ),
    );
    balance.stop();
  }

  void openSearchSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xff0d0d0d),
      isScrollControlled: true,
      builder: (ctx) => _QuickSearchSheet(
        apps: apps,
        buildIcon: _buildAppIcon,
        onOpen: (app) {
          Navigator.pop(ctx);
          open(app);
        },
        onOptions: (app) {
          Navigator.pop(ctx);
          options(app);
        },
      ),
    );
  }

  Future<void> open(Map<String, String> app) async {
    final id = app['id']!;
    final block = blockedApps[id];
    if (block != null && block.isActive) {
      await _showBlockedShield(id, block.untilMs, block.strict);
      return;
    }
    if (paused.contains(id)) {
      final secs = userPrefs.pauseSeconds;
      final go = await Navigator.of(context).push<bool>(
        PageRouteBuilder(
          opaque: true,
          transitionDuration: const Duration(milliseconds: 220),
          pageBuilder: (_, _, _) => _MindfulPauseScreen(
            appName: app['name']!,
            seconds: secs,
            accent: seasonAccent,
            sky: sky,
            showSky: homeAtmosphere != 'still' && userPrefs.animations,
            atmosphere: homeAtmosphere,
            snowDensity: userPrefs.snowDensity,
          ),
          transitionsBuilder: (_, anim, _, child) =>
              FadeTransition(opacity: anim, child: child),
        ),
      );
      if (go != true) return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    native.invokeMethod('open', app['id']);
  }

  void options(Map<String, String> app) {
    final id = app['id']!;
    Widget item(String label, Set<String> set, String key) => ListTile(
      title: Text(label),
      onTap: () async {
        setState(() => set.contains(id) ? set.remove(id) : set.add(id));
        Navigator.pop(context);
        await _saveSet(key, set);
      },
    );
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xff151515),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            item(
              pinned.contains(id)
                  ? 'Remove from favorites'
                  : 'Pin to favorites (up to ${userPrefs.maxPinned})',
              pinned,
              'pinned',
            ),
            item(
              paused.contains(id)
                  ? 'Remove mindful pause'
                  : 'Add ${userPrefs.pauseSeconds}s mindful pause',
              paused,
              'paused',
            ),
            if (app['protected'] != 'true')
              ListTile(
                title: Text(
                  blockedApps[id]?.isActive == true
                      ? 'Manage focus block'
                      : 'Block for 30 min',
                ),
                onTap: () async {
                  Navigator.pop(context);
                  if (blockedApps[id]?.isActive == true) {
                    openBlocker();
                  } else {
                    final res = await native.invokeMethod<Map>(
                      'startFocusBlock',
                      {
                        'packages': [id],
                        'durationMinutes': 30,
                        'strict': false,
                        'untilMidnight': false,
                      },
                    );
                    if (mounted) {
                      setState(
                        () => blockedApps = _parseBlockedMap(
                          res?['blocks'] as Map?,
                        ),
                      );
                    }
                  }
                },
              ),
            item(
              hidden.contains(id) ? 'Unhide app' : 'Hide from app list',
              hidden,
              'hidden',
            ),
            ListTile(
              title: const Text('App info'),
              onTap: () {
                Navigator.pop(context);
                native.invokeMethod('appInfo', id);
              },
            ),
            ListTile(
              title: const Text(
                'Uninstall',
                style: TextStyle(color: Colors.redAccent),
              ),
              onTap: () {
                Navigator.pop(context);
                native.invokeMethod('uninstall', id);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppIcon(String pkg, {double size = 26}) {
    if (userPrefs.iconStyle == 'none') return const SizedBox.shrink();
    if (userPrefs.iconStyle == 'dots') {
      return Padding(
        padding: const EdgeInsets.only(right: 16),
        child: Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: _dotColor(pkg),
            shape: BoxShape.circle,
          ),
        ),
      );
    }
    _ensureIcon(pkg);
    final bytes = _iconCache[pkg];
    Widget img = bytes != null
        ? ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Image.memory(
              bytes,
              width: size,
              height: size,
              fit: BoxFit.cover,
              gaplessPlayback: true,
            ),
          )
        : Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: Colors.white12,
              borderRadius: BorderRadius.circular(6),
            ),
          );
    if (userPrefs.iconStyle == 'monochrome' && bytes != null) {
      img = ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          0.2126,
          0.7152,
          0.0722,
          0,
          20,
          0.2126,
          0.7152,
          0.0722,
          0,
          20,
          0.2126,
          0.7152,
          0.0722,
          0,
          20,
          0,
          0,
          0,
          0.9,
          0,
        ]),
        child: img,
      );
    }
    return Padding(padding: const EdgeInsets.only(right: 16), child: img);
  }

  Widget appRow(Map<String, String> a, {double fontSize = 21}) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: () => open(a),
    onLongPress: () => options(a),
    child: SizedBox(
      width: double.infinity,
      height: 52,
      child: Row(
        children: [
          _buildAppIcon(a['id']!),
          Expanded(
            child: Text(
              a['name']!,
              style: light(fontSize),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (blockedApps[a['id']]?.isActive == true)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Icon(Icons.lock_outline, size: 15, color: seasonAccent),
            )
          else if (paused.contains(a['id']))
            const Padding(
              padding: EdgeInsets.only(left: 8),
              child: Icon(
                Icons.hourglass_bottom,
                size: 15,
                color: Colors.white30,
              ),
            ),
        ],
      ),
    ),
  );

  String _formatTime(DateTime now) {
    String two(int n) => '$n'.padLeft(2, '0');
    if (userPrefs.use24Hour) return '${two(now.hour)}:${two(now.minute)}';
    final h = now.hour % 12 == 0 ? 12 : now.hour % 12;
    final suffix = now.hour >= 12 ? 'PM' : 'AM';
    return '$h:${two(now.minute)} $suffix';
  }

  String _formatTemp() {
    if (temp == null) return '--°';
    if (!userPrefs.useFahrenheit) return '$temp°C';
    final f = (temp! * 9 / 5 + 32).round();
    return '$f°F';
  }

  String _weekdayShort(DateTime now) {
    const days = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    return days[(now.weekday - 1).clamp(0, 6)];
  }

  String _dayMonthShort(DateTime now) {
    const months = [
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MAY',
      'JUN',
      'JUL',
      'AUG',
      'SEP',
      'OCT',
      'NOV',
      'DEC',
    ];
    return '${now.day} ${months[(now.month - 1).clamp(0, 11)]}';
  }

  String _shortReadableDate(DateTime now) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${days[(now.weekday - 1).clamp(0, 6)]}, ${now.day} ${months[(now.month - 1).clamp(0, 11)]}';
  }

  (double, String, bool) _ringMetrics() {
    switch (userPrefs.ringMode) {
      case 'screen_time':
        final used = (minutes ?? 0).toDouble();
        final limit = max(1, userPrefs.dailyScreenLimitMin).toDouble();
        final label = minutes == null
            ? 'Screen time'
            : '${minutes! ~/ 60}h ${minutes! % 60}m';
        return ((used / limit).clamp(0.0, 1.0), label, used >= limit);
      case 'battery':
        return (batteryLevel / 100.0, '$batteryLevel%', batteryCharging);
      case 'scroll':
      default:
        final limit = max(1, userPrefs.dailyScrollLimitM).toDouble();
        final label = scrollMetrics.enabled
            ? '↕ ${formatDistance(scrollMetrics.today)}'
            : '↕ Scroll';
        return (
          (scrollMetrics.today / limit).clamp(0.0, 1.0),
          label,
          scrollMetrics.today >= limit,
        );
    }
  }

  Widget _buildSplitWeekdayClock(DateTime now) {
    final dayLetters = _weekdayShort(now);
    const bigStyle = TextStyle(
      fontSize: 64,
      fontWeight: FontWeight.w200,
      color: Colors.white,
      letterSpacing: 18,
      height: 1.0,
    );
    const infoStyle = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w400,
      color: Colors.white,
      letterSpacing: 1.6,
    );

    return SizedBox(
      width: 312,
      height: 144,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/orbit.png',
              fit: BoxFit.fill,
              excludeFromSemantics: true,
            ),
          ),
          // Top half of the giant weekday letters
          ClipRect(
            clipper: const _HorizontalBandClipper(0.0, 0.36),
            child: Text(dayLetters, style: bigStyle),
          ),
          // Bottom half of the giant weekday letters
          ClipRect(
            clipper: const _HorizontalBandClipper(0.64, 1.0),
            child: Text(dayLetters, style: bigStyle),
          ),
          // Crisp time · date · temp strip running right through the center slice
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              GestureDetector(
                onTap: () => native.invokeMethod('clock'),
                child: Text(_formatTime(now), style: infoStyle),
              ),
              const SizedBox(width: 20),
              GestureDetector(
                onTap: () => native.invokeMethod('calendar'),
                child: Text(_dayMonthShort(now), style: infoStyle),
              ),
              const SizedBox(width: 20),
              GestureDetector(
                onTap: openForecastSheet,
                child: Text(
                  _formatTemp(),
                  style: infoStyle.copyWith(color: seasonAccent),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCenteredClock(DateTime now) {
    String two(int n) => '$n'.padLeft(2, '0');
    if (userPrefs.clockStyle == 'weekday') {
      return _buildSplitWeekdayClock(now);
    }

    final (ringProgress, ringLabel, ringAccent) = _ringMetrics();
    Widget clockFace;
    switch (userPrefs.clockStyle) {
      case 'circle':
        clockFace = SizedBox(
          width: 152,
          height: 152,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                child: Transform.scale(
                  scale: 1.28,
                  child: const OrbitMark(child: SizedBox.shrink()),
                ),
              ),
              CustomPaint(
                painter: CircleClockPainter(
                  progress: ringProgress,
                  color: ringAccent ? seasonAccent : Colors.white,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        userPrefs.use24Hour
                            ? '${two(now.hour)}:${two(now.minute)}'
                            : '${now.hour % 12 == 0 ? 12 : now.hour % 12}:${two(now.minute)}',
                        style: light(34),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (!userPrefs.use24Hour)
                            Text(
                              now.hour >= 12 ? 'PM · ' : 'AM · ',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                              ),
                            ),
                          if (userPrefs.ringMode == 'battery' &&
                              batteryCharging)
                            Icon(Icons.bolt, size: 12, color: seasonAccent),
                          Text(
                            ringLabel,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      case 'analog':
        clockFace = SizedBox(
          width: 140,
          height: 140,
          child: CustomPaint(
            painter: AnalogClockPainter(
              now: now,
              batteryProgress: ringProgress,
              accent: seasonAccent,
            ),
          ),
        );
      case 'stacked':
        final hourStr = userPrefs.use24Hour
            ? two(now.hour)
            : two(now.hour % 12 == 0 ? 12 : now.hour % 12);
        clockFace = Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(hourStr, style: light(58).copyWith(height: 0.92)),
                Text(
                  two(now.minute),
                  style: light(58, seasonAccent).copyWith(height: 0.96),
                ),
              ],
            ),
            if (!userPrefs.use24Hour)
              Padding(
                padding: const EdgeInsets.only(left: 8, bottom: 8),
                child: Text(now.hour >= 12 ? 'PM' : 'AM', style: grey),
              ),
          ],
        );
      case 'digital':
      default:
        clockFace = FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(_formatTime(now), style: light(64)),
        );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: () => native.invokeMethod('clock'),
          child: clockFace,
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              onTap: () => native.invokeMethod('calendar'),
              child: Text(
                _shortReadableDate(now),
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                  fontWeight: FontWeight.w300,
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Text('·', style: TextStyle(color: Colors.white54)),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: openForecastSheet,
              child: Text(
                _formatTemp(),
                style: TextStyle(
                  color: seasonAccent,
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildTopUtilityRow() {
    return Row(
      children: [
        if (!isDefaultLauncher)
          OutlinedButton(
            onPressed: () => native.invokeMethod('setDefaultLauncher'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Colors.white54),
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text(
              'Set default home',
              style: TextStyle(fontSize: 12),
            ),
          ),
        const Spacer(),
        IconButton(
          onPressed: openSettings,
          icon: const Icon(Icons.tune, color: Colors.white70, size: 21),
          tooltip: 'Preferences',
        ),
      ],
    );
  }

  Widget _buildMiddleContextLine() {
    if (nextEventTitle != null && nextEventMs != null) {
      return GestureDetector(
        onTap: () => native.invokeMethod('calendar'),
        child: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(
            'Next: $nextEventTitle · ${_formatClockMs(nextEventMs!)}',
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 13,
              fontWeight: FontWeight.w300,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    if (nextAlarmMs != null) {
      return GestureDetector(
        onTap: () => native.invokeMethod('clock'),
        child: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.alarm, size: 14, color: Colors.white70),
              const SizedBox(width: 6),
              Text(
                _formatClockMs(nextAlarmMs!),
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  fontWeight: FontWeight.w300,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return const SizedBox.shrink();
  }

  static const double _sectionHeaderHeight = 44.0;
  static const double _appRowHeight = 52.0;

  (List<({String? header, Map<String, String>? app})>, Map<String, double>)
  _buildIndexedAllApps() {
    final items = <({String? header, Map<String, String>? app})>[];
    final offsets = <String, double>{};
    double y = 0.0;
    String? currentBucket;
    for (final app in visibleApps) {
      final bucket = _bucketOf(app['name']!);
      if (bucket != currentBucket) {
        currentBucket = bucket;
        offsets[bucket] = y;
        items.add((header: bucket, app: null));
        y += _sectionHeaderHeight;
      }
      items.add((header: null, app: app));
      y += _appRowHeight;
    }
    return (items, offsets);
  }

  void _selectAlphabetLetter(String letter) {
    if (letter == '☆') {
      goHome();
      return;
    }
    final (_, offsets) = _buildIndexedAllApps();
    final target = offsets[letter] ?? 0.0;
    final wasBrowsing = browsingAllApps;
    if (!wasBrowsing || !scrubbingAlphabet) {
      setState(() {
        browsingAllApps = true;
        activeLetter = letter;
      });
    } else {
      // Jump the existing list during a scrub, but do not rebuild the whole
      // launcher for every letter crossed by the finger.
      _pendingAlphabetLetter = letter;
    }
    void jump() {
      if (!allAppsScroll.hasClients) return;
      final clamped = target.clamp(0.0, allAppsScroll.position.maxScrollExtent);
      allAppsScroll.jumpTo(clamped);
    }

    if (wasBrowsing && allAppsScroll.hasClients) {
      jump();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => jump());
    }
  }

  Widget _buildCenterList() {
    if (browsingAllApps) {
      final (items, offsets) = _buildIndexedAllApps();
      final orderedBuckets = offsets.entries.toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(activeLetter ?? 'All', style: light(32, seasonAccent)),
              const Spacer(),
              TextButton.icon(
                onPressed: goHome,
                icon: const Icon(Icons.close, size: 16, color: Colors.white54),
                label: const Text(
                  'Favorites',
                  style: TextStyle(
                    color: Colors.white54,
                    fontWeight: FontWeight.w300,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Expanded(
            child: NotificationListener<ScrollNotification>(
              onNotification: (notification) {
                if (!scrubbingAlphabet &&
                    notification is ScrollUpdateNotification) {
                  final pos = notification.metrics.pixels + 16;
                  String? current;
                  for (final entry in orderedBuckets) {
                    if (entry.value <= pos) {
                      current = entry.key;
                    } else {
                      break;
                    }
                  }
                  if (current != null && current != activeLetter) {
                    setState(() => activeLetter = current);
                  }
                }
                return false;
              },
              child: ListView.builder(
                controller: allAppsScroll,
                padding: const EdgeInsets.only(bottom: 32),
                itemCount: items.length,
                itemBuilder: (_, i) {
                  final item = items[i];
                  if (item.header != null) {
                    return SizedBox(
                      height: _sectionHeaderHeight,
                      child: Align(
                        alignment: Alignment.bottomLeft,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            item.header!,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: seasonAccent.withAlpha(210),
                              letterSpacing: 1.4,
                            ),
                          ),
                        ),
                      ),
                    );
                  }
                  return appRow(item.app!, fontSize: 20);
                },
              ),
            ),
          ),
        ],
      );
    }

    final favs = visibleApps
        .where((a) => pinned.contains(a['id']))
        .take(userPrefs.maxPinned)
        .toList();
    if (favs.isEmpty && _showAlphabetHint) _markAlphabetHintShown();
    return ListView(
      padding: const EdgeInsets.only(top: 12, bottom: 12),
      children: [
        if (favs.isEmpty && _showAlphabetHint)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Text(
              'Slide along A–Z on the edge to browse apps.\nHold any app to add it to your favorites.',
              style: grey,
            ),
          )
        else if (favs.isEmpty)
          const SizedBox.shrink()
        else
          ...favs.map((a) => appRow(a, fontSize: 21)),
      ],
    );
  }

  Widget _buildBottomBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: LayoutBuilder(
        builder: (context, constraints) => Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Container(
                width: constraints.maxWidth / 3,
                decoration: BoxDecoration(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: IconButton(
                  onPressed: openSearchSheet,
                  icon: const Icon(
                    Icons.search,
                    color: Colors.white70,
                    size: 22,
                  ),
                  tooltip: 'Search',
                ),
              ),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  onPressed: () => native.invokeMethod('phone'),
                  icon: const Icon(
                    Icons.phone_outlined,
                    color: Colors.white70,
                    size: 24,
                  ),
                  tooltip: 'Phone',
                ),
                IconButton(
                  onPressed: () => native.invokeMethod('messages'),
                  icon: const Icon(
                    Icons.chat_bubble_outline,
                    color: Colors.white70,
                    size: 23,
                  ),
                  tooltip: 'Messages',
                ),
                IconButton(
                  onPressed: () => native.invokeMethod('camera'),
                  icon: const Icon(
                    Icons.camera_alt_outlined,
                    color: Colors.white70,
                    size: 24,
                  ),
                  tooltip: 'Camera',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMinimalLockScreen(DateTime now) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragEnd: (details) {
        if ((details.primaryVelocity ?? 0) < -250) {
          native.invokeMethod('unlock');
        }
      },
      onTap: () => native.invokeMethod('unlock'),
      child: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (lockBackgroundPath != null)
              Image.file(File(lockBackgroundPath!), fit: BoxFit.cover),
            if (lockBackgroundPath == null && activeAtmosphere == 'still')
              const ColoredBox(color: Colors.black),
            DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withAlpha(
                  lockBackgroundPath == null ? 0 : 80,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
              child: Column(
                children: [
                  const Spacer(flex: 2),
                  Center(child: _buildCenteredClock(now)),
                  if (userPrefs.showScreenTime && minutes != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      '${minutes! ~/ 60}h ${minutes! % 60}m today',
                      style: const TextStyle(
                        color: Colors.white38,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const Spacer(flex: 3),
                  const Icon(
                    Icons.lock_outline,
                    color: Colors.white38,
                    size: 20,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Swipe up to unlock',
                    style: TextStyle(
                      color: Colors.white38,
                      fontSize: 13,
                      fontWeight: FontWeight.w300,
                      letterSpacing: 1.0,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final atmosphere = activeAtmosphere;
    final showSky = atmosphere != 'still' && userPrefs.animations;
    final railLeft = userPrefs.showAlphabet && userPrefs.leftHanded;
    final railRight = userPrefs.showAlphabet && !userPrefs.leftHanded;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && browsingAllApps) {
          goHome();
        }
      },
      child: Scaffold(
        body: Stack(
          children: [
            if (showSky)
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: SkyPainter(sky, atmosphere, userPrefs.snowDensity),
                  ),
                ),
              ),
            if (isLocked && userPrefs.minimalLockScreen)
              _buildMinimalLockScreen(now)
            else
              GestureDetector(
                behavior: HitTestBehavior.translucent,
                onVerticalDragEnd: (details) {
                  if (!browsingAllApps &&
                      (details.primaryVelocity ?? 0) > 450) {
                    openSearchSheet();
                  }
                },
                onHorizontalDragEnd: (details) {
                  if (browsingAllApps) return;
                  final v = details.primaryVelocity ?? 0;
                  if (v < -450) {
                    openMetrics();
                  } else if (v > 450) {
                    openSettings();
                  }
                },
                child: SafeArea(
                  child: Stack(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                        child: Column(
                          children: [
                            _buildTopUtilityRow(),
                            const SizedBox(height: 12),
                            Center(child: _buildCenteredClock(now)),
                            if (userPrefs.showScreenTime) ...[
                              const SizedBox(height: 8),
                              minutes == null
                                  ? GestureDetector(
                                      onTap: () =>
                                          native.invokeMethod('usageSettings'),
                                      child: Text(
                                        'Allow screen time access',
                                        style: TextStyle(
                                          color: seasonAccent,
                                          fontSize: 13,
                                        ),
                                      ),
                                    )
                                  : GestureDetector(
                                      onTap: openMetrics,
                                      child: Text(
                                        '${minutes! ~/ 60}h ${minutes! % 60}m today',
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                            ],
                            const SizedBox(height: 3),
                            GestureDetector(
                              onTap: openMetrics,
                              child: Text(
                                scrollMetrics.enabled
                                    ? '↕ ${formatDistance(scrollMetrics.today)} scrolled'
                                    : '↕ Track scroll distance',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            _buildMiddleContextLine(),
                            const SizedBox(height: 14),
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  left: railLeft ? 38 : 12,
                                  right: railRight ? 38 : 12,
                                ),
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 160),
                                  child: KeyedSubtree(
                                    key: ValueKey(
                                      browsingAllApps
                                          ? 'all_apps'
                                          : 'favorites',
                                    ),
                                    child: _buildCenterList(),
                                  ),
                                ),
                              ),
                            ),
                            _buildBottomBar(),
                          ],
                        ),
                      ),
                      if (userPrefs.showAlphabet)
                        Positioned(
                          top: 220,
                          bottom: 72,
                          left: railLeft ? 2 : null,
                          right: railRight ? 2 : null,
                          child: WaveAlphabetRail(
                            letters: availableLetters,
                            activeLetter: browsingAllApps
                                ? (activeLetter ?? '☆')
                                : '☆',
                            accentColor: seasonAccent,
                            onLeft: railLeft,
                            onSelectLetter: _selectAlphabetLetter,
                            onScrubStateChanged: (s) {
                              setState(() {
                                scrubbingAlphabet = s;
                                if (!s && _pendingAlphabetLetter != null) {
                                  activeLetter = _pendingAlphabetLetter;
                                  _pendingAlphabetLetter = null;
                                }
                              });
                            },
                          ),
                        ),
                      if (scrubbingAlphabet && activeLetter != null)
                        IgnorePointer(
                          child: Center(
                            child: Container(
                              width: 84,
                              height: 84,
                              decoration: BoxDecoration(
                                color: Colors.black.withAlpha(205),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: seasonAccent.withAlpha(180),
                                  width: 1.5,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                activeLetter!,
                                style: light(42, seasonAccent),
                              ),
                            ),
                          ),
                        ),
                      if (_showContextGuide)
                        ContextualGuideOverlay(
                          step: _contextGuideStep,
                          onNext: () {
                            if (_contextGuideStep >= 2) {
                              setState(() => _showContextGuide = false);
                              SharedPreferences.getInstance().then(
                                (p) => p.setBool('seen_contextual_guide', true),
                              );
                            } else {
                              setState(() => _contextGuideStep++);
                            }
                          },
                          onSkip: () {
                            setState(() => _showContextGuide = false);
                            SharedPreferences.getInstance().then(
                              (p) => p.setBool('seen_contextual_guide', true),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HorizontalBandClipper extends CustomClipper<Rect> {
  const _HorizontalBandClipper(this.topFrac, this.bottomFrac);
  final double topFrac;
  final double bottomFrac;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    0,
    size.height * topFrac,
    size.width,
    size.height * bottomFrac,
  );

  @override
  bool shouldReclip(_HorizontalBandClipper old) =>
      old.topFrac != topFrac || old.bottomFrac != bottomFrac;
}

class _QuickSearchSheet extends StatefulWidget {
  const _QuickSearchSheet({
    required this.apps,
    required this.buildIcon,
    required this.onOpen,
    required this.onOptions,
  });

  final List<Map<String, String>> apps;
  final Widget Function(String pkg, {double size}) buildIcon;
  final ValueChanged<Map<String, String>> onOpen;
  final ValueChanged<Map<String, String>> onOptions;

  @override
  State<_QuickSearchSheet> createState() => _QuickSearchSheetState();
}

class _QuickSearchSheetState extends State<_QuickSearchSheet> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Evaluates simple arithmetic like "14*8", "(25+5)/3", "100-17.5".
  String? _evalMath(String input) {
    final cleaned = input
        .replaceAll(' ', '')
        .replaceAll('×', '*')
        .replaceAll('÷', '/');
    if (cleaned.isEmpty || !RegExp(r'^[0-9.+\-*/()]+$').hasMatch(cleaned))
      return null;
    if (!RegExp(r'[+\-*/]').hasMatch(cleaned)) return null;
    try {
      var pos = 0;
      late final double Function() parseExpr;
      late final double Function() parseTerm;
      late final double Function() parseFactor;

      parseExpr = () {
        var v = parseTerm();
        while (pos < cleaned.length &&
            (cleaned[pos] == '+' || cleaned[pos] == '-')) {
          final op = cleaned[pos++];
          final r = parseTerm();
          v = op == '+' ? v + r : v - r;
        }
        return v;
      };

      parseTerm = () {
        var v = parseFactor();
        while (pos < cleaned.length &&
            (cleaned[pos] == '*' || cleaned[pos] == '/')) {
          final op = cleaned[pos++];
          final r = parseFactor();
          v = op == '*' ? v * r : v / r;
        }
        return v;
      };

      parseFactor = () {
        if (pos < cleaned.length && cleaned[pos] == '-') {
          pos++;
          return -parseFactor();
        }
        if (pos < cleaned.length && cleaned[pos] == '(') {
          pos++;
          final v = parseExpr();
          if (pos < cleaned.length && cleaned[pos] == ')') pos++;
          return v;
        }
        final start = pos;
        while (pos < cleaned.length &&
            (RegExp(r'[0-9.]').hasMatch(cleaned[pos]))) {
          pos++;
        }
        return double.parse(cleaned.substring(start, pos));
      };

      final result = parseExpr();
      if (pos != cleaned.length || result.isNaN || result.isInfinite)
        return null;
      return result == result.roundToDouble()
          ? result.round().toString()
          : result.toStringAsFixed(4).replaceFirst(RegExp(r'\.?0+$'), '');
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final mathResult = _evalMath(_query);
    final found = q.isEmpty
        ? widget.apps
        : widget.apps
              .where((a) => a['name']!.toLowerCase().contains(q))
              .toList();

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 10,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: SizedBox(
          height: MediaQuery.of(context).size.height * 0.72,
          child: Column(
            children: [
              Container(
                width: 48,
                height: 4,
                decoration: BoxDecoration(
                  color: kMuted,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _controller,
                autofocus: true,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w500,
                ),
                decoration: InputDecoration(
                  hintText: 'Search apps or calculate...',
                  hintStyle: const TextStyle(
                    color: kMuted,
                    fontWeight: FontWeight.w500,
                  ),
                  filled: true,
                  fillColor: kCard,
                  prefixIcon: const Icon(Icons.search, color: kMuted),
                  suffixIcon: _query.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close, color: kMuted),
                          onPressed: () {
                            _controller.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                ),
                onChanged: (v) => setState(() => _query = v),
                onSubmitted: (_) {
                  if (found.length == 1) widget.onOpen(found.first);
                },
              ),
              const SizedBox(height: 12),
              if (mathResult != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: mathResult));
                      showMinimalToast(
                        context,
                        'Copied $mathResult',
                        icon: Icons.copy,
                      );
                    },
                    child: dCard(
                      child: Row(
                        children: [
                          const Icon(
                            Icons.calculate_outlined,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: dText(
                              '= $mathResult',
                              size: 24,
                              weight: FontWeight.w800,
                            ),
                          ),
                          dText('Copy', size: 13, color: kMuted),
                        ],
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: ListView.builder(
                  itemCount: found.length,
                  itemBuilder: (_, i) {
                    final a = found[i];
                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => widget.onOpen(a),
                      onLongPress: () => widget.onOptions(a),
                      child: SizedBox(
                        height: 52,
                        child: Row(
                          children: [
                            widget.buildIcon(a['id']!, size: 24),
                            Expanded(
                              child: Text(
                                a['name']!,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CircleClockPainter extends CustomPainter {
  CircleClockPainter({required this.progress, required this.color});
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) / 2 - 4;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Colors.white12
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke,
    );

    final sweep = 2 * pi * progress.clamp(0.0, 1.0);
    canvas.drawArc(
      rect,
      -pi / 2,
      sweep,
      false,
      Paint()
        ..color = color
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(CircleClockPainter old) =>
      old.progress != progress || old.color != color;
}

class AnalogClockPainter extends CustomPainter {
  AnalogClockPainter({
    required this.now,
    required this.batteryProgress,
    required this.accent,
  });
  final DateTime now;
  final double batteryProgress;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = min(size.width, size.height) / 2 - 4;
    final rect = Rect.fromCircle(center: center, radius: r);

    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = Colors.white12
        ..strokeWidth = 1.6
        ..style = PaintingStyle.stroke,
    );
    canvas.drawArc(
      rect,
      -pi / 2,
      2 * pi * batteryProgress.clamp(0.0, 1.0),
      false,
      Paint()
        ..color = Colors.white70
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );

    final tickPaint = Paint()
      ..color = Colors.white30
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 12; i++) {
      final a = i * pi / 6 - pi / 2;
      final inner = i % 3 == 0 ? r - 9 : r - 5;
      canvas.drawLine(
        Offset(center.dx + cos(a) * inner, center.dy + sin(a) * inner),
        Offset(center.dx + cos(a) * (r - 2), center.dy + sin(a) * (r - 2)),
        tickPaint,
      );
    }

    final hourAngle = ((now.hour % 12) + now.minute / 60.0) * (pi / 6) - pi / 2;
    canvas.drawLine(
      center,
      Offset(
        center.dx + cos(hourAngle) * (r * 0.48),
        center.dy + sin(hourAngle) * (r * 0.48),
      ),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );

    final minAngle = now.minute * (pi / 30) - pi / 2;
    canvas.drawLine(
      center,
      Offset(
        center.dx + cos(minAngle) * (r * 0.70),
        center.dy + sin(minAngle) * (r * 0.70),
      ),
      Paint()
        ..color = accent
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );

    canvas.drawCircle(center, 3.0, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(AnalogClockPainter old) =>
      old.now.minute != now.minute ||
      old.now.hour != now.hour ||
      old.batteryProgress != batteryProgress ||
      old.accent != accent;
}

class SkyPainter extends CustomPainter {
  SkyPainter(this.time, this.atmosphere, this.snowDensity)
    : super(repaint: time);
  final Animation<double> time;
  final String atmosphere; // 'snow', 'freeze', 'sun', 'hot', 'still'
  final String snowDensity;

  void _drawSnowStar(
    Canvas canvas,
    Offset center,
    double r,
    double angle,
    Paint paint,
    bool detailed,
  ) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    for (var k = 0; k < 6; k++) {
      final a = k * pi / 3;
      final dx = cos(a), dy = sin(a);
      canvas.drawLine(Offset.zero, Offset(dx * r, dy * r), paint);
      if (detailed) {
        final bx = dx * r * 0.62, by = dy * r * 0.62;
        final br = r * 0.32;
        final a1 = a + pi / 4, a2 = a - pi / 4;
        canvas.drawLine(
          Offset(bx, by),
          Offset(bx + cos(a1) * br, by + sin(a1) * br),
          paint,
        );
        canvas.drawLine(
          Offset(bx, by),
          Offset(bx + cos(a2) * br, by + sin(a2) * br),
          paint,
        );
      }
    }
    canvas.restore();
  }

  void _paintSnow(
    Canvas canvas,
    Size size,
    Random random,
    double t, {
    bool icy = false,
  }) {
    final snowColor = icy ? const Color(0xffb8ecff) : const Color(0xffe6f4ff);
    final hSpan = size.height + 40;
    final count = snowDensity == 'light'
        ? 24
        : snowDensity == 'heavy'
        ? 80
        : 48;
    final bigCutoff = (count * 0.17).round();
    final medCutoff = (count * 0.46).round();
    for (var i = 0; i < count; i++) {
      final isBig = i < bigCutoff;
      final isMed = i >= bigCutoff && i < medCutoff;
      final r = isBig
          ? 9.0 + random.nextDouble() * 6.0
          : isMed
          ? 4.5 + random.nextDouble() * 3.0
          : 1.8 + random.nextDouble() * 2.0;
      final speed = isBig ? 2.0 : 1.0;
      final sway =
          (isBig
              ? 22.0
              : isMed
              ? 15.0
              : 9.0) *
          (0.6 + random.nextDouble() * 0.6);
      final phase = random.nextDouble() * 2 * pi;
      final baseX = random.nextDouble() * size.width;
      final baseY = random.nextDouble();
      final x = baseX + sin(t * 2 * pi + phase) * sway;
      final y = ((baseY + t * speed) % 1.0) * hSpan - 20;
      final alpha = isBig
          ? 175 + random.nextInt(55)
          : isMed
          ? 135 + random.nextInt(55)
          : 85 + random.nextInt(55);
      final paint = Paint()
        ..color = snowColor.withAlpha(alpha)
        ..strokeWidth = isBig
            ? 1.5
            : isMed
            ? 1.1
            : 0.85
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      final rotDir = i.isEven ? 1.0 : -1.0;
      final angle = phase + t * 2 * pi * rotDir * (isBig ? 1.0 : 0.0);
      _drawSnowStar(canvas, Offset(x, y), r, angle, paint, isBig);
    }
  }

  void _paintCold(Canvas canvas, Size size, Random random, double t) {
    // Cool misty chill along the bottom & top edges
    final chillGlow = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xff6b93b8).withAlpha(28),
          Colors.transparent,
          Colors.transparent,
          const Color(0xff7ca6cc).withAlpha(48),
        ],
        stops: const [0.0, 0.28, 0.68, 1.0],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, chillGlow);

    // Minimalist cold wind wisps drifting horizontally across the screen
    for (var w = 0; w < 6; w++) {
      final yBase = size.height * (0.14 + w * 0.14);
      final speed = w.isEven ? 1.0 : 2.0;
      final len = 90.0 + (w % 3) * 45.0;
      final xHead =
          (((t * speed + w * 0.19) % 1.0) * (size.width + len * 2)) - len;
      final path = Path();
      const steps = 10;
      for (var s = 0; s <= steps; s++) {
        final frac = s / steps;
        final x = xHead - frac * len;
        final y = yBase + sin(frac * 2 * pi + t * 2 * pi + w) * 8.0;
        if (s == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            colors: [
              Colors.transparent,
              const Color(0xffc2ddf5).withAlpha(75),
              Colors.transparent,
            ],
          ).createShader(Rect.fromLTWH(xHead - len, yBase - 12, len, 24))
          ..strokeWidth = 1.3
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke,
      );
    }

    // Sparse chilled air motes carried diagonally by the cold breeze
    final motePaint = Paint()..color = const Color(0xffcfe6fa).withAlpha(110);
    for (var i = 0; i < 22; i++) {
      final speed = i < 8 ? 2.0 : 1.0;
      final x = ((random.nextDouble() + t * speed) % 1.0) * size.width;
      final y =
          ((random.nextDouble() + t * 0.5) % 1.0) * size.height +
          sin(t * 2 * pi + i) * 6;
      canvas.drawCircle(
        Offset(x, y),
        0.9 + random.nextDouble() * 1.4,
        motePaint,
      );
    }
  }

  void _paintFreeze(Canvas canvas, Size size, Random random, double t) {
    // Subtle glacial blue frost glow around screen borders
    final pulse = 0.78 + 0.22 * sin(t * 2 * pi);
    final frostBorder = Paint()
      ..shader = RadialGradient(
        center: Alignment.center,
        radius: 0.95,
        colors: [
          Colors.transparent,
          const Color(0xff5cc8ff).withAlpha((28 * pulse).round()),
          const Color(0xff9ce4ff).withAlpha((55 * pulse).round()),
        ],
        stops: const [0.55, 0.84, 1.0],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, frostBorder);

    // Shimmering crystalline frost stars anchored in the 4 corners
    final cornerPaint = Paint()
      ..color = const Color(0xffbfefff).withAlpha((110 * pulse).round())
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final corners = [
      Offset(18, 28),
      Offset(size.width - 18, 28),
      Offset(22, size.height - 26),
      Offset(size.width - 22, size.height - 26),
    ];
    for (var c = 0; c < corners.length; c++) {
      _drawSnowStar(
        canvas,
        corners[c],
        34 + (c % 2) * 8.0,
        t * 0.5 * pi + c,
        cornerPaint,
        true,
      );
      _drawSnowStar(
        canvas,
        corners[c],
        16,
        -t * 0.5 * pi + c,
        cornerPaint,
        false,
      );
    }

    // Drifting icy snow stars + sparkling diamond ice dust
    _paintSnow(canvas, size, random, t, icy: true);
    for (var i = 0; i < 24; i++) {
      final sx = random.nextDouble() * size.width;
      final sy = random.nextDouble() * size.height;
      final twinkle = (0.5 + 0.5 * sin(t * 4 * pi + i * 1.3));
      final sparklePaint = Paint()
        ..color = const Color(
          0xffd8f6ff,
        ).withAlpha((40 + 160 * twinkle).round())
        ..strokeWidth = 1.0
        ..strokeCap = StrokeCap.round;
      final sr = 2.0 + 3.5 * twinkle;
      canvas.drawLine(Offset(sx - sr, sy), Offset(sx + sr, sy), sparklePaint);
      canvas.drawLine(Offset(sx, sy - sr), Offset(sx, sy + sr), sparklePaint);
    }
  }

  void _paintSun(Canvas canvas, Size size, Random random, double t) {
    final dot = Paint()..color = const Color(0xffffcf7a).withAlpha(130);
    for (var i = 0; i < 18; i++) {
      final x = random.nextDouble() * size.width;
      final y = (random.nextDouble() - t) % 1 * size.height;
      canvas.drawCircle(
        Offset(x + sin(t * 2 * pi + i) * 12, y),
        1 + random.nextDouble() * 2,
        dot,
      );
    }
    final sun = Offset(size.width - 56, 108),
        breath = 1 + .08 * sin(t * 4 * pi);
    canvas.drawCircle(
      sun,
      34 * breath,
      Paint()..color = const Color(0xffffb43a),
    );
    for (var i = 1; i <= 3; i++) {
      canvas.drawCircle(
        sun,
        (34 + i * 22) * breath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..color = const Color(0xffffb43a).withAlpha(140 - i * 35),
      );
    }
  }

  void _paintVeryHot(Canvas canvas, Size size, Random random, double t) {
    // Warm radiant heat haze gradient from top sun & bottom shimmer
    final heatGlow = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [
          const Color(0xffff551a).withAlpha(55),
          const Color(0xffff9a2e).withAlpha(18),
          Colors.transparent,
          const Color(0xffff4d1a).withAlpha(38),
        ],
        stops: const [0.0, 0.35, 0.68, 1.0],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, heatGlow);

    // Blazing sun with rotating rays & pulsing heat corona
    final sun = Offset(size.width - 58, 104);
    final pulse = 1.0 + 0.1 * sin(t * 4 * pi);
    canvas.drawCircle(
      sun,
      92 * pulse,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xffffa938).withAlpha(110),
            const Color(0xffff5722).withAlpha(45),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: sun, radius: 92 * pulse)),
    );
    canvas.drawCircle(
      sun,
      30 * pulse,
      Paint()..color = const Color(0xffffb74d),
    );

    final rayPaint = Paint()
      ..color = const Color(0xffff8a3d).withAlpha(170)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    const rayCount = 12;
    for (var k = 0; k < rayCount; k++) {
      final a = k * (2 * pi / rayCount) + t * 2 * pi;
      final inner = 38 * pulse;
      final outer = (k.isEven ? 62 : 52) * pulse;
      canvas.drawLine(
        Offset(sun.dx + cos(a) * inner, sun.dy + sin(a) * inner),
        Offset(sun.dx + cos(a) * outer, sun.dy + sin(a) * outer),
        rayPaint,
      );
    }

    // Undulating heat-wave shimmer ribbons rising from the bottom
    for (var w = 0; w < 4; w++) {
      final waveY = size.height - ((t + w * 0.25) % 1.0) * (size.height * 0.55);
      final fade = (1.0 - ((size.height - waveY) / (size.height * 0.55))).clamp(
        0.0,
        1.0,
      );
      final path = Path();
      for (double x = 0; x <= size.width; x += 18) {
        final dy = sin((x / size.width) * 4 * pi + t * 4 * pi + w * 1.5) * 7.0;
        if (x == 0) {
          path.moveTo(x, waveY + dy);
        } else {
          path.lineTo(x, waveY + dy);
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xffff8c42).withAlpha((65 * fade).round())
          ..strokeWidth = 1.4
          ..style = PaintingStyle.stroke,
      );
    }

    // Rising fiery embers / heat motes
    for (var i = 0; i < 28; i++) {
      final speed = i < 10 ? 2.0 : 1.0;
      final x = random.nextDouble() * size.width + sin(t * 4 * pi + i) * 14;
      final y = (1.0 - ((random.nextDouble() + t * speed) % 1.0)) * size.height;
      final r = 1.2 + random.nextDouble() * 2.2;
      final emberColor = i.isEven
          ? const Color(0xffff9e44)
          : const Color(0xffff5e2b);
      canvas.drawCircle(
        Offset(x, y),
        r,
        Paint()..color = emberColor.withAlpha(110 + random.nextInt(95)),
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final random = Random(4), t = time.value;
    switch (atmosphere) {
      case 'snow':
        _paintSnow(canvas, size, random, t);
      case 'cold':
        _paintCold(canvas, size, random, t);
      case 'freeze':
        _paintFreeze(canvas, size, random, t);
      case 'sun':
        _paintSun(canvas, size, random, t);
      case 'hot':
        _paintVeryHot(canvas, size, random, t);
      default:
        break;
    }
  }

  @override
  bool shouldRepaint(SkyPainter old) =>
      old.atmosphere != atmosphere || old.snowDensity != snowDensity;
}

class BalancePainter extends CustomPainter {
  BalancePainter(this.time, this.still) : super(repaint: time);
  final Animation<double> time;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final p = still
        ? 1.0
        : t > .9
        ? (1 - t) * 10
        : Curves.easeInOut.transform(((t - .1) / .5).clamp(0.0, 1.0));
    Paint line(Color c, double w) => Paint()
      ..color = c
      ..strokeWidth = w
      ..style = PaintingStyle.stroke;
    void label(String s, double y, double font) {
      final painter = TextPainter(
        text: TextSpan(text: s, style: light(font)),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, Offset((size.width - painter.width) / 2, y));
    }

    final mid = size.width / 2, h = size.height;
    final r = min(mid - 20, h * .25);
    final arc = Rect.fromCircle(center: Offset(mid, h * .32), radius: r);
    canvas.drawArc(arc, pi, pi, false, line(Colors.white24, 24));
    canvas.drawArc(
      arc,
      pi,
      pi * (.38 + .52 * p),
      false,
      line(Colors.white, 24),
    );
    label('${(38 + 52 * p).round()}%', h * .32 - 52, 46);
    label('productive time', h * .32 + 8, 14);

    canvas.save();
    canvas.translate(mid, h * .56);
    canvas.rotate(-.22 * (1 - p));
    canvas.drawLine(Offset(-r, 0), Offset(r, 0), line(Colors.white, 2));
    canvas.drawCircle(Offset(-r + 20, -20), 18, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(r - 20, -20), 18, line(Colors.white, 2));
    canvas.restore();
    canvas.drawPath(
      Path()..addPolygon([
        Offset(mid, h * .56),
        Offset(mid - 18, h * .63),
        Offset(mid + 18, h * .63),
      ], true),
      Paint()..color = Colors.grey,
    );

    final curve = Path()
      ..moveTo(0, h * .72)
      ..cubicTo(
        size.width * .4,
        h * .66,
        size.width * .5,
        h * .87,
        size.width,
        h * .86,
      );
    for (final m in curve.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * p), line(Colors.white, 3));
    }
    final minutes = (340 - 210 * p).round();
    label('${minutes ~/ 60}h ${minutes % 60}m a day', h * .9, 24);
  }

  @override
  bool shouldRepaint(BalancePainter old) => old.still != still;
}

class _MindfulPauseScreen extends StatefulWidget {
  const _MindfulPauseScreen({
    required this.appName,
    required this.seconds,
    required this.accent,
    required this.sky,
    required this.showSky,
    required this.atmosphere,
    required this.snowDensity,
  });

  final String appName;
  final int seconds;
  final Color accent;
  final Animation<double> sky;
  final bool showSky;
  final String atmosphere;
  final String snowDensity;

  @override
  State<_MindfulPauseScreen> createState() => _MindfulPauseScreenState();
}

class _MindfulPauseScreenState extends State<_MindfulPauseScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _countdown = AnimationController(
    vsync: this,
    duration: Duration(seconds: widget.seconds),
  )..forward();

  @override
  void dispose() {
    _countdown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          if (widget.showSky)
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: SkyPainter(
                    widget.sky,
                    widget.atmosphere,
                    widget.snowDensity,
                  ),
                ),
              ),
            ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 36),
              child: AnimatedBuilder(
                animation: _countdown,
                builder: (_, _) {
                  final done = _countdown.isCompleted;
                  final remaining = ((1.0 - _countdown.value) * widget.seconds)
                      .ceil();
                  return Column(
                    children: [
                      const Spacer(flex: 2),
                      SizedBox(
                        width: 152,
                        height: 152,
                        child: CustomPaint(
                          painter: CircleClockPainter(
                            progress: _countdown.value,
                            color: done ? widget.accent : Colors.white,
                          ),
                          child: Center(
                            child: Text(
                              done ? 'Ready' : '$remaining',
                              style: light(
                                done ? 24 : 44,
                                done ? widget.accent : Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),
                      Text(
                        widget.appName,
                        style: light(26),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        done ? 'Still want to open it?' : 'Take a breath.',
                        style: grey,
                        textAlign: TextAlign.center,
                      ),
                      const Spacer(flex: 3),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          OutlinedButton(
                            onPressed: () => Navigator.pop(context, false),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white70,
                              side: const BorderSide(color: Colors.white24),
                              shape: const StadiumBorder(),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 12,
                              ),
                            ),
                            child: const Text('Go back'),
                          ),
                          if (done) ...[
                            const SizedBox(width: 14),
                            ElevatedButton(
                              onPressed: () => Navigator.pop(context, true),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: Colors.black,
                                shape: const StadiumBorder(),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 28,
                                  vertical: 12,
                                ),
                              ),
                              child: const Text('Open'),
                            ),
                          ],
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
