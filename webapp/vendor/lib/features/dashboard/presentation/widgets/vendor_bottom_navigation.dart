import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/i18n/app_i18n.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../../core/widgets/pass_anim.dart';
import '../../../../core/widgets/site.dart';
import '../../../../core/widgets/web_frame.dart';

/// The vendor bottom bar: Home, Business, Passwala Pay, Activity and Profile.
/// The Hero keeps it still while pages change behind it.
class VendorBottomNavigation extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTabSelected;

  const VendorBottomNavigation({
    super.key,
    required this.currentIndex,
    required this.onTabSelected,
  });

  @override
  Widget build(BuildContext context) => isSite(context) ? _bar : Hero(
    tag: 'vendor-nav',
    // Also while the page is swiped back with a finger.
    transitionOnUserGestures: true,
    child: _bar,
  );

  PassPillNav get _bar => PassPillNav(
      index: currentIndex,
      onTap: onTabSelected,
      items: const [
        (LucideIcons.house, 'nav_home', 'Home', null),
        (LucideIcons.store, 'nav_business', 'Business', null),
        (LucideIcons.wallet, null, 'Pay', Key('nav-pay')),
        (LucideIcons.chartColumn, 'nav_activity', 'Activity', null),
        (LucideIcons.user, 'nav_profile', 'Profile', null),
      ],
  );
}

/// The same bar as the customer app: a white floating pill with an aqua
/// outline and round buttons; the open tab glows. Used by vendors and riders.
class PassPillNav extends StatelessWidget {
  const PassPillNav({
    super.key,
    required this.index,
    required this.onTap,
    required this.items,
  });

  final int index;
  final ValueChanged<int> onTap;

  /// Icon, animated icon name (or null), label, key.
  final List<(IconData, String?, String, Key?)> items;

  @override
  Widget build(BuildContext context) {
    // The website shows these tabs in its menu instead.
    if (isSite(context)) {
      SiteShell.showMenu(context, this);
      return const SizedBox.shrink();
    }
    return NavDock(
      child: SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(14, 6, 14, 10),
      child: Container(
        decoration: BoxDecoration(
          color: VendorColors.cardBg,
          borderRadius: BorderRadius.circular(36),
          border: Border.all(
            color: const PassColor(0xFF63D5DC, 0xFF335557),
            width: 1.4,
          ),
          boxShadow: const [
            BoxShadow(
              color: PassColor(0x1435CBD5, 0x1435CBD5),
              blurRadius: 18,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: SizedBox(
          height: 68,
          child: Material(
            color: Colors.transparent,
            child: Row(
              children: [
                for (final (i, item) in items.indexed)
                  Expanded(child: _tab(i, item)),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }

  Widget _tab(int i, (IconData, String?, String, Key?) item) {
    final (icon, anim, label, key) = item;
    final selected = i == index;
    final glyph = Icon(
      icon,
      size: 20,
      color: selected ? VendorColors.onPrimary : VendorColors.primaryText,
    );
    return Semantics(
      button: true,
      selected: selected,
      child: InkResponse(
        key: key,
        radius: 34,
        onTap: () => onTap(i),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: VendorColors.cardBg,
                gradient: selected ? VendorColors.glowGradient : null,
                border: Border.all(
                  color: selected
                      ? const PassColor(0xFF35CBD5, 0xFF325558)
                      : VendorColors.border,
                ),
                boxShadow: selected
                    ? const [
                        BoxShadow(
                          color: PassColor(0x4035CBD5, 0x4035CBD5),
                          blurRadius: 10,
                          offset: Offset(0, 3),
                        ),
                      ]
                    : null,
              ),
              child: AnimatedScale(
                scale: selected ? 1.08 : 1,
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutBack,
                child: anim == null
                    ? glyph
                    : PassAnim(
                        anim,
                        width: 22,
                        height: 22,
                        repeat: false,
                        animate: selected,
                        fallback: glyph,
                      ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              style: GoogleFonts.poppins(
                fontSize: 10.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected
                    ? VendorColors.primaryText
                    : VendorColors.tertiaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The fixed floor under the bottom bar. The page scrolls away softly behind it
/// instead of ending in a hard cut line above a floating bar.
class NavDock extends StatelessWidget {
  const NavDock({super.key, required this.child});

  final Widget child;

  /// How far the soft edge reaches over the page.
  static const double fade = 26;

  @override
  Widget build(BuildContext context) {
    const floor = PassColor(0xFFE1F5ED, 0xFF0C1B1D);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: -fade,
          height: fade + 1,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [floor.withValues(alpha: 0), floor],
                ),
              ),
            ),
          ),
        ),
        const Positioned.fill(child: ColoredBox(color: floor)),
        child,
      ],
    );
  }
}
