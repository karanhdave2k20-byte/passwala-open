import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/app_colors.dart';
import 'brand_logo.dart';
import 'onboarding_one_illustration.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

// -------------------------------------------------------------
// Visual 1: Central Location Pin surrounded by 6 Categories
// (Shops, Services, Rides, Connect, Shows, Events)
// -------------------------------------------------------------
class OnboardingVisualOne extends StatelessWidget {
  const OnboardingVisualOne({super.key});

  @override
  Widget build(BuildContext context) {
    return const OnboardingOneIllustration();
  }
}

// -------------------------------------------------------------
// Visual 2: Smartphone with 6 Floating Service Badges
// -------------------------------------------------------------
class OnboardingVisualTwo extends StatelessWidget {
  const OnboardingVisualTwo({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 330,
      height: 315,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Center Smartphone Mockup
          Container(
            width: 154,
            height: 275,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(32),
              border: Border.all(color: const Color(0xFF23263A), width: 6),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 30,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            child: Column(
              children: [
                const SizedBox(height: 10),
                // Speaker & Camera Notch
                Container(
                  width: 48,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: const Color(0xFF23263A),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const Spacer(flex: 3),
                // Passwala Brand on Phone Screen
                const BrandLogo(size: 48, showTagline: false),
                const SizedBox(height: 6),
                Text(
                  'Passwala',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.4,
                  ),
                ),
                const Spacer(flex: 4),
                // Home Bar at phone bottom
                Container(
                  width: 44,
                  height: 3.5,
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF9A9EB0),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
            ),
          ),

          // 1. Near Shop (Top Left)
          Positioned(
            top: 12,
            left: 4,
            child: _buildBadge(
              title: 'Near Shop',
              icon: LucideIcons.shoppingBag,
              iconColor: const Color(0xFF17A9B4),
            ),
          ),

          // 2. Service (Top Right)
          Positioned(
            top: 12,
            right: 4,
            child: _buildBadge(
              title: 'Service',
              icon: LucideIcons.wrench,
              iconColor: const Color(0xFFF59E0B),
            ),
          ),

          // 3. Ride (Mid Left)
          Positioned(
            top: 106,
            left: 2,
            child: _buildBadge(
              title: 'Ride',
              icon: LucideIcons.car,
              iconColor: const Color(0xFF5CCFD6),
            ),
          ),

          // 4. Communicated (Mid Right)
          Positioned(
            top: 106,
            right: 2,
            child: _buildBadge(
              title: 'Communicated',
              icon: LucideIcons.messageCircle,
              iconColor: const Color(0xFF0A7480),
            ),
          ),

          // 5. Book Show (Bottom Left)
          Positioned(
            bottom: 14,
            left: 4,
            child: _buildBadge(
              title: 'Book Show',
              icon: LucideIcons.ticket,
              iconColor: const Color(0xFF0A7480),
            ),
          ),

          // 6. Event (Bottom Right)
          Positioned(
            bottom: 14,
            right: 4,
            child: _buildBadge(
              title: 'Event',
              icon: Icons.star_rounded,
              iconColor: const Color(0xFFFBBF24),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBadge({
    required String title,
    required IconData icon,
    required Color iconColor,
  }) {
    return Container(
      width: 88,
      height: 82,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFF3F4F9), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.07),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 24, color: iconColor),
          ),
          const SizedBox(height: 5),
          Text(
            title,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

// -------------------------------------------------------------
// Visual 3: Boy in Hoodie on Beanbag with Orbiting Bubbles
// -------------------------------------------------------------
class OnboardingVisualThree extends StatelessWidget {
  const OnboardingVisualThree({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 330,
      height: 310,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Comfy Beanbag Chair
          Positioned(
            bottom: 22,
            child: Container(
              width: 195,
              height: 130,
              decoration: BoxDecoration(
                color: const Color(0xFFF3F4F9),
                borderRadius: BorderRadius.circular(65),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 24,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: CustomPaint(painter: _BeanbagStitchPainter()),
            ),
          ),

          // Character Vector Illustration (Head, Hoodie, Phone, Legs)
          Positioned(
            bottom: 44,
            child: SizedBox(
              width: 130,
              height: 190,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Head & Hair
                  Positioned(
                    top: 10,
                    child: Column(
                      children: [
                        // Hair & Face
                        SizedBox(
                          width: 58,
                          height: 58,
                          child: Stack(
                            children: [
                              // Face
                              Container(
                                width: 56,
                                height: 56,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFBFE9EB),
                                  shape: BoxShape.circle,
                                ),
                                child: Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const SizedBox(height: 10),
                                      // Eyes
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Container(
                                            width: 4,
                                            height: 4,
                                            decoration: const BoxDecoration(
                                              color: Color(0xFF263238),
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Container(
                                            width: 4,
                                            height: 4,
                                            decoration: const BoxDecoration(
                                              color: Color(0xFF263238),
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 5),
                                      // Smile
                                      Container(
                                        width: 10,
                                        height: 4,
                                        decoration: const BoxDecoration(
                                          border: Border(
                                            bottom: BorderSide(
                                              color: Color(0xFF263238),
                                              width: 2,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              // Stylish Brown Hair
                              Positioned(
                                top: 0,
                                left: 4,
                                right: 4,
                                child: Container(
                                  height: 22,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF0E2023),
                                    borderRadius: BorderRadius.vertical(
                                      top: Radius.circular(30),
                                      bottom: Radius.circular(10),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Orange Hoodie Torso
                  Positioned(
                    top: 68,
                    child: Container(
                      width: 82,
                      height: 74,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF17A9B4), Color(0xFF0A7480)],
                        ),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          // Hoodie Pocket
                          Positioned(
                            bottom: 6,
                            child: Container(
                              width: 46,
                              height: 18,
                              decoration: BoxDecoration(
                                color: const Color(0xFF17A9B4),
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                          // Phone held in hands
                          Positioned(
                            top: 14,
                            child: Container(
                              width: 32,
                              height: 46,
                              decoration: BoxDecoration(
                                color: const Color(0xFF23263A),
                                borderRadius: BorderRadius.circular(6),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black26,
                                    blurRadius: 6,
                                    offset: Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Center(
                                child: Container(
                                  width: 26,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF6FE0E5),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: const Icon(
                                    LucideIcons.play,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Blue Jeans & Sneakers
                  Positioned(
                    bottom: 0,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Left Leg & Sneaker
                        Column(
                          children: [
                            Container(
                              width: 24,
                              height: 38,
                              decoration: BoxDecoration(
                                color: const Color(0xFF075E66),
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            Container(
                              width: 28,
                              height: 14,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(7),
                                border: Border.all(
                                  color: const Color(0xFFE4E6EF),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 14),
                        // Right Leg & Sneaker
                        Column(
                          children: [
                            Container(
                              width: 24,
                              height: 38,
                              decoration: BoxDecoration(
                                color: const Color(0xFF075E66),
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            Container(
                              width: 28,
                              height: 14,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(7),
                                border: Border.all(
                                  color: const Color(0xFFE4E6EF),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 7 Floating Orbiting Service Bubbles
          // 1. Orange Location Pin (Top Left)
          Positioned(
            top: 25,
            left: 28,
            child: _buildBubble(
              LucideIcons.mapPin,
              const Color(0xFF17A9B4),
            ),
          ),
          // 2. Orange Chat Bubble (Top Right)
          Positioned(
            top: 25,
            right: 28,
            child: _buildBubble(
              Icons.chat_bubble_rounded,
              const Color(0xFF35CBD5),
            ),
          ),
          // 3. Blue Car (Mid Left)
          Positioned(
            top: 100,
            left: 8,
            child: _buildBubble(
              LucideIcons.car,
              const Color(0xFFF59E0B),
            ),
          ),
          // 4. Pink Music Note (Mid Right)
          Positioned(
            top: 95,
            right: 10,
            child: _buildBubble(
              LucideIcons.music,
              const Color(0xFF0A7480),
            ),
          ),
          // 5. Purple Ticket (Lower Left)
          Positioned(
            bottom: 75,
            left: 12,
            child: _buildBubble(
              LucideIcons.ticket,
              const Color(0xFF0A7480),
            ),
          ),
          // 6. Violet Message (Lower Mid-Right)
          Positioned(
            bottom: 125,
            right: 2,
            child: _buildBubble(LucideIcons.messageCircle, const Color(0xFF0A7480)),
          ),
          // 7. Green Gamepad (Bottom Right)
          Positioned(
            bottom: 70,
            right: 18,
            child: _buildBubble(
              Icons.sports_esports_rounded,
              const Color(0xFF075E66),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBubble(IconData icon, Color color) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: color.withValues(alpha: 0.22), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.28),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Center(child: Icon(icon, size: 22, color: color)),
    );
  }
}

class _BeanbagStitchPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final stitchPaint = Paint()
      ..color = const Color(0xFFD4D4D4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final path = Path();
    path.moveTo(size.width * 0.3, 10);
    path.quadraticBezierTo(
      size.width * 0.5,
      size.height * 0.5,
      size.width * 0.35,
      size.height - 10,
    );
    canvas.drawPath(path, stitchPaint);

    final path2 = Path();
    path2.moveTo(size.width * 0.7, 10);
    path2.quadraticBezierTo(
      size.width * 0.55,
      size.height * 0.5,
      size.width * 0.65,
      size.height - 10,
    );
    canvas.drawPath(path2, stitchPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
