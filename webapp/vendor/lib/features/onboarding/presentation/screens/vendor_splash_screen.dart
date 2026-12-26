import '../../../../core/widgets/page_canvas.dart';
import '../../../../core/widgets/pass_anim.dart';
import '../../../../core/widgets/scene_art.dart';
import 'dart:async';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import '../../../../core/theme/vendor_colors.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/widgets/passwala_mark.dart';
import '../../../../core/api/vendor_api.dart';
import '../../../../core/state/vendor_account.dart';
import 'vendor_welcome_screen.dart';

/// The first page: logo, one line about the app, and the street of shops.
class VendorSplashScreen extends StatefulWidget {
  const VendorSplashScreen({super.key});

  @override
  State<VendorSplashScreen> createState() => _VendorSplashScreenState();
}

class _VendorSplashScreenState extends State<VendorSplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _scaleAnimation;
  Timer? _navigationTimer;

  @override
  void initState() {
    super.initState();
    VendorApi.wakeServer();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeIn,
    );

    _scaleAnimation = Tween<double>(begin: 0.94, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutBack),
    );

    _animController.forward();

    // Saved login → dashboard; otherwise the Welcome screen.
    final restoring = VendorApi.instance.restore();
    _navigationTimer = Timer(const Duration(milliseconds: 900), () async {
      await restoring;
      if (!mounted) return;
      // Open at once with the saved account. Home, the profile steps and the
      // waiting page each ask the server again and move on if it changed.
      final profile = VendorApi.instance.profile;
      if (VendorApi.instance.isLoggedIn && profile != null) {
        openDashboardFor(context, profile);
        return;
      }
      if (mounted) {
        Navigator.of(context).pushReplacement(
          PageRouteBuilder(
            transitionDuration: const Duration(milliseconds: 250),
            pageBuilder: (context, animation, secondaryAnimation) =>
                const PageCanvas(child: VendorWelcomeScreen()),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return FadeTransition(opacity: animation, child: child);
                },
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    _navigationTimer?.cancel();
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // The street of shops, melting into the page above it.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: size.height * 0.42,
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.black],
                stops: [0, 0.45],
              ).createShader(r),
              child: const SceneArt(Scene.shops),
            ),
          ),
          Positioned(
            top: size.height * 0.17,
            left: 24,
            right: 24,
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: ScaleTransition(
                scale: _scaleAnimation,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const PassAnim(
                      'splash',
                      width: 190,
                      height: 190,
                      repeat: false,
                      fallback: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PasswalaMark(size: 112),
                          SizedBox(height: 20),
                          PasswalaWordmark(fontSize: 36),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Your shop, now online',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: VendorColors.primaryText,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Sell to customers near you on Passwala',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        color: VendorColors.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
