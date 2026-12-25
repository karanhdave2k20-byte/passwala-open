import 'package:passwala/theme/pass_theme.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:flutter/widgets.dart' as w show Text;
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:passwala/theme/pass_fonts.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../constants/app_colors.dart';

/// One shop pin on the radar map.
class RadarShop {
  const RadarShop({
    required this.id,
    required this.name,
    required this.point,
    this.distanceKm,
    this.isOpen,
  });

  final String id;
  final String name;
  final LatLng point;
  final double? distanceKm;
  final bool? isOpen;
}

/// "Shop radar": an OpenStreetMap (no Google billing) centred on the user,
/// the chosen distance drawn as a real circle on the ground (metres), a
/// rotating radar sweep, a pulsing "you" dot and a pin for every real shop
/// inside. Tapping a pin calls [onShopTap].
class NearRadarMap extends StatefulWidget {
  const NearRadarMap({
    super.key,
    required this.center,
    required this.shops,
    required this.onShopTap,
    this.radiusKm,
    this.interactive = false,
  });

  final LatLng center;

  /// null = any distance (the map fits all shops).
  final double? radiusKm;
  final List<RadarShop> shops;
  final ValueChanged<String> onShopTap;

  /// The card version is fixed (the page scrolls); the full-screen one pans.
  final bool interactive;

  @override
  State<NearRadarMap> createState() => _NearRadarMapState();
}

