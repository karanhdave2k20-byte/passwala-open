import 'package:passwala/constants/app_colors.dart';
import 'package:passwala/theme/pass_theme.dart';
import 'page_canvas.dart';
import 'package:flutter/material.dart';

import '../screens/bookings_screen.dart';
import '../screens/events_home_screen.dart';
import '../screens/explore_screen.dart';
import '../screens/profile_screen.dart';
import 'passwala_nav_tab.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'site.dart';
import 'web_frame.dart';

/// The main tabs of the app. Events, the heart of Passwala, sits in the middle.
enum AppTab { home, explore, events, bookings, profile }

/// The one bottom bar used on every main page (Passwala AQUA: a white
/// floating pill, round buttons, an aqua glow on the open tab).
/// [current] is the highlighted tab (null: none).
///
/// Home goes back to the Home screen (the first page). The other tabs open
/// on top of Home, so the back stack never grows from tab to tab.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({super.key, this.current, this.followOrigin = false});

  final AppTab? current;

  /// For pages opened from Home or Explore (Services, Rides...): the bar
  /// highlights the tab the user came from, not always Explore.
  final bool followOrigin;

  /// The last main tab shown (Home or Explore).
  static AppTab origin = AppTab.home;

  static const _tabs = [
    (AppTab.home, LucideIcons.house, 'Home'),
    (AppTab.explore, LucideIcons.compass, 'Explore'),
    (AppTab.events, LucideIcons.ticket, 'Events'),
    (AppTab.bookings, LucideIcons.calendarCheck, 'Bookings'),
    (AppTab.profile, LucideIcons.circleUser, 'Profile'),
  ];

  static void open(BuildContext context, AppTab tab) {
    final nav = Navigator.of(context);
    nav.popUntil((route) => route.isFirst);
    if (tab == AppTab.home) return;
    final Widget page = switch (tab) {
      AppTab.explore => const ExploreScreen(),
      AppTab.events => const EventsHomeScreen(),
      AppTab.bookings => const BookingsScreen(),
      _ => const ProfileScreen(),
    };
    nav.push(
      PageRouteBuilder(
        settings: RouteSettings(name: '/${tab.name}'),
        pageBuilder: (_, _, _) => PageCanvas(child: page),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
        transitionDuration: const Duration(milliseconds: 200),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!followOrigin && (current == AppTab.home || current == AppTab.explore)) {
      origin = current!;
    }
    // The website has its menu at the top instead.
    if (isSite(context)) {
      SiteShell.showMenu(context);
      return const SizedBox.shrink();
    }
    final shown = followOrigin ? origin : current;
    // A floating pill with an aqua outline, on the page background.
    // The Hero keeps it still while pages open and close behind it.
    return Hero(
      tag: 'app-nav',
      transitionOnUserGestures: true,
      child: NavDock(
      child: SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(14, 6, 14, 10),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(36),
          border: Border.all(color: const PassColor(0xFF63D5DC, 0xFF335557), width: 1.4),
          boxShadow: const [
            BoxShadow(color: PassColor(0x1435CBD5, 0x1435CBD5), blurRadius: 18, offset: Offset(0, 6)),
          ],
        ),
        child: SizedBox(
          height: 68,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              // Equal shares, so five tabs fit even a 320 px wide phone.
              for (final (tab, icon, label) in _tabs)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: tab == shown,
                    child: GestureDetector(
                      key: Key('nav-${tab.name}'),
                      behavior: HitTestBehavior.opaque,
                      onTap: tab == shown && !followOrigin ? null : () => open(context, tab),
                      child: PasswalaNavTab(
                        icon: icon,
                        animName: 'nav_${tab.name}',
                        label: label,
                        isSelected: tab == shown,
                        isCenter: tab == AppTab.events,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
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
