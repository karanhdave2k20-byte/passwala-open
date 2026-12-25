import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:passwala_vendor/core/theme/pass_fonts.dart';

import '../i18n/app_i18n.dart';
import '../theme/vendor_colors.dart';
import 'motion.dart';
import 'scene_art.dart';

/// A drawn 2:1 scene with a title and a line of text over a soft fade at the
/// bottom.
class PicBanner extends StatelessWidget {
  final Scene scene;
  final String title;
  final String subtitle;
  final double radius;
  final double aspectRatio;

  const PicBanner({
    super.key,
    this.aspectRatio = 2,
    required this.scene,
    required this.title,
    required this.subtitle,
    this.radius = 24,
  });

  @override
  Widget build(BuildContext context) {
    return FadeSlideIn(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 18,
              offset: const Offset(0, 9),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: AspectRatio(
            aspectRatio: aspectRatio,
            child: Stack(
              fit: StackFit.expand,
              children: [
                SceneArt(scene),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        VendorColors.violetSoft.withValues(alpha: 0),
                        VendorColors.violetSoft.withValues(alpha: 0.97),
                      ],
                      stops: const [0.4, 0.8],
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 12,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: VendorColors.primaryText,
                        ),
                      ),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          height: 1.3,
                          color: VendorColors.primaryText,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
