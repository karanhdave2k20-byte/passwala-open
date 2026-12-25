import 'package:passwala/theme/pass_theme.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:passwala/theme/pass_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_colors.dart';
import '../i18n/app_i18n.dart';
import '../models/ride_models.dart';
import '../services/api_service.dart';
import '../widgets/motion.dart';
import '../services/location_service.dart';
import '../services/category_search.dart';
import '../services/photon_client.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Places the user searched for before (kept on the phone, newest first).
class RecentPlaces {
  RecentPlaces._();
  static const _key = 'recentRidePlaces';

  static Future<List<Place>> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return const [];
      return [
        for (final m in (jsonDecode(raw) as List).whereType<Map>())
          Place.fromJson(Map<String, dynamic>.from(m)),
      ];
    } catch (_) {
      return const [];
    }
  }

  static Future<void> add(Place p) async {
    try {
      final list = await load();
      final next = [
        p,
        ...list.where((x) => x.address != p.address),
      ].take(6).toList();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode([for (final x in next) x.toJson()]),
      );
    } catch (_) {}
  }
}

/// Full-screen place search. Returns the chosen [Place] (or null).
/// Search runs when the user presses the search key or the button; the server
/// looks the text up in OpenStreetMap, around [near] when it is known.
class PlaceSearchScreen extends StatefulWidget {
  const PlaceSearchScreen({
    super.key,
    required this.title,
    this.near,
    this.allowCurrentLocation = false,
  });

  final String title;
  final Place? near;
  final bool allowCurrentLocation;

  @override
  State<PlaceSearchScreen> createState() => _PlaceSearchScreenState();
}

class _PlaceSearchScreenState extends State<PlaceSearchScreen> {
  final _ctrl = TextEditingController();
  List<Place> _results = const [];
  List<Place> _recent = const [];
  bool _busy = false;
  bool _searched = false;
  bool _locating = false;
  String? _error;
  Timer? _debounce;
  int _seq = 0; // newest search wins: a slow old answer must not replace it

