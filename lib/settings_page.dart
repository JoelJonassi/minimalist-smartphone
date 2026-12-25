import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'design_system.dart';

const _settingsChannel = MethodChannel('launcher');

class LauncherPrefs {
  const LauncherPrefs({
    this.seasonMode = 'auto',
    this.lockAtmosphere = 'same',
    this.animations = true,
    this.snowDensity = 'normal',
    this.use24Hour = true,
    this.clockStyle = 'weekday',
    this.ringMode = 'scroll',
    this.dailyScrollLimitM = 330,
    this.dailyScreenLimitMin = 180,
    this.useFahrenheit = false,
    this.showScreenTime = true,
    this.maxPinned = 6,
    this.pauseSeconds = 5,
    this.iconStyle = 'monochrome',
    this.leftHanded = false,
    this.showAlphabet = true,
    this.minimalLockScreen = true,
    this.dailyAppLimits = const {},
    this.monochromeColors = false,
  });

  final String seasonMode;
  final String lockAtmosphere;
  final bool animations;
  final String snowDensity;
  final bool use24Hour;
  final String clockStyle;
  final String ringMode;
  final int dailyScrollLimitM;
  final int dailyScreenLimitMin;
  final bool useFahrenheit;
  final bool showScreenTime;
  final int maxPinned;
  final int pauseSeconds;
  final String iconStyle;
  final bool leftHanded;
  final bool showAlphabet;
  final bool minimalLockScreen;
  final Map<String, int> dailyAppLimits;
  final bool monochromeColors;

  static String _migrateAtmosphere(String? raw, String fallback) {
    if (raw == 'winter') return 'snow';
    if (raw == 'summer') return 'sun';
    return raw ?? fallback;
  }

  static LauncherPrefs fromSharedPreferences(SharedPreferences p) =>
      LauncherPrefs(
        seasonMode: _migrateAtmosphere(p.getString('pref_season_mode'), 'auto'),
        lockAtmosphere: _migrateAtmosphere(
          p.getString('pref_lock_atmosphere'),
          'same',
        ),
        animations: p.getBool('pref_animations') ?? true,
        snowDensity: p.getString('pref_snow_density') ?? 'normal',
        use24Hour: p.getBool('pref_use_24h') ?? true,
        clockStyle: p.getString('pref_clock_style') ?? 'weekday',
        ringMode: p.getString('pref_ring_mode') ?? 'scroll',
        dailyScrollLimitM: p.getInt('pref_scroll_limit_m') ?? 330,
        dailyScreenLimitMin: p.getInt('pref_screen_limit_min') ?? 180,
        useFahrenheit: p.getBool('pref_use_fahrenheit') ?? false,
        showScreenTime: p.getBool('pref_show_screen_time') ?? true,
        maxPinned: p.getInt('pref_max_pinned') ?? 6,
        pauseSeconds: p.getInt('pref_pause_seconds') ?? 5,
        iconStyle: p.getString('pref_icon_style') ?? 'monochrome',
        leftHanded: p.getBool('pref_left_handed') ?? false,
        showAlphabet: p.getBool('pref_show_alphabet') ?? true,
        minimalLockScreen: p.getBool('pref_minimal_lock_screen') ?? true,
        dailyAppLimits: _readDailyAppLimits(
          p.getString('pref_daily_app_limits'),
        ),
        monochromeColors: p.getBool('pref_monochrome_colors') ?? false,
      );

  static Map<String, int> _readDailyAppLimits(String? raw) {
    if (raw == null) return const {};
    try {
      return Map<String, int>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return const {};
    }
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('pref_season_mode', seasonMode);
    await p.setString('pref_lock_atmosphere', lockAtmosphere);
    await p.setBool('pref_animations', animations);
    await p.setString('pref_snow_density', snowDensity);
    await p.setBool('pref_use_24h', use24Hour);
    await p.setString('pref_clock_style', clockStyle);
    await p.setString('pref_ring_mode', ringMode);
    await p.setInt('pref_scroll_limit_m', dailyScrollLimitM);
    await p.setInt('pref_screen_limit_min', dailyScreenLimitMin);
    await p.setBool('pref_use_fahrenheit', useFahrenheit);
    await p.setBool('pref_show_screen_time', showScreenTime);
    await p.setInt('pref_max_pinned', maxPinned);
    await p.setInt('pref_pause_seconds', pauseSeconds);
    await p.setString('pref_icon_style', iconStyle);
    await p.setBool('pref_left_handed', leftHanded);
    await p.setBool('pref_show_alphabet', showAlphabet);
    await p.setBool('pref_minimal_lock_screen', minimalLockScreen);
    await p.setString('pref_daily_app_limits', jsonEncode(dailyAppLimits));
    await p.setBool('pref_monochrome_colors', monochromeColors);
  }

