import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../api/vendor_api.dart';
import '../i18n/app_i18n.dart';
import '../theme/vendor_colors.dart';

/// Which bookings a [VendorTrendCard] counts.
enum TrendKind { orders, services, tickets }

/// "Last 14 days" bar chart of real bookings from GET /stats, plus a total.
/// Loads by itself; shows an honest empty state when nothing was booked.
class VendorTrendCard extends StatefulWidget {
  const VendorTrendCard({super.key, required this.kind, this.days = 14});

  final TrendKind kind;
  final int days;

  @override
  State<VendorTrendCard> createState() => _VendorTrendCardState();
}

class _VendorTrendCardState extends State<VendorTrendCard> {
  List<Map<String, dynamic>>? _daily;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await VendorApi.instance.stats(days: widget.days);
      if (!mounted) return;
      setState(() {
        _daily = [
          for (final d in (s['daily'] as List? ?? []))
            Map<String, dynamic>.from(d as Map),
        ];
      });
    } on VendorApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'no connection');
    }
  }

  String get _key => switch (widget.kind) {
    TrendKind.orders => 'orders',
    TrendKind.services => 'services',
    TrendKind.tickets => 'tickets',
  };

  String get _label => switch (widget.kind) {
    TrendKind.orders => 'Orders',
    TrendKind.services => 'Bookings',
    TrendKind.tickets => 'Tickets sold',
  };

  @override
  Widget build(BuildContext context) {
    final daily = _daily;
    final values = [
      for (final d in daily ?? const <Map<String, dynamic>>[])
        (d[_key] as num?)?.toDouble() ?? 0,
    ];
    final total = values.fold<double>(0, (a, b) => a + b);
    final top = values.isEmpty ? 0.0 : values.reduce((a, b) => a > b ? a : b);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      decoration: BoxDecoration(
        color: VendorColors.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: VendorColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.chartColumn, size: 17, color: VendorColors.primaryOrange),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$_label · last ${widget.days} days',
                  style: GoogleFonts.poppins(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
              ),
              if (daily != null)
                Text(
                  total.round().toString(),
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: VendorColors.primaryOrange,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (_error != null)
            Text(
              'Could not load: $_error',
              style: GoogleFonts.poppins(fontSize: 12, color: const PassColor(0xFFC2343C, 0xFFDF868B)),
            )
          else if (daily == null)
            // A still placeholder (no endless spinner while loading).
            SizedBox(
              height: 120,
              child: Center(
                child: Text(
                  'Loading…',
                  style: GoogleFonts.poppins(fontSize: 12, color: VendorColors.secondaryText),
                ),
              ),
            )
          else if (total == 0)
            SizedBox(
              height: 70,
              child: Center(
                child: Text(
                  'No ${_label.toLowerCase()} in the last ${widget.days} days yet.',
                  style: GoogleFonts.poppins(fontSize: 12, color: VendorColors.secondaryText),
                ),
              ),
            )
          else
            SizedBox(
              height: 130,
              child: BarChart(
                BarChartData(
                  maxY: top * 1.25,
                  alignment: BarChartAlignment.spaceBetween,
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    leftTitles: const AxisTitles(),
                    topTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 20,
                        getTitlesWidget: (v, _) {
                          final i = v.toInt();
                          // A date label every few days, and the last day.
                          if (i % 4 != 0 && i != values.length - 1) {
                            return const SizedBox.shrink();
                          }
                          final date = '${daily[i]['date']}';
                          return Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              date.length >= 10 ? date.substring(8, 10) : '',
                              style: GoogleFonts.poppins(
                                fontSize: 9.5,
                                color: VendorColors.secondaryText,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipItem: (group, _, rod, _) => BarTooltipItem(
                        '${daily[group.x]['date']}\n${rod.toY.round()} ${_label.toLowerCase()}',
                        GoogleFonts.poppins(color: VendorColors.primaryText, fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < values.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: values[i],
                            width: 9,
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                            color: i == values.length - 1
                                ? VendorColors.primaryOrange
                                : VendorColors.secondaryOrange,
                          ),
                        ],
                      ),
                  ],
                ),
                duration: const Duration(milliseconds: 600),
                curve: Curves.easeOutCubic,
              ),
            ),
        ],
      ),
    );
  }
}

/// Per event: tickets sold, revenue and seats left (GET /stats), with a
/// fill bar. Hidden when the organiser has no events.
class VendorEventSeatsCard extends StatefulWidget {
  const VendorEventSeatsCard({super.key});

  @override
  State<VendorEventSeatsCard> createState() => _VendorEventSeatsCardState();
}

class _VendorEventSeatsCardState extends State<VendorEventSeatsCard> {
  List<Map<String, dynamic>>? _events;

  @override
  void initState() {
    super.initState();
    VendorApi.instance.stats(days: 7).then((s) {
      if (!mounted) return;
      setState(() {
        _events = [
          for (final e in (s['events'] as List? ?? []))
            if ((e as Map)['status'] != 'cancelled') Map<String, dynamic>.from(e),
        ];
      });
    }).catchError((_) {
      if (mounted) setState(() => _events = const []);
    });
  }

  @override
  Widget build(BuildContext context) {
    final events = _events;
    if (events == null || events.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: VendorColors.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: VendorColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Seats by event',
            style: GoogleFonts.poppins(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          for (final e in events.take(6)) _row(e),
        ],
      ),
    );
  }

  Widget _row(Map<String, dynamic> e) {
    final sold = (e['ticketsSold'] as num?)?.toInt() ?? 0;
    final total = (e['totalSeats'] as num?)?.toInt();
    final left = (e['seatsLeft'] as num?)?.toInt();
    final fill = total == null || total == 0
        ? null
        : ((total - (left ?? total)) / total).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${e['title']}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                total == null ? '$sold sold · no seat limit' : '$sold sold · ${left ?? 0} left',
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: left == 0 ? const PassColor(0xFFC2343C, 0xFFDF868B) : VendorColors.secondaryText,
                ),
              ),
            ],
          ),
          if (fill != null) ...[
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: fill),
                duration: const Duration(milliseconds: 800),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => LinearProgressIndicator(
                  value: v,
                  minHeight: 7,
                  backgroundColor: VendorColors.lightOrange,
                  color: VendorColors.primaryOrange,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
