import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:passwala_vendor/core/theme/vendor_colors.dart';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:flutter/widgets.dart' as w show Text;
import 'package:passwala_vendor/core/i18n/app_i18n.dart' show Tooltip;
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:google_maps_flutter/google_maps_flutter.dart' as gm;
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// One map for the whole app. It is OpenStreetMap, which needs no key and no
/// billing. Google Maps is kept in the code but is used only when the app is
/// built with --dart-define=GOOGLE_MAPS=true (needs a Google Cloud billing
/// account); then a small button lets the user switch between the two.
class PassMapConfig {
  PassMapConfig._();

  /// Build with --dart-define=GOOGLE_MAPS=true to allow Google Maps.
  static const _googleOn = String.fromEnvironment('GOOGLE_MAPS') == 'true';

  /// Google Maps can be used on this phone at all.
  static bool get canGoogle => !kIsWeb && _googleOn && _android;

  static bool useGoogle = canGoogle;

  static bool _loaded = false;
  static const _prefKey = 'passMapProvider';

  /// Reads the saved choice ("osm" or "google"). Called once by the first map.
  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final saved = (await SharedPreferences.getInstance()).getString(_prefKey);
      if (saved == 'osm') useGoogle = false;
      if (saved == 'google' && canGoogle) useGoogle = true;
    } catch (_) {}
  }

  static Future<void> choose({required bool google}) async {
    useGoogle = google && canGoogle;
    try {
      await (await SharedPreferences.getInstance()).setString(_prefKey, useGoogle ? 'google' : 'osm');
    } catch (_) {}
  }

  static bool get _android {
    try {
      return Platform.isAndroid;
    } catch (_) {
      return false;
    }
  }
}

enum PassMarkerKind { me, pickup, drop, vehicle }

class PassMarker {
  const PassMarker(this.point, this.kind);
  final LatLng point;
  final PassMarkerKind kind;
}

/// Moves the camera of a [PassMap].
class PassMapController {
  Future<void> Function(List<LatLng> points)? _fit;
  Future<void> Function(LatLng point, double zoom)? _move;

  /// Shows all [points] on the screen. [bottomPad] keeps them above a panel.
  Future<void> fit(List<LatLng> points) async => _fit?.call(points);
  Future<void> move(LatLng point, {double zoom = 15}) async =>
      _move?.call(point, zoom);
}

class PassMap extends StatefulWidget {
  const PassMap({
    super.key,
    required this.center,
    this.zoom = 14.5,
    this.markers = const [],
    this.route = const [],
    this.onTap,
    this.onLongPress,
    this.controller,
    this.interactive = true,
    this.padding = const EdgeInsets.fromLTRB(60, 190, 60, 330),
  });

  final LatLng center;
  final double zoom;
  final List<PassMarker> markers;

  /// A line drawn between points (dashed, orange).
  final List<LatLng> route;
  final void Function(LatLng point)? onTap;
  final void Function(LatLng point)? onLongPress;
  final PassMapController? controller;
  final bool interactive;

  /// Space kept free when fitting points: top card and bottom panel.
  final EdgeInsets padding;

  @override
  State<PassMap> createState() => _PassMapState();
}

class _PassMapState extends State<PassMap> {
  final fm.MapController _osm = fm.MapController();
  gm.GoogleMapController? _google;

  @override
  void initState() {
    super.initState();
    _attach();
    final before = PassMapConfig.useGoogle;
    PassMapConfig.load().then((_) {
      if (mounted && before != PassMapConfig.useGoogle) setState(() {});
    });
  }

