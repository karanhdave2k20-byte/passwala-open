import 'package:passwala/theme/pass_theme.dart';
import '../widgets/page_canvas.dart';
import '../widgets/depth3d.dart';
import 'dart:async';
import '../widgets/pass_anim.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../widgets/passwala_brand_mark.dart';
import '../widgets/scene_art.dart';
import '../constants/app_colors.dart';
import '../services/api_service.dart';
import 'get_started_screen.dart';
import 'home_screen.dart';
import 'onboarding_screen.dart';
import '../widgets/web_frame.dart';

/// Passwala – Screen 01: Splash
/// The logo above the neighbourhood street; opens the app after a moment.
class SplashScreen extends StatefulWidget {
  final bool autoNavigate;

  const SplashScreen({super.key, this.autoNavigate = true});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _navTimer;
  bool _isNavigating = false;

  @override
  void initState() {
    super.initState();

    // Transparent status bar for edge-to-edge experience
    SystemChrome.setSystemUIOverlayStyle(
      PassTheme.bars,
    );

    // Start waking the server now, so login and OTP are quick later.
    ApiService().wakeServer();

    // Automatically navigate to OnboardingScreen after a moment
    if (widget.autoNavigate) {
      _navTimer = Timer(const Duration(milliseconds: 900), () {
        if (mounted) {
          _navigateToOnboarding();
        }
      });
    }
  }

  Future<void> _navigateToOnboarding() async {
    if (_isNavigating) return;
    _isNavigating = true;
    _navTimer?.cancel();

    final api = ApiService();
    final Widget next;
    if (await api.isLoggedIn()) {
      next = const HomeScreen();
    } else if (await api.hasSeenOnboarding() || (mounted && isSite(context))) {
      next = const GetStartedScreen();
    } else {
      next = const OnboardingScreen();
    }
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => PageCanvas(child: next),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            FadeTransition(opacity: animation, child: child),
        transitionDuration: const Duration(milliseconds: 250),
      ),
    );
  }

  @override
  void dispose() {
    _navTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final screenSize = mediaQuery.size;
    final bool isDesktop = screenSize.width > 600 && !isSite(context);
    final landscapeHeight = screenSize.height * 0.44;

    Widget splashBody = Scaffold(
      backgroundColor: Colors.transparent,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: PassTheme.bars,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _navigateToOnboarding,
          child: SizedBox.expand(
            child: Stack(
              fit: StackFit.expand,
              children: [
                // The street at the bottom, melting into the page above it.
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: landscapeHeight,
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

                // Logo and tagline
                Positioned(
                  top: screenSize.height * 0.22,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PassAnim(
                          'splash',
                          width: 160,
                          height: 160,
                          repeat: false,
                          fallback: Logo3DReveal(
                          child: Image.asset(
                            'assets/images/3d/splash_logo_3d.webp',
                            width: 140,
                            height: 150,
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) =>
                                const PasswalaLogoMark(size: 140),
                          ),
                        ),
                        ),
                        const SizedBox(height: 8),
                        const PasswalaTagline(fontSize: 13, onDark: true),
                      ],
                    ),
                  ),
                ),

              ],
            ),
          ),
        ),
      ),
    );

    if (!isDesktop) {
      return splashBody;
    }

    // Centered mobile mockup frame on desktop screens (> 600px)
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Center(
        child: Container(
          width: 395,
          height: 852,
          margin: const EdgeInsets.symmetric(vertical: 24),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(46),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 40,
                spreadRadius: 2,
                offset: const Offset(0, 16),
              ),
            ],
            border: Border.all(color: AppColors.border, width: 8),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(38),
            child: splashBody,
          ),
        ),
      ),
    );
  }
}