  LauncherPrefs copyWith({
    String? seasonMode,
    String? lockAtmosphere,
    bool? animations,
    String? snowDensity,
    bool? use24Hour,
    String? clockStyle,
    String? ringMode,
    int? dailyScrollLimitM,
    int? dailyScreenLimitMin,
    bool? useFahrenheit,
    bool? showScreenTime,
    int? maxPinned,
    int? pauseSeconds,
    String? iconStyle,
    bool? leftHanded,
    bool? showAlphabet,
    bool? minimalLockScreen,
    Map<String, int>? dailyAppLimits,
    bool? monochromeColors,
  }) => LauncherPrefs(
    seasonMode: seasonMode ?? this.seasonMode,
    lockAtmosphere: lockAtmosphere ?? this.lockAtmosphere,
    animations: animations ?? this.animations,
    snowDensity: snowDensity ?? this.snowDensity,
    use24Hour: use24Hour ?? this.use24Hour,
    clockStyle: clockStyle ?? this.clockStyle,
    ringMode: ringMode ?? this.ringMode,
    dailyScrollLimitM: dailyScrollLimitM ?? this.dailyScrollLimitM,
    dailyScreenLimitMin: dailyScreenLimitMin ?? this.dailyScreenLimitMin,
    useFahrenheit: useFahrenheit ?? this.useFahrenheit,
    showScreenTime: showScreenTime ?? this.showScreenTime,
    maxPinned: maxPinned ?? this.maxPinned,
    pauseSeconds: pauseSeconds ?? this.pauseSeconds,
    iconStyle: iconStyle ?? this.iconStyle,
    leftHanded: leftHanded ?? this.leftHanded,
    showAlphabet: showAlphabet ?? this.showAlphabet,
    minimalLockScreen: minimalLockScreen ?? this.minimalLockScreen,
    dailyAppLimits: dailyAppLimits ?? this.dailyAppLimits,
    monochromeColors: monochromeColors ?? this.monochromeColors,
  );
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.prefs,
    required this.isDefaultLauncher,
    required this.hiddenApps,
    required this.apps,
    required this.onChanged,
    required this.onUnhideApp,
    required this.onOpenHomeSettings,
    required this.onOpenUsageSettings,
    required this.onOpenAccessibilitySettings,
    required this.onOpenAppPermissions,
    required this.onOpenNotificationSettings,
    required this.onRequestCalendarPermission,
    required this.onOpenGuide,
    required this.onOpenSupport,
    required this.onOpenBlocker,
    required this.onOpenMetrics,
    required this.onPickLockBackground,
    required this.onClearLockBackground,
    required this.hasCustomLockBackground,
  });

  final LauncherPrefs prefs;
  final bool isDefaultLauncher;
  final List<Map<String, String>> hiddenApps;
  final List<Map<String, String>> apps;
  final ValueChanged<LauncherPrefs> onChanged;
  final ValueChanged<String> onUnhideApp;
  final VoidCallback onOpenHomeSettings;
  final VoidCallback onOpenUsageSettings;
  final VoidCallback onOpenAccessibilitySettings;
  final VoidCallback onOpenAppPermissions;
  final VoidCallback onOpenNotificationSettings;
  final VoidCallback onRequestCalendarPermission;
  final VoidCallback onOpenGuide;
  final VoidCallback onOpenSupport;
  final VoidCallback onOpenBlocker;
  final VoidCallback onOpenMetrics;
  final VoidCallback onPickLockBackground;
  final VoidCallback onClearLockBackground;
  final bool hasCustomLockBackground;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage>
    with WidgetsBindingObserver {
  late LauncherPrefs _prefs = widget.prefs;
  late final List<Map<String, String>> _hidden = List.of(widget.hiddenApps);
  late bool _hasCustomLockBackground = widget.hasCustomLockBackground;
  int _settingsTab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(covariant SettingsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hasCustomLockBackground != widget.hasCustomLockBackground) {
      _hasCustomLockBackground = widget.hasCustomLockBackground;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if ((state == AppLifecycleState.paused ||
            state == AppLifecycleState.hidden) &&
        mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _update(LauncherPrefs next) {
    setState(() => _prefs = next);
    next.save();
    widget.onChanged(next);
    showMinimalToast(context, 'Preference saved');
  }

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: dText(title, size: 12, color: kMuted, weight: FontWeight.w700),
  );

  Widget _choiceCard<T>({
    required String title,
    required T value,
    required List<(T, String)> options,
    required ValueChanged<T> onSelect,
  }) => dCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        dText(title, size: 16, weight: FontWeight.w700),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: options.map((opt) {
            final selected = opt.$1 == value;
            return ChoiceChip(
              label: Text(opt.$2),
              selected: selected,
              onSelected: (_) => onSelect(opt.$1),
              selectedColor: Colors.white,
              backgroundColor: kSheet,
              labelStyle: TextStyle(
                color: selected ? Colors.black : Colors.white,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                fontSize: 13,
              ),
              side: BorderSide(
                color: selected ? Colors.white : const Color(0xFF4A4A4A),
              ),
              shape: const StadiumBorder(),
              showCheckmark: false,
            );
          }).toList(),
        ),
      ],
    ),
  );

  Widget _toggleCard(
    String title,
    String subtitle,
    bool value,
    ValueChanged<bool> onChanged,
  ) => dCard(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
    child: SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: dText(title, size: 16, weight: FontWeight.w600),
      subtitle: dText(subtitle, size: 13, color: kMuted),
      value: value,
      onChanged: onChanged,
    ),
  );

  Widget _navCard({
    IconData? icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool outlined = false,
  }) => InkWell(
    borderRadius: BorderRadius.circular(20),
    onTap: onTap,
    child: dCard(
      outlined: outlined,
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, color: Colors.white, size: 22),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                dText(title, size: 16, weight: FontWeight.w700),
                const SizedBox(height: 2),
                dText(subtitle, size: 13, color: kMuted),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: Colors.white),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return DesignScreen(
      title: 'Preferences',
      children: [
        dCard(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: DefaultTabController(
            length: 3,
            initialIndex: _settingsTab,
            child: TabBar(
              onTap: (index) => setState(() => _settingsTab = index),
              indicator: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.all(Radius.circular(18)),
              ),
              indicatorSize: TabBarIndicatorSize.tab,
              labelColor: Colors.black,
              unselectedLabelColor: Colors.white70,
              dividerColor: Colors.transparent,
              tabs: const [
                Tab(text: 'Look'),
                Tab(text: 'Home'),
                Tab(text: 'System'),
              ],
            ),
          ),
        ),
        if (_settingsTab == 0) ...[
          _navCard(
            icon: Icons.favorite_border,
            title: 'Support Minimalist Smartphone',
            subtitle: 'Donate with Card (Stripe) or PayPal',
            outlined: true,
            onTap: widget.onOpenSupport,
          ),
          _section('LOOK & ERGONOMICS'),
          _choiceCard<String>(
            title: 'App icon style',
            value: _prefs.iconStyle,
            options: const [
              ('monochrome', 'Minimal icons'),
              ('color', 'Color icons'),
              ('dots', 'Dots'),
              ('none', 'Text only'),
            ],
            onSelect: (v) => _update(_prefs.copyWith(iconStyle: v)),
          ),
          _toggleCard(
            'Monochrome colors',
            'Use only black, white, and gray across the launcher',
            _prefs.monochromeColors,
            (v) => _update(_prefs.copyWith(monochromeColors: v)),
          ),
          _toggleCard(
            'Wave alphabet rail',
            'Slide along A–Z on the edge for instant app access',
            _prefs.showAlphabet,
            (v) => _update(_prefs.copyWith(showAlphabet: v)),
          ),
          if (_prefs.showAlphabet)
            _choiceCard<bool>(
              title: 'Alphabet rail side',
              value: _prefs.leftHanded,
              options: const [(false, 'Right edge'), (true, 'Left edge')],
              onSelect: (v) => _update(_prefs.copyWith(leftHanded: v)),
            ),
          _section('SEASON & WEATHER VISUALS'),
          _choiceCard<String>(
            title: 'Home atmosphere',
            value: _prefs.seasonMode,
            options: const [
              ('auto', 'Auto'),
              ('snow', 'Snowfall'),
              ('cold', 'Cold'),
              ('freeze', 'Freeze'),
              ('sun', 'Sun'),
              ('hot', 'Very hot'),
              ('still', 'Still'),
            ],
            onSelect: (v) => _update(_prefs.copyWith(seasonMode: v)),
          ),
          if (_prefs.minimalLockScreen)
            _choiceCard<String>(
              title: 'Lock screen atmosphere',
              value: _prefs.lockAtmosphere,
              options: const [
                ('same', 'Same as home'),
                ('snow', 'Snowfall'),
                ('cold', 'Cold'),
                ('freeze', 'Freeze'),
                ('sun', 'Sun'),
                ('hot', 'Very hot'),
                ('still', 'Still'),
              ],
              onSelect: (v) => _update(_prefs.copyWith(lockAtmosphere: v)),
            ),
          _toggleCard(
            'Background animations',
            'Snowfall, cold wind, frost, sun, or heatwave',
            _prefs.animations,
            (v) => _update(_prefs.copyWith(animations: v)),
          ),
          if (_prefs.animations &&
              (_prefs.seasonMode == 'auto' ||
                  _prefs.seasonMode == 'snow' ||
                  _prefs.seasonMode == 'freeze' ||
                  _prefs.lockAtmosphere == 'snow' ||
                  _prefs.lockAtmosphere == 'freeze'))
            _choiceCard<String>(
              title: 'Snow & frost density',
              value: _prefs.snowDensity,
              options: const [
                ('light', 'Light'),
                ('normal', 'Normal'),
                ('heavy', 'Heavy'),
              ],
              onSelect: (v) => _update(_prefs.copyWith(snowDensity: v)),
            ),
          _section('CLOCK & WEATHER'),
          _choiceCard<String>(
            title: 'Clock display style',
            value: _prefs.clockStyle,
            options: const [
              ('weekday', 'Split weekday'),
              ('circle', 'Circle ring'),
              ('digital', 'Digital'),
              ('stacked', 'Stacked'),
              ('analog', 'Analog'),
            ],
            onSelect: (v) => _update(_prefs.copyWith(clockStyle: v)),
          ),
          if (_prefs.clockStyle == 'circle' || _prefs.clockStyle == 'analog')
            _choiceCard<String>(
              title: 'Clock ring tracks',
              value: _prefs.ringMode,
              options: const [
                ('scroll', 'Daily scroll limit'),
                ('screen_time', 'Daily screen time'),
                ('battery', 'Battery'),
              ],
              onSelect: (v) => _update(_prefs.copyWith(ringMode: v)),
            ),
          if (_prefs.ringMode == 'scroll')
            _choiceCard<int>(
              title: 'Daily scroll distance limit',
              value: _prefs.dailyScrollLimitM,
              options: const [
                (200, '200 m'),
                (330, '330 m (Eiffel)'),
                (500, '500 m'),
                (1000, '1 km'),
              ],
              onSelect: (v) => _update(_prefs.copyWith(dailyScrollLimitM: v)),
            ),
          if (_prefs.ringMode == 'screen_time')
            _choiceCard<int>(
              title: 'Daily screen time goal',
              value: _prefs.dailyScreenLimitMin,
              options: const [
                (120, '2 hours'),
                (180, '3 hours'),
                (240, '4 hours'),
              ],
              onSelect: (v) => _update(_prefs.copyWith(dailyScreenLimitMin: v)),
            ),
          _toggleCard(
            '24-hour clock',
            _prefs.use24Hour
                ? 'Showing 14:30 format'
                : 'Showing 2:30 PM format',
            _prefs.use24Hour,
            (v) => _update(_prefs.copyWith(use24Hour: v)),
          ),
          _choiceCard<bool>(
            title: 'Temperature unit',
            value: _prefs.useFahrenheit,
            options: const [(false, 'Celsius (°C)'), (true, 'Fahrenheit (°F)')],
            onSelect: (v) => _update(_prefs.copyWith(useFahrenheit: v)),
          ),
        ],
        if (_settingsTab == 1) ...[
          _section('HOME & WELLBEING'),
          _navCard(
            icon: Icons.lock_clock,
            title: 'Block now & Focus schedules',
            subtitle: 'Temporarily block social media or distracting apps',
            onTap: widget.onOpenBlocker,
          ),
          _navCard(
            icon: Icons.bar_chart_rounded,
            title: 'Digital Wellbeing',
            subtitle: 'Graphs for screen time, unlocks, and scroll distance',
            onTap: widget.onOpenMetrics,
          ),
          _dailyLimitsCard(),
          _toggleCard(
            'Minimalist lock screen',
            'Show matching clock and weather when locked',
            _prefs.minimalLockScreen,
            (v) => _update(_prefs.copyWith(minimalLockScreen: v)),
          ),
          if (_prefs.minimalLockScreen)
            dCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  dText(
                    'Lock screen background',
                    size: 16,
                    weight: FontWeight.w700,
                  ),
                  const SizedBox(height: 4),
                  dText(
                    _hasCustomLockBackground
                        ? 'Using your selected image while the phone is locked.'
                        : 'Using the launcher background while the phone is locked.',
                    size: 13,
                    color: kMuted,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            widget.onPickLockBackground();
                          },
                          icon: const Icon(Icons.image_outlined, size: 18),
                          label: Text(
                            _hasCustomLockBackground
                                ? 'Change image'
                                : 'Choose image',
                          ),
                        ),
                      ),
                      if (_hasCustomLockBackground) ...[
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'Use launcher background',
                          onPressed: () {
                            widget.onClearLockBackground();
                            setState(() => _hasCustomLockBackground = false);
                          },
                          icon: const Icon(Icons.refresh),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          _toggleCard(
            'Show screen time',
            'Display today\'s phone usage on home',
            _prefs.showScreenTime,
            (v) => _update(_prefs.copyWith(showScreenTime: v)),
          ),
          _choiceCard<int>(
            title: 'Favorites on home',
            value: _prefs.maxPinned,
            options: const [(4, '4 apps'), (6, '6 apps'), (8, '8 apps')],
            onSelect: (v) => _update(_prefs.copyWith(maxPinned: v)),
          ),
          _choiceCard<int>(
            title: 'Mindful pause duration',
            value: _prefs.pauseSeconds,
            options: const [(5, '5 sec'), (10, '10 sec'), (15, '15 sec')],
            onSelect: (v) => _update(_prefs.copyWith(pauseSeconds: v)),
          ),
          if (_hidden.isNotEmpty) ...[
            _section('HIDDEN APPS'),
            dCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(
                children: _hidden.map((app) {
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: dText(
                          app['name']!,
                          size: 15,
                          weight: FontWeight.w500,
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          final id = app['id']!;
                          widget.onUnhideApp(id);
                          setState(
                            () => _hidden.removeWhere((a) => a['id'] == id),
                          );
                        },
                        child: const Text(
                          'Unhide',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ],
        ],
        if (_settingsTab == 2) ...[
          _section('SYSTEM'),
          _navCard(
            icon: Icons.admin_panel_settings_outlined,
            title: 'Android app permissions',
            subtitle: 'Location and Calendar access for weather and events',
            onTap: widget.onOpenAppPermissions,
          ),
          _navCard(
            icon: Icons.notifications_none,
            title: 'Notification inbox',
            subtitle:
                'Choose apps, save notifications, and clear the status bar',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => NotificationInboxPage(
                  apps: widget.apps,
                  onOpenAccess: widget.onOpenNotificationSettings,
                ),
              ),
            ),
          ),
          _navCard(
            title: 'Default home app',
            subtitle: widget.isDefaultLauncher
                ? 'Minimalist Smartphone is active'
                : 'Tap to set as default launcher',
            onTap: widget.onOpenHomeSettings,
          ),
          _navCard(
            title: 'Screen time access',
            subtitle: 'Manage Android usage access permission',
            onTap: widget.onOpenUsageSettings,
          ),
          _navCard(
            title: 'Precision mode (Accessibility)',
            subtitle: 'System-wide app blocking and scroll tracking',
            onTap: widget.onOpenAccessibilitySettings,
          ),
          _navCard(
            title: 'Calendar access',
            subtitle: 'Show your next upcoming event on the home screen',
            onTap: widget.onRequestCalendarPermission,
          ),
          _section('HELP & SUPPORT'),
          _navCard(
            icon: Icons.menu_book_outlined,
            title: 'App guide & gestures',
            subtitle: 'Walkthrough of gestures, A–Z wave, and metrics',
            onTap: widget.onOpenGuide,
          ),
          _navCard(
            icon: Icons.favorite_border,
            title: 'Support / Donate',
            subtitle: 'Help keep Minimalist Smartphone free & independent',
            onTap: widget.onOpenSupport,
          ),
        ],
      ],
    );
  }

  Widget _dailyLimitsCard() {
    final active = _prefs.dailyAppLimits.length;
    return _navCard(
      icon: Icons.timer_outlined,
      title: 'Daily app limits',
      subtitle: active == 0
          ? 'Choose apps and block them after a daily time limit'
          : '$active app${active == 1 ? '' : 's'} have a daily limit',
      onTap: () async {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => DailyLimitsPage(
              prefs: _prefs,
              apps: widget.apps,
              onChanged: _update,
            ),
          ),
        );
      },
    );
  }
}

