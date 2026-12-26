import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/ride_models.dart';

/// "school", "hospital", "atm" ... : finds every such place around the user
/// from OpenStreetMap (Overpass). A name search cannot do this, because most
/// schools are not called "school".
class CategorySearch {
  CategorySearch._();

  /// Off in tests, so they never call the internet.
  static bool enabled = !_inTest;

  static bool get _inTest {
    try {
      return Platform.environment.containsKey('FLUTTER_TEST');
    } catch (_) {
      return false;
    }
  }

  static const _endpoints = [
    'https://overpass-api.de/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
  ];

  /// Each place type: the words people type for it, and the OpenStreetMap
  /// filters (any one may match). `name` types are found by their name instead.
  static const List<_Def> _defs = [
    _Def(['school', 'schools'], ['["amenity"="school"]']),
    _Def(['college'], ['["amenity"="college"]', '["amenity"="university"]']),
    _Def(['university'], ['["amenity"="university"]']),
    _Def(['coaching center', 'coaching', 'coaching class'], ['["amenity"="prep_school"]', '["name"~"[Cc]oaching|[Cc]lasses|[Aa]cademy|[Ii]nstitute"]["amenity"!~"^(school|college|university)\$"]']),
    _Def(['tuition classes', 'tuition', 'tuition class'], ['["name"~"[Tt]uition|[Cc]lasses"]']),
    _Def(['temple', 'mandir'], ['["amenity"="place_of_worship"]["religion"="hindu"]']),
    _Def(['mosque', 'masjid'], ['["amenity"="place_of_worship"]["religion"="muslim"]']),
    _Def(['church'], ['["amenity"="place_of_worship"]["religion"="christian"]']),
    _Def(['gurudwara'], ['["amenity"="place_of_worship"]["religion"="sikh"]']),
    _Def(['gym'], ['["leisure"="fitness_centre"]', '["amenity"="gym"]']),
    _Def(['fitness center', 'fitness'], ['["leisure"="fitness_centre"]', '["amenity"="gym"]']),
    _Def(['hospital'], ['["amenity"="hospital"]']),
    _Def(['clinic', 'doctor'], ['["amenity"="clinic"]', '["amenity"="doctors"]']),
    _Def(['medical store', 'medical', 'chemist'], ['["amenity"="pharmacy"]', '["shop"="chemist"]']),
    _Def(['pharmacy'], ['["amenity"="pharmacy"]', '["shop"="chemist"]']),
    _Def(['shopping mall', 'mall'], ['["shop"="mall"]']),
    _Def(['supermarket'], ['["shop"="supermarket"]']),
    _Def(['grocery store', 'grocery', 'kirana'], ['["shop"="convenience"]', '["shop"="grocery"]', '["shop"="supermarket"]']),
    _Def(['restaurant', 'food'], ['["amenity"="restaurant"]', '["amenity"="fast_food"]']),
    _Def(['cafe'], ['["amenity"="cafe"]']),
    _Def(['hotel'], ['["tourism"="hotel"]', '["tourism"="guest_house"]']),
    _Def(['cinema', 'theatre'], ['["amenity"="cinema"]', '["amenity"="theatre"]']),
    _Def(['bus station', 'bus stand'], ['["amenity"="bus_station"]']),
    _Def(['bus stop'], ['["highway"="bus_stop"]']),
    _Def(['railway station', 'station', 'railway'], ['["railway"="station"]']),
    _Def(['airport'], ['["aeroway"="aerodrome"]']),
    _Def(['metro station', 'metro'], ['["station"="subway"]', '["railway"="subway_entrance"]']),
    _Def(['petrol pump', 'petrol', 'pump', 'fuel'], ['["amenity"="fuel"]']),
    _Def(['ev charging station', 'ev charging', 'ev station', 'charging station'], ['["amenity"="charging_station"]']),
    _Def(['bank'], ['["amenity"="bank"]']),
    _Def(['atm'], ['["amenity"="atm"]']),
    _Def(['post office'], ['["amenity"="post_office"]']),
    _Def(['police station', 'police'], ['["amenity"="police"]']),
    _Def(['fire station'], ['["amenity"="fire_station"]']),
    _Def(['government office', 'govt office'], ['["office"="government"]', '["amenity"="townhall"]']),
    _Def(['court'], ['["amenity"="courthouse"]']),
    _Def(['park'], ['["leisure"="park"]']),
    _Def(['garden'], ['["leisure"="garden"]', '["leisure"="park"]']),
    _Def(['playground'], ['["leisure"="playground"]']),
    _Def(['stadium'], ['["leisure"="stadium"]']),
    _Def(['sports club', 'sports'], ['["leisure"="sports_centre"]', '["club"="sport"]']),
    _Def(['swimming pool', 'pool'], ['["leisure"="swimming_pool"]', '["sport"="swimming"]']),
    _Def(['library'], ['["amenity"="library"]']),
    _Def(['museum'], ['["tourism"="museum"]']),
    _Def(['tourist attraction', 'tourist place', 'attraction'], ['["tourism"~"^(attraction|viewpoint|zoo|theme_park)\$"]'], wide: true),
    _Def(['beach'], ['["natural"="beach"]'], wide: true),
    _Def(['wedding hall', 'party plot', 'banquet'], ['["amenity"="events_venue"]', '["name"~"[Ww]edding|[Pp]arty [Pp]lot|[Bb]anquet"]']),
    _Def(['community hall', 'hall'], ['["amenity"="community_centre"]']),
    _Def(['office'], ['["office"]']),
    _Def(['it company', 'software company', 'it park'], ['["office"="it"]', '["office"="company"]["name"~"[Tt]ech|[Ss]oft|[Ii]nfo|[Ss]ystem|[Dd]igital"]']),
    _Def(['factory'], ['["man_made"="works"]', '["building"="industrial"]["name"]']),
    _Def(['industrial area', 'gidc', 'industrial estate'], ['["landuse"="industrial"]'], wide: true, oneByName: true),
    _Def(['market', 'bazaar'], ['["amenity"="marketplace"]']),
    _Def(['salon', 'beauty parlour', 'parlour'], ['["shop"="hairdresser"]', '["shop"="beauty"]']),
    _Def(['spa'], ['["leisure"="spa"]', '["shop"="massage"]', '["amenity"="spa"]']),
    _Def(['laundry'], ['["shop"="laundry"]', '["shop"="dry_cleaning"]']),
    _Def(['automobile garage', 'garage'], ['["shop"="car_repair"]', '["craft"="car_repair"]']),
    _Def(['car service center', 'car service', 'service center'], ['["shop"="car_repair"]', '["shop"="car"]["service"]', '["amenity"="car_wash"]']),
    _Def(['parking'], ['["amenity"="parking"]']),
    _Def(['residential society', 'society'], ['["name"~"[Ss]ociety|[Rr]esidency|[Ee]nclave|[Tt]ownship"]["building"!~"."]', '["landuse"="residential"]["name"]'], oneByName: true),
    _Def(['apartment', 'flat', 'flats'], ['["building"="apartments"]["name"]', '["residential"="apartments"]["name"]'], oneByName: true),
    _Def(['township'], ['["name"~"[Tt]ownship|[Cc]ity\$"]["landuse"]', '["place"="suburb"]'], wide: true, oneByName: true),
    _Def(['village', 'gam'], ['["place"~"^(village|hamlet)\$"]'], wide: true, oneByName: true),
    _Def(['city center', 'city centre', 'downtown', 'city'], ['["place"~"^(city|town|suburb)\$"]'], wide: true, oneByName: true),
    _Def(['main road', 'road'], ['["highway"~"^(trunk|primary|secondary)\$"]'], oneByName: true),
    _Def(['highway'], ['["highway"~"^(trunk|primary)\$"]'], oneByName: true),
    _Def(['pol'], ['["name"~"(^| )[Pp]ol( |\$)"]'], oneByName: true),
    _Def(['chowk', 'circle', 'cross road', 'crossroad'], ['["name"~"[Cc]how?k|[Cc]ircle|[Cc]ross ?[Rr]oad"]'], oneByName: true),
    _Def(['bridge'], ['["bridge"="yes"]["highway"]["name"]'], oneByName: true),
    _Def(['dairy'], ['["shop"="dairy"]']),
    _Def(['bakery'], ['["shop"="bakery"]']),
    _Def(['toilet', 'toilets'], ['["amenity"="toilets"]']),
  ];

