import 'package:passwala/widgets/scene_art.dart';
import 'package:passwala/theme/pass_theme.dart';
import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:passwala/theme/pass_fonts.dart';
import 'package:latlong2/latlong.dart';

import '../constants/app_colors.dart';
import '../i18n/app_i18n.dart';
import '../models/ride_models.dart';
import '../services/api_service.dart';
import '../services/route_service.dart';
import '../services/rider_math.dart';
import '../services/location_service.dart';
import '../utils/format.dart';
import '../widgets/pass_map.dart';
import 'place_search_screen.dart';
import 'rider_trip_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Rider: book a bike, auto or car like Uber or Rapido. Pickup and drop are
/// chosen with the place search or by tapping the map. Prices come from the
/// server (the admin panel sets them), also the evening and night prices.
/// A ride can be booked for someone else too: their name and phone go to the
/// rider.
class RiderScreen extends StatefulWidget {
  const RiderScreen({super.key});

  @override
  State<RiderScreen> createState() => _RiderScreenState();
}

class _RiderScreenState extends State<RiderScreen> {
  static const _fallback = LatLng(23.0225, 72.5714); // Ahmedabad

  final PassMapController _map = PassMapController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _api = ApiService();

  Place? _pickup;
  LatLng? _me; // where the phone is now (blue dot)
  Place? _drop;
  RideQuotes? _quotes;
  List<LatLng> _road = const []; // the road route between pickup and drop
  RideVehicle _vehicle = RideVehicle.bike;
  bool _locating = true;
  bool _quoting = false;
  bool _booking = false;
  bool _forOther = false;
  String? _message;
  List<Place> _recent = const [];

  @override
  void initState() {
    super.initState();
    RecentPlaces.load().then((v) {
      if (mounted) setState(() => _recent = v);
    });
    _checkActive();
    _locate();
    _watchMe();
  }

  StreamSubscription<Position>? _posSub;
  bool _pickupIsMe = false; // the pickup is still "where I am"
  DateTime _lastFix = DateTime.fromMillisecondsSinceEpoch(0);

