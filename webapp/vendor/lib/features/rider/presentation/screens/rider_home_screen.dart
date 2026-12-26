import 'package:passwala_vendor/core/theme/pass_theme.dart';
import '../../../dashboard/presentation/widgets/vendor_bottom_navigation.dart';
import 'dart:async';

import '../../../../core/services/notifier.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:geolocator/geolocator.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/api/vendor_api.dart';
import '../../../../core/i18n/app_i18n.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../../core/services/route_service.dart';
import '../../../../core/widgets/motion.dart';
import '../../../../core/state/vendor_account.dart' show runOnServer;
import '../../../../core/widgets/pass_map.dart';
import '../../../../core/widgets/photo_picker.dart';
import '../../../../core/widgets/web_photo.dart';
import '../../../settings/presentation/screens/vendor_app_settings_screen.dart';
import 'rider_plans_screen.dart';
import 'rider_registration_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

String _rupees(num n) {
  final whole = n.round();
  final s = whole.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    final fromEnd = s.length - i;
    buf.write(s[i]);
    if (fromEnd > 1 &&
        (fromEnd == 4 || (fromEnd > 4 && (fromEnd - 3) % 2 == 0))) {
      buf.write(',');
    }
  }
  return '₹${whole < 0 ? '-' : ''}$buf';
}

/// The app of a rider account: ride requests on a map, accept, go to the
/// customer, start with their code, finish. Plus trips, earnings and account.
/// No shop, service, event, order, team or wallet screens.
class RiderHomeScreen extends StatefulWidget {
  const RiderHomeScreen({super.key});

  /// How often the screen asks the server for new requests.
  static Duration pollEvery = const Duration(seconds: 5);

  @override
  State<RiderHomeScreen> createState() => _RiderHomeScreenState();
}

class _RiderHomeScreenState extends State<RiderHomeScreen> {
  static const _fallback = LatLng(23.0225, 72.5714); // Ahmedabad

  final _api = VendorApi.instance;
  final _map = PassMapController();
  final _otp = TextEditingController();
  // The session can end while this page is opening: show an empty profile
  // instead of crashing.
  late VendorProfile _p =
      _api.profile ??
      const VendorProfile(
        id: '',
        phone: '',
        name: '',
        businessName: '',
        vendorType: 'rider',
      );

  int _tab = 0;
  bool _busy = false;
  Timer? _timer;
  Timer? _duesTimer;
  LatLng? _here;
  Map<String, dynamic> _stats = const {};
  Map<String, dynamic> _dues = const {}; // what the rider owes Passwala
  Map<String, dynamic> _plan = const {}; // {active, waiting} plan of the rider
  List<Map<String, dynamic>> _requests = const [];
  final _skipped = <String>{};
  Map<String, dynamic>? _active;
  String? _error;
  String? _fittedRide;
  List<LatLng> _road = const []; // pickup to drop along real roads
  Future<List<Map<String, dynamic>>>? _trips;

