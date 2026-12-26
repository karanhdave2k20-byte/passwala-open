import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../constants/app_colors.dart';
import '../i18n/app_i18n.dart';
import '../screens/about_passwala_screen.dart';
import '../screens/bookings_screen.dart';
import '../screens/email_verify_screen.dart';
import '../screens/event_categories_screen.dart';
import '../screens/event_details_screen.dart';
import '../screens/event_listing_screen.dart';
import '../screens/events_home_screen.dart';
import '../screens/explore_screen.dart';
import '../screens/forgot_password_screen.dart';
import '../screens/get_started_screen.dart';
import '../screens/global_search_screen.dart';
import '../screens/help_support_screen.dart';
import '../screens/home_screen.dart';
import '../screens/login_screen.dart';
import '../screens/nearby_shops_screen.dart';
import '../screens/notifications_screen.dart';
import '../screens/onboarding_screen.dart';
import '../screens/privacy_policy_screen.dart';
import '../screens/product_details_screen.dart';
import '../screens/product_listing_screen.dart';
import '../screens/profile_screen.dart';
import '../screens/saved_items_screen.dart';
import '../screens/search_results_screen.dart';
import '../screens/service_categories_screen.dart';
import '../screens/service_details_screen.dart';
import '../screens/service_listing_screen.dart';
import '../screens/services_screen.dart';
import '../screens/shop_categories_screen.dart';
import '../screens/shop_details_screen.dart';
import '../screens/sign_in_screen.dart';
import '../screens/sign_up_screen.dart';
import '../screens/splash_screen.dart';
import '../screens/terms_conditions_screen.dart';
import '../screens/verify_otp_screen.dart';
import '../screens/wallet_screen.dart';
import '../services/location_service.dart';
import '../theme/pass_fonts.dart';
import 'language_button.dart';
import 'location_picker_sheet.dart';
import 'page_canvas.dart';
import 'scene_art.dart';
import 'web_frame.dart';

/// Widest page and the width of forms and simple pages.
const double _wide = 1180;
const double _narrow = 600;

/// The links in the website's menu, with the address shown in the browser.
enum SiteLink {
  home('Home', '/'),
  explore('Explore', '/explore'),
  shops('Shops', '/shops'),
  services('Services', '/services'),
  events('Events', '/events'),
  bookings('Bookings', '/bookings'),
  profile('Profile', '/profile');

  const SiteLink(this.label, this.path);

  final String label;
  final String path;

  Widget get page => switch (this) {
    home => const HomeScreen(),
    explore => const ExploreScreen(),
    shops => const NearbyShopsScreen(),
    services => const ServicesScreen(),
    events => const EventsHomeScreen(),
    bookings => const BookingsScreen(),
    profile => const ProfileScreen(),
  };

  /// The link a page belongs to.
  static SiteLink? of(Widget page) => switch (page) {
    HomeScreen() => home,
    ExploreScreen() => explore,
    NearbyShopsScreen() ||
    ShopCategoriesScreen() ||
    ShopDetailsScreen() ||
    ProductListingScreen() ||
    ProductDetailsScreen() => shops,
    ServicesScreen() ||
    ServiceCategoriesScreen() ||
    ServiceListingScreen() ||
    ServiceDetailsScreen() => services,
    EventsHomeScreen() ||
    EventCategoriesScreen() ||
    EventListingScreen() ||
    EventDetailsScreen() => events,
    BookingsScreen() => bookings,
    ProfileScreen() => profile,
    _ => null,
  };

  /// Opens the page on top of Home, so Back always returns to Home.
  void open(BuildContext context) {
    final nav = Navigator.of(context);
    nav.popUntil((route) => route.isFirst);
    if (this != home) nav.push(route());
  }

