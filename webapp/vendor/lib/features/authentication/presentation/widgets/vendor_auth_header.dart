import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/i18n/app_i18n.dart';
import '../../../../core/theme/pass_fonts.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../../core/widgets/awning.dart';
import '../../../../core/widgets/passwala_mark.dart';
import '../../../../core/widgets/scene_art.dart';
import '../../../../core/widgets/vendor_category_card.dart';
import '../../../../core/widgets/web_frame.dart';

/// The picture that belongs to what the person chose on the first screen.
Scene sceneOf(VendorCategoryType type, {bool rider = false}) => rider
    ? Scene.rides
    : switch (type) {
        VendorCategoryType.retailShop => Scene.shops,
        VendorCategoryType.localServices => Scene.services,
        VendorCategoryType.eventOrganizer => Scene.events,
      };

/// Top of the login pages: the street picture under a shop awning edge, with
/// Back and the Passwala Business mark on it.
class AuthSceneHeader extends StatelessWidget {
  const AuthSceneHeader({super.key, required this.scene, this.height = 220});

  final Scene scene;
  final double height;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return SizedBox(
      key: const Key('auth-hero'),
      // The website has the picture and the logo beside the form.
      height: isSite(context) ? 72 : height + top,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (!isSite(context)) ClipPath(
            clipper: const ScallopClipper(scallop: 40, depth: 14),
            child: SceneArt(scene),
          ),
          Positioned(
            left: 16,
            top: top + 10,
            child: Material(
              color: VendorColors.cardBg,
              shape: const CircleBorder(),
              child: IconButton(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(
                  LucideIcons.arrowLeft,
                  size: 20,
                  color: VendorColors.primaryText,
                ),
              ),
            ),
          ),
          if (!isSite(context)) Positioned(
            right: 16,
            top: top + 14,
            child: Container(
              padding: const EdgeInsets.fromLTRB(5, 5, 12, 5),
              decoration: BoxDecoration(
                color: VendorColors.cardBg,
                borderRadius: BorderRadius.circular(30),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const PasswalaMark(size: 30, shadow: false),
                  const SizedBox(width: 8),
                  Text(
                    'Passwala Business',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: VendorColors.primaryText,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
