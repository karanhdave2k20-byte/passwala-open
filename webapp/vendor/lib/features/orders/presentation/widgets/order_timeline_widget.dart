import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../data/models/vendor_order.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Visual timeline of order lifecycle progression.
class OrderTimelineWidget extends StatelessWidget {
  final OrderStatus currentStatus;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const OrderTimelineWidget({
    super.key,
    required this.currentStatus,
    required this.createdAt,
    this.updatedAt,
  });

  @override
  Widget build(BuildContext context) {
    if (currentStatus == OrderStatus.cancelled) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const PassColor(0xFFFDEAEA, 0xFF391B1B),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const PassColor(0xFFF2C4C6, 0xFF573234)),
        ),
        child: Row(
          children: [
            const Icon(
              LucideIcons.circleX,
              color: PassColor(0xFFC2343C, 0xFFDF868B),
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'This order was cancelled.',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: const PassColor(0xFFC2343C, 0xFFDF868B),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final steps = [
      {'title': 'Order Placed', 'status': OrderStatus.newOrder},
      {'title': 'Accepted', 'status': OrderStatus.accepted},
      {'title': 'Preparing', 'status': OrderStatus.preparing},
      {'title': 'Ready for Handover', 'status': OrderStatus.ready},
      {'title': 'Completed', 'status': OrderStatus.completed},
    ];

    final currentIndex = steps.indexWhere((s) => s['status'] == currentStatus);

    return Column(
      children: List.generate(steps.length, (index) {
        final step = steps[index];
        final isDone = currentIndex >= index;
        final isCurrent = currentIndex == index;
        final isLast = index == steps.length - 1;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              children: [
                Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDone
                        ? VendorColors.glow
                        : VendorColors.surfaceSubtle,
                    border: Border.all(
                      color: isDone
                          ? VendorColors.primaryOrange
                          : VendorColors.border,
                      width: 2,
                    ),
                  ),
                  child: isDone
                      ? const Icon(
                          Icons.check,
                          size: 12,
                          color: VendorColors.onPrimary,
                        )
                      : null,
                ),
                if (!isLast)
                  Container(
                    width: 2,
                    height: 28,
                    color: currentIndex > index
                        ? VendorColors.glow
                        : VendorColors.border,
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        step['title'] as String,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: isCurrent
                              ? FontWeight.w700
                              : (isDone ? FontWeight.w600 : FontWeight.w500),
                          color: isDone
                              ? VendorColors.primaryText
                              : VendorColors.secondaryText,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (isCurrent)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: VendorColors.lightOrange,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'Current',
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: VendorColors.primaryOrange,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      }),
    );
  }
}
