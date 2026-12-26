import 'package:passwala/theme/pass_theme.dart';
import '../widgets/depth3d.dart';
import '../widgets/motion.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/app_colors.dart';
import '../utils/quick_actions.dart';
import '../controllers/saved_items_controller.dart';
import 'service_booking_screen.dart';
import 'service_listing_screen.dart';
import 'service_review_screen.dart';
import 'shop_details_screen.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../widgets/web_frame.dart';

/// Passwala – Screen 26: Service Details Screen
///
/// Features:
/// 1. Large Provider Cover Section:
///    - Actual image or warm Apple-style vector placeholder
///    - Floating back button, local favourite toggle, share button, and report overflow menu
/// 2. Provider Basic Information:
///    - Provider name, category pill, verified badge, and verified ratings
///    - Live availability status pill
/// 3. Quick Action Buttons:
///    - Call Provider (enabled only when phone exists)
///    - Get Directions (enabled only when address exists)
///    - Share Provider
/// 4. About Provider Section:
///    - Genuine description or clean fallback
/// 5. Services Offered:
///    - Chips list of specific services or clean fallback
/// 6. Pricing Details:
///    - Starting price and price unit (only when supplied)
/// 7. Working Hours & Location:
///    - Available schedule & address (no fake map tiles)
/// 8. Customer Reviews Section:
///    - Reusable review cards or "No reviews available yet."
/// 9. Report Provider Bottom Sheet:
///    - Frontend reporting options with confirmation feedback
/// 10. Fixed Bottom Action Area:
///    - "Book Service" primary button with transparent pending-backend modal
/// 11. Responsive Desktop Wrapper (> 600px)
class ServiceDetailsScreen extends StatefulWidget {
  final ServiceProvider provider;
  final List<ShopReview>? reviews;
  final VoidCallback? onHomeTap;
  final VoidCallback? onExploreTap;
  final VoidCallback? onBookingsTap;
  final VoidCallback? onProfileTap;

  const ServiceDetailsScreen({
    super.key,
    required this.provider,
    this.reviews,
    this.onHomeTap,
    this.onExploreTap,
    this.onBookingsTap,
    this.onProfileTap,
  });

  @override
  State<ServiceDetailsScreen> createState() => _ServiceDetailsScreenState();
}

class _ServiceDetailsScreenState extends State<ServiceDetailsScreen> {
  late bool _isFavourite;

  @override
  void initState() {
    super.initState();
    _isFavourite =
        SavedItemsController.instance.isServiceSaved(widget.provider.id) ||
        widget.provider.isFavourite;
  }

