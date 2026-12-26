import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

/// A driving route along real roads: the points to draw, the distance and the
/// time. From OSRM (OpenStreetMap data), no key needed.
class RoadRoute {
  const RoadRoute(this.points, this.km, this.minutes);
  final List<LatLng> points;
  final double km;
  final double minutes;
}

class RouteService {
  RouteService._();

  /// Tests switch this off so they never call the internet.
  static bool enabled = true;

  static final Map<String, RoadRoute> _cache = {};

  /// The road route between two points, or null when it cannot be found (the
  /// map then draws a straight line instead).
  static Future<RoadRoute?> between(LatLng a, LatLng b) async {
    if (!enabled) return null;
    final key =
        '${a.latitude.toStringAsFixed(4)},${a.longitude.toStringAsFixed(4)}>'
        '${b.latitude.toStringAsFixed(4)},${b.longitude.toStringAsFixed(4)}';
    final hit = _cache[key];
    if (hit != null) return hit;
    try {
      final uri = Uri.https(
        'router.project-osrm.org',
        '/route/v1/driving/${a.longitude},${a.latitude};${b.longitude},${b.latitude}',
        {'overview': 'full', 'geometries': 'geojson'},
      );
      final res = await http
          .get(uri, headers: kIsWeb ? null : {'User-Agent': 'PasswalaApp/1.0'})
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;
      final json = jsonDecode(res.body) as Map<String, dynamic>;
      final routes = json['routes'] as List? ?? const [];
      if (routes.isEmpty) return null;
      final r = routes.first as Map<String, dynamic>;
      final coords = (r['geometry']?['coordinates'] as List? ?? const []);
      final points = [
        for (final c in coords)
          if (c is List && c.length >= 2)
            LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()),
      ];
      if (points.length < 2) return null;
      final route = RoadRoute(
        points,
        ((r['distance'] as num?) ?? 0).toDouble() / 1000,
        ((r['duration'] as num?) ?? 0).toDouble() / 60,
      );
      if (_cache.length > 40) _cache.remove(_cache.keys.first);
      _cache[key] = route;
      return route;
    } catch (e) {
      debugPrint('Road route failed: $e');
      return null;
    }
  }
}
