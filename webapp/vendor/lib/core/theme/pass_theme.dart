import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the user picked under Settings.
enum PassThemeMode { light, dark, system }

/// The colours of a festival: the aqua accent becomes [hue], and the page
/// gradient gets its own top and bottom (light mode).
class FestivalLook {
  const FestivalLook(this.hue, this.top, this.bottom);

  final double hue;
  final int top;
  final int bottom;

  static const _all = {
    'christmas': FestivalLook(355, 0xFFFBDFDB, 0xFFDDF2E1),
    'saffron': FestivalLook(20, 0xFFFFE3CC, 0xFFFFF3DC),
    'marigold': FestivalLook(36, 0xFFFFEBC2, 0xFFFFF6DF),
    'rose': FestivalLook(338, 0xFFFCDDE8, 0xFFFFF0E6),
    'royal': FestivalLook(258, 0xFFE8E1FB, 0xFFF8EAF6),
    'leaf': FestivalLook(145, 0xFFE3F5DE, 0xFFF7F4DC),
    'sky': FestivalLook(212, 0xFFDCEBFC, 0xFFFDF1DE),
    'tricolour': FestivalLook(222, 0xFFFFE2C4, 0xFFDDF3DA),
  };

  /// The look for a festival from the server ({theme, art, ...}), or null.
  /// Christmas is red, whatever theme was picked for its card.
  static String? keyOf(Map<dynamic, dynamic>? festival) {
    if (festival == null) return null;
    if (festival['art'] == 'christmas') return 'christmas';
    return _all.containsKey(festival['theme']) ? festival['theme'] as String : null;
  }
}

/// Light or dark, for the whole app.
///
/// Colours are [PassColor]s: each knows its light and its dark value, so
/// `const` widgets work in both. When the choice changes, [PassThemeScope]
/// draws every open page again; what the user typed or opened stays.
/// The same file is in the customer and the vendor app.
class PassTheme extends ChangeNotifier with WidgetsBindingObserver {
  PassTheme._();
  static final PassTheme instance = PassTheme._();
  static const _key = 'theme_mode';
  static const _festivalKey = 'festival_look';
  static const _festivalOnKey = 'festival_colours';

  /// Read by every [PassColor] when it is painted.
  static bool dark = false;

  /// The festival colours in use now, or null on other days.
  static FestivalLook? _look;
  static final _shifted = <int, int>{};

  String? _festival;
  bool _festivalOn = true;

  /// The festival of today, also when its colours are switched off.
  String? get festival => _festival;

  /// "Festival colours" in Settings.
  bool get festivalOn => _festivalOn;

  /// [argb] in today's festival colours: only the aqua family changes.
  static int _paint(int argb) {
    final look = _look;
    if (look == null) return argb;
    return _shifted[argb] ??= _shift(argb, look);
  }

  static int _shift(int argb, FestivalLook look) {
    if (argb == 0xFFFDEBDC) return look.top;
    if (argb == 0xFFDDF5EE || argb == 0xFFE1F5ED) return look.bottom;
    final c = HSLColor.fromColor(Color(argb));
    // The dark cards are a little bluer than the accent.
    final top = c.lightness < 0.3 ? 205 : 198;
    if (c.hue < 170 || c.hue > top || c.saturation < 0.12) return argb;
    // Blue, violet and red look darker than aqua at the same lightness: the
    // light-on-dark accents of dark mode get a little brighter.
    final dim = look.hue > 200 || look.hue < 15;
    final light = dark && dim && c.lightness > 0.5 && c.lightness < 0.75
        ? c.lightness + 0.09
        : c.lightness;
    return c.withHue(look.hue).withLightness(light).toColor().toARGB32();
  }

  void _useLook() {
    _shifted.clear();
    _look = _festivalOn ? FestivalLook._all[_festival] : null;
  }

  /// Today's festival from the server ({theme, art, ends_on}), null for none.
  /// Kept until it is over, so the next start has its colours at once.
  Future<void> setFestival(Map<dynamic, dynamic>? festival) async {
    final key = FestivalLook.keyOf(festival);
    if (key != _festival) {
      _festival = key;
      _useLook();
      SystemChrome.setSystemUIOverlayStyle(bars);
      notifyListeners();
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      if (key == null) {
        await prefs.remove(_festivalKey);
      } else {
        await prefs.setString(_festivalKey, '$key|${festival!['ends_on'] ?? ''}');
      }
    } catch (_) {}
  }