  Route<void> route() => PageRouteBuilder(
    settings: RouteSettings(name: path),
    pageBuilder: (_, _, _) => PageCanvas(child: page),
    transitionsBuilder: (_, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
    transitionDuration: const Duration(milliseconds: 160),
  );
}

bool _isWide(Widget page) =>
    SiteLink.of(page) != null || page is SearchResultsScreen;

bool _isLogin(Widget page) =>
    page is LoginScreen ||
    page is SignInScreen ||
    page is SignUpScreen ||
    page is ForgotPasswordScreen ||
    page is VerifyOtpScreen ||
    page is EmailVerifyScreen ||
    page is OnboardingScreen;

/// Puts one screen of the app into the website: the menu above it and the
/// page in the middle. Pages for logging in get a picture beside the form.
class SiteShell extends StatefulWidget {
  const SiteShell({super.key, required this.page, required this.child});

  final Widget page;
  final Widget child;

  /// Called by the app's bottom bar: this page has a menu.
  static void showMenu(BuildContext context) =>
      context.findAncestorStateOfType<_SiteShellState>()?._showMenu();

  @override
  State<SiteShell> createState() => _SiteShellState();
}

class _SiteShellState extends State<SiteShell> {
  bool _menu = false;

  void _showMenu() {
    if (_menu) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_menu) setState(() => _menu = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final page = widget.page;
    if (page is SplashScreen || page is GetStartedScreen) return widget.child;
    if (_isLogin(page)) {
      return Row(
        children: [
          const Expanded(child: SiteWelcome()),
          Expanded(child: SiteScroll(width: 480, child: widget.child)),
        ],
      );
    }
    return Column(
      children: [
        SiteHeader(current: SiteLink.of(page), page: page, menu: _menu),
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

TextStyle _text(double size, FontWeight weight, [Color? color]) =>
    GoogleFonts.poppins(
      fontSize: size,
      fontWeight: weight,
      color: color ?? AppColors.textPrimary,
    );

class _Logo extends StatelessWidget {
  const _Logo({this.size = 34});

  final double size;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Image.asset('assets/images/passwala_p_logo.png', height: size),
      const SizedBox(width: 10),
      Text('Passwala', style: _text(size * 0.62, FontWeight.w800)),
    ],
  );
}

/// The menu at the top of every page of the website.
class SiteHeader extends StatelessWidget {
  const SiteHeader({
    super.key,
    this.current,
    this.page,
    this.menu = true,
    this.actions,
  });

  final SiteLink? current;
  final Widget? page;

  /// False on pages without the app's bottom bar: only the logo.
  final bool menu;

  /// Shown on the right instead of the menu (before the login).
  final List<Widget>? actions;

  static const _links = [
    SiteLink.home,
    SiteLink.explore,
    SiteLink.shops,
    SiteLink.services,
    SiteLink.events,
    SiteLink.bookings,
  ];

  @override
  Widget build(BuildContext context) {
    final roomy = MediaQuery.sizeOf(context).width >= 1060;
    void push(Widget page) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    return Material(
      color: AppColors.surface,
      shape: const Border(bottom: BorderSide(color: AppColors.border)),
      child: Center(
        heightFactor: 1,
        child: Container(
          constraints: const BoxConstraints(maxWidth: _wide),
          height: 68,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: menu ? () => SiteLink.home.open(context) : null,
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: _Logo(),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: !menu
                    ? const SizedBox.shrink()
                    : FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          children: [
                            for (final link in _links) _link(context, link),
                          ],
                        ),
                      ),
              ),
              ...?actions,
              if (menu) ...[
                if (roomy) _location(context),
                _icon(
                  context,
                  LucideIcons.search,
                  'Search',
                  () => push(const GlobalSearchScreen()),
                ),
                _icon(
                  context,
                  Icons.translate_rounded,
                  'Language',
                  () => showLanguageSheet(context),
                ),
                _icon(
                  context,
                  LucideIcons.bell,
                  'Notifications',
                  () => push(const NotificationsScreen()),
                ),
                _icon(
                  context,
                  LucideIcons.circleUser,
                  'Profile',
                  () => SiteLink.profile.open(context),
                  selected: current == SiteLink.profile,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _link(BuildContext context, SiteLink link) {
    final selected = link == current;
    return Padding(
      padding: const EdgeInsets.only(right: 2),
      child: InkWell(
        key: Key('site-${link.name}'),
        borderRadius: BorderRadius.circular(20),
        onTap: () => link.open(context),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: selected ? AppColors.lightOrange : null,
          ),
          child: Text(
            link.label,
            style: _text(
              14,
              selected ? FontWeight.w700 : FontWeight.w500,
              selected ? AppColors.primaryDark : AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _icon(
    BuildContext context,
    IconData icon,
    String label,
    VoidCallback onTap, {
    bool selected = false,
  }) => IconButton(
    tooltip: tr(label),
    onPressed: onTap,
    icon: Icon(
      icon,
      size: 21,
      color: selected ? AppColors.primary : AppColors.textPrimary,
    ),
  );

  Widget _location(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(20),
    onTap: () async {
      final picked = await showLocationPicker(context);
      // A main page starts again, so its lists fit the new place.
      final link = current;
      if (picked == null || !context.mounted || link == null) return;
      if (link != SiteLink.home && page?.runtimeType == link.page.runtimeType) {
        link.open(context);
      }
    },
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Row(
        children: [
          const Icon(LucideIcons.mapPin, size: 17, color: AppColors.primary),
          const SizedBox(width: 5),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 170),
            child: ListenableBuilder(
              listenable: LocationService.instance,
              builder: (_, _) => Text(
                LocationService.instance.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _text(13, FontWeight.w600),
              ),
            ),
          ),
          const Icon(
            LucideIcons.chevronDown,
            size: 15,
            color: AppColors.textMuted,
          ),
        ],
      ),
    ),
  );
}

/// The end of the main pages: where everything is, and the legal pages.
class SiteFooter extends StatelessWidget {
  const SiteFooter({super.key, this.login = true});

  /// False before the login: only the pages everybody may read.
  final bool login;

  @override
  Widget build(BuildContext context) {
    void push(Widget page) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    Widget column(String title, List<(String, VoidCallback)> links) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: _text(14, FontWeight.w700)),
          const SizedBox(height: 8),
          for (final (label, open) in links)
            InkWell(
              onTap: open,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Text(
                  label,
                  style: _text(13, FontWeight.w500, AppColors.textSecondary),
                ),
              ),
            ),
        ],
      ),
    );
    return Container(
      margin: const EdgeInsets.only(top: 48),
      padding: const EdgeInsets.fromLTRB(4, 32, 4, 24),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _Logo(size: 30),
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.only(right: 40),
                      child: Text(
                        'Shops, services and events in your neighbourhood.',
                        style: _text(
                          13,
                          FontWeight.w400,
                          AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (login) ...[
                column('Explore', [
                  for (final l in [
                    SiteLink.shops,
                    SiteLink.services,
                    SiteLink.events,
                  ])
                    (l.label, () => l.open(context)),
                ]),
                column('Account', [
                  ('My Bookings', () => SiteLink.bookings.open(context)),
                  ('Saved Items', () => push(const SavedItemsScreen())),
                  ('Passwala Pay', () => push(const WalletScreen())),
                ]),
              ],
              column('Help', [
                if (login) ('Help', () => push(const HelpSupportScreen())),
                ('About Passwala', () => push(const AboutPasswalaScreen())),
                ('Privacy Policy', () => push(const PrivacyPolicyScreen())),
                (
                  'Terms & Conditions',
                  () => push(const TermsConditionsScreen()),
                ),
              ]),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            '© ${DateTime.now().year} Passwala',
            style: _text(12, FontWeight.w500, AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}

/// "Everything you need, near you." in large letters.
class SiteHeadline extends StatelessWidget {
  const SiteHeadline({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) => RichText(
    text: TextSpan(
      style: _text(
        size,
        FontWeight.w800,
      ).copyWith(height: 1.18, letterSpacing: -1),
      children: const [
        TextSpan(text: 'Everything You Need,\n'),
        TextSpan(
          text: 'Near You.',
          style: TextStyle(color: AppColors.primary),
        ),
      ],
    ),
  );
}

/// The picture beside the login form.
class SiteWelcome extends StatelessWidget {
  const SiteWelcome({super.key});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(gradient: AppColors.nightGradient),
    child: Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(48, 32, 32, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.of(context).maybePop(),
                    child: const _Logo(),
                  ),
                  const Spacer(),
                  const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SiteHeadline(size: 38),
                  ),
                  const SizedBox(height: 12),
                  Flexible(
                    child: Text(
                      'Shops, services and events in your neighbourhood.',
                      style: _text(15, FontWeight.w500, AppColors.textSecondary),
                    ),
                  ),
                  const Spacer(),
                ],
              ),
            ),
          ),
          const SiteScene(Scene.shops, height: 300),
        ],
      ),
    ),
  );
}

