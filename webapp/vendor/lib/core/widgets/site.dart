import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;

import '../../features/appointments/presentation/screens/vendor_appointments_screen.dart';
import '../../features/attendees/presentation/screens/vendor_attendees_screen.dart';
import '../../features/authentication/presentation/screens/vendor_forgot_password_screen.dart';
import '../../features/authentication/presentation/screens/vendor_login_screen.dart';
import '../../features/authentication/presentation/screens/vendor_otp_screen.dart';
import '../../features/authentication/presentation/screens/vendor_registration_screen.dart';
import '../../features/dashboard/presentation/screens/vendor_event_dashboard_screen.dart';
import '../../features/dashboard/presentation/screens/vendor_main_dashboard_screen.dart';
import '../../features/dashboard/presentation/screens/vendor_service_dashboard_screen.dart';
import '../../features/dashboard/presentation/screens/vendor_shop_dashboard_screen.dart';
import '../../features/events/presentation/screens/vendor_events_screen.dart';
import '../../features/finance/presentation/screens/vendor_transactions_screen.dart';
import '../../features/inventory/presentation/screens/vendor_inventory_screen.dart';
import '../../features/inventory/presentation/screens/vendor_stock_alerts_screen.dart';
import '../../features/onboarding/presentation/screens/vendor_get_started_screen.dart';
import '../../features/onboarding/presentation/screens/vendor_splash_screen.dart';
import '../../features/onboarding/presentation/screens/vendor_welcome_screen.dart';
import '../../features/orders/presentation/screens/vendor_orders_screen.dart';
import '../../features/product_catalog/presentation/screens/vendor_product_catalog_screen.dart';
import '../../features/services/presentation/screens/vendor_service_catalog_screen.dart';
import '../../features/team/presentation/screens/vendor_team_members_screen.dart';
import '../../features/ticket_orders/presentation/screens/vendor_ticket_orders_screen.dart';
import '../../features/tours/presentation/screens/vendor_tours_screen.dart';
import '../../features/account/data/vendor_account_store.dart';
import '../../features/dashboard/presentation/widgets/vendor_bottom_navigation.dart';
import '../i18n/app_i18n.dart';
import '../theme/pass_fonts.dart';
import '../theme/vendor_colors.dart';
import 'passwala_mark.dart';
import 'scene_art.dart';
import 'web_frame.dart';

/// Widest page (lists, dashboards) and the width of forms and simple pages.
const double _wide = 1100;
const double _narrow = 700;

bool _isWide(Widget page) =>
    page is VendorMainDashboardScreen ||
    page is VendorShopDashboardScreen ||
    page is VendorServiceDashboardScreen ||
    page is VendorEventDashboardScreen ||
    page is VendorEventsScreen ||
    page is VendorTicketOrdersScreen ||
    page is VendorAttendeesScreen ||
    page is VendorOrdersScreen ||
    page is VendorProductCatalogScreen ||
    page is VendorServiceCatalogScreen ||
    page is VendorInventoryScreen ||
    page is VendorStockAlertsScreen ||
    page is VendorTeamMembersScreen ||
    page is VendorTransactionsScreen ||
    page is VendorAppointmentsScreen ||
    page is VendorToursScreen;

bool _isLogin(Widget page) =>
    page is VendorWelcomeScreen ||
    page is VendorGetStartedScreen ||
    page is VendorLoginScreen ||
    page is VendorOtpScreen ||
    page is VendorRegistrationScreen ||
    page is VendorForgotPasswordScreen;

/// Puts one screen of the app into the website: the menu on the left and the
/// page beside it. Pages for logging in get a picture beside the form.
class SiteShell extends StatefulWidget {
  const SiteShell({super.key, required this.page, required this.child});

  final Widget page;
  final Widget child;

  /// Called by the app's bottom bar: the menu shows the same tabs instead,
  /// and a tap does the same (forms ask before leaving).
  static void showMenu(BuildContext context, PassPillNav nav) =>
      context.findAncestorStateOfType<_SiteShellState>()?._showMenu(nav);

  @override
  State<SiteShell> createState() => _SiteShellState();
}

class _SiteShellState extends State<SiteShell> {
  PassPillNav? _nav;

  void _showMenu(PassPillNav nav) {
    final same = _nav?.index == nav.index;
    _nav = nav;
    if (same) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final page = widget.page;
    if (page is VendorSplashScreen) return widget.child;
    if (_isLogin(page)) {
      return Row(
        children: [
          const Expanded(child: _Welcome()),
          Expanded(child: SiteScroll(width: 540, child: widget.child)),
        ],
      );
    }
    final nav = _nav;
    return Row(
      children: [
        if (nav == null)
          const SizedBox.shrink()
        else
          _SideMenu(index: nav.index, items: nav.items, onTap: (i) => _nav?.onTap(i)),
        Expanded(
          child: SiteScroll(
            width: _isWide(page) ? _wide : _narrow,
            child: widget.child,
          ),
        ),
      ],
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) => const Row(
    children: [
      PasswalaMark(size: 38),
      SizedBox(width: 10),
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: PasswalaWordmark(fontSize: 18, stacked: false),
        ),
      ),
    ],
  );
}

/// The website's menu: the same tabs as the app's bottom bar.
class _SideMenu extends StatelessWidget {
  const _SideMenu({
    required this.index,
    required this.items,
    required this.onTap,
  });

  final int index;
  final List<(IconData, String?, String, Key?)> items;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final business = VendorAccountStore.instance.activeDraft.businessName;
    return Material(
      color: VendorColors.cardBg,
      shape: const Border(right: BorderSide(color: VendorColors.border)),
      child: SizedBox(
        width: MediaQuery.sizeOf(context).width >= 1000 ? 236 : 200,
        height: double.infinity,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 24, 14, 16),
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: _Logo(),
            ),
            if (business.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 14, 8, 0),
                child: Text(
                  business,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: VendorColors.secondaryText,
                  ),
                ),
              ),
            const SizedBox(height: 22),
            for (final (i, item) in items.indexed) _tab(i, item.$1, item.$3),
          ],
        ),
      ),
    );
  }

  Widget _tab(int i, IconData icon, String label) {
    final selected = i == index;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? VendorColors.lightOrange : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            key: Key('site-tab-$i'),
            borderRadius: BorderRadius.circular(14),
            onTap: () => onTap(i),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Icon(icon, size: 20, color: VendorColors.primaryText),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 14.5,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: VendorColors.primaryText,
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

/// The picture beside the login form.
class _Welcome extends StatelessWidget {
  const _Welcome();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(gradient: VendorColors.primaryGradient),
    child: Material(
      type: MaterialType.transparency,
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(48, 32, 32, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const _Logo(),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          flex: 6,
                          child: Text(
                            'Sell to your neighbourhood',
                            style: GoogleFonts.poppins(
                              fontSize: 40,
                              fontWeight: FontWeight.w800,
                              height: 1.2,
                              letterSpacing: -1,
                              color: VendorColors.primaryText,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Flexible(
                          flex: 3,
                          child: Text(
                            'Shops, services and events on Passwala.',
                            style: GoogleFonts.poppins(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: VendorColors.secondaryText,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(
            height: 300,
            width: double.infinity,
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.black],
                stops: [0, 0.4],
              ).createShader(r),
              child: const SceneArt(Scene.shops),
            ),
          ),
        ],
      ),
    ),
  );
}