  static final Map<String, _Def> _byWord = {
    for (final d in _defs)
      for (final w in d.words) w: d,
  };

  /// The place type a typed text means ("Schools" -> school), or null.
  static String? categoryOf(String text) => _defOf(text)?.words.first;

  static _Def? _defOf(String text) {
    var q = text.trim().toLowerCase().replaceAll(RegExp(r'[-_/]'), ' ').replaceAll(RegExp(r'\s+'), ' ');
    q = q.replaceAll(RegExp(r'\s*(near me|nearby|near)\s*$'), '').replaceAll('centre', 'center').trim();
    if (_byWord.containsKey(q)) return _byWord[q];
    for (final cut in const ['s', 'es']) {
      if (q.endsWith(cut) && _byWord.containsKey(q.substring(0, q.length - cut.length))) {
        return _byWord[q.substring(0, q.length - cut.length)];
      }
    }
    return null;
  }

  static double _km(double lat1, double lng1, double lat2, double lng2) {
    const r = 6371.0;
    double rad(double d) => d * math.pi / 180;
    final a = math.pow(math.sin(rad(lat2 - lat1) / 2), 2) +
        math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(rad(lng2 - lng1) / 2), 2);
    return 2 * r * math.asin(math.sqrt(a));
  }

  /// Nearest places of the type in [text] around the point, or null when
  /// [text] is not a known type or the service could not be reached.
  static Future<List<Place>?> near(String text, double lat, double lng) async {
    if (!enabled) return null;
    final def = _defOf(text);
    if (def == null) return null;
    var best = <Place>[];
    for (final radius in def.wide ? const [10000, 35000] : const [5000, 15000]) {
      final parts = [for (final f in def.filters) 'nwr(around:$radius,$lat,$lng)$f["name"];'].join();
      final query = '[out:json][timeout:20];($parts);out center 300;';
      for (final url in _endpoints) {
        try {
          final res = await http
              .post(Uri.parse(url), body: {'data': query}, headers: kIsWeb ? null : {'User-Agent': 'PasswalaApp/1.0'})
              .timeout(const Duration(seconds: 18));
          if (res.statusCode != 200) continue;
          final elements = (jsonDecode(res.body)['elements'] as List? ?? const []).whereType<Map>();
          final list = <(double, Place)>[];
          final seen = <String>{};
          for (final e in elements) {
            final tags = Map<String, dynamic>.from(e['tags'] as Map? ?? const {});
            final name = '${tags['name'] ?? ''}'.trim();
            final pLat = (e['lat'] ?? e['center']?['lat']) as num?;
            final pLng = (e['lon'] ?? e['center']?['lon']) as num?;
            if (name.isEmpty || pLat == null || pLng == null) continue;
            final key = def.oneByName ? name.toLowerCase() : '${name.toLowerCase()}|${pLat.toStringAsFixed(3)}';
            if (!seen.add(key)) continue;
            final km = _km(lat, lng, pLat.toDouble(), pLng.toDouble());
            final where = [
              tags['addr:street'],
              tags['addr:suburb'] ?? tags['addr:neighbourhood'],
              tags['addr:city'],
            ].where((v) => v != null && '$v'.isNotEmpty).join(', ');
            final away = km < 1 ? '${(km * 1000).round()} m away' : '${km.toStringAsFixed(1)} km away';
            list.add((
              km,
              Place(
                name: name,
                address: where.isEmpty ? '$name, $away' : '$name, $where · $away',
                lat: pLat.toDouble(),
                lng: pLng.toDouble(),
              ),
            ));
          }
          list.sort((a, b) => a.$1.compareTo(b.$1));
          final found = [for (final x in list.take(40)) x.$2];
          if (found.length > best.length) best = found;
          break; // answered: go on to the wider radius only when few were found
        } catch (e) {
          debugPrint('Category search failed: $e');
        }
      }
    }
    return best;
  }

  /// Places whose NAME contains the typed text (a school or a society that
  /// the name search missed), within about 25 km. Only for 3+ letters.
  static Future<List<Place>> byName(String text, double lat, double lng) async {
    if (!enabled) return const [];
    final q = text.trim();
    if (q.length < 3 || q.length > 40) return const [];
    final safe = q.replaceAll(RegExp(r'[^A-Za-z0-9 ]'), '').trim();
    if (safe.length < 3) return const [];
    final query = '[out:json][timeout:20];nwr["name"~"$safe",i]["amenity"~"^(school|college|university|kindergarten|hospital|clinic|place_of_worship|restaurant|cafe|bank|pharmacy|library|cinema)\$"](around:25000,$lat,$lng);out center 60;';
    for (final url in _endpoints) {
      try {
        final res = await http
            .post(Uri.parse(url), body: {'data': query}, headers: kIsWeb ? null : {'User-Agent': 'PasswalaApp/1.0'})
            .timeout(const Duration(seconds: 18));
        if (res.statusCode != 200) continue;
        final out = <(double, Place)>[];
        for (final e in (jsonDecode(res.body)['elements'] as List? ?? const []).whereType<Map>()) {
          final tags = Map<String, dynamic>.from(e['tags'] as Map? ?? const {});
          final name = '${tags['name'] ?? ''}'.trim();
          final pLat = (e['lat'] ?? e['center']?['lat']) as num?;
          final pLng = (e['lon'] ?? e['center']?['lon']) as num?;
          if (name.isEmpty || pLat == null || pLng == null) continue;
          final km = _km(lat, lng, pLat.toDouble(), pLng.toDouble());
          final where = [tags['addr:street'], tags['addr:suburb'] ?? tags['addr:neighbourhood'], tags['addr:city']]
              .where((v) => v != null && '$v'.isNotEmpty)
              .join(', ');
          final away = km < 1 ? '${(km * 1000).round()} m away' : '${km.toStringAsFixed(1)} km away';
          out.add((km, Place(name: name, address: where.isEmpty ? '$name, $away' : '$name, $where · $away', lat: pLat.toDouble(), lng: pLng.toDouble())));
        }
        out.sort((a, b) => a.$1.compareTo(b.$1));
        return [for (final x in out.take(20)) x.$2];
      } catch (e) {
        debugPrint('Name search failed: $e');
      }
    }
    return const [];
  }
}

class _Def {
  const _Def(this.words, this.filters, {this.wide = false, this.oneByName = false});
  final List<String> words;
  final List<String> filters;

  /// Rare or large things (villages, beaches): look further away.
  final bool wide;

  /// Roads, pols and societies come in many pieces with one name: show each once.
  final bool oneByName;
}