  void _toggleFavourite() {
    SavedItemsController.instance.toggleService(widget.provider);
    setState(() {
      _isFavourite = SavedItemsController.instance.isServiceSaved(
        widget.provider.id,
      );
    });

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _isFavourite
              ? '${widget.provider.name} saved to favourites'
              : '${widget.provider.name} removed from favourites',
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: AppColors.onAction,
          ),
        ),
        backgroundColor: AppColors.action,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _handleShare() {
    final p = widget.provider;
    QuickActions.share(
      [
        p.name,
        p.serviceCategory,
        p.address,
        'Find it on the Passwala app.',
      ].whereType<String>().where((x) => x.trim().isNotEmpty).join('\n'),
    );
  }

  void _handleCall() {
    QuickActions.call(context, widget.provider.contactPhone);
  }

  void _handleDirections() {
    QuickActions.directions(
      context,
      latitude: widget.provider.latitude,
      longitude: widget.provider.longitude,
      address: widget.provider.address,
      name: widget.provider.name,
    );
  }

  void _showReportSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) =>
          _ReportProviderBottomSheet(providerName: widget.provider.name),
    );
  }

  void _handleBookService() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ServiceBookingScreen(
          provider: widget.provider,
          onHomeTap: widget.onHomeTap,
          onExploreTap: widget.onExploreTap,
          onBookingsTap: widget.onBookingsTap,
          onProfileTap: widget.onProfileTap,
        ),
      ),
    );
  }

  /// The website's page: details on the left, the main facts and the button
  /// on the right.
  Widget _site() => SiteDetails(
    left: [
      ClipRRect(borderRadius: BorderRadius.circular(24), child: _buildCoverSection()),
      const SizedBox(height: 20),
      _buildAboutSection(),
      const SizedBox(height: 16),
      _buildServicesSection(),
      const SizedBox(height: 16),
      _buildReviewsSection(),
      const SizedBox(height: 16),
    ],
    right: [
      _buildBasicInfoSection(),
      const SizedBox(height: 16),
      ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: _buildBottomActionArea(),
      ),
      const SizedBox(height: 16),
      _buildQuickActionButtons(),
      const SizedBox(height: 16),
      _buildPricingSection(),
      const SizedBox(height: 16),
      _buildWorkingHoursAndLocationSection(),
      const SizedBox(height: 16),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth > 600 && !isSite(context);

        Widget content = Scaffold(
          bottomNavigationBar: const AppBottomNav(current: AppTab.explore, followOrigin: true),
          backgroundColor: Colors.transparent,
          body: isSite(context) ? _site() : Stack(
            children: [
              // Scrollable Content
              Positioned.fill(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: 110),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Cover Section
                      _buildCoverSection(),

                      // 2. Provider Basic Information
                      _buildBasicInfoSection(),

                      const SizedBox(height: 16),

                      // 3. Quick Action Buttons
                      _buildQuickActionButtons(),

                      const SizedBox(height: 16),

                      // 4. About Provider Section
                      _buildAboutSection(),

                      const SizedBox(height: 16),

                      // 5. Services Offered
                      _buildServicesSection(),

                      const SizedBox(height: 16),

                      // 6. Pricing Details
                      _buildPricingSection(),

                      const SizedBox(height: 16),

                      // 7. Working Hours & Location
                      _buildWorkingHoursAndLocationSection(),

                      const SizedBox(height: 16),

                      // 8. Customer Reviews Section
                      _buildReviewsSection(),

                      const SizedBox(height: 32),
                    ],
                  ),
                ),
              ),

              // 10. Fixed Bottom Action Area
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: _buildBottomActionArea(),
              ),
            ],
          ),
        );

        if (isDesktop) {
          return Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 480),
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border.all(color: AppColors.border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 20,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: content,
            ),
          );
        }

        return content;
      },
    );
  }

  // ==========================================
  // 1. COVER SECTION
  // ==========================================

  Widget _buildCoverSection() {
    final hasImage =
        widget.provider.imageUrl != null &&
        widget.provider.imageUrl!.trim().isNotEmpty;

    return Stack(
      children: [
        // Cover Image or Warm Placeholder
        Container(
          width: double.infinity,
          height: 280,
          color: AppColors.lightBg,
          child: hasImage
              ? PassNetImage(
                  widget.provider.imageUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (ctx, err, st) => _buildCoverPlaceholder(),
                )
              : _buildCoverPlaceholder(),
        ),

        // Gradient overlay
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.background.withValues(alpha: 0.45),
                  AppColors.background.withValues(alpha: 0),
                  AppColors.background.withValues(alpha: 0.5),
                ],
                stops: const [0.0, 0.4, 1.0],
              ),
            ),
          ),
        ),

        // Floating Top Bar
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  const Spacer(),
                  HeartBurst(active: _isFavourite, child: _buildFloatingButton(
                    icon: _isFavourite
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    iconColor: _isFavourite
                        ? const PassColor(0xFFC2343C, 0xFFDF868B)
                        : AppColors.textPrimary,
                    onTap: _toggleFavourite,
                  )),
                  const SizedBox(width: 10),
                  _buildFloatingButton(
                    icon: LucideIcons.share2,
                    onTap: _handleShare,
                  ),
                  const SizedBox(width: 10),
                  _buildMoreMenuButton(),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCoverPlaceholder() {
    return Container(
      color: AppColors.lightOrange.withValues(alpha: 0.6),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: AppColors.surface,
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.3),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Center(
                child: Icon(
                  LucideIcons.hammer,
                  size: 36,
                  color: AppColors.primary,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              widget.provider.serviceCategory,
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFloatingButton({
    required IconData icon,
    Color iconColor = AppColors.textPrimary,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.surface.withValues(alpha: 0.92),
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.25),
              width: 1,
            ),
          ),
          child: Icon(icon, size: 20, color: iconColor),
        ),
      ),
    );
  }

  Widget _buildMoreMenuButton() {
    return PopupMenuButton<String>(
      onSelected: (val) {
        if (val == 'share') {
          _handleShare();
        } else if (val == 'report') {
          _showReportSheet();
        }
      },
      elevation: 6,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      offset: const Offset(0, 48),
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'share',
          child: Row(
            children: [
              const Icon(
                LucideIcons.share2,
                size: 18,
                color: AppColors.textPrimary,
              ),
              const SizedBox(width: 12),
              Text(
                'Share Provider',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'report',
          child: Row(
            children: [
              const Icon(
                LucideIcons.flag,
                size: 18,
                color: PassColor(0xFFC2343C, 0xFFDF868B),
              ),
              const SizedBox(width: 12),
              Text(
                'Report Provider',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: const PassColor(0xFFC2343C, 0xFFDF868B),
                ),
              ),
            ],
          ),
        ),
      ],
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: AppColors.surface.withValues(alpha: 0.92),
          shape: BoxShape.circle,
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.25),
            width: 1,
          ),
        ),
        child: const Icon(
          LucideIcons.ellipsisVertical,
          size: 20,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }

  // ==========================================
  // 2. BASIC INFO SECTION
  // ==========================================

  Widget _buildBasicInfoSection() {
    final hasRating = widget.provider.rating != null;
    final hasDistance =
        widget.provider.distance != null &&
        widget.provider.distance!.trim().isNotEmpty;
    final hasAvailability = widget.provider.isAvailable != null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        color: Colors.transparent,
        border: Border(bottom: BorderSide(color: AppColors.border, width: 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Category pill, Verified badge & Availability
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.lightOrange,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  widget.provider.serviceCategory,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),

              if (widget.provider.isVerified) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.lightOrange,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        LucideIcons.badgeCheck,
                        size: 14,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Verified Pro',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const Spacer(),

              if (hasAvailability)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: widget.provider.isAvailable!
                        ? const PassColor(0xFFE2F5EC, 0xFF21332B)
                        : const PassColor(0xFFFDEAEA, 0xFF391B1B),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: widget.provider.isAvailable!
                              ? const Color(0xFF2A855D)
                              : const Color(0xFFC94F55),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        widget.provider.isAvailable!
                            ? 'Available'
                            : 'Unavailable',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: widget.provider.isAvailable!
                              ? const PassColor(0xFF0A7480, 0xFF79E0EC)
                              : const PassColor(0xFFC2343C, 0xFFDF868B),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),

          const SizedBox(height: 12),

          // Provider Name
          Text(
            widget.provider.name,
            style: GoogleFonts.poppins(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
              height: 1.25,
            ),
          ),

          const SizedBox(height: 8),

          // Rating & Distance Row
          Row(
            children: [
              if (hasRating) ...[
                const Icon(
                  Icons.star_rounded,
                  size: 18,
                  color: Color(0xFFF2A516),
                ),
                const SizedBox(width: 4),
                Text(
                  widget.provider.rating!.toStringAsFixed(1),
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (widget.provider.reviewCount != null) ...[
                  const SizedBox(width: 4),
                  Text(
                    '(${widget.provider.reviewCount} verified reviews)',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
              if (hasRating && hasDistance) ...[
                const SizedBox(width: 10),
                const Text('•', style: TextStyle(color: AppColors.textMuted)),
                const SizedBox(width: 10),
              ],
              if (hasDistance) ...[
                const Icon(
                  LucideIcons.mapPin,
                  size: 14,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 4),
                Text(
                  widget.provider.distance!,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================
  // 3. QUICK ACTION BUTTONS
  // ==========================================

  Widget _buildQuickActionButtons() {
    final hasPhone =
        widget.provider.contactPhone != null &&
        widget.provider.contactPhone!.trim().isNotEmpty;
    final hasAddress =
        widget.provider.address != null &&
        widget.provider.address!.trim().isNotEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: _buildActionButton(
              icon: LucideIcons.phone,
              label: 'Call Pro',
              isEnabled: hasPhone,
              onTap: hasPhone ? _handleCall : null,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _buildActionButton(
              icon: Icons.directions_outlined,
              label: 'Directions',
              isEnabled: hasAddress,
              onTap: hasAddress ? _handleDirections : null,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _buildActionButton(
              icon: LucideIcons.share2,
              label: 'Share',
              isEnabled: true,
              onTap: _handleShare,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required String label,
    required bool isEnabled,
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isEnabled ? onTap : null,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: isEnabled ? AppColors.surface : AppColors.lightBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isEnabled
                  ? AppColors.border
                  : AppColors.border,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 20,
                color: isEnabled ? AppColors.primary : AppColors.textMuted,
              ),
              const SizedBox(height: 6),
              Text(
                label,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isEnabled
                      ? AppColors.textPrimary
                      : AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // 4. ABOUT PROVIDER SECTION
  // ==========================================

  Widget _buildAboutSection() {
    final hasDescription =
        widget.provider.description != null &&
        widget.provider.description!.trim().isNotEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  LucideIcons.user,
                  size: 18,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'About Provider',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              hasDescription
                  ? widget.provider.description!
                  : 'Provider description is not available yet.',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: hasDescription
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // 5. SERVICES OFFERED
  // ==========================================

  Widget _buildServicesSection() {
    final services = widget.provider.servicesOffered;
    final hasServices = services != null && services.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.build_circle_outlined,
                  size: 18,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Services Offered',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (hasServices)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: services.map((s) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.lightBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.check_circle_rounded,
                          size: 14,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          s,
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              )
            else
              Text(
                'Service list will be available soon.',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: AppColors.textSecondary,
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // 6. PRICING SECTION
  // ==========================================

  Widget _buildPricingSection() {
    final hasPrice = widget.provider.startingPrice != null;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  LucideIcons.banknote,
                  size: 18,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Pricing & Rate Card',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (hasPrice)
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [
                  Text(
                    'Starting from ',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  Text(
                    widget.provider.priceMax != null &&
                            widget.provider.priceMax! >
                                widget.provider.startingPrice!
                        ? '₹${widget.provider.startingPrice!.toStringAsFixed(0)} – ₹${widget.provider.priceMax!.toStringAsFixed(0)}'
                        : '₹${widget.provider.startingPrice!.toStringAsFixed(0)}',
                    style: GoogleFonts.poppins(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (widget.provider.priceUnit != null) ...[
                    Text(
                      ' / ${widget.provider.priceUnit}',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              )
            else
              Text(
                'Pricing details are available upon consultation.',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: AppColors.textSecondary,
                ),
              ),
            if (widget.provider.serviceLocation != null) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(LucideIcons.mapPin, size: 15, color: AppColors.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      switch (widget.provider.serviceLocation) {
                        'provider' => 'Done at the provider\'s place',
                        'both' => 'At your place or the provider\'s',
                        _ => 'The provider comes to your place',
                      },
                      style: GoogleFonts.poppins(fontSize: 12.5, color: AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ],
            for (final (title, text, icon, color) in [
              ('Included', widget.provider.inclusions, LucideIcons.circleCheck, AppColors.success),
              ('Not included', widget.provider.exclusions, LucideIcons.circleX, AppColors.error),
            ])
              if (text != null) ...[
                const SizedBox(height: 12),
                Text(
                  title,
                  style: GoogleFonts.poppins(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                for (final item in text.split(RegExp(r'[\n,]')).map((x) => x.trim()).where((x) => x.isNotEmpty))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(icon, size: 15, color: color),
                        const SizedBox(width: 8),
                        Expanded(child: Text(item, style: GoogleFonts.poppins(fontSize: 12.5))),
                      ],
                    ),
                  ),
              ],
          ],
        ),
      ),
    );
  }

  // ==========================================
  // 7. WORKING HOURS & LOCATION
  // ==========================================

  Widget _buildWorkingHoursAndLocationSection() {
    final hasHours =
        widget.provider.workingHours != null &&
        widget.provider.workingHours!.isNotEmpty;
    final hasAddress =
        widget.provider.address != null && widget.provider.address!.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Hours
            Row(
              children: [
                const Icon(
                  LucideIcons.clock,
                  size: 18,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Working Hours',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              hasHours
                  ? widget.provider.workingHours!
                  : 'Working hours are available upon request.',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: hasHours
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
              ),
            ),

            const SizedBox(height: 14),
            const Divider(height: 1, color: AppColors.border),
            const SizedBox(height: 14),

            // Location
            Row(
              children: [
                const Icon(
                  LucideIcons.mapPin,
                  size: 18,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Service Area & Address',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              hasAddress
                  ? widget.provider.address!
                  : 'Service area will be confirmed based on your location.',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: hasAddress
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // 8. CUSTOMER REVIEWS SECTION
  // ==========================================

  Widget _buildReviewsSection() {
    final reviews = widget.reviews;
    final hasReviews = reviews != null && reviews.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  LucideIcons.messageSquareText,
                  size: 18,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Customer Reviews',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (hasReviews)
              ...reviews.map((r) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.lightBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              r.customerName,
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Spacer(),
                            Row(
                              children: [
                                const Icon(
                                  Icons.star_rounded,
                                  size: 14,
                                  color: Color(0xFFF2A516),
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  r.rating.toStringAsFixed(1),
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          r.reviewText,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              })
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.lightBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    const Icon(
                      LucideIcons.messageCircle,
                      size: 28,
                      color: AppColors.textMuted,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'No reviews available yet.',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Be the first to share your experience once you book.',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ServiceReviewScreen(
                        serviceId: widget.provider.id,
                        providerName: widget.provider.name,
                        providerCategory: widget.provider.serviceCategory,
                      ),
                    ),
                  );
                },
                icon: const Icon(
                  LucideIcons.messageSquareText,
                  size: 16,
                  color: AppColors.primary,
                ),
                label: Text(
                  'Rate this Service Professional',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.primary),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // 10. FIXED BOTTOM ACTION AREA
  // ==========================================

  Widget _buildBottomActionArea() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: const Border(
          top: BorderSide(color: AppColors.border, width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            onPressed: _handleBookService,
            style: ElevatedButton.styleFrom(
              shadowColor: const Color(0x14000000),
              backgroundColor: AppColors.action,
              foregroundColor: AppColors.onAction,
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              'Book Service',
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ==========================================
// REPORT PROVIDER BOTTOM SHEET
// ==========================================

class _ReportProviderBottomSheet extends StatefulWidget {
  final String providerName;

  const _ReportProviderBottomSheet({required this.providerName});

  @override
  State<_ReportProviderBottomSheet> createState() =>
      _ReportProviderBottomSheetState();
}

class _ReportProviderBottomSheetState
    extends State<_ReportProviderBottomSheet> {
  int _selectedReasonIndex = -1;

  final List<String> _reasons = const [
    'Incorrect contact or service details',
    'Provider unreachable or no response',
    'Unprofessional or suspicious conduct',
    'Fake listing or identity fraud',
    'Other issue',
  ];

  void _submitReport() {
    if (_selectedReasonIndex == -1) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    QuickActions.report(
      messenger,
      what: widget.providerName,
      reason: _reasons[_selectedReasonIndex],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.lightBg,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Report Provider',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Help us maintain verified local services for ${widget.providerName}.',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 18),
            ...List.generate(_reasons.length, (index) {
              final isSelected = _selectedReasonIndex == index;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  onTap: () {
                    setState(() {
                      _selectedReasonIndex = index;
                    });
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.lightOrange.withValues(alpha: 0.5)
                          : AppColors.lightBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.border,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isSelected
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_off_rounded,
                          size: 18,
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.textSecondary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _reasons[index],
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: isSelected
                                  ? AppColors.textPrimary
                                  : AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _selectedReasonIndex != -1 ? _submitReport : null,
                style: ElevatedButton.styleFrom(
                  shadowColor: const Color(0x14000000),
                  backgroundColor: AppColors.action,
                  foregroundColor: AppColors.onAction,
                  disabledBackgroundColor: AppColors.lightBg,
                  disabledForegroundColor: AppColors.textMuted,
                  elevation: 4,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  'Submit Report',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
