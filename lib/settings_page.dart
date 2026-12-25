import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  });

  final String seasonMode; // 'auto', 'snow', 'cold', 'freeze', 'sun', 'hot', 'still'
  final String lockAtmosphere; // 'same', 'snow', 'cold', 'freeze', 'sun', 'hot', 'still'
  final bool animations;
  final String snowDensity; // 'light', 'normal', 'heavy'
  final bool use24Hour;
  final String clockStyle; // 'weekday', 'circle', 'digital', 'stacked', 'analog'
  final String ringMode; // 'scroll', 'screen_time', 'battery'
  final int dailyScrollLimitM; // 200, 330, 500, 1000
  final int dailyScreenLimitMin; // 120, 180, 240
  final bool useFahrenheit;
  final bool showScreenTime;
  final int maxPinned; // 4, 6, 8
  final int pauseSeconds; // 5, 10, 15
  final String iconStyle; // 'monochrome', 'color', 'dots', 'none'
  final bool leftHanded; // Alphabet rail on left edge
  final bool showAlphabet; // Show wave alphabet rail
  final bool minimalLockScreen; // Show minimalist clock on lock screen

  static String _migrateAtmosphere(String? raw, String fallback) {
    if (raw == 'winter') return 'snow';
    if (raw == 'summer') return 'sun';
    return raw ?? fallback;
  }

  static LauncherPrefs fromSharedPreferences(SharedPreferences p) => LauncherPrefs(
        seasonMode: _migrateAtmosphere(p.getString('pref_season_mode'), 'auto'),
        lockAtmosphere: _migrateAtmosphere(p.getString('pref_lock_atmosphere'), 'same'),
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
      );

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
  }) =>
      LauncherPrefs(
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
      );
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.prefs,
    required this.isDefaultLauncher,
    required this.hiddenApps,
    required this.onChanged,
    required this.onUnhideApp,
    required this.onOpenHomeSettings,
    required this.onOpenUsageSettings,
    required this.onOpenAccessibilitySettings,
    required this.onRequestCalendarPermission,
    required this.onOpenGuide,
    required this.onOpenSupport,
    required this.onOpenBlocker,
  });

  final LauncherPrefs prefs;
  final bool isDefaultLauncher;
  final List<Map<String, String>> hiddenApps;
  final ValueChanged<LauncherPrefs> onChanged;
  final ValueChanged<String> onUnhideApp;
  final VoidCallback onOpenHomeSettings;
  final VoidCallback onOpenUsageSettings;
  final VoidCallback onOpenAccessibilitySettings;
  final VoidCallback onRequestCalendarPermission;
  final VoidCallback onOpenGuide;
  final VoidCallback onOpenSupport;
  final VoidCallback onOpenBlocker;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> with WidgetsBindingObserver {
  late LauncherPrefs _prefs = widget.prefs;
  late final List<Map<String, String>> _hidden = List.of(widget.hiddenApps);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if ((state == AppLifecycleState.paused || state == AppLifecycleState.hidden) && mounted) {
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
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
        child: Text(
          title,
          style: const TextStyle(
            color: Colors.white54,
            fontSize: 12,
            letterSpacing: 1.4,
            fontWeight: FontWeight.w500,
          ),
        ),
      );

  Widget _choiceRow<T>({
    required String title,
    required T value,
    required List<(T, String)> options,
    required ValueChanged<T> onSelect,
  }) =>
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w300, color: Colors.white)),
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
          ],
        ),
      );

  Widget _toggle(String title, String subtitle, bool value, ValueChanged<bool> onChanged) => SwitchListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 2),
        title: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w300, color: Colors.white)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 13, color: Colors.white54)),
        value: value,
        activeThumbColor: Colors.black,
        activeTrackColor: Colors.white,
        inactiveThumbColor: Colors.white54,
        inactiveTrackColor: const Color(0xff1e1e1e),
        onChanged: onChanged,
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        title: const Text('Preferences', style: TextStyle(fontWeight: FontWeight.w300, fontSize: 22)),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 40),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 4),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: widget.onOpenSupport,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: const Color(0xff141414),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white24),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.favorite_border, color: Colors.white, size: 22),
                    SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Support Season Launcher', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w400)),
                          SizedBox(height: 2),
                          Text('Donate with Card (Stripe) or PayPal', style: TextStyle(color: Colors.white70, fontSize: 13)),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right, color: Colors.white60),
                  ],
                ),
              ),
            ),
          ),
          _section('LOOK & ERGONOMICS'),
          _choiceRow<String>(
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
          _toggle(
            'Wave alphabet rail',
            'Slide along A–Z on the edge for instant app access',
            _prefs.showAlphabet,
            (v) => _update(_prefs.copyWith(showAlphabet: v)),
          ),
          if (_prefs.showAlphabet)
            _choiceRow<bool>(
              title: 'Alphabet rail side',
              value: _prefs.leftHanded,
              options: const [
                (false, 'Right edge'),
                (true, 'Left edge'),
              ],
              onSelect: (v) => _update(_prefs.copyWith(leftHanded: v)),
            ),
          _section('SEASON & WEATHER VISUALS'),
          _choiceRow<String>(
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
            _choiceRow<String>(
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
          _toggle(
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
            _choiceRow<String>(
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
          _choiceRow<String>(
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
            _choiceRow<String>(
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
            _choiceRow<int>(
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
            _choiceRow<int>(
              title: 'Daily screen time goal',
              value: _prefs.dailyScreenLimitMin,
              options: const [
                (120, '2 hours'),
                (180, '3 hours'),
                (240, '4 hours'),
              ],
              onSelect: (v) => _update(_prefs.copyWith(dailyScreenLimitMin: v)),
            ),
          _toggle(
            '24-hour clock',
            _prefs.use24Hour ? 'Showing 14:30 format' : 'Showing 2:30 PM format',
            _prefs.use24Hour,
            (v) => _update(_prefs.copyWith(use24Hour: v)),
          ),
          _choiceRow<bool>(
            title: 'Temperature unit',
            value: _prefs.useFahrenheit,
            options: const [
              (false, 'Celsius (°C)'),
              (true, 'Fahrenheit (°F)'),
            ],
            onSelect: (v) => _update(_prefs.copyWith(useFahrenheit: v)),
          ),
          _section('HOME & WELLBEING'),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
            leading: const Icon(Icons.lock_clock, color: Colors.white70),
            title: const Text('Focus & App Blocker', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w300)),
            subtitle: const Text('Temporarily block social media or distracting apps', style: TextStyle(fontSize: 13, color: Colors.white60)),
            trailing: const Icon(Icons.chevron_right, color: Colors.white60),
            onTap: widget.onOpenBlocker,
          ),
          _toggle(
            'Minimalist lock screen',
            'Show matching clock and snowfall when screen is locked',
            _prefs.minimalLockScreen,
            (v) => _update(_prefs.copyWith(minimalLockScreen: v)),
          ),
          _toggle(
            'Show screen time',
            'Display today\'s phone usage on home',
            _prefs.showScreenTime,
            (v) => _update(_prefs.copyWith(showScreenTime: v)),
          ),
          _choiceRow<int>(
            title: 'Favorites on home',
            value: _prefs.maxPinned,
            options: const [
              (4, '4 apps'),
              (6, '6 apps'),
              (8, '8 apps'),
            ],
            onSelect: (v) => _update(_prefs.copyWith(maxPinned: v)),
          ),
          _choiceRow<int>(
            title: 'Mindful pause duration',
            value: _prefs.pauseSeconds,
            options: const [
              (5, '5 sec'),
              (10, '10 sec'),
              (15, '15 sec'),
            ],
            onSelect: (v) => _update(_prefs.copyWith(pauseSeconds: v)),
          ),
          if (_hidden.isNotEmpty) ...[
            _section('HIDDEN APPS'),
            ..._hidden.map((app) => ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                  title: Text(app['name']!, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w300)),
                  trailing: TextButton(
                    onPressed: () {
                      final id = app['id']!;
                      widget.onUnhideApp(id);
                      setState(() => _hidden.removeWhere((a) => a['id'] == id));
                    },
                    child: const Text('Unhide', style: TextStyle(color: Colors.white70)),
                  ),
                )),
          ],
          _section('SYSTEM'),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
            title: const Text('Default home app', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w300)),
            subtitle: Text(
              widget.isDefaultLauncher ? 'Season Launcher is active' : 'Tap to set as default launcher',
              style: const TextStyle(fontSize: 13, color: Colors.white54),
            ),
            trailing: const Icon(Icons.chevron_right, color: Colors.white38),
            onTap: widget.onOpenHomeSettings,
          ),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
            title: const Text('Screen time access', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w300)),
            subtitle: const Text('Manage Android usage access permission', style: TextStyle(fontSize: 13, color: Colors.white60)),
            trailing: const Icon(Icons.chevron_right, color: Colors.white60),
            onTap: widget.onOpenUsageSettings,
          ),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
            title: const Text('Scroll distance tracker', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w300)),
            subtitle: const Text('Focus blocking and scroll tracking (stays on device)', style: TextStyle(fontSize: 13, color: Colors.white60)),
            trailing: const Icon(Icons.chevron_right, color: Colors.white60),
            onTap: widget.onOpenAccessibilitySettings,
          ),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
            title: const Text('Calendar access', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w300)),
            subtitle: const Text('Show your next upcoming event on the home screen', style: TextStyle(fontSize: 13, color: Colors.white60)),
            trailing: const Icon(Icons.chevron_right, color: Colors.white60),
            onTap: widget.onRequestCalendarPermission,
          ),
          _section('HELP & SUPPORT'),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
            leading: const Icon(Icons.menu_book_outlined, color: Colors.white70),
            title: const Text('App guide & gestures', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w300)),
            subtitle: const Text('Walkthrough of gestures, A–Z wave, and metrics', style: TextStyle(fontSize: 13, color: Colors.white60)),
            trailing: const Icon(Icons.chevron_right, color: Colors.white60),
            onTap: widget.onOpenGuide,
          ),
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 24),
            leading: const Icon(Icons.favorite_border, color: Colors.white70),
            title: const Text('Support / Donate', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w300)),
            subtitle: const Text('Help keep Season Launcher free & independent', style: TextStyle(fontSize: 13, color: Colors.white60)),
            trailing: const Icon(Icons.chevron_right, color: Colors.white60),
            onTap: widget.onOpenSupport,
          ),
        ],
      ),
    );
  }
}
