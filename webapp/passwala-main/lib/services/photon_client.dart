import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/ride_models.dart';

/// Place search straight from the phone (Photon, built on OpenStreetMap data),
/// used only when the Passwala server cannot answer. No key is needed.
class PhotonClient {
  PhotonClient._();

  /// Tests switch this off so they never call the internet.
  static bool enabled = true;

  /// Returns null when the service could not be reached (no internet, blocked),
  /// an empty list when it answered but found nothing.
  static Future<List<Place>?> search(String q, {double? lat, double? lng, double? aroundDeg}) async {
    if (!enabled) return null;
    try {
      final uri = Uri.https('photon.komoot.io', '/api/', {
        'q': q,
        'lang': 'en',
        'limit': aroundDeg != null ? '12' : '8',
        // India, or only the square around the user (about 50 km) so a name
        // that also exists in another state cannot push the local one out.
        'bbox': (aroundDeg != null && lat != null && lng != null)
            ? '${lng - aroundDeg},${lat - aroundDeg},${lng + aroundDeg},${lat + aroundDeg}'
            : '68.1,6.5,97.5,37.1',
        if (lat != null && lng != null) ...{
          'lat': '$lat',
          'lon': '$lng',
          'location_bias_scale': '0.8',
        },
      });
      final res = await http
          .get(uri, headers: kIsWeb ? null : {'User-Agent': 'PasswalaApp/1.0'})
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;
      final features = (jsonDecode(res.body)['features'] as List? ?? const []);
      final words = q.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
      final out = <Place>[];
      final seen = <String>{};
      for (final f in features.whereType<Map>()) {
        final p = Map<String, dynamic>.from(f['properties'] as Map? ?? const {});
        if (p['countrycode'] != 'IN') continue;
        final coords = (f['geometry']?['coordinates'] as List?) ?? const [];
        if (coords.length < 2) continue;
        final name = '${p['name'] ?? p['street'] ?? ''}'.trim();
        if (name.isEmpty) continue;
        final parts = <String>{
          name,
          if (p['housenumber'] != null && p['street'] != null)
            '${p['housenumber']} ${p['street']}'
          else if (p['street'] != null)
            '${p['street']}',
          // Taluka / tehsil / district names are dropped: they hid the city
          // (a Surat place showed as "Majura Taluka").
          for (final k in ['locality', 'city', 'county', 'state'])
            if (p[k] != null && !RegExp(r'(taluka|tehsil|tahsil|district|division|mandal)$', caseSensitive: false).hasMatch('${p[k]}'.trim()))
              '${p[k]}',
        }.toList();
        final address = parts.join(', ');
        final hay = address.toLowerCase();
        if (!words.every(hay.contains)) continue; // unrelated: drop
        final key = '${name.toLowerCase()}|${(coords[1] as num).toStringAsFixed(3)}';
        if (!seen.add(key)) continue;
        out.add(Place(
          name: name,
          address: '$address, India',
          lat: (coords[1] as num).toDouble(),
          lng: (coords[0] as num).toDouble(),
        ));
      }
      return out;
    } catch (e) {
      debugPrint('Photon search failed: $e');
      return null;
    }
  }
}
