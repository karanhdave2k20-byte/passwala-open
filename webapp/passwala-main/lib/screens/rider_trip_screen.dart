import 'package:passwala/theme/pass_theme.dart';
import 'dart:async';

import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:passwala/theme/pass_fonts.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../constants/app_colors.dart';
import '../i18n/app_i18n.dart';
import '../models/ride_models.dart';
import '../services/api_service.dart';
import '../services/route_service.dart';
import '../services/rider_math.dart';
import '../utils/format.dart';
import '../utils/pass_photo.dart';
import '../utils/quick_actions.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/pass_map.dart';
import 'rider_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../widgets/anim_kit.dart';

/// One ride, from "finding a rider" to "completed". The screen asks the
/// server every few seconds (there is no live rider position yet).
class RiderTripScreen extends StatefulWidget {
  const RiderTripScreen({super.key, required this.ride});
  final Ride ride;

  /// How often the screen asks the server.
  static Duration pollEvery = const Duration(seconds: 4);

  @override
  State<RiderTripScreen> createState() => _RiderTripScreenState();
}

class _RiderTripScreenState extends State<RiderTripScreen> {
  final _api = ApiService();
  late Ride _ride = widget.ride;
  Timer? _timer;
  final PassMapController _mapCtrl = PassMapController();
  bool _cancelling = false;
  bool _rating = false;
  String? _message;