  @override
  void initState() {
    super.initState();
    RecentPlaces.load().then((v) {
      if (mounted) setState(() => _recent = v);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  /// Suggestions while typing: waits for a short pause, then asks the server.
  void _onChanged(String text) {
    setState(() {});
    _debounce?.cancel();
    final q = text.trim();
    if (q.length < 2) {
      _seq++;
      setState(() {
        _busy = false;
        _searched = false;
        _results = const [];
        _error = null;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 220), () => _search(q));
  }

  final Map<String, List<Place>> _cache = {};

  Future<void> _search([String? text]) async {
    _debounce?.cancel();
    final q = (text ?? _ctrl.text).trim();
    if (q.length < 2) {
      setState(() => _error = 'Type at least 2 letters.');
      return;
    }
    final mine = ++_seq;
    final here = LocationService.instance.current;
    final aroundLat = widget.near?.lat ?? here?.latitude;
    final aroundLng = widget.near?.lng ?? here?.longitude;
    final hasAround = aroundLat != null && aroundLng != null;
    final key = '${q.toLowerCase()}|${hasAround ? '${aroundLat.toStringAsFixed(2)},${aroundLng.toStringAsFixed(2)}' : ''}';
    final cached = _cache[key];
    if (cached != null && cached.isNotEmpty) {
      setState(() {
        _busy = false;
        _searched = true;
        _error = null;
        _results = cached;
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });

    // Every source answers on its own. The list fills as each one arrives, so
    // the first places show in about a second instead of after the slowest.
    final parts = <String, List<Place>>{};
    String? serverError;
    double dist(Place p) =>
        hasAround ? (p.lat - aroundLat).abs() + (p.lng - aroundLng).abs() : 0;
    List<Place> combine() {
      final seen = <String>{};
      bool fresh(Place p) => seen.add(
        '${p.name.toLowerCase()}|${p.lat.toStringAsFixed(3)}|${p.lng.toStringAsFixed(3)}',
      );
      final out = <Place>[];
      for (final k in const ['cat', 'local', 'name']) {
        for (final p in parts[k] ?? const <Place>[]) {
          if (fresh(p)) out.add(p);
        }
      }
      final rest = [...?parts['wide'], ...?parts['server']]
        ..sort((a, b) => dist(a).compareTo(dist(b)));
      for (final p in rest) {
        if (fresh(p)) out.add(p);
      }
      return out.take(60).toList();
    }

    void show({bool done = false}) {
      if (!mounted || mine != _seq) return;
      final list = combine();
      setState(() {
        _searched = true;
        _results = list;
        if (list.isNotEmpty || done) _busy = false;
        if (done && list.isEmpty) _error = serverError ?? 'No place found. Try another word.';
      });
    }

    Future<void> run(String name, Future<List<Place>?> f) async {
      try {
        final v = await f;
        if (v != null) parts[name] = v;
      } catch (_) {}
      show();
    }

    await Future.wait([
      if (hasAround) run('cat', CategorySearch.near(q, aroundLat, aroundLng)),
      if (hasAround)
        run('local', PhotonClient.search(q, lat: aroundLat, lng: aroundLng, aroundDeg: 0.45)),
      run('wide', PhotonClient.search(q, lat: aroundLat, lng: aroundLng)),
      run('server', () async {
        final r = await ApiService().searchPlaces(q, lat: aroundLat, lng: aroundLng);
        if (!r.ok) {
          serverError = r.error;
          return null;
        }
        return [
          for (final p in (r.data['places'] as List? ?? const []).whereType<Map>())
            Place.fromJson(Map<String, dynamic>.from(p)),
        ];
      }()),
      if (hasAround && CategorySearch.categoryOf(q) == null)
        run('name', CategorySearch.byName(q, aroundLat, aroundLng)),
    ]);
    if (!mounted || mine != _seq) return;
    final all = combine();
    if (all.isNotEmpty) _cache[key] = all;
    show(done: true);
  }

  Future<void> _useCurrent() async {
    setState(() => _locating = true);
    final res = await LocationService.instance.detect(save: false);
    if (!mounted) return;
    setState(() => _locating = false);
    final loc = res.location;
    if (!res.ok || loc == null || !loc.hasCoordinates) {
      setState(() => _error = res.message);
      return;
    }
    final label = loc.fullText.isEmpty ? 'Current location' : loc.fullText;
    Navigator.pop(
      context,
      Place(
        name: 'Current location',
        address: label,
        lat: loc.latitude!,
        lng: loc.longitude!,
      ),
    );
  }

  void _pick(Place p) {
    RecentPlaces.add(p);
    Navigator.pop(context, p);
  }

  Widget _tile(Place p, {IconData icon = LucideIcons.mapPin}) =>
      ListTile(
        key: Key('place-${p.lat.toStringAsFixed(4)}'),
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        leading: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppColors.lightOrange,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 20, color: AppColors.primary),
        ),
        title: Text(
          p.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          p.address,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.poppins(
            fontSize: 11.5,
            color: AppColors.textSecondary,
          ),
        ),
        onTap: () => _pick(p),
      );

  static const _groups = <(String, Color, Color, List<(String, IconData)>)>[
    ('Education', AppColors.primary, AppColors.primary, [
      ('School', LucideIcons.graduationCap), ('College', LucideIcons.bookOpen), ('University', LucideIcons.school),
      ('Coaching Center', LucideIcons.presentation), ('Tuition Classes', LucideIcons.notebookPen), ('Library', LucideIcons.library),
    ]),
    ('Worship', PassColor(0xFF9A5E00, 0xFFECBF79), PassColor(0xFF9A5E00, 0xFFECBF79), [
      ('Temple', LucideIcons.sparkles), ('Mosque', LucideIcons.moonStar), ('Church', LucideIcons.church), ('Gurudwara', LucideIcons.heart),
    ]),
    ('Health and fitness', PassColor(0xFFC2343C, 0xFFDF868B), PassColor(0xFFC2343C, 0xFFDF868B), [
      ('Hospital', LucideIcons.hospital), ('Clinic', LucideIcons.stethoscope), ('Medical Store', LucideIcons.pill), ('Pharmacy', LucideIcons.cross),
      ('Gym', LucideIcons.dumbbell), ('Fitness Center', LucideIcons.activity), ('Spa', LucideIcons.flower2),
    ]),
    ('Food and shopping', AppColors.primary, AppColors.primary, [
      ('Restaurant', LucideIcons.utensils), ('Cafe', LucideIcons.coffee), ('Hotel', LucideIcons.bedDouble), ('Shopping Mall', LucideIcons.shoppingBag),
      ('Supermarket', LucideIcons.shoppingCart), ('Grocery Store', LucideIcons.apple), ('Market', LucideIcons.store), ('Salon', LucideIcons.scissors),
      ('Laundry', LucideIcons.shirt),
    ]),
    ('Travel', PassColor(0xFF2A66B8, 0xFF82ABE3), PassColor(0xFF2A66B8, 0xFF82ABE3), [
      ('Bus Station', LucideIcons.bus), ('Railway Station', LucideIcons.trainFront), ('Airport', LucideIcons.plane), ('Metro Station', LucideIcons.trainTrack),
      ('Petrol Pump', LucideIcons.fuel), ('EV Charging Station', LucideIcons.zap), ('Parking', LucideIcons.circleParking),
    ]),
    ('Money and government', AppColors.primary, AppColors.primary, [
      ('Bank', LucideIcons.landmark), ('ATM', LucideIcons.creditCard), ('Post Office', LucideIcons.mail), ('Police Station', LucideIcons.shieldCheck),
      ('Fire Station', LucideIcons.flame), ('Government Office', LucideIcons.building2), ('Court', LucideIcons.gavel),
    ]),
    ('Fun and sports', PassColor(0xFF0B7F56, 0xFF79ECC3), PassColor(0xFF0B7F56, 0xFF79ECC3), [
      ('Cinema', LucideIcons.clapperboard), ('Park', LucideIcons.trees), ('Garden', LucideIcons.flower), ('Playground', LucideIcons.tent),
      ('Stadium', LucideIcons.trophy), ('Sports Club', LucideIcons.medal), ('Swimming Pool', LucideIcons.waves), ('Museum', LucideIcons.landmark),
      ('Tourist Attraction', LucideIcons.camera), ('Beach', LucideIcons.umbrella),
    ]),
    ('Events and work', PassColor(0xFFB92E63, 0xFFE184A8), PassColor(0xFFB92E63, 0xFFE184A8), [
      ('Wedding Hall', LucideIcons.partyPopper), ('Community Hall', LucideIcons.users), ('Office', LucideIcons.briefcase),
      ('IT Company', LucideIcons.laptop), ('Factory', LucideIcons.factory), ('Industrial Area', LucideIcons.warehouse),
    ]),
    ('Car care', AppColors.textSecondary, AppColors.textMuted, [
      ('Automobile Garage', LucideIcons.wrench), ('Car Service Center', LucideIcons.carFront),
    ]),
    ('Living and roads', PassColor(0xFF0A7480, 0xFF79E0EC), PassColor(0xFF0A7480, 0xFF79E0EC), [
      ('Residential Society', LucideIcons.house), ('Apartment', LucideIcons.building), ('Township', LucideIcons.houseHeart), ('Village', LucideIcons.treePine),
      ('City Center', LucideIcons.mapPin), ('Main road', LucideIcons.route), ('Pol', LucideIcons.signpost), ('Chowk', LucideIcons.milestone),
    ]),
  ];

  Widget _nearbyGrid() {
    var n = 0;
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final g in _groups) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
              child: Row(
                children: [
                  Container(
                    width: 5,
                    height: 18,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [g.$2, g.$3]),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(g.$1, style: GoogleFonts.poppins(fontSize: 14.5, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: g.$4.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisSpacing: 10,
                crossAxisSpacing: 6,
                mainAxisExtent: 98,
              ),
              itemBuilder: (context, i) {
                final item = g.$4[i];
                final index = n++;
                return PopIn(
                  index: index,
                  child: Pressable(
                    child: InkWell(
                      key: Key('cat-${item.$1}'),
                      borderRadius: BorderRadius.circular(18),
                      onTap: () {
                        _ctrl.text = item.$1;
                        FocusScope.of(context).unfocus();
                        _search(item.$1);
                      },
                      child: Column(
                        children: [
                          Container(
                            width: 54,
                            height: 54,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [g.$2, g.$3]),
                              borderRadius: BorderRadius.circular(18),
                              boxShadow: [BoxShadow(color: g.$3.withValues(alpha: 0.26), blurRadius: 9, offset: const Offset(0, 4))],
                            ),
                            child: Icon(item.$2, color: AppColors.onAction, size: 26),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.$1,
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(fontSize: 10.5, height: 1.15, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showRecent = !_searched && _recent.isNotEmpty;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          widget.title,
          style: GoogleFonts.poppins(fontSize: 17, fontWeight: FontWeight.w800),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            TextField(
              key: const Key('place-search-field'),
              controller: _ctrl,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: _onChanged,
              onSubmitted: (_) {
                FocusScope.of(context).unfocus();
                _search();
              },
              decoration: InputDecoration(
                hintText: 'Search area, landmark or street...',
                filled: true,
                fillColor: AppColors.lightBg,
                prefixIcon: const Icon(
                  LucideIcons.search,
                  color: AppColors.primary,
                ),
                suffixIcon: _busy
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : IconButton(
                        key: const Key('place-search-go'),
                        icon: const Icon(
                          LucideIcons.arrowRight,
                          color: AppColors.primary,
                        ),
                        onPressed: _search,
                      ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _error!,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: const PassColor(0xFFC2343C, 0xFFDF868B),
                    ),
                  ),
                ),
              ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(top: 8),
                children: [
                  if (widget.allowCurrentLocation && !_searched)
                    ListTile(
                      key: const Key('place-use-current'),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      leading: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: const PassColor(0xFFE6F0FC, 0xFF1C2938),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: _locating
                            ? const Padding(
                                padding: EdgeInsets.all(10),
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(
                                LucideIcons.locateFixed,
                                size: 20,
                                color: PassColor(0xFF2A66B8, 0xFF82ABE3),
                              ),
                      ),
                      title: Text(
                        'Use my location',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onTap: _locating ? null : _useCurrent,
                    ),
                  if (!_searched && !_busy && _ctrl.text.trim().length < 2) _nearbyGrid(),
                  if (showRecent) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 8, 4, 2),
                      child: Text(
                        'Recent Searches',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                    for (final p in _recent)
                      _tile(p, icon: LucideIcons.history),
                  ],
                  if (_searched && _results.isEmpty && _error == null)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'No place found. Try another name.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  for (final p in _results) _tile(p),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