class _NearRadarMapState extends State<NearRadarMap>
    with TickerProviderStateMixin {
  final _map = fm.MapController();
  late final AnimationController _sweep = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  )..repeat(count: 5);
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat(count: 11);
  bool _ready = false;
  double _zoom = 14;

  @override
  void didUpdateWidget(NearRadarMap old) {
    super.didUpdateWidget(old);
    if (old.radiusKm != widget.radiusKm ||
        old.center != widget.center ||
        (widget.radiusKm == null && old.shops.length != widget.shops.length)) {
      _fit();
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    _pulse.dispose();
    _map.dispose();
    super.dispose();
  }

  /// Shows the whole circle (or every shop for "any distance").
  void _fit() {
    if (!_ready) return;
    final c = widget.center;
    final List<LatLng> points;
    final r = widget.radiusKm;
    if (r != null) {
      final dLat = r / 111.0;
      final dLng = r / (111.0 * math.max(math.cos(c.latitude * math.pi / 180), 0.01));
      points = [
        LatLng(c.latitude - dLat, c.longitude - dLng),
        LatLng(c.latitude + dLat, c.longitude + dLng),
      ];
    } else {
      points = [c, for (final s in widget.shops) s.point];
    }
    try {
      if (points.length < 2) {
        _map.move(c, 14.5);
      } else {
        _map.fitCamera(
          fm.CameraFit.bounds(
            bounds: fm.LatLngBounds.fromPoints(points),
            // Same top and bottom space, so the user stays in the exact middle
            // (the radar sweep is drawn around the middle).
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 80),
          ),
        );
      }
      setState(() => _zoom = _map.camera.zoom);
    } catch (_) {
      // Not laid out yet.
    }
  }

  /// Circle radius on screen, in pixels, at the current zoom.
  double get _radiusPx {
    final r = widget.radiusKm;
    if (r == null) return 0;
    final metersPerPx = 156543.03392 *
        math.cos(widget.center.latitude * math.pi / 180) /
        math.pow(2, _zoom);
    return r * 1000 / metersPerPx;
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.radiusKm;
    final nearest = widget.shops.isEmpty
        ? null
        : (List.of(widget.shops)
                ..sort((a, b) => (a.distanceKm ?? 1e9).compareTo(b.distanceKm ?? 1e9)))
              .first;
    return Stack(
      fit: StackFit.expand,
      children: [
        fm.FlutterMap(
          mapController: _map,
          options: fm.MapOptions(
        backgroundColor: const PassColor(0xFFFFFFFF, 0xFF18242A),
            initialCenter: widget.center,
            initialZoom: 14,
            minZoom: 4,
            maxZoom: 19,
            onMapReady: () {
              _ready = true;
              _fit();
            },
            onPositionChanged: (camera, _) {
              if ((camera.zoom - _zoom).abs() > 0.01 && mounted) {
                setState(() => _zoom = camera.zoom);
              }
            },
            interactionOptions: fm.InteractionOptions(
              flags: widget.interactive
                  ? fm.InteractiveFlag.all & ~fm.InteractiveFlag.rotate
                  : fm.InteractiveFlag.none,
            ),
          ),
          children: [
            fm.TileLayer(
              tileBuilder: PassTheme.dark ? fm.darkModeTileBuilder : null,
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              maxNativeZoom: 19,
              retinaMode: fm.RetinaMode.isHighDensity(context),
              userAgentPackageName: 'com.passwala.passwala',
            ),
            // A light warm wash so the map matches Passwala's orange theme.
            const _ColorWash(),
            if (r != null)
              fm.CircleLayer(
                circles: [
                  fm.CircleMarker(
                    point: widget.center,
                    radius: r * 1000,
                    useRadiusInMeter: true,
                    color: AppColors.primary.withValues(alpha: 0.10),
                    borderColor: AppColors.primary.withValues(alpha: 0.85),
                    borderStrokeWidth: 2.2,
                  ),
                  fm.CircleMarker(
                    point: widget.center,
                    radius: r * 500,
                    useRadiusInMeter: true,
                    color: Colors.transparent,
                    borderColor: AppColors.primary.withValues(alpha: 0.30),
                    borderStrokeWidth: 1.2,
                  ),
                ],
              ),
            fm.MarkerLayer(
              markers: [
                for (final s in widget.shops)
                  fm.Marker(
                    point: s.point,
                    width: s == nearest ? 280 : 40,
                    height: 52,
                    alignment: Alignment.topCenter,
                    child: GestureDetector(
                      key: Key('radar-shop-${s.id}'),
                      onTap: () => widget.onShopTap(s.id),
                      child: _ShopPin(shop: s, showName: s == nearest),
                    ),
                  ),
                fm.Marker(
                  point: widget.center,
                  width: 90,
                  height: 90,
                  child: _YouDot(pulse: _pulse),
                ),
              ],
            ),
          ],
        ),
        // Rotating radar sweep over the circle (card version: map is fixed
        // and centred on the user, so the sweep stays on the circle).
        if (r != null && !widget.interactive)
          IgnorePointer(
            child: Center(
              child: RotationTransition(
                turns: _sweep,
                child: SizedBox.square(
                  dimension: _radiusPx * 2,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: SweepGradient(
                        colors: [
                          PassColor(0x0017A9B4, 0x0017A9B4),
                          PassColor(0x0017A9B4, 0x0017A9B4),
                          PassColor(0x3317A9B4, 0x3317A9B4),
                          PassColor(0x6617A9B4, 0x6617A9B4),
                        ],
                        stops: [0, 0.72, 0.97, 1],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        const Positioned(
          left: 6,
          bottom: 2,
          child: w.Text(
            '© OpenStreetMap',
            style: TextStyle(fontSize: 8.5, color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }
}

class _ColorWash extends StatelessWidget {
  const _ColorWash();

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Container(color: AppColors.lightOrange.withValues(alpha: 0.28)),
  );
}

/// Pulsing blue "you are here" dot.
class _YouDot extends StatelessWidget {
  const _YouDot({required this.pulse});
  final Animation<double> pulse;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: pulse,
      builder: (_, _) {
        final t = pulse.value;
        return Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 24 + 60 * t,
              height: 24 + 60 * t,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF3F72BE).withValues(alpha: 0.28 * (1 - t)),
              ),
            ),
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF3F72BE),
                border: Border.all(color: AppColors.surface, width: 3.5),
                boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6)],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Orange shop pin; the nearest one also shows its name.
class _ShopPin extends StatelessWidget {
  const _ShopPin({required this.shop, required this.showName});
  final RadarShop shop;
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final closed = shop.isOpen == false;
    final color = closed ? AppColors.textMuted : AppColors.primary;
    final pin = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.surface, width: 2.5),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.45),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: const Icon(LucideIcons.store, size: 15, color: AppColors.textPrimary),
        ),
        CustomPaint(size: const Size(10, 7), painter: _Tip(color)),
      ],
    );
    if (!showName) return pin;
    // The marker box is 280 wide and centred on the shop: the pin sits in the
    // middle (140 - 16 = 124 px in), the name label to its right.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(width: 124),
        pin,
        Flexible(
          child: Container(
            margin: const EdgeInsets.only(left: 4, top: 6),
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(8),
              boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 6)],
            ),
            child: w.Text(
              shop.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Tip extends CustomPainter {
  _Tip(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Tip old) => old.color != color;
}