  List<LatLng> _road = const [];

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(RiderTripScreen.pollEvery, (_) => _refresh());
    RouteService.between(
      LatLng(_ride.pickup.lat, _ride.pickup.lng),
      LatLng(_ride.drop.lat, _ride.drop.lng),
    ).then((route) {
      if (!mounted || route == null) return;
      setState(() => _road = route.points);
      _mapCtrl.fit(route.points);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _mapCtrl.fit([
        LatLng(_ride.pickup.lat, _ride.pickup.lng),
        LatLng(_ride.drop.lat, _ride.drop.lng),
      ]);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (!_ride.isActive) {
      _timer?.cancel();
      return;
    }
    final r = await _api.getRide(_ride.id);
    if (!mounted || !r.ok || r.data['ride'] == null) return;
    final before = _ride.status;
    setState(() {
      _ride = Ride.fromJson(Map<String, dynamic>.from(r.data['ride'] as Map));
    });
    if (!_ride.isActive) _timer?.cancel();
    // The rider finished the trip in the rider app: open the payment now.
    if (before != 'completed' && _ride.status == 'completed' && !_payPrompted) {
      _payPrompted = true;
      if ((_ride.rider?.upiId ?? '').isNotEmpty) _paySheet(_ride);
    }
  }

  bool _payPrompted = false;

  Future<void> _paySheet(Ride r) async {
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(LucideIcons.circleCheck, size: 44, color: PassColor(0xFF0B7F56, 0xFF79ECC3)),
            const SizedBox(height: 8),
            Text('Ride complete', style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w800)),
            Text(
              'Pay ${Fmt.rupees(r.fare)} to ${r.rider?.name ?? 'your rider'}',
              style: GoogleFonts.poppins(fontSize: 14, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                key: const Key('pay-paytm'),
                style: ElevatedButton.styleFrom(shape: const StadiumBorder(), backgroundColor: const PassColor(0xFF26777B, 0xFF26777B)),
                onPressed: () {
                  Navigator.pop(ctx);
                  _payUpi(r, paytm: true);
                },
                child: Text('Pay with Paytm', style: GoogleFonts.poppins(fontWeight: FontWeight.w800, color: AppColors.onAction)),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton(
                key: const Key('pay-other-upi'),
                style: OutlinedButton.styleFrom(shape: const StadiumBorder()),
                onPressed: () {
                  Navigator.pop(ctx);
                  _payUpi(r);
                },
                child: Text('Other UPI app (GPay, PhonePe...)', style: GoogleFonts.poppins(fontWeight: FontWeight.w700)),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('I will pay in cash', style: GoogleFonts.poppins(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _cancel() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Cancel this ride?',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w800),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Keep'),
          ),
          TextButton(
            key: const Key('trip-cancel-yes'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Cancel Booking'),
          ),
        ],
      ),
    );
    if (sure != true) return;
    setState(() {
      _cancelling = true;
      _message = null;
    });
    final r = await _api.cancelRide(_ride.id);
    if (!mounted) return;
    setState(() {
      _cancelling = false;
      if (r.ok) {
        _ride = Ride.fromJson(Map<String, dynamic>.from(r.data['ride'] as Map));
        _timer?.cancel();
      } else {
        _message = r.error;
      }
    });
  }

  Future<void> _rate(int stars) async {
    if (_rating) return;
    setState(() => _rating = true);
    final r = await _api.rateRide(_ride.id, stars);
    if (!mounted) return;
    setState(() {
      _rating = false;
      if (r.ok) {
        _ride = Ride.fromJson(Map<String, dynamic>.from(r.data['ride'] as Map));
      } else {
        _message = r.error;
      }
    });
  }

  /// Safety: call the emergency number, call the rider, or send the trip to a friend.
  void _safety() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Safety',
                style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              ListTile(
                key: const Key('safety-112'),
                leading: const Icon(Icons.local_police_rounded, color: PassColor(0xFFC2343C, 0xFFDF868B)),
                title: Text('Call 112 (emergency)'),
                subtitle: Text('Police, fire and ambulance'),
                onTap: () {
                  Navigator.pop(ctx);
                  _call('112');
                },
              ),
              ListTile(
                key: const Key('safety-share'),
                leading: const Icon(LucideIcons.share2, color: AppColors.primary),
                title: Text('Share trip with a friend'),
                subtitle: Text('Rider, vehicle number and route'),
                onTap: () {
                  Navigator.pop(ctx);
                  _share();
                },
              ),
              if (_ride.rider != null && _ride.rider!.phone.isNotEmpty)
                ListTile(
                  leading: const Icon(LucideIcons.phone, color: PassColor(0xFF0B7F56, 0xFF79ECC3)),
                  title: Text('Call the rider'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _call(_ride.rider!.phone);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _call(String phone) async {
    final ok = await launchUrl(Uri(scheme: 'tel', path: phone));
    if (!ok && mounted) setState(() => _message = 'Could not open the dialler.');
  }

  /// Opens the customer's UPI app with the rider's UPI id and the fare filled in.
  Future<void> _payUpi(Ride r, {bool paytm = false}) async {
    final upi = r.rider?.upiId ?? '';
    if (upi.isEmpty) return;
    Uri link(String scheme) => Uri(
      scheme: scheme,
      host: 'pay',
      queryParameters: {
        'pa': upi,
        'pn': r.rider!.name,
        'am': r.fare.toStringAsFixed(2),
        'cu': 'INR',
        'tn': 'Passwala ride ${r.reference}',
      },
    );
    var ok = false;
    if (paytm) {
      try {
        ok = await launchUrl(link('paytmmp'), mode: LaunchMode.externalApplication);
      } catch (_) {}
    }
    if (!ok) {
      try {
        ok = await launchUrl(link('upi'), mode: LaunchMode.externalApplication);
      } catch (_) {}
    }
    if (!ok && mounted) {
      setState(() => _message = 'No UPI app found. Pay ${Fmt.rupees(r.fare)} to $upi.');
    }
  }

  Future<void> _openMaps() async {
    await launchUrl(
      googleMapsDirections(
        fromLat: _ride.pickup.lat,
        fromLng: _ride.pickup.lng,
        toLat: _ride.drop.lat,
        toLng: _ride.drop.lng,
        travelMode: _ride.vehicle == RideVehicle.bike ? 'two-wheeler' : 'driving',
      ),
      mode: LaunchMode.externalApplication,
    );
  }

  /// A message the customer can send to the person who rides.
  void _share() {
    final r = _ride;
    final lines = <String>[
      '🛵 Passwala ride ${r.reference}',
      if (r.forOther && r.passengerName != null) 'For: ${r.passengerName}',
      'From: ${r.pickup.address}',
      'To: ${r.drop.address}',
      '${r.vehicle.label} · ${r.distanceKm.toStringAsFixed(1)} km · ${Fmt.rupees(r.fare)}',
      if (r.rider != null) ...[
        'Rider: ${r.rider!.name}${r.rider!.phone.isEmpty ? '' : ' (${r.rider!.phone})'}',
        if (r.rider!.vehicleNumber != null) 'Vehicle: ${r.rider!.vehicleNumber}',
      ],
      if (r.otp != null) 'Start code (tell the rider): ${r.otp}',
      'Pay the rider directly. Booked on the Passwala app.',
    ];
    QuickActions.share(lines.join('\n'));
  }

  String get _title => switch (_ride.status) {
    'requested' => 'Finding a rider...',
    'accepted' => 'Your rider is on the way',
    'arrived' => 'Your rider has arrived',
    'started' => 'Trip in progress',
    'completed' => 'Trip completed',
    _ => 'Ride cancelled',
  };

  @override
  Widget build(BuildContext context) {
    final r = _ride;
    final pickup = LatLng(r.pickup.lat, r.pickup.lng);
    final drop = LatLng(r.drop.lat, r.drop.lng);
    return Scaffold(
      backgroundColor: Colors.transparent,
      bottomNavigationBar: const AppBottomNav(current: AppTab.explore, followOrigin: true),
      body: Stack(
        children: [
          PassMap(
            center: LatLng(
              (pickup.latitude + drop.latitude) / 2,
              (pickup.longitude + drop.longitude) / 2,
            ),
            zoom: 12.5,
            controller: _mapCtrl,
            markers: [
              PassMarker(pickup, PassMarkerKind.pickup),
              PassMarker(drop, PassMarkerKind.drop),
            ],
            route: _road.isNotEmpty ? _road : [pickup, drop],
            padding: const EdgeInsets.fromLTRB(60, 120, 60, 380),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Material(
                color: AppColors.surface,
                shape: const CircleBorder(),
                elevation: 4,
                child: InkWell(
                  key: const Key('trip-back'),
                  customBorder: const CircleBorder(),
                  onTap: () => Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const RiderScreen()),
                    (route) => route.isFirst,
                  ),
                  child: const SizedBox(
                    width: 46,
                    height: 46,
                    child: Icon(LucideIcons.arrowLeft),
                  ),
                ),
              ),
            ),
          ),
          Align(alignment: Alignment.bottomCenter, child: _panel(r)),
        ],
      ),
    );
  }

