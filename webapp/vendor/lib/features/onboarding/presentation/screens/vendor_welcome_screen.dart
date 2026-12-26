import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/state/vendor_session.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../../core/widgets/passwala_mark.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../../core/widgets/vendor_category_card.dart';
import '../../../../core/widgets/pic_banner.dart';
import '../../../../core/widgets/scene_art.dart';
import '../../../authentication/presentation/widgets/vendor_auth_header.dart';
import 'vendor_get_started_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:passwala_vendor/core/widgets/web_frame.dart';

/// SCREEN 02 – VENDOR WELCOME SCREEN
/// First choice: does this vendor run a shop, offer services or host events?
class VendorWelcomeScreen extends StatefulWidget {
  const VendorWelcomeScreen({super.key});

  @override
  State<VendorWelcomeScreen> createState() => _VendorWelcomeScreenState();
}

class _VendorWelcomeScreenState extends State<VendorWelcomeScreen> {
  VendorCategoryType? _picked = VendorSession.instance.selectedType;
  bool _rider = false;

  static const _style = {
    VendorCategoryType.retailShop: (
      LucideIcons.store,
      VendorColors.primaryOrange,
      VendorColors.lightOrange,
    ),
    VendorCategoryType.localServices: (
      LucideIcons.hammer,
      PassColor(0xFF0B7F56, 0xFF79ECC3),
      PassColor(0xFFE2F5EC, 0xFF21332B),
    ),
    VendorCategoryType.eventOrganizer: (
      LucideIcons.partyPopper,
      VendorColors.primaryOrange,
      VendorColors.lightOrange,
    ),
  };

  void _continue() {
    VendorSession.instance.riderFlow = _rider;
    if (_rider) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const VendorGetStartedScreen(rider: true),
        ),
      );
      return;
    }
    final picked = _picked;
    if (picked == null) return;
    VendorSession.instance.selectedType = picked;
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const VendorGetStartedScreen()));
  }

  static const _headline = {
    VendorCategoryType.retailShop: (
      'Your shop, online',
      'Customers near you find your products.',
    ),
    VendorCategoryType.localServices: (
      'Get booked, get paid',
      'Show your skills to your neighbourhood.',
    ),
    VendorCategoryType.eventOrganizer: (
      'Fill every seat',
      'Sell tickets for your next event.',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final picked = _picked;
    final heroScene = sceneOf(
      picked ?? VendorCategoryType.retailShop,
      rider: _rider,
    );
    final heroText = picked == null || _rider
        ? (
            'Sell to your neighbourhood',
            'Shops, services and events on Passwala.',
          )
        : _headline[picked]!;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ResponsiveLayout(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 14),
                      // The website shows the logo and picture beside this.
                      if (!isSite(context)) const Row(
                        children: [
                          PasswalaMark(size: 38),
                          SizedBox(width: 10),
                          PasswalaWordmark(fontSize: 18, stacked: false),
                        ],
                      ),
                      const SizedBox(height: 16),
                      // The picture changes with what is picked.
                      if (!isSite(context)) AnimatedSwitcher(
                        duration: const Duration(milliseconds: 350),
                        child: PicBanner(
                          key: ValueKey(heroScene),
                          scene: heroScene,
                          title: heroText.$1,
                          subtitle: heroText.$2,
                          aspectRatio: 2.1,
                        ),
                      ),
                      SizedBox(height: isSite(context) ? 60 : 18),
                      Text.rich(
                        TextSpan(
                          text: 'What do you ',
                          children: [
                            TextSpan(
                              text: 'want to sell?',
                              style: GoogleFonts.poppins(
                                color: VendorColors.primaryOrange,
                              ),
                            ),
                          ],
                        ),
                        style: GoogleFonts.poppins(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                          letterSpacing: -0.4,
                          color: VendorColors.primaryText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Pick one. We will set up the app for your kind of business.',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          height: 1.4,
                          color: VendorColors.secondaryText,
                        ),
                      ),
                      const SizedBox(height: 14),
                      for (final type in VendorCategoryType.values) ...[
                        _TypeCard(
                          icon: _style[type]!.$1,
                          color: _style[type]!.$2,
                          tint: _style[type]!.$3,
                          scene: sceneOf(type),
                          title: type.shortName,
                          subtitle: type.tagline,
                          selected: !_rider && _picked == type,
                          onTap: () => setState(() {
                            _picked = type;
                            _rider = false;
                          }),
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (VendorFlags.showRider) ...[
                        _TypeCard(
                          key: const Key('welcome-rider'),
                          icon: LucideIcons.bike,
                          color: const PassColor(0xFF2A66B8, 0xFF82ABE3),
                          tint: const PassColor(0xFFE6F0FC, 0xFF1C2938),
                          scene: Scene.rides,
                          title: 'Rider',
                          subtitle: 'Ride with Passwala and earn',
                          selected: _rider,
                          onTap: () => setState(() => _rider = true),
                        ),
                        const SizedBox(height: 10),
                      ],
                      const SizedBox(height: 6),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton(
                    onPressed: _picked == null && !_rider ? null : _continue,
                    style: ElevatedButton.styleFrom(
                      disabledBackgroundColor: VendorColors.lightOrange,
                      disabledForegroundColor: VendorColors.primaryOrange,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _rider
                              ? 'Continue as Rider'
                              : (_picked == null
                                    ? 'Choose one to continue'
                                    : 'Continue as ${_picked!.shortName}'),
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (_picked != null || _rider) ...[
                          const SizedBox(width: 8),
                          const Icon(LucideIcons.arrowRight, size: 20),
                        ],
                      ],
                    ),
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

class _TypeCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Color tint;
  final Scene scene;
  final bool selected;
  final VoidCallback onTap;

  const _TypeCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.tint,
    required this.scene,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: selected ? tint : VendorColors.cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: selected ? color : VendorColors.border,
          width: selected ? 2 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: SizedBox(
                        width: 64,
                        height: 52,
                        child: SceneArt(scene),
                      ),
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: selected ? color : VendorColors.cardBg,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(10),
                          ),
                        ),
                        child: Icon(
                          icon,
                          size: 13,
                          color: selected ? VendorColors.primaryText : color,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.poppins(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          color: VendorColors.primaryText,
                        ),
                      ),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: VendorColors.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? color : Colors.transparent,
                    border: Border.all(
                      color: selected ? color : VendorColors.border,
                      width: 2,
                    ),
                  ),
                  child: selected
                      ? const Icon(
                          Icons.check_rounded,
                          size: 15,
                          color: VendorColors.primaryText,
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