  @override
  void didUpdateWidget(PassMap old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) _attach();
  }

  void _attach() {
    widget.controller
      ?.._fit = _fit
      .._move = _move;
  }

  @override
  void dispose() {
    widget.controller
      ?.._fit = null
      .._move = null;
    _osm.dispose();
    _google?.dispose();
    super.dispose();
  }

  gm.LatLng _g(LatLng p) => gm.LatLng(p.latitude, p.longitude);

  Future<void> _fit(List<LatLng> points) async {
    if (points.isEmpty) return;
    if (points.length == 1) return _move(points.first, 15);
    try {
      if (PassMapConfig.useGoogle) {
        final lats = points.map((p) => p.latitude);
        final lngs = points.map((p) => p.longitude);
        final b = gm.LatLngBounds(
          southwest: gm.LatLng(lats.reduce((a, b) => a < b ? a : b), lngs.reduce((a, b) => a < b ? a : b)),
          northeast: gm.LatLng(lats.reduce((a, b) => a > b ? a : b), lngs.reduce((a, b) => a > b ? a : b)),
        );
        await _google?.animateCamera(gm.CameraUpdate.newLatLngBounds(b, 80));
      } else {
        _osm.fitCamera(
          fm.CameraFit.bounds(
            bounds: fm.LatLngBounds.fromPoints(points),
            padding: widget.padding,
          ),
        );
      }
    } catch (_) {
      // The map is not drawn yet.
    }
  }

  Future<void> _move(LatLng p, double zoom) async {
    try {
      if (PassMapConfig.useGoogle) {
        await _google?.animateCamera(gm.CameraUpdate.newLatLngZoom(_g(p), zoom));
      } else {
        _osm.move(p, zoom);
      }
    } catch (_) {}
  }

  Future<void> _switchMap() async {
    await PassMapConfig.choose(google: !PassMapConfig.useGoogle);
    _google = null;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final map = PassMapConfig.useGoogle ? _googleMap() : _osmMap();
    if (!PassMapConfig.canGoogle) return map;
    return Stack(
      fit: StackFit.expand,
      children: [
        map,
        Positioned(
          top: 8,
          right: 8,
          child: Tooltip(
            message: PassMapConfig.useGoogle
                ? 'Map blank? Switch to the basic map'
                : 'Switch to Google Maps',
            child: Material(
              color: VendorColors.cardBg,
              elevation: 3,
              shape: const StadiumBorder(),
              child: InkWell(
                key: const Key('map-switch'),
                customBorder: const StadiumBorder(),
                onTap: _switchMap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.layers_rounded, size: 16, color: VendorColors.primaryOrange),
                      const SizedBox(width: 4),
                      w.Text(
                        PassMapConfig.useGoogle ? 'Map blank?' : 'Google map',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: VendorColors.primaryText),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // -------------------------------------------------------------- Google
  Widget _googleMap() {
    double hue(PassMarkerKind k) => switch (k) {
      PassMarkerKind.me => gm.BitmapDescriptor.hueAzure,
      PassMarkerKind.pickup => gm.BitmapDescriptor.hueGreen,
      PassMarkerKind.drop => gm.BitmapDescriptor.hueOrange,
      PassMarkerKind.vehicle => gm.BitmapDescriptor.hueRose,
    };
    return gm.GoogleMap(
      key: const Key('rider-google-map'),
      initialCameraPosition: gm.CameraPosition(target: _g(widget.center), zoom: widget.zoom),
      onMapCreated: (c) => _google = c,
      onTap: widget.onTap == null ? null : (p) => widget.onTap!(LatLng(p.latitude, p.longitude)),
      onLongPress: widget.onLongPress == null ? null : (p) => widget.onLongPress!(LatLng(p.latitude, p.longitude)),
      zoomControlsEnabled: false,
      myLocationButtonEnabled: false,
      mapToolbarEnabled: false,
      compassEnabled: false,
      rotateGesturesEnabled: widget.interactive,
      scrollGesturesEnabled: widget.interactive,
      zoomGesturesEnabled: widget.interactive,
      markers: {
        for (var i = 0; i < widget.markers.length; i++)
          gm.Marker(
            markerId: gm.MarkerId('m$i'),
            position: _g(widget.markers[i].point),
            icon: gm.BitmapDescriptor.defaultMarkerWithHue(hue(widget.markers[i].kind)),
          ),
      },
      polylines: {
        if (widget.route.length > 1)
          gm.Polyline(
            polylineId: const gm.PolylineId('route'),
            points: [for (final p in widget.route) _g(p)],
            width: 5,
            color: VendorColors.primaryOrange,
            patterns: [gm.PatternItem.dash(18), gm.PatternItem.gap(10)],
          ),
      },
    );
  }

  // ---------------------------------------------------------- OpenStreetMap
  Widget _osmMap() {
    Widget marker(PassMarkerKind k) => switch (k) {
      PassMarkerKind.drop => const Icon(LucideIcons.mapPin, color: VendorColors.primaryOrange, size: 44),
      PassMarkerKind.me => _dot(const PassColor(0xFF2A66B8, 0xFF82ABE3)),
      PassMarkerKind.pickup => _dot(const PassColor(0xFF0B7F56, 0xFF79ECC3)),
      PassMarkerKind.vehicle => _dot(VendorColors.primaryOrange, icon: LucideIcons.bike),
    };
    return fm.FlutterMap(
      key: const Key('rider-map'),
      mapController: _osm,
      options: fm.MapOptions(
        backgroundColor: const PassColor(0xFFFFFFFF, 0xFF18242A),
        initialCenter: widget.center,
        initialZoom: widget.zoom,
        minZoom: 3,
        maxZoom: 19,
        onTap: widget.onTap == null ? null : (_, p) => widget.onTap!(p),
        onLongPress: widget.onLongPress == null ? null : (_, p) => widget.onLongPress!(p),
        interactionOptions: fm.InteractionOptions(
          flags: widget.interactive ? fm.InteractiveFlag.all : fm.InteractiveFlag.none,
        ),
      ),
      children: [
        fm.TileLayer(
          tileBuilder: PassTheme.dark ? fm.darkModeTileBuilder : null,
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          maxNativeZoom: 19,
          retinaMode: fm.RetinaMode.isHighDensity(context),
          evictErrorTileStrategy: fm.EvictErrorTileStrategy.notVisibleRespectMargin,
          userAgentPackageName: 'com.passwala.passwala_vendor',
        ),
        if (widget.route.length > 1)
          fm.PolylineLayer(
            polylines: [
              fm.Polyline(
                points: widget.route,
                strokeWidth: 5,
                color: VendorColors.primaryOrange,
                pattern: fm.StrokePattern.dashed(segments: const [10, 8]),
              ),
            ],
          ),
        fm.MarkerLayer(
          markers: [
            for (final m in widget.markers)
              fm.Marker(
                point: m.point,
                width: m.kind == PassMarkerKind.drop ? 48 : 40,
                height: m.kind == PassMarkerKind.drop ? 48 : 40,
                alignment: m.kind == PassMarkerKind.drop ? Alignment.topCenter : Alignment.center,
                child: marker(m.kind),
              ),
          ],
        ),
        const Align(
          alignment: Alignment.topLeft,
          child: Padding(
            padding: EdgeInsets.fromLTRB(6, 4, 0, 0),
            child: w.Text(
              '© OpenStreetMap',
              style: TextStyle(fontSize: 9, color: VendorColors.secondaryText),
            ),
          ),
        ),
      ],
    );
  }

  Widget _dot(Color c, {IconData? icon}) => Center(
    child: Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: c,
        shape: BoxShape.circle,
        border: Border.all(color: VendorColors.cardBg, width: 3),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
      ),
      child: icon == null ? null : Icon(icon, color: VendorColors.primaryText, size: 14),
    ),
  );
}