  Widget _panel(Ride r) {
    final done = r.status == 'completed';
    final cancelled = r.status == 'cancelled';
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.64,
      ),
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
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
            if (r.status == 'requested')
              const Center(child: RadarPulse(size: 120)),
            const SizedBox(height: 12),
            Row(
              children: [
                if (r.status == 'requested')
                  const Padding(
                    padding: EdgeInsets.only(right: 12),
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 3),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Icon(
                      cancelled
                          ? LucideIcons.circleX
                          : (done
                                ? Icons.check_circle_rounded
                                : LucideIcons.bike),
                      color: cancelled
                          ? const PassColor(0xFFC2343C, 0xFFDF868B)
                          : (done ? const PassColor(0xFF0B7F56, 0xFF79ECC3) : AppColors.primary),
                    ),
                  ),
                Expanded(
                  child: Text(
                    _title,
                    key: const Key('trip-title'),
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  Fmt.rupees(r.fare),
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              r.status == 'requested'
                  ? 'Riders near you can see your request. This takes a few minutes at most.'
                  : '${r.vehicle.label} · ${r.distanceKm.toStringAsFixed(1)} km · ${r.reference}',
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  _message!,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: const PassColor(0xFFC2343C, 0xFFDF868B),
                  ),
                ),
              ),
            if (cancelled && r.cancelReason != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  r.cancelReason!,
                  style: GoogleFonts.poppins(fontSize: 12.5),
                ),
              ),
            const SizedBox(height: 12),
            if (r.rider != null && !cancelled) _riderCard(r),
            if (r.otp != null) _otpCard(r.otp!),
            _route(r),
            if (r.forOther && r.passengerName != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Riding: ${r.passengerName}${r.passengerPhone == null ? '' : ' · ${r.passengerPhone}'}',
                  key: const Key('trip-passenger'),
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            if (done)
              Container(
                margin: const EdgeInsets.only(top: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.lightOrange,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  'Pay ${Fmt.rupees(r.fare)} to your rider, in cash or by UPI.',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            if (done && r.rider?.upiId != null && r.rider!.upiId!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    key: const Key('trip-pay-upi'),
                    onPressed: () => _paySheet(r),
                    icon: const Icon(LucideIcons.indianRupee, size: 18),
                    label: Text('Pay ${Fmt.rupees(r.fare)} by UPI', style: GoogleFonts.poppins(fontWeight: FontWeight.w800)),
                    style: ElevatedButton.styleFrom(shape: const StadiumBorder()),
                  ),
                ),
              ),
            if (done) _ratingCard(r),
            const SizedBox(height: 12),
            if (r.isActive && r.status != 'requested')
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    key: const Key('trip-safety'),
                    onPressed: _safety,
                    icon: const Icon(LucideIcons.shield, size: 18, color: PassColor(0xFFC2343C, 0xFFDF868B)),
                    label: Text('Safety', style: GoogleFonts.poppins(fontWeight: FontWeight.w700)),
                    style: OutlinedButton.styleFrom(
                      shape: const StadiumBorder(),
                      minimumSize: const Size(0, 44),
                      side: const BorderSide(color: PassColor(0xFFF2C4C6, 0xFF573234)),
                      foregroundColor: const PassColor(0xFFC2343C, 0xFFDF868B),
                    ),
                  ),
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('trip-share'),
                    onPressed: _share,
                    icon: const Icon(LucideIcons.share2, size: 18),
                    label: Text(
                      r.forOther ? 'Share with rider' : 'Share trip',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: OutlinedButton.styleFrom(
                      shape: const StadiumBorder(),
                      minimumSize: const Size(0, 46),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('trip-maps'),
                    onPressed: _openMaps,
                    icon: const Icon(Icons.navigation_rounded, size: 18),
                    label: Text(
                      'Google Maps',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: OutlinedButton.styleFrom(
                      shape: const StadiumBorder(),
                      minimumSize: const Size(0, 46),
                    ),
                  ),
                ),
              ],
            ),
            if (['requested', 'accepted', 'arrived'].contains(r.status))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    key: const Key('trip-cancel'),
                    onPressed: _cancelling ? null : _cancel,
                    child: Text(
                      'Cancel Booking',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w700,
                        color: const PassColor(0xFFC2343C, 0xFFDF868B),
                      ),
                    ),
                  ),
                ),
              ),
            if (done || cancelled)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    key: const Key('trip-again'),
                    onPressed: () => Navigator.of(context).pushAndRemoveUntil(
                      MaterialPageRoute(builder: (_) => const RiderScreen()),
                      (route) => route.isFirst,
                    ),
                    style: ElevatedButton.styleFrom(shape: const StadiumBorder()),
                    child: Text(done ? 'Done' : 'Book again'),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _ratingCard(Ride r) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.lightBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Text(
            r.rating == null ? 'How was your ride?' : 'Thanks for rating!',
            key: const Key('trip-rate-title'),
            style: GoogleFonts.poppins(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  key: Key('star-$i'),
                  onPressed: r.rating != null || _rating ? null : () => _rate(i),
                  icon: Icon(
                    (r.rating ?? 0) >= i ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: AppColors.primary,
                    size: 34,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _riderCard(Ride r) {
    final rider = r.rider!;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.lightBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            key: const Key('rider-photo'),
            radius: 22,
            backgroundColor: AppColors.glow,
            foregroundImage: (rider.photoUrl ?? '').isEmpty ? null : NetworkImage(PassPhoto.sized(rider.photoUrl!, 480)),
            child: Text(
              rider.name.isEmpty ? 'R' : rider.name.characters.first.toUpperCase(),
              style: GoogleFonts.poppins(
                color: AppColors.onPrimary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  rider.name,
                  key: const Key('trip-rider-name'),
                  style: GoogleFonts.poppins(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${(rider.vehicleType ?? '').isEmpty ? '' : '${rider.vehicleType![0].toUpperCase()}${rider.vehicleType!.substring(1)} · '}${rider.vehicleNumber ?? ''}',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (rider.phone.isNotEmpty)
            IconButton.filled(
              key: const Key('trip-call'),
              onPressed: () => _call(rider.phone),
              icon: const Icon(LucideIcons.phone),
              style: IconButton.styleFrom(backgroundColor: const Color(0xFF2A855D)),
            ),
        ],
      ),
    );
  }

  Widget _otpCard(String otp) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: AppColors.lightOrange,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const PassColor(0xFFCDEBEC, 0xFF385152)),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            'Tell this code to the rider to start the trip',
            style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
        Text(
          otp,
          key: const Key('trip-otp'),
          style: GoogleFonts.poppins(
            fontSize: 26,
            fontWeight: FontWeight.w800,
            letterSpacing: 6,
            color: AppColors.primary,
          ),
        ),
      ],
    ),
  );

  Widget _route(Ride r) => Column(
    children: [
      _routeLine(const PassColor(0xFF0B7F56, 0xFF79ECC3), r.pickup.address, circle: true, at: r.pickup, keyName: 'pickup'),
      _routeLine(AppColors.primary, r.drop.address, at: r.drop, keyName: 'drop'),
    ],
  );

  Widget _routeLine(Color c, String text, {bool circle = false, Place? at, String keyName = ''}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: c,
            shape: circle ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: circle ? null : BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ),
        if (at != null)
          IconButton(
            key: Key('trip-map-$keyName'),
            tooltip: tr('Open in Google Maps'),
            visualDensity: VisualDensity.compact,
            icon: const Icon(LucideIcons.mapPin, size: 20, color: AppColors.primary),
            onPressed: () => launchUrl(googleMapsPin(at.lat, at.lng), mode: LaunchMode.externalApplication),
          ),
      ],
    ),
  );
}