class NotificationInboxPage extends StatefulWidget {
  const NotificationInboxPage({
    super.key,
    required this.apps,
    required this.onOpenAccess,
  });
  final List<Map<String, String>> apps;
  final VoidCallback onOpenAccess;
  @override
  State<NotificationInboxPage> createState() => _NotificationInboxPageState();
}

class _NotificationInboxPageState extends State<NotificationInboxPage> {
  List<Map<String, dynamic>> _items = [];
  final Set<String> _filters = {};
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final raw =
        await _settingsChannel.invokeListMethod<Map>('getSavedNotifications') ??
        [];
    if (!mounted) return;
    setState(() {
      _items = raw.map((e) => Map<String, dynamic>.from(e)).toList();
      _loaded = true;
    });
  }

  Future<void> _saveFilters() async => _settingsChannel.invokeMethod(
    'setNotificationFilters',
    _filters.toList(),
  );

  @override
  Widget build(BuildContext context) {
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final item in _items)
      grouped.putIfAbsent(item['package'] as String, () => []).add(item);
    return DesignScreen(
      title: 'Notification inbox',
      children: [
        dText(
          'Notification text stays on this phone. Calls, alarms, and security messages are always left in the system shade.',
          size: 14,
          color: kMuted,
        ),
        OutlinedButton.icon(
          onPressed: widget.onOpenAccess,
          icon: const Icon(Icons.settings_outlined),
          label: const Text('Enable Notification Access'),
        ),
        dCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              dText(
                'Filter notifications from these apps',
                size: 15,
                weight: FontWeight.w700,
              ),
              const SizedBox(height: 8),
              for (final app
                  in widget.apps
                      .where((a) => a['protected'] != 'true')
                      .take(40))
                CheckboxListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(app['name'] ?? app['id'] ?? ''),
                  value: _filters.contains(app['id']),
                  onChanged: (value) {
                    setState(
                      () => value == true
                          ? _filters.add(app['id']!)
                          : _filters.remove(app['id']),
                    );
                    _saveFilters();
                  },
                ),
            ],
          ),
        ),
        if (_loaded && _items.isEmpty)
          dCard(
            child: dText(
              'No saved notifications yet.',
              size: 14,
              color: kMuted,
            ),
          ),
        for (final group in grouped.entries) ...[
          _notificationAppName(group.key),
          for (final item in group.value)
            Dismissible(
              key: ValueKey(item['id']),
              direction: DismissDirection.horizontal,
              onDismissed: (_) async {
                await _settingsChannel.invokeMethod(
                  'clearSavedNotification',
                  item['id'],
                );
                setState(
                  () => _items.removeWhere((e) => e['id'] == item['id']),
                );
              },
              child: InkWell(
                onTap: () => _settingsChannel.invokeMethod(
                  'openSavedNotification',
                  item['package'],
                ),
                child: dCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      dText(
                        item['title'] as String,
                        size: 15,
                        weight: FontWeight.w700,
                      ),
                      if ((item['text'] as String).isNotEmpty)
                        dText(item['text'] as String, size: 14, color: kMuted),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _notificationAppName(String pkg) {
    final matches = widget.apps.where((a) => a['id'] == pkg).toList();
    return dText(
      matches.isEmpty ? pkg : (matches.first['name'] ?? pkg),
      size: 12,
      color: kMuted,
      weight: FontWeight.w700,
    );
  }
}

class DailyLimitsPage extends StatefulWidget {
  const DailyLimitsPage({
    super.key,
    required this.prefs,
    required this.apps,
    required this.onChanged,
  });
  final LauncherPrefs prefs;
  final List<Map<String, String>> apps;
  final ValueChanged<LauncherPrefs> onChanged;
  @override
  State<DailyLimitsPage> createState() => _DailyLimitsPageState();
}

class _DailyLimitsPageState extends State<DailyLimitsPage> {
  late LauncherPrefs _prefs = widget.prefs;
  late List<Map<String, String>> _availableApps = List.of(widget.apps);
  final _search = TextEditingController();
  static const _options = <int, String>{
    15: '15 min',
    30: '30 min',
    60: '1 hour',
    120: '2 hours',
    240: '4 hours',
  };

  @override
  void initState() {
    super.initState();
    _loadApps();
  }

  Future<void> _loadApps() async {
    try {
      final raw = await _settingsChannel.invokeListMethod<Map>('apps');
      if (!mounted || raw == null || raw.isEmpty) return;
      setState(() {
        _availableApps =
            raw.map((app) => Map<String, String>.from(app)).toList()..sort(
              (a, b) => (a['name'] ?? '').toLowerCase().compareTo(
                (b['name'] ?? '').toLowerCase(),
              ),
            );
      });
    } catch (_) {
      // Keep the list supplied by the launcher if the native refresh fails.
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _setLimit(String id, int? minutes) {
    final next = Map<String, int>.from(_prefs.dailyAppLimits);
    if (minutes == null) {
      next.remove(id);
    } else {
      next[id] = minutes;
    }
    final updated = _prefs.copyWith(dailyAppLimits: next);
    setState(() => _prefs = updated);
    widget.onChanged(updated);
    showMinimalToast(
      context,
      minutes == null ? 'Daily limit removed' : 'Daily limit saved',
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final apps =
        _availableApps
            .where(
              (app) =>
                  app['protected'] != 'true' &&
                  (query.isEmpty ||
                      (app['name'] ?? '').toLowerCase().contains(query)),
            )
            .toList()
          ..sort((a, b) {
            final aLimited = _prefs.dailyAppLimits.containsKey(a['id']);
            final bLimited = _prefs.dailyAppLimits.containsKey(b['id']);
            if (aLimited != bLimited) return aLimited ? -1 : 1;
            return (a['name'] ?? '').toLowerCase().compareTo(
              (b['name'] ?? '').toLowerCase(),
            );
          });
    return DesignScreen(
      title: 'Daily app limits',
      children: [
        dText(
          'Set a daily allowance. When an app reaches it, Minimalist Smartphone blocks it until tomorrow.',
          size: 14,
          color: kMuted,
        ),
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Find an app',
          ),
        ),
        if (_prefs.dailyAppLimits.isNotEmpty)
          dText(
            '${_prefs.dailyAppLimits.length} limits active',
            size: 13,
            color: kMuted,
          ),
        dCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          child: Column(
            children: [
              for (final app in apps)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    app['name'] ?? app['id'] ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    _prefs.dailyAppLimits.containsKey(app['id'])
                        ? 'Blocks for the rest of today at the limit'
                        : 'No limit set',
                  ),
                  trailing: PopupMenuButton<int?>(
                    tooltip: 'Change daily limit',
                    onSelected: (value) => _setLimit(app['id']!, value),
                    itemBuilder: (_) => [
                      ..._options.entries.map(
                        (entry) => PopupMenuItem<int?>(
                          value: entry.key,
                          child: Text(entry.value),
                        ),
                      ),
                      const PopupMenuDivider(),
                      const PopupMenuItem<int?>(
                        value: null,
                        child: Text('Remove limit'),
                      ),
                    ],
                    child: Text(
                      _options[_prefs.dailyAppLimits[app['id']]] ?? 'Set',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
