import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';

import '../../features/finance/data/models/vendor_transaction.dart';
import '../theme/vendor_colors.dart';

/// Last 7 days of money coming in, one bar per day, drawn from the vendor's
/// real earnings ledger (no new API, nothing made up). Days with no sales are
/// empty bars.
class SalesChart extends StatelessWidget {
  const SalesChart({super.key, required this.transactions, this.height = 170});

  final List<VendorTransaction> transactions;
  final double height;

  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  List<double> _perDay(DateTime today) {
    final totals = List<double>.filled(7, 0);
    for (final t in transactions) {
      if (t.status != TransactionStatus.completed || !t.type.isCredit) continue;
      final d = DateTime(t.timestamp.year, t.timestamp.month, t.timestamp.day);
      final ago = today.difference(d).inDays;
      if (ago >= 0 && ago < 7) totals[6 - ago] += t.amount;
    }
    return totals;
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final totals = _perDay(today);
    final top = totals.reduce((a, b) => a > b ? a : b);
    final maxY = top <= 0 ? 100.0 : top * 1.25;

    return SizedBox(
      height: height,
      child: BarChart(
        BarChartData(
          maxY: maxY,
          alignment: BarChartAlignment.spaceAround,
          gridData: FlGridData(
            drawVerticalLine: false,
            horizontalInterval: maxY / 4,
            getDrawingHorizontalLine: (_) =>
                FlLine(color: VendorColors.border, strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            leftTitles: const AxisTitles(),
            topTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                getTitlesWidget: (v, meta) {
                  final day = today.subtract(Duration(days: 6 - v.toInt()));
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      _days[day.weekday - 1],
                      style: GoogleFonts.poppins(
                        fontSize: 10.5,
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
                '₹${rod.toY.toStringAsFixed(0)}',
                GoogleFonts.poppins(
                  color: VendorColors.primaryText,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < 7; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: totals[i],
                    width: 18,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(6),
                    ),
                    color: i == 6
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
    );
  }
}
