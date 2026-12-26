import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import '../../../../core/widgets/app_text_scale.dart';
import '../../../../core/widgets/awning.dart';
import '../../../../core/widgets/scene_art.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/state/vendor_session.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../../core/widgets/vendor_category_card.dart';
import '../../../../core/widgets/passwala_mark.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../authentication/presentation/screens/vendor_login_screen.dart';
import '../../../authentication/presentation/widgets/vendor_auth_header.dart';
import '../../../authentication/presentation/screens/vendor_registration_screen.dart';
import '../../../rider/presentation/screens/rider_registration_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:passwala_vendor/core/widgets/web_frame.dart';

/// SCREEN 05 – VENDOR GET STARTED SCREEN
/// The street picture, then two ways on: create an account or log in.
class VendorGetStartedScreen extends StatelessWidget {
  const VendorGetStartedScreen({super.key, this.rider = false});

  /// A rider chose "Rider": same screen, rider words, and Create account opens
  /// the rider sign-up form.
  final bool rider;

  void _push(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final type = VendorSession.instance.type;
    // A short screen or a bigger font (any phone): scroll instead of overflowing.
    final compactIos = needsScroll(context);

    // The drawn street fills the top, cut like a shop awning.
    final hero = SizedBox(
      width: double.infinity,
      height: compactIos ? 240 : null,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipPath(
            clipper: const ScallopClipper(scallop: 44, depth: 16),
            child: SceneArt(sceneOf(type, rider: rider)),
          ),
          if (!isSite(context)) Positioned(
            left: 16,
            top: top + 12,
            child: Container(
              padding: const EdgeInsets.fromLTRB(6, 6, 14, 6),
              decoration: BoxDecoration(
                color: VendorColors.cardBg,
                borderRadius: BorderRadius.circular(30),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PasswalaMark(size: 32, shadow: false),
                  SizedBox(width: 8),
                  PasswalaWordmark(fontSize: 16, stacked: false),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    final actionsBody = SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 12),
        child: Column(
          mainAxisSize: compactIos ? MainAxisSize.min : MainAxisSize.max,
          children: [
            _TypeChip(type: type, rider: rider),
            const SizedBox(height: 12),
            Text.rich(
              TextSpan(
                text: rider ? 'Earn on every ' : 'Sell more in your ',
                children: [
                  TextSpan(
                    text: rider ? 'ride' : 'neighbourhood',
                    style: GoogleFonts.poppins(
                      color: VendorColors.primaryOrange,
                    ),
                  ),
                ],
              ),
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                height: 1.2,
                color: VendorColors.primaryText,
              ),
            ),
            if (compactIos) const SizedBox(height: 16) else const Spacer(),
            Row(
              children: [
                _Perk(
                  icon: LucideIcons.navigation,
                  text: rider ? 'Rides\nnear you' : 'Customers\nnearby',
                ),
                _Perk(
                  icon: LucideIcons.bellRing,
                  text: rider
                      ? 'Instant\nride alerts'
                      : 'Instant\norder alerts',
                ),
                _Perk(
                  icon: LucideIcons.chartColumn,
                  text: rider
                      ? 'Daily earnings\nat a glance'
                      : 'Daily sales\nat a glance',
                ),
              ],
            ),
            if (compactIos) const SizedBox(height: 16) else const Spacer(),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton.icon(
                key: const Key('get-started-create'),
                onPressed: () => _push(
                  context,
                  rider
                      ? const RiderRegistrationScreen()
                      : const VendorRegistrationScreen(),
                ),
                icon: const Icon(LucideIcons.userPlus, size: 20),
                label: Text(
                  rider ? 'Create rider account' : 'Create account',
                  style: GoogleFonts.poppins(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: OutlinedButton.icon(
                key: const Key('get-started-login'),
                onPressed: () => _push(context, const VendorLoginScreen()),
                icon: const Icon(LucideIcons.logIn, size: 20),
                label: Text(
                  'I have an account',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(
                    color: VendorColors.primaryOrange,
                    width: 1.4,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ResponsiveLayout(
        padding: EdgeInsets.zero,
        scrollable: false,
        child: compactIos
            ? SingleChildScrollView(
                child: Column(children: [hero, actionsBody]),
              )
            : Column(
                children: [
                  Expanded(flex: 8, child: hero),
                  Expanded(flex: 12, child: actionsBody),
                ],
              ),
      ),
    );
  }
}

/// "Selling: Shop  ·  Change" pill under the hero.
class _TypeChip extends StatelessWidget {
  final VendorCategoryType type;
  final bool rider;

  const _TypeChip({required this.type, this.rider = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 5, 6, 5),
      decoration: BoxDecoration(
        color: VendorColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: VendorColors.lightOrange),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: const BoxDecoration(
              color: VendorColors.glow,
              shape: BoxShape.circle,
            ),
            child: Icon(
              rider ? LucideIcons.bike : type.icon,
              size: 14,
              color: VendorColors.onPrimary,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            rider ? 'Riding with Passwala' : 'Selling: ${type.shortName}',
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: VendorColors.primaryText,
            ),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: () => Navigator.of(context).maybePop(),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: VendorColors.cardBg,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                'Change',
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: VendorColors.primaryOrange,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Perk extends StatelessWidget {
  final IconData icon;
  final String text;

  const _Perk({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: VendorColors.lightOrange,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, size: 21, color: VendorColors.primaryOrange),
          ),
          const SizedBox(height: 6),
          Text(
            text,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 11,
              height: 1.3,
              color: VendorColors.secondaryText,
            ),
          ),
        ],
      ),
    );
  }
}