  Future<void> setFestivalOn(bool on) async {
    _festivalOn = on;
    _useLook();
    SystemChrome.setSystemUIOverlayStyle(bars);
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_festivalOnKey, on);
    } catch (_) {}
  }

  PassThemeMode _mode = PassThemeMode.light;
  PassThemeMode get mode => _mode;

  /// Reads the saved choice (call before runApp).
  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_key);
      _mode = PassThemeMode.values.firstWhere(
        (m) => m.name == saved,
        orElse: () => PassThemeMode.light,
      );
      _festivalOn = prefs.getBool(_festivalOnKey) ?? true;
      final parts = (prefs.getString(_festivalKey) ?? '').split('|');
      final ends = parts.length == 2 ? DateTime.tryParse(parts[1]) : null;
      if (ends != null && DateTime.now().isBefore(ends.add(const Duration(days: 1)))) {
        _festival = parts[0];
      }
      _useLook();
    } catch (_) {}
    WidgetsBinding.instance.addObserver(this);
    dark = _wanted;
  }

  bool get _wanted => switch (_mode) {
    PassThemeMode.light => false,
    PassThemeMode.dark => true,
    PassThemeMode.system =>
      WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark,
  };

  Future<void> set(PassThemeMode mode) async {
    _mode = mode;
    dark = _wanted;
    _shifted.clear();
    SystemChrome.setSystemUIOverlayStyle(bars);
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, mode.name);
    } catch (_) {}
  }

  /// Draws every open page again (the language was changed).
  void redraw() => notifyListeners();

  @override
  void didChangePlatformBrightness() {
    if (_mode != PassThemeMode.system || dark == _wanted) return;
    dark = _wanted;
    _shifted.clear();
    notifyListeners();
  }

  /// Status and navigation bar for the current theme.
  static SystemUiOverlayStyle get bars => SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    statusBarBrightness: dark ? Brightness.dark : Brightness.light,
    systemNavigationBarColor: dark
        ? const Color(0xFF0C1719)
        : Color(_paint(0xFFDDF5EE)),
    systemNavigationBarIconBrightness: dark
        ? Brightness.light
        : Brightness.dark,
  );
}

/// A colour with a light and a dark value.
class PassColor extends Color {
  const PassColor(this.light, this.night) : super(light);

  final int light;
  final int night;

  int get _now => PassTheme._paint(PassTheme.dark ? night : light);

  @override
  double get a => (_now >> 24 & 0xFF) / 255;
  @override
  double get r => (_now >> 16 & 0xFF) / 255;
  @override
  double get g => (_now >> 8 & 0xFF) / 255;
  @override
  double get b => (_now & 0xFF) / 255;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is Color && other.toARGB32() == _now;

  @override
  int get hashCode => Object.hash(light, night);
}

/// Sits above all pages and redraws them when light or dark is switched.
///
/// Flutter skips widgets that did not change, and `const` widgets never do. So
/// the page tree is moved to a new place (same state, fresh painters), every
/// widget is built again and every text is laid out again.
class PassThemeScope extends StatefulWidget {
  const PassThemeScope({super.key, required this.child});

  final Widget child;

  @override
  State<PassThemeScope> createState() => _PassThemeScopeState();
}

class _PassThemeScopeState extends State<PassThemeScope> {
  final _tree = GlobalKey();
  int _round = 0;

  @override
  void initState() {
    super.initState();
    PassTheme.instance.addListener(_redraw);
  }

  @override
  void dispose() {
    PassTheme.instance.removeListener(_redraw);
    super.dispose();
  }

  void _redraw() {
    if (!mounted) return;
    void visit(Element e) {
      e.markNeedsBuild();
      if (e is RenderObjectElement) e.renderObject.markNeedsPaint();
      e.visitChildren(visit);
    }

    (context as Element).visitChildren(visit);
    PaintingBinding.instance.handleSystemMessage(const {'type': 'fontsChange'});
    setState(() => _round++);
  }

  @override
  Widget build(BuildContext context) => KeyedSubtree(
    key: ValueKey(_round),
    child: KeyedSubtree(key: _tree, child: widget.child),
  );
}