  @override
  void initState() {
    super.initState();
    _loadStats();
    _poll();
    _timer = Timer.periodic(RiderHomeScreen.pollEvery, (_) => _poll());
    // Evening reminder: look again every 15 minutes while the app is open.
    _duesTimer = Timer.periodic(
      const Duration(minutes: 15),
      (_) => _loadStats(),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _duesTimer?.cancel();
    _otp.dispose();
    super.dispose();
  }

  Future<void> _loadStats() async {
    try {
      final me = await _api.riderMe();
      if (mounted) {
        setState(() {
          _stats = Map<String, dynamic>.from(me['stats'] as Map? ?? {});
          _dues = Map<String, dynamic>.from(me['dues'] as Map? ?? {});
          _plan = Map<String, dynamic>.from(me['plan'] as Map? ?? {});
        });
        _remindIfDue();
      }
    } catch (_) {}
  }

  /// Why the phone's location is not available (shown to the rider), or null.
  String? _locNote;

  void _setLocNote(String? note) {
    if (mounted && note != _locNote) setState(() => _locNote = note);
  }

  Future<void> _locate() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        _setLocNote('Turn on location (GPS) to see rides near you.');
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied) {
        _setLocNote('Allow location for Passwala to see rides near you.');
        return;
      }
      if (perm == LocationPermission.deniedForever) {
        _setLocNote(
          'Location is blocked. Allow it in the phone Settings to see rides near you.',
        );
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      if (!mounted) return;
      final first = _here == null;
      setState(() {
        _here = LatLng(pos.latitude, pos.longitude);
        _locNote = null;
      });
      if (first) {
        _map.move(_here!, zoom: 14.5);
      }
    } catch (_) {
      // No GPS fix: requests still show, not sorted by distance.
      _setLocNote(
        'Could not find your location. Requests are not sorted by distance.',
      );
    }
  }

  /// Asks the server for the current ride and for new requests.
  Future<void> _poll() async {
    if (!mounted || _busy) return;
    try {
      final active = await _api.riderActive();
      if (!mounted) return;
      var requests = const <Map<String, dynamic>>[];
      if (active == null && _p.riderOnline) {
        await _locate();
        requests = await _api.riderRequests(
          lat: _here?.latitude,
          lng: _here?.longitude,
        );
      }
      if (!mounted) return;
      if (active != null && _fittedRide != '${active['id']}') {
        _fittedRide = '${active['id']}';
        _road = const [];
        final pk = Map<String, dynamic>.from(active['pickup'] as Map);
        final dr = Map<String, dynamic>.from(active['drop'] as Map);
        final rideId = _fittedRide;
        RouteService.between(
          LatLng((pk['lat'] as num).toDouble(), (pk['lng'] as num).toDouble()),
          LatLng((dr['lat'] as num).toDouble(), (dr['lng'] as num).toDouble()),
        ).then((route) {
          if (!mounted || route == null || _fittedRide != rideId) return;
          setState(() => _road = route.points);
          _map.fit([?_here, ...route.points]);
        });
        _map.fit([
          ?_here,
          LatLng((pk['lat'] as num).toDouble(), (pk['lng'] as num).toDouble()),
          LatLng((dr['lat'] as num).toDouble(), (dr['lng'] as num).toDouble()),
        ]);
      } else if (active == null) {
        _fittedRide = null;
        _road = const [];
      }
      setState(() {
        _active = active;
        _requests = [
          for (final r in requests)
            if (!_skipped.contains(r['id'])) r,
        ];
        _error = null;
      });
    } on VendorApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {}
  }

  Future<void> _toggle(bool online) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (online) await _locate();
      final p = await _api.setRiderOnline(online);
      if (mounted) setState(() => _p = p);
    } on VendorApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    _poll();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    String? problem;
    try {
      await action();
    } on VendorApiException catch (e) {
      problem = e.message;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    await _poll();
    // The refresh clears old messages, so the problem is shown after it.
    if (mounted && problem != null) setState(() => _error = problem);
    _loadStats();
  }

  Future<void> _accept(Map<String, dynamic> r) =>
      _run(() async => _api.riderAccept('${r['id']}'));

  Future<void> _status(String status) {
    final id = '${_active!['id']}';
    final otp = _otp.text.trim();
    return _run(() async {
      await _api.riderRideStatus(
        id,
        status,
        otp: status == 'started' ? otp : null,
      );
      if (status == 'started') _otp.clear();
    });
  }

  Future<void> _giveBack() {
    final id = '${_active!['id']}';
    return _run(() => _api.riderLeaveRide(id));
  }

  Future<void> _navigate(Map point) async {
    final lat = point['lat'];
    final lng = point['lng'];
    await launchUrl(
      Uri.https('www.google.com', '/maps/dir/', {
        'api': '1',
        if (_here != null) 'origin': '${_here!.latitude},${_here!.longitude}',
        'destination': '$lat,$lng',
        'travelmode': _p.vehicleType == 'bike' ? 'two-wheeler' : 'driving',
      }),
      mode: LaunchMode.externalApplication,
    );
  }

  Future<void> _call(String? phone) async {
    if (phone == null || phone.isEmpty) return;
    await launchUrl(Uri(scheme: 'tel', path: phone));
  }

  String get _vehicleLabel => switch (_p.vehicleType) {
    'auto' => 'Auto',
    'car' => 'Car',
    _ => 'Bike',
  };

  IconData get _vehicleIcon => switch (_p.vehicleType) {
    'auto' => LucideIcons.car,
    'car' => LucideIcons.car,
    _ => LucideIcons.bike,
  };

  @override
  Widget build(BuildContext context) {
    final pages = [_home(), _tripsTab(), _account()];
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: pages[_tab],
      bottomNavigationBar: PassPillNav(
        index: _tab,
        onTap: (i) {
          setState(() => _tab = i);
          if (i == 1) _trips = _api.riderTrips();
          if (i == 1 || i == 2) _loadStats();
        },
        items: const [
          (LucideIcons.house, null, 'Home', Key('rider-tab-home')),
          (LucideIcons.route, null, 'Trips', Key('rider-tab-trips')),
          (LucideIcons.user, null, 'Account', Key('rider-tab-account')),
        ],
      ),
    );
  }

  // ------------------------------------------------------------------ home
  Widget _home() {
    final online = _p.riderOnline;
    final pickup = _active == null
        ? null
        : Map<String, dynamic>.from(_active!['pickup'] as Map);
    final drop = _active == null
        ? null
        : Map<String, dynamic>.from(_active!['drop'] as Map);
    final map = Stack(
      children: [
        PassMap(
          center: _here ?? _fallback,
          controller: _map,
          markers: [
            if (_here != null) PassMarker(_here!, PassMarkerKind.vehicle),
            if (pickup != null)
              PassMarker(
                LatLng(
                  (pickup['lat'] as num).toDouble(),
                  (pickup['lng'] as num).toDouble(),
                ),
                PassMarkerKind.pickup,
              ),
            if (drop != null)
              PassMarker(
                LatLng(
                  (drop['lat'] as num).toDouble(),
                  (drop['lng'] as num).toDouble(),
                ),
                PassMarkerKind.drop,
              ),
          ],
          route: _road.isNotEmpty
              ? _road
              : [
                  if (pickup != null && drop != null) ...[
                    LatLng(
                      (pickup['lat'] as num).toDouble(),
                      (pickup['lng'] as num).toDouble(),
                    ),
                    LatLng(
                      (drop['lat'] as num).toDouble(),
                      (drop['lng'] as num).toDouble(),
                    ),
                  ],
                ],
          padding: const EdgeInsets.fromLTRB(60, 40, 60, 360),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: FadeSlideIn(offset: 40, child: _bottomPanel(online)),
        ),
      ],
    );
    // Name, status and today's earnings sit in their own bar above the map,
    // so they never cover it.
    return Column(
      children: [
        Container(
          color: VendorColors.cardBg,
          child: SafeArea(bottom: false, child: _topBar(online)),
        ),
        Expanded(child: map),
      ],
    );
  }

  Widget _avatar(double radius) {
    final url = _p.photoUrl;
    final initial = _p.name.isEmpty
        ? 'R'
        : _p.name.characters.first.toUpperCase();
    return CircleAvatar(
      key: const Key('rider-avatar'),
      radius: radius,
      backgroundColor: VendorColors.glow,
      foregroundImage: (url == null || url.isEmpty) ? null : NetworkImage(webPhotoUrl(url)),
      child: Text(
        initial,
        style: GoogleFonts.poppins(
          color: VendorColors.onPrimary,
          fontWeight: FontWeight.w800,
          fontSize: radius * 0.9,
        ),
      ),
    );
  }

  Future<void> _changePhoto() async {
    final path = await pickVendorPhoto(context, title: 'Your photo');
    if (path == null || !mounted) return;
    await runOnServer(context, () async {
      final url = await _api.uploadPhoto(path);
      final p = await _api.updateProfile({'photoUrl': url});
      if (mounted) setState(() => _p = p);
    });
  }

  Widget _topBar(bool online) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: VendorColors.cardBg,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          _avatar(20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: online
                            ? const Color(0xFF2A855D)
                            : VendorColors.tertiaryText,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        '${online ? 'Online' : 'Offline'} · $_vehicleLabel ${_p.vehicleNumber ?? ''}',
                        key: const Key('rider-status'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          color: VendorColors.secondaryText,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: VendorColors.lightOrange,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _rupees((_stats['todayEarnings'] as num?) ?? 0),
                  key: const Key('rider-today'),
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: VendorColors.primaryOrange,
                  ),
                ),
                Text(
                  'Today',
                  style: GoogleFonts.poppins(
                    fontSize: 9.5,
                    color: VendorColors.secondaryText,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _bottomPanel(bool online) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.62,
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: BoxDecoration(
        color: VendorColors.cardBg,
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
                  color: VendorColors.border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _error!,
                  key: const Key('rider-error'),
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: const PassColor(0xFFC2343C, 0xFFDF868B),
                  ),
                ),
              ),
            if (_locNote != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.location_off_rounded,
                      size: 16,
                      color: VendorColors.primaryOrange,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _locNote!,
                        key: const Key('rider-location-note'),
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: VendorColors.secondaryText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (_active == null) _planCard(),
            if (_active != null)
              ..._activeRide(_active!)
            else if (!online)
              ..._offline()
            else
              ..._online(),
          ],
        ),
      ),
    );
  }

  List<Widget> _offline() => [
    Text(
      'You are offline',
      style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w800),
    ),
    Text(
      'Go online to see ride requests near you.',
      style: GoogleFonts.poppins(
        fontSize: 12.5,
        color: VendorColors.secondaryText,
      ),
    ),
    const SizedBox(height: 14),
    _bigButton(
      'GO ONLINE',
      Icons.power_settings_new_rounded,
      () => _toggle(true),
      key: const Key('rider-go-online'),
    ),
  ];

  List<Widget> _online() => [
    Row(
      children: [
        const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            color: VendorColors.primaryOrange,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            _requests.isEmpty
                ? 'Looking for rides near you...'
                : '${_requests.length} ride request${_requests.length == 1 ? '' : 's'}',
            key: const Key('rider-looking'),
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        TextButton(
          key: const Key('rider-go-offline'),
          onPressed: _busy ? null : () => _toggle(false),
          child: Text(
            'Go offline',
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w700,
              color: const PassColor(0xFFC2343C, 0xFFDF868B),
            ),
          ),
        ),
      ],
    ),
    const SizedBox(height: 6),
    for (final r in _requests)
      FadeSlideIn(key: ValueKey('req-${r['id']}'), child: _requestCard(r)),
  ];

  Widget _requestCard(Map<String, dynamic> r) {
    final pickup = Map<String, dynamic>.from(r['pickup'] as Map);
    final drop = Map<String, dynamic>.from(r['drop'] as Map);
    final away = r['pickupDistanceKm'];
    return Container(
      key: Key('request-${r['id']}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: VendorColors.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: VendorColors.primaryOrange.withValues(alpha: 0.5),
          width: 1.4,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                _rupees((r['fare'] as num?) ?? 0),
                style: GoogleFonts.poppins(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: VendorColors.primaryOrange,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${(r['distanceKm'] as num?)?.toStringAsFixed(1) ?? ''} km trip${away == null ? '' : ' · $away km away'}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: VendorColors.secondaryText,
                  ),
                ),
              ),
            ],
          ),
          if (r['fareNote'] != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: VendorColors.lightOrange,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${r['fareNote']}',
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 8),
          _line(
            const PassColor(0xFF0B7F56, 0xFF79ECC3),
            '${pickup['address']}',
            circle: true,
          ),
          _line(VendorColors.primaryOrange, '${drop['address']}'),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  key: Key('skip-${r['id']}'),
                  onPressed: () => setState(() {
                    _skipped.add('${r['id']}');
                    _requests = [
                      for (final x in _requests)
                        if (x['id'] != r['id']) x,
                    ];
                  }),
                  style: OutlinedButton.styleFrom(
                    shape: const StadiumBorder(),
                    minimumSize: const Size(0, 46),
                  ),
                  child: Text('Skip'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: _bigButton(
                  'Accept',
                  Icons.check_rounded,
                  () => _accept(r),
                  key: Key('accept-${r['id']}'),
                  height: 46,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _line(Color c, String text, {bool circle = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            color: c,
            shape: circle ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: circle ? null : BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );

  /// The ride in progress: one big step at a time.
  List<Widget> _activeRide(Map<String, dynamic> r) {
    final status = '${r['status']}';
    final pickup = Map<String, dynamic>.from(r['pickup'] as Map);
    final drop = Map<String, dynamic>.from(r['drop'] as Map);
    final customer = Map<String, dynamic>.from(r['customer'] as Map? ?? {});
    final passenger = Map<String, dynamic>.from(r['passenger'] as Map? ?? {});
    final forOther = passenger['forOther'] == true;
    final riderName = forOther
        ? '${passenger['name']}'
        : '${customer['name'] ?? 'Customer'}';
    final riderPhone = forOther
        ? '${passenger['phone']}'
        : '${customer['phone'] ?? ''}';
    final title = switch (status) {
      'accepted' => 'Go to the pickup',
      'arrived' => 'Waiting for the customer',
      _ => 'Trip in progress',
    };
    return [
      Row(
        children: [
          Expanded(
            child: Text(
              title,
              key: const Key('rider-active-title'),
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Text(
            _rupees((r['fare'] as num?) ?? 0),
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: VendorColors.primaryOrange,
            ),
          ),
        ],
      ),
      Text(
        '${r['reference']} · ${(r['distanceKm'] as num?)?.toStringAsFixed(1)} km',
        style: GoogleFonts.poppins(
          fontSize: 12,
          color: VendorColors.secondaryText,
        ),
      ),
      const SizedBox(height: 10),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: VendorColors.surfaceSubtle,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    forOther
                        ? 'Rider: $riderName (booked by ${customer['name'] ?? 'customer'})'
                        : riderName,
                    key: const Key('rider-customer'),
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    riderPhone.isEmpty ? '' : '+91 $riderPhone',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: VendorColors.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
            if (riderPhone.isNotEmpty)
              IconButton.filled(
                key: const Key('rider-call'),
                onPressed: () => _call(riderPhone),
                icon: const Icon(LucideIcons.phone),
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xFF2A855D),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      _line(
        const PassColor(0xFF0B7F56, 0xFF79ECC3),
        '${pickup['address']}',
        circle: true,
      ),
      _line(VendorColors.primaryOrange, '${drop['address']}'),
      const SizedBox(height: 10),
      if (status == 'arrived') ...[
        TextField(
          key: const Key('rider-otp'),
          controller: _otp,
          keyboardType: TextInputType.number,
          maxLength: 4,
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: 8,
          ),
          decoration: InputDecoration(
            labelText: 'Customer\'s 4 digit code',
            counterText: '',
            filled: true,
            fillColor: VendorColors.surfaceSubtle,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 8),
      ],
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              key: const Key('rider-navigate'),
              onPressed: () => _navigate(status == 'started' ? drop : pickup),
              icon: const Icon(Icons.navigation_rounded, size: 18),
              label: Text(
                status == 'started' ? 'Navigate to drop' : 'Navigate',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              style: OutlinedButton.styleFrom(
                shape: const StadiumBorder(),
                minimumSize: const Size(0, 48),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: switch (status) {
              'accepted' => _bigButton(
                'I have arrived',
                LucideIcons.flag,
                () => _status('arrived'),
                key: const Key('rider-arrived'),
                height: 48,
              ),
              'arrived' => _bigButton(
                'Start trip',
                LucideIcons.play,
                () => _status('started'),
                key: const Key('rider-start'),
                height: 48,
              ),
              _ => _bigButton(
                'Complete · ${_rupees((r['fare'] as num?) ?? 0)}',
                Icons.check_circle_rounded,
                () => _status('completed'),
                key: const Key('rider-complete'),
                height: 48,
              ),
            },
          ),
        ],
      ),
      if (status == 'started')
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'Collect ${_rupees((r['fare'] as num?) ?? 0)} from the customer in cash or UPI.',
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: VendorColors.secondaryText,
            ),
          ),
        ),
      if (status == 'accepted' || status == 'arrived')
        Align(
          alignment: Alignment.center,
          child: TextButton(
            key: const Key('rider-give-back'),
            onPressed: _busy ? null : _giveBack,
            child: Text(
              'Cannot take this ride',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w700,
                color: const PassColor(0xFFC2343C, 0xFFDF868B),
              ),
            ),
          ),
        ),
    ];
  }

  Widget _bigButton(
    String label,
    IconData icon,
    VoidCallback onTap, {
    Key? key,
    double height = 54,
  }) {
    final button = Opacity(
      opacity: _busy ? 0.6 : 1,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          gradient: VendorColors.actionGradient,
          borderRadius: BorderRadius.circular(height / 2),
          boxShadow: [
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
            key: key,
            borderRadius: BorderRadius.circular(height / 2),
            onTap: _busy ? null : onTap,
            child: Center(
              child: _busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: VendorColors.onAction,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, color: VendorColors.onAction, size: 20),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: height > 50 ? 16 : 14.5,
                              fontWeight: FontWeight.w800,
                              color: VendorColors.onAction,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
    return Pressable(
      child: _busy ? button : AttentionPulse(scale: 1.02, child: button),
    );
  }

  // ----------------------------------------------------------------- trips
  Widget _tripsTab() {
    _trips ??= _api.riderTrips();
    return SafeArea(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _trips,
        builder: (context, snap) {
          final trips = snap.data ?? const <Map<String, dynamic>>[];
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Trips',
                style: GoogleFonts.poppins(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _stat(
                    'Today',
                    _rupees((_stats['todayEarnings'] as num?) ?? 0),
                    '${_stats['todayTrips'] ?? 0} trips',
                  ),
                  const SizedBox(width: 12),
                  _stat(
                    'Total',
                    _rupees((_stats['totalEarnings'] as num?) ?? 0),
                    '${_stats['totalTrips'] ?? 0} trips',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _info(
                Icons.star_rounded,
                _stats['rating'] == null
                    ? 'No ratings yet'
                    : '${_stats['rating']} ★ rating',
                _stats['rating'] == null
                    ? 'Customers rate you after each trip.'
                    : 'From ${_stats['ratingCount']} rating${_stats['ratingCount'] == 1 ? '' : 's'}.',
              ),
              const SizedBox(height: 12),
              FadeSlideIn(child: _planCard()),
              FadeSlideIn(child: _duesCard()),
              FadeSlideIn(index: 1, child: _daysCard()),
              const SizedBox(height: 16),
              if (snap.connectionState != ConnectionState.done)
                const Center(child: CircularProgressIndicator())
              else if (trips.isEmpty)
                Column(
                  children: [
                    const SizedBox(height: 20),
                    const Icon(
                      LucideIcons.route,
                      size: 56,
                      color: VendorColors.tertiaryText,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'No trips yet',
                      key: const Key('rider-no-trips'),
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Your trips will appear here.',
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        color: VendorColors.secondaryText,
                      ),
                    ),
                  ],
                )
              else
                for (final t in trips) _tripTile(t),
            ],
          );
        },
      ),
    );
  }

  /// Indian time now (the phone may be set to another zone).
  DateTime get _istNow =>
      DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));

  /// From 8 pm: what is owed is shown strongly in the app.
  bool get _dayEnding => _istNow.hour >= 20;

  /// One phone notification a day, from 8 pm, while something is owed.
  /// (Works while the app is open or in the background; a closed app needs
  /// server push, which is not set up.)
  Future<void> _remindIfDue() async {
    final owed = (_dues['owed'] as num?) ?? 0;
    if (_dues['ready'] != true || owed <= 0 || !_dayEnding) return;
    try {
      final now = _istNow;
      final day = '${now.year}-${now.month}-${now.day}';
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getString('duesRemindedOn') == day) return;
      await prefs.setString('duesRemindedOn', day);
      await Notifier.instance.show(
        'Pay Passwala ${_rupees(owed)}',
        "Passwala's share of today's rides is due. Please pay before the day ends.",
      );
    } catch (_) {}
  }

  /// Opens the UPI app with Passwala's UPI ID and the amount filled in.
  /// The admin marks it paid after seeing the money.
  Future<void> _payNow() async {
    final payTo = _dues['payTo'] is Map
        ? Map<String, dynamic>.from(_dues['payTo'] as Map)
        : null;
    final owed = (_dues['owed'] as num?) ?? 0;
    final msg = ScaffoldMessenger.of(context);
    if (payTo == null || owed <= 0) return;
    final upiId = '${payTo['upiId']}';
    final uri = Uri(
      scheme: 'upi',
      host: 'pay',
      queryParameters: {
        'pa': upiId,
        'pn': '${payTo['name'] ?? 'Passwala'}',
        'am': owed.toStringAsFixed(2),
        'cu': 'INR',
        'tn': 'Passwala share',
      },
    );
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!opened) {
      msg.showSnackBar(
        SnackBar(
          content: Text('No UPI app found. Pay ${_rupees(owed)} to $upiId.'),
        ),
      );
    } else {
      msg.showSnackBar(
        const SnackBar(
          content: Text('Passwala marks it paid after it sees your payment.'),
        ),
      );
    }
  }

  /// The rider's plan: what is running, what is waiting, or a way to choose one.
  Widget _planCard() {
    final active = _plan['active'] is Map
        ? Map<String, dynamic>.from(_plan['active'] as Map)
        : null;
    final waiting = _plan['waiting'] is Map
        ? Map<String, dynamic>.from(_plan['waiting'] as Map)
        : null;
    Map<String, dynamic> planOf(Map<String, dynamic>? m) => m?['plan'] is Map
        ? Map<String, dynamic>.from(m!['plan'] as Map)
        : <String, dynamic>{};
    String title;
    String sub;
    if (active != null) {
      final p = planOf(active);
      final until = DateTime.tryParse('${active['expires_at']}')?.toLocal();
      title = '${p['name'] ?? 'Plan'} is active';
      sub =
          'Passwala share ${p['commission_percent'] ?? 0}%'
          '${until == null ? '' : ' · until ${until.day}/${until.month}/${until.year}'}';
    } else if (waiting != null) {
      title = '${planOf(waiting)['name'] ?? 'Plan'} is waiting';
      sub = 'Passwala starts it after it sees your payment.';
    } else {
      title = 'Choose a plan';
      sub =
          'Daily, weekly and monthly plans lower the Passwala share on every ride.';
    }
    return GestureDetector(
      key: const Key('rider-plan-card'),
      onTap: () async {
        await Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const RiderPlansScreen()));
        _loadStats();
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: VendorColors.lightOrange,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            const Icon(LucideIcons.crown, color: VendorColors.primaryOrange),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    sub,
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      color: VendorColors.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              active == null && waiting == null ? 'See plans' : 'Details',
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: VendorColors.primaryOrange,
              ),
            ),
            const Icon(
              LucideIcons.chevronRight,
              color: VendorColors.primaryOrange,
            ),
          ],
        ),
      ),
    );
  }

  /// What the rider owes Passwala: its share of finished rides, paid at the end of the day.
  Widget _duesCard() {
    final owed = (_dues['owed'] as num?) ?? 0;
    final today = (_dues['today'] as num?) ?? 0;
    if (_dues['ready'] != true || (owed <= 0 && today <= 0)) {
      return const SizedBox.shrink();
    }
    final urgent = owed > 0 && _dayEnding;
    final canPay = owed > 0 && _dues['payTo'] is Map;
    return Container(
      key: const Key('rider-dues'),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: urgent ? VendorColors.lightOrange : VendorColors.lightOrange,
        borderRadius: BorderRadius.circular(18),
        border: urgent
            ? Border.all(color: VendorColors.primaryOrange, width: 1.4)
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.wallet, color: VendorColors.primaryOrange),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      owed > 0
                          ? 'Pay Passwala ${_rupees(owed)}'
                          : 'Nothing to pay Passwala',
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      urgent
                          ? 'The day is ending. Please pay now.'
                          : "Passwala's share of today's rides: ${_rupees(today)}. "
                                'Pay at the end of the day.',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: VendorColors.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (canPay) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('rider-pay-now'),
                onPressed: _payNow,
                style: FilledButton.styleFrom(
                  backgroundColor: VendorColors.action,
                ),
                icon: const Icon(LucideIcons.banknote),
                label: Text('Pay ${_rupees(owed)} by UPI'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// Last 7 days (Indian time): trips and money per day, and the week and month totals.
  Widget _daysCard() {
    final days = (_stats['days'] as List? ?? const [])
        .whereType<Map>()
        .map((d) => Map<String, dynamic>.from(d))
        .toList();
    if (days.isEmpty) return const SizedBox.shrink();
    final week = Map<String, dynamic>.from(
      (_stats['week'] as Map?) ?? const {},
    );
    final month = Map<String, dynamic>.from(
      (_stats['month'] as Map?) ?? const {},
    );
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    String label(String iso, int i) {
      if (i == 0) return 'Today';
      if (i == 1) return 'Yesterday';
      final p = iso.split('-');
      if (p.length != 3) return iso;
      return '${int.tryParse(p[2]) ?? p[2]} ${months[(int.tryParse(p[1]) ?? 1) - 1]}';
    }

    return Container(
      key: const Key('rider-days'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: VendorColors.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: VendorColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Last 7 days',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            'This week ${_rupees((week['earnings'] as num?) ?? 0)} · ${week['trips'] ?? 0} trips'
            '   This month ${_rupees((month['earnings'] as num?) ?? 0)} · ${month['trips'] ?? 0} trips',
            style: GoogleFonts.poppins(
              fontSize: 11.5,
              color: VendorColors.secondaryText,
            ),
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < days.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      label(days[i]['date']?.toString() ?? '', i),
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    '${days[i]['trips'] ?? 0} trips'
                    '${(days[i]['cancelled'] as num? ?? 0) > 0 ? ' · ${days[i]['cancelled']} cancelled' : ''}',
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      color: VendorColors.secondaryText,
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 72,
                    child: Text(
                      _rupees((days[i]['earnings'] as num?) ?? 0),
                      textAlign: TextAlign.right,
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: VendorColors.primaryOrange,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _tripTile(Map<String, dynamic> t) {
    final done = t['status'] == 'completed';
    final pickup = Map<String, dynamic>.from(t['pickup'] as Map);
    final drop = Map<String, dynamic>.from(t['drop'] as Map);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: VendorColors.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: VendorColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${'${pickup['address']}'.split(',').first} → ${'${drop['address']}'.split(',').first}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${t['reference']} · ${(t['distanceKm'] as num?)?.toStringAsFixed(1)} km',
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    color: VendorColors.secondaryText,
                  ),
                ),
              ],
            ),
          ),
          Text(
            done ? _rupees((t['fare'] as num?) ?? 0) : 'Cancelled',
            style: GoogleFonts.poppins(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: done
                  ? const PassColor(0xFF0B7F56, 0xFF79ECC3)
                  : const PassColor(0xFFC2343C, 0xFFDF868B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(String label, String value, String sub) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: VendorColors.lightOrange,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: VendorColors.secondaryText,
            ),
          ),
          Text(
            value,
            style: GoogleFonts.poppins(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: VendorColors.primaryOrange,
            ),
          ),
          Text(
            sub,
            style: GoogleFonts.poppins(
              fontSize: 11.5,
              color: VendorColors.secondaryText,
            ),
          ),
        ],
      ),
    ),
  );

  // --------------------------------------------------------------- account
  Future<void> _changeBank() async {
    final holder = TextEditingController(text: '${_p.bank?['holder'] ?? ''}');
    final account = TextEditingController();
    final confirm = TextEditingController();
    final ifsc = TextEditingController(text: '${_p.bank?['ifsc'] ?? ''}');
    final bankName = TextEditingController(
      text: '${_p.bank?['bankName'] ?? ''}',
    );
    final upi = TextEditingController(text: '${_p.bank?['upiId'] ?? ''}');
    final key = GlobalKey<FormState>();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: VendorColors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          18,
          20,
          20 + MediaQuery.of(ctx).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: key,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Bank details',
                  style: GoogleFonts.poppins(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'Type the full account number again. It is kept safe.',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: VendorColors.secondaryText,
                  ),
                ),
                const SizedBox(height: 14),
                BankFields(
                  holder: holder,
                  account: account,
                  confirm: confirm,
                  ifsc: ifsc,
                  bankName: bankName,
                  upi: upi,
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    key: const Key('bank-save'),
                    onPressed: () {
                      if (key.currentState!.validate()) {
                        Navigator.pop(ctx, true);
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      shape: const StadiumBorder(),
                    ),
                    child: Text('Save bank details'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final body = {
      'holderName': holder.text.trim(),
      'accountNumber': account.text.trim(),
      'ifsc': ifsc.text.trim().toUpperCase(),
      'bankName': bankName.text.trim(),
      'upiId': upi.text.trim(),
    };
    // The sheet is still sliding away: dispose a moment later.
    Future<void>.delayed(const Duration(milliseconds: 500), () {
      for (final c in [holder, account, confirm, ifsc, bankName, upi]) {
        c.dispose();
      }
    });
    if (saved != true || !mounted) return;
    try {
      final p = await _api.riderChangeBank(body);
      if (mounted) setState(() => _p = p);
    } on VendorApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Widget _info(IconData icon, String title, String subtitle) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: VendorColors.cardBg,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: VendorColors.border),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: VendorColors.primaryOrange),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (subtitle.isNotEmpty)
                Text(
                  subtitle,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: VendorColors.secondaryText,
                    height: 1.35,
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _account() => SafeArea(
    child: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Account',
          style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 16),
        Center(
          child: GestureDetector(
            key: const Key('rider-photo-change'),
            onTap: _changePhoto,
            child: Stack(
              children: [
                _avatar(48),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: VendorColors.cardBg,
                      shape: BoxShape.circle,
                      border: Border.all(color: VendorColors.primaryOrange),
                    ),
                    child: const Icon(
                      LucideIcons.camera,
                      size: 16,
                      color: VendorColors.primaryOrange,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Center(
          child: Text(
            (_p.photoUrl ?? '').isEmpty
                ? 'Add your photo. Customers see it when you accept their ride.'
                : 'Tap the photo to change it.',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 11.5,
              color: VendorColors.secondaryText,
            ),
          ),
        ),
        const SizedBox(height: 14),
        _info(LucideIcons.user, _p.name, '+91 ${_p.phone}'),
        _info(
          _vehicleIcon,
          '$_vehicleLabel · ${_p.vehicleNumber ?? ''}',
          'Driving licence ${_p.licenceNumber ?? ''}',
        ),
        _info(LucideIcons.mapPin, _p.city ?? '', _p.addressLine ?? ''),
        _info(
          LucideIcons.landmark,
          _p.bank == null
              ? 'No bank account'
              : 'Bank •••• ${_p.bank!['accountLast4']}',
          _p.bank == null
              ? 'Add your bank details to get paid.'
              : '${_p.bank!['holder']} · ${_p.bank!['ifsc']}',
        ),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('rider-bank-change'),
                onPressed: _changeBank,
                icon: const Icon(LucideIcons.pencil, size: 18),
                label: Text(
                  'Bank details',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                style: OutlinedButton.styleFrom(
                  shape: const StadiumBorder(),
                  minimumSize: const Size(0, 48),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('rider-plans'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const RiderPlansScreen()),
                ),
                icon: const Icon(LucideIcons.crown, size: 18),
                label: Text(
                  'Rider plans',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                style: OutlinedButton.styleFrom(
                  shape: const StadiumBorder(),
                  minimumSize: const Size(0, 48),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 52,
          child: FilledButton.icon(
            key: const Key('rider-settings'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const VendorAppSettingsScreen(),
              ),
            ),
            icon: const Icon(Icons.settings_rounded),
            label: Text(
              'Settings, language, log out',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    ),
  );
}
