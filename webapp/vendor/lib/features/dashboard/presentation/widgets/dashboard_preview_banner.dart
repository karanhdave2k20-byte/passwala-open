import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';

import '../../../../core/api/vendor_api.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../../core/widgets/vendor_notice.dart';
import '../../../vendor_registration/data/models/vendor_registration_draft.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Note shown on dashboards until the business is approved.
class DashboardPreviewBanner extends StatelessWidget {
  final VendorVerificationStatus status;
  final VoidCallback? onBannerTap;

  const DashboardPreviewBanner({
    super.key,
    required this.status,
    this.onBannerTap,
  });

  @override
  Widget build(BuildContext context) {
    // The real state comes from the server (the profile flow at the start
    // submits it; an admin or the auto-approval opens the account). An
    // approved business sees no banner. Before: always shown, from a local
    // draft value that never changed.
    final profile = VendorApi.instance.profile;
    if (profile == null || profile.isApproved) return const SizedBox.shrink();
    final waiting = profile.isWaiting;
    final label = waiting ? 'Under review' : 'Profile pending';
    final color = waiting ? VendorColors.warning : status.color;
    final notice = VendorNotice(
      margin: const EdgeInsets.only(bottom: 16),
      icon: LucideIcons.shieldCheck,
      message: waiting
          ? 'Your business is being reviewed. You can take orders once it is approved.'
          : 'Finish your business profile to start taking orders.',
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ),
    );
    if (onBannerTap == null) return notice;
    return GestureDetector(onTap: onBannerTap, child: notice);
  }
}