/// One of the app's drawings, melting into the page above it.
class SiteScene extends StatelessWidget {
  const SiteScene(this.scene, {super.key, required this.height});

  final Scene scene;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (r) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.transparent, Colors.black],
        stops: [0, 0.4],
      ).createShader(r),
      child: SceneArt(scene),
    ),
  );
}

/// The first page of the website, before the login.
class SiteLanding extends StatelessWidget {
  const SiteLanding({super.key});

  @override
  Widget build(BuildContext context) {
    void push(Widget page) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    Widget button(String label, Widget page, {bool main = false, bool big = false}) {
      final style = ButtonStyle(
        elevation: const WidgetStatePropertyAll(0),
        backgroundColor: WidgetStatePropertyAll(
          main ? AppColors.action : AppColors.surface,
        ),
        foregroundColor: WidgetStatePropertyAll(
          main ? AppColors.onAction : AppColors.textPrimary,
        ),
        side: main
            ? null
            : const WidgetStatePropertyAll(BorderSide(color: AppColors.border)),
        minimumSize: const WidgetStatePropertyAll(Size.zero),
        padding: WidgetStatePropertyAll(
          EdgeInsets.symmetric(
            horizontal: big ? 32 : 20,
            vertical: big ? 20 : 14,
          ),
        ),
        shape: const WidgetStatePropertyAll(StadiumBorder()),
      );
      return ElevatedButton(
        style: style,
        onPressed: () => push(page),
        child: Text(
          label,
          style: _text(
            big ? 15 : 13.5,
            FontWeight.w700,
            main ? AppColors.onAction : AppColors.textPrimary,
          ),
        ),
      );
    }

    Widget card(Scene scene, String title, String text) => Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(height: 190, width: double.infinity, child: SceneArt(scene)),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: _text(18, FontWeight.w700)),
                const SizedBox(height: 4),
                Text(
                  text,
                  style: _text(13.5, FontWeight.w400, AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    const cards = [
      (Scene.shops, 'Shops', 'Local stores, nearest first.'),
      (Scene.services, 'Services', 'Trusted local professionals.'),
      (Scene.events, 'Events', 'Concerts, festivals, workshops and tours.'),
    ];
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          SiteHeader(
            menu: false,
            actions: [
              IconButton(
                tooltip: tr('Language'),
                onPressed: () => showLanguageSheet(context),
                icon: const Icon(Icons.translate_rounded, size: 21),
              ),
              const SizedBox(width: 8),
              button('Login', const LoginScreen()),
              const SizedBox(width: 10),
              button('Create Account', const SignUpScreen(), main: true),
            ],
          ),
          Expanded(
            child: SiteScroll(
              width: _wide,
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 28),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: SiteHeadline(size: 50),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Discover nearby shops, book trusted services and explore local events and offers – all in one place.',
                                style: _text(
                                  16,
                                  FontWeight.w400,
                                  AppColors.textSecondary,
                                ).copyWith(height: 1.5),
                              ),
                              const SizedBox(height: 28),
                              Wrap(
                                spacing: 12,
                                runSpacing: 12,
                                children: [
                                  button(
                                    'Login',
                                    const LoginScreen(),
                                    main: true,
                                    big: true,
                                  ),
                                  button(
                                    'Create Account',
                                    const SignUpScreen(),
                                    big: true,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 24),
                        Expanded(
                          child: Image.asset(
                            'assets/images/3d/home_hero_3d.webp',
                            height: 400,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 36),
                    SiteRow(
                      count: cards.length,
                      min: 200,
                      fill: true,
                      builder: (_, i, _) =>
                          card(cards[i].$1, cards[i].$2, cards[i].$3),
                    ),
                    const SiteFooter(login: false),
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