  /// Follows the phone's real position, so the blue dot and the pickup stay
  /// exactly where the person stands (not where the first rough fix was).
  void _watchMe() {
    try {
      _posSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.best, distanceFilter: 8),
      ).listen((pos) {
        if (!mounted || pos.accuracy > 80) return;
        final now = DateTime.now();
        if (now.difference(_lastFix).inMilliseconds < 1500) return;
        _lastFix = now;
        final me = LatLng(pos.latitude, pos.longitude);
        setState(() {
          _me = me;
          final p = _pickup;
          if (_pickupIsMe && p != null) {
            _pickup = Place(name: p.name, address: p.address, lat: me.latitude, lng: me.longitude);
          }
        });
      }, onError: (_) {});
    } catch (_) {}
  }

  @override
  void dispose() {
    _posSub?.cancel();
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  /// A ride already in progress opens its own screen.
  Future<void> _checkActive() async {
    final r = await _api.activeRide();
    if (!mounted || !r.ok || r.data['ride'] == null) return;
    final ride = Ride.fromJson(Map<String, dynamic>.from(r.data['ride'] as Map));
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => RiderTripScreen(ride: ride)),
    );
  }

  Future<void> _locate() async {
    setState(() {
      _locating = true;
      _message = null;
    });
    final res = await LocationService.instance.detect(save: false);
    if (!mounted) return;
    final loc = res.location;
    setState(() {
      _locating = false;
      if (res.ok && loc != null && loc.hasCoordinates) {
        _me = LatLng(loc.latitude!, loc.longitude!);
        _pickupIsMe = true;
        _pickup = Place(
          name: 'Current location',
          address: loc.fullText.isEmpty ? 'Current location' : loc.fullText,
          lat: loc.latitude!,
          lng: loc.longitude!,
        );
      } else if (_pickup == null) {
        _message = res.message;
      }
    });
    _frame();
    _requote();
  }

  void _frame() {
    final p = _pickup;
    final d = _drop;
    if (p != null && d != null) {
      _map.fit([LatLng(p.lat, p.lng), LatLng(d.lat, d.lng)]);
    } else if (p != null || d != null) {
      final x = p ?? d!;
      _map.move(LatLng(x.lat, x.lng));
    }
  }

  Future<void> _requote() async {
    final p = _pickup;
    final d = _drop;
    if (p == null || d == null) {
      setState(() {
        _quotes = null;
        _road = const [];
      });
      return;
    }
    setState(() {
      _quoting = true;
      _message = null;
    });
    // The road to drive (not a straight line), drawn as soon as it is found.
    RouteService.between(LatLng(p.lat, p.lng), LatLng(d.lat, d.lng)).then((route) {
      if (!mounted || _pickup != p || _drop != d) return;
      if (route != null) {
        setState(() => _road = route.points);
        _map.fit(route.points);
      }
    });
    final r = await _api.rideQuote(p.lat, p.lng, d.lat, d.lng);
    if (!mounted) return;
    setState(() {
      _quoting = false;
      if (r.ok) {
        _quotes = RideQuotes.fromJson(r.data);
      } else {
        _quotes = null;
        _message = r.status == 401 ? 'Please log in to book a ride.' : r.error;
      }
    });
  }

  Future<void> _searchPlace({required bool drop}) async {
    final p = await Navigator.of(context).push<Place>(
      MaterialPageRoute(
        builder: (_) => PlaceSearchScreen(
          title: drop ? 'Where to?' : 'Pickup location',
          near: _pickup ?? _drop,
          allowCurrentLocation: !drop,
        ),
      ),
    );
    if (p == null || !mounted) return;
    setState(() {
      if (!drop) _pickupIsMe = false;
      drop ? _drop = p : _pickup = p;
    });
    _frame();
    _requote();
  }

  Future<void> _tapMap(LatLng point, {required bool drop}) async {
    final fallback = Place(
      name: 'Pinned location',
      address: 'Pinned location',
      lat: point.latitude,
      lng: point.longitude,
    );
    setState(() {
      if (!drop) _pickupIsMe = false;
      drop ? _drop = fallback : _pickup = fallback;
    });
    _requote();
    final r = await _api.reversePlace(point.latitude, point.longitude);
    if (!mounted || !r.ok || r.data['place'] is! Map) return;
    final place = Place.fromJson(Map<String, dynamic>.from(r.data['place'] as Map));
    setState(() {
      final current = drop ? _drop : _pickup;
      if (current?.lat == point.latitude && current?.lng == point.longitude) {
        final named = Place(
          name: place.name,
          address: place.address,
          lat: point.latitude,
          lng: point.longitude,
        );
        if (drop) {
          _drop = named;
        } else {
          _pickup = named;
        }
      }
    });
  }

  String? get _formError {
    if (!_forOther) return null;
    if (_name.text.trim().length < 2) return 'Enter the name of the person who will ride.';
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(_phone.text.replaceAll(RegExp(r'\D'), ''))) {
      return 'Enter a valid 10 digit mobile number for the person who will ride.';
    }
    return null;
  }

  Future<void> _book() async {
    final p = _pickup;
    final d = _drop;
    if (p == null || d == null || _booking) return;
    final problem = _formError;
    if (problem != null) {
      setState(() => _message = problem);
      return;
    }
    setState(() {
      _booking = true;
      _message = null;
    });
    final r = await _api.bookRide({
      'vehicleType': _vehicle.id,
      'pickup': p.toRidePoint(),
      'drop': d.toRidePoint(),
      'forOther': _forOther,
      if (_forOther)
        'passenger': {
          'name': _name.text.trim(),
          'phone': _phone.text.replaceAll(RegExp(r'\D'), ''),
        },
    });
    if (!mounted) return;
    setState(() => _booking = false);
    if (!r.ok) {
      if (r.status == 409) {
        _checkActive();
      }
      setState(() => _message = r.status == 401 ? 'Please log in to book a ride.' : r.error);
      return;
    }
    RecentPlaces.add(d);
    final ride = Ride.fromJson(Map<String, dynamic>.from(r.data['ride'] as Map));
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => RiderTripScreen(ride: ride)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final start = _pickup != null
        ? LatLng(_pickup!.lat, _pickup!.lng)
        : (_drop != null ? LatLng(_drop!.lat, _drop!.lng) : _fallback);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          PassMap(
            center: start,
            controller: _map,
            markers: [
              if (_me != null) PassMarker(_me!, PassMarkerKind.me),
              if (_pickup != null)
                PassMarker(LatLng(_pickup!.lat, _pickup!.lng), PassMarkerKind.pickup),
              if (_drop != null)
                PassMarker(LatLng(_drop!.lat, _drop!.lng), PassMarkerKind.drop),
            ],
            route: _road.isNotEmpty
                ? _road
                : [
                    if (_pickup != null && _drop != null) ...[
                      LatLng(_pickup!.lat, _pickup!.lng),
                      LatLng(_drop!.lat, _drop!.lng),
                    ],
                  ],
            onTap: (point) => _tapMap(point, drop: true),
            onLongPress: (point) => _tapMap(point, drop: false),
          ),
          // Top card: pickup and drop.
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
              child: Column(
                children: [
                  Container(
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(18),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.08),
                                blurRadius: 16,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              _routeRow(
                                key: const Key('rider-pickup'),
                                dot: const _Dot(color: PassColor(0xFF0B7F56, 0xFF79ECC3), size: 12),
                                label: 'Pickup',
                                value: _locating && _pickup == null
                                    ? 'Finding your location...'
                                    : (_pickup?.address ?? 'Set pickup location'),
                                at: _pickup,
                                onTap: () => _searchPlace(drop: false),
                              ),
                              const Divider(height: 1, indent: 40, endIndent: 14),
                              _routeRow(
                                key: const Key('rider-drop'),
                                dot: Container(
                                  width: 12,
                                  height: 12,
                                  decoration: BoxDecoration(
                                    color: AppColors.glow,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                                label: 'Drop',
                                value: _drop?.address ?? 'Where to?',
                                bold: _drop == null,
                                at: _drop,
                                onTap: () => _searchPlace(drop: true),
                              ),
                            ],
                          ),
                        ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 12,
            bottom: _drop == null ? 250 : 360,
            child: FloatingActionButton.small(
              key: const Key('rider-locate'),
              heroTag: 'rider-locate',
              backgroundColor: AppColors.surface,
              foregroundColor: AppColors.primary,
              onPressed: _locating ? null : _locate,
              child: _locating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(LucideIcons.locateFixed),
            ),
          ),
          Align(alignment: Alignment.bottomCenter, child: _panel()),
        ],
      ),
    );
  }

  Widget _routeRow({
    required Key key,
    required Widget dot,
    required String label,
    required String value,
    required VoidCallback onTap,
    bool bold = false,
    Place? at,
  }) => InkWell(
    key: key,
    onTap: onTap,
    borderRadius: BorderRadius.circular(18),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          SizedBox(width: 18, child: Center(child: dot)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    height: 1.25,
                    fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          if (at != null)
            IconButton(
              key: Key(key.toString().contains('pickup') ? 'rider-map-pickup' : 'rider-map-drop'),
              tooltip: tr('Show in Google Maps'),
              visualDensity: VisualDensity.compact,
              icon: const Icon(LucideIcons.mapPin, size: 19, color: AppColors.textSecondary),
              onPressed: () => launchUrl(googleMapsPin(at.lat, at.lng), mode: LaunchMode.externalApplication),
            ),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(color: AppColors.lightOrange, shape: BoxShape.circle),
            child: const Icon(LucideIcons.search, size: 19, color: AppColors.primary),
          ),
        ],
      ),
    ),
  );

  Widget _panel() {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.62,
      ),
      padding: EdgeInsets.fromLTRB(16, 10, 16, 12 + MediaQuery.of(context).padding.bottom),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 22,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _message!,
                  key: const Key('rider-message'),
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: const PassColor(0xFFC2343C, 0xFFDF868B),
                  ),
                ),
              ),
            if (_drop == null) ..._whereTo() else ..._booking_(),
          ],
        ),
      ),
    );
  }

  List<Widget> _whereTo() => [
    Text(
      'Where to?',
      style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w800),
    ),
    const SizedBox(height: 4),
    Text(
      'Search a place, tap the map to set where to go, or press and hold to set pickup.',
      style: GoogleFonts.poppins(fontSize: 12, color: AppColors.textSecondary),
    ),
    const SizedBox(height: 10),
    Row(
      children: [
        for (final v in RideVehicle.values) ...[
          Expanded(
            child: InkWell(
              key: Key('rider-pick-${v.id}'),
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                setState(() => _vehicle = v);
                _searchPlace(drop: true);
              },
              child: Container(
                padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    _vehiclePhoto(v, double.infinity, 58),
                    const SizedBox(height: 6),
                    Text(v.label, style: GoogleFonts.poppins(fontSize: 12.5, fontWeight: FontWeight.w800)),
                  ],
                ),
              ),
            ),
          ),
          if (v != RideVehicle.values.last) const SizedBox(width: 8),
        ],
      ],
    ),
    const SizedBox(height: 8),
    for (final p in _recent.take(3))
      ListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        leading: const Icon(LucideIcons.history, color: AppColors.primary),
        title: Text(
          p.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.poppins(fontSize: 13.5, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          p.address,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textSecondary),
        ),
        onTap: () {
          setState(() => _drop = p);
          _frame();
          _requote();
        },
      ),
  ];

  InputDecoration _dec(String label, {String? prefix}) => InputDecoration(
    labelText: label,
    prefixText: prefix,
    isDense: true,
    filled: true,
    fillColor: AppColors.lightBg,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AppColors.border),
    ),
  );

  List<Widget> _booking_() {
    final q = _quotes;
    final selected = q?.of(_vehicle);
    return [
      if (q != null && q.surgeLabel != null)
        Container(
          key: const Key('rider-surge'),
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.lightOrange,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(LucideIcons.zap, size: 18, color: AppColors.primary),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${q.surgeLabel}: prices are x${q.surgeMultiplier} right now',
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      if (_quoting) const LinearProgressIndicator(minHeight: 2),
      for (final v in RideVehicle.values) _vehicleTile(v, q?.of(v), q?.distanceKm),
      const SizedBox(height: 4),
      SwitchListTile.adaptive(
        key: const Key('rider-for-other'),
        contentPadding: EdgeInsets.zero,
        dense: true,
        value: _forOther,
        onChanged: (v) => setState(() {
          _forOther = v;
          _message = null;
        }),
        title: Text(
          'Book for someone else',
          style: GoogleFonts.poppins(fontSize: 13.5, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          'Their name and number go to the rider.',
          style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textSecondary),
        ),
      ),
      if (_forOther) ...[
        TextField(
          key: const Key('rider-passenger-name'),
          controller: _name,
          textCapitalization: TextCapitalization.words,
          decoration: _dec('Name of the person who will ride'),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('rider-passenger-phone'),
          controller: _phone,
          keyboardType: TextInputType.phone,
          maxLength: 10,
          decoration: _dec('Mobile number', prefix: '+91 ').copyWith(counterText: ''),
        ),
        const SizedBox(height: 4),
        Text(
          'The pickup is where this person is waiting.',
          style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textSecondary),
        ),
      ],
      const SizedBox(height: 8),
      Text(
        'Pay the rider directly, in cash or by UPI.',
        style: GoogleFonts.poppins(fontSize: 11, color: AppColors.textSecondary),
      ),
      const SizedBox(height: 10),
      SizedBox(
        width: double.infinity,
        height: 54,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: selected == null
                  ? [AppColors.border, AppColors.border]
                  : const [
                      AppColors.primaryGradientStart,
                      AppColors.primaryGradientEnd,
                    ],
            ),
            borderRadius: BorderRadius.circular(28),
            boxShadow: selected == null
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              key: const Key('rider-book'),
              borderRadius: BorderRadius.circular(28),
              onTap: selected == null || _booking ? null : _book,
              child: Center(
                child: _booking
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: AppColors.textPrimary,
                        ),
                      )
                    : Text(
                        selected == null
                            ? 'Book ${_vehicle.label}'
                            : 'Book ${_vehicle.label} · ${Fmt.rupees(selected.fare)}',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
      TextButton(
        key: const Key('rider-clear'),
        onPressed: () => setState(() {
          _drop = null;
          _quotes = null;
          _message = null;
        }),
        child: Text(
          'Change drop',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
        ),
      ),
    ];
  }

  /// The picture of the vehicle (bike, auto or car).
  Widget _vehiclePhoto(RideVehicle v, double w, double h, {bool selected = false}) {
    final scene = switch (v) {
      RideVehicle.bike => Scene.bike,
      RideVehicle.auto => Scene.auto,
      RideVehicle.car => Scene.car,
    };
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: AppColors.lightOrange,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: selected ? AppColors.primary : Colors.transparent, width: 1.6),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12.5),
        child: SceneArt(scene),
      ),
    );
  }

  Widget _vehicleTile(RideVehicle v, RideQuote? quote, double? km) {
    final selected = v == _vehicle;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        key: Key('rider-vehicle-${v.id}'),
        borderRadius: BorderRadius.circular(18),
        onTap: () => setState(() => _vehicle = v),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: selected ? AppColors.lightOrange : AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Row(
            children: [
              _vehiclePhoto(v, 78, 58, selected: selected),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      v.label,
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      km == null ? v.tagline : '${v.tagline} · ${km.toStringAsFixed(1)} km',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              quote != null
                  ? Text(
                      Fmt.rupees(quote.fare),
                      key: Key('rider-fare-${v.id}'),
                      style: GoogleFonts.poppins(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: selected ? AppColors.primary : AppColors.textPrimary,
                      ),
                    )
                  : Container(
                      key: Key('rider-fare-${v.id}'),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.lightBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        // No drop yet: say what to do, not a bare dash.
                        km == null && !_quoting ? 'Add drop' : 'Finding fare…',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color, this.size = 22});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.surface, width: size > 14 ? 3 : 2),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
      ),
    ),
  );
}
