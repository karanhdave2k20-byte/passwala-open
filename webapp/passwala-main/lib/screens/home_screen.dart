import 'package:passwala/theme/pass_theme.dart';
import '../widgets/depth3d.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../widgets/motion.dart';
import '../i18n/app_i18n.dart';
import 'package:flutter/services.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/feature_flags.dart';
import '../constants/app_colors.dart';
import '../widgets/passwala_service_icon.dart';
import '../widgets/service_illustration.dart';
import '../services/api_service.dart';
import '../services/saved_replies.dart';
import '../services/deep_links.dart';
import '../services/location_service.dart';
import '../services/notification_permission.dart';
import '../services/phone_alerts.dart';
import '../widgets/location_picker_sheet.dart';
import '../widgets/festival_card.dart';
import 'book_show_screen.dart';
import 'bookings_screen.dart';
import 'saved_items_screen.dart';
import 'wallet_screen.dart';
import 'communicate_screen.dart';
import 'events_home_screen.dart';
import 'event_details_screen.dart';
import '../models/event_model.dart';
import '../widgets/event_cards.dart';
import '../controllers/saved_items_controller.dart';
import 'global_search_screen.dart';
import 'notifications_screen.dart';
import 'nearby_shops_screen.dart';
import 'rides_screen.dart';
import 'rider_screen.dart';
import 'service_details_screen.dart';
import 'service_listing_screen.dart';
import 'services_screen.dart';
import 'shop_details_screen.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/language_button.dart';
import '../widgets/ride_hero_card.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../widgets/web_frame.dart';
import '../widgets/site.dart';

/// Passwala – Screen 09: Home Screen
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with ReloadWhenFresh {
  @override
  void reloadFresh() => _loadPopular();

  final int _selectedNavIndex = 0;
  final _location = LocationService.instance;
  String get _selectedLocation => _location.label;

  // The three core services first (Events, Near Shops, Services), then extras.
  final List<Map<String, dynamic>> _mainServices = const [
    {
      'title': 'Events',
      'tagline': "What's on",
      'art': ServiceArt.events,
      'icon': LucideIcons.partyPopper,
      'screen': EventsHomeScreen(),
    },
    {
      'title': 'Near Shops',
      'tagline': 'Stores nearby',
      'art': ServiceArt.shop,
      'icon': LucideIcons.store,
      'screen': NearbyShopsScreen(),
    },
    {
      'title': 'Services',
      'tagline': 'Trusted pros',
      'art': ServiceArt.services,
      'icon': LucideIcons.hammer,
      'screen': ServicesScreen(),
    },
    if (FeatureFlags.showRider)
    {
      'title': 'Rider',
      'tagline': 'Bike, auto, car',
      'art': ServiceArt.car,
      'icon': LucideIcons.bike,
      'screen': RiderScreen(),
    },
    if (FeatureFlags.showRides)
      {
        'title': 'Ride',
        'art': ServiceArt.car,
        'icon': LucideIcons.car,
        'screen': RidesScreen(),
      },
    if (FeatureFlags.showCommunity)
      {
        'title': 'Connect',
        'icon': Icons.people_alt_rounded,
        'screen': CommunicateScreen(),
      },
    if (FeatureFlags.showMovies)
      {
        'title': 'Shows & Movies',
        'icon': LucideIcons.ticket,
        'screen': BookShowScreen(),
      },
  ];

  /// Upcoming events for the Home spotlight (user's city first). Null while
  /// loading; the spotlight shows a plain entry card when there are none.
  List<EventModel>? _homeEvents;


  @override
  void initState() {
    super.initState();
    _location.addListener(_onLocationChanged);
    SavedItemsController.instance.loadFromServer();
    _initLocation();
    _loadPopular();
    _loadName();
    // A shared event link that opened the app: show that event now.
    WidgetsBinding.instance.addPostFrameCallback((_) => DeepLinks.openPending());
    _openAlert();
  }

  static bool _alertHandled = false;

  /// The app was opened by tapping a phone alert: show the notifications.
  Future<void> _openAlert() async {
    if (_alertHandled) return;
    _alertHandled = true;
    if (await PhoneAlerts.openedFromAlert() && mounted) _showNotificationSheet();
  }

  @override
  void dispose() {
    _location.removeListener(_onLocationChanged);
    super.dispose();
  }

  void _onLocationChanged() {
    if (!mounted) return;
    setState(() {});
    if (_location.hasLocation && !_location.isDetecting) _loadPopular();
  }

  /// Restore the saved location; on first use, find it with GPS once.
  Future<void> _initLocation() async {
    // First start: "Allow notifications?" then location, one after the other.
    await NotificationPermission.askOnce();
    await _location.load();
    if (!_location.hasLocation) {
      final result = await _location.detect();
      if (!result.ok && mounted) _openLocationSelector();
    }
  }

  /// "1.2 km away" when both places are known, otherwise the city.
  String _distanceOrCity(Map raw) {
    final km = _location.distanceKmTo(
      double.tryParse(raw['latitude']?.toString() ?? ''),
      double.tryParse(raw['longitude']?.toString() ?? ''),
    );
    if (km != null) return LocationService.formatKm(km);
    return raw['city']?.toString() ?? '';
  }

  Future<void> _loadPopular() async {
    final api = ApiService();
    final here = _location.current;
    final near = here != null && here.hasCoordinates;
    final results = await Future.wait([
      api.getShops(
        lat: near ? here.latitude : null,
        lng: near ? here.longitude : null,
        radiusKm: near ? 15 : null,
      ),
      api.getServices(city: _location.city),
      api.getEvents(limit: 20),
    ]);
    if (!mounted) return;
    final ev = results[2];
    setState(() {
      _homeEvents = ev.ok
          ? eventsCityFirst(
              (ev.data['events'] as List? ?? [])
                  .whereType<Map>()
                  .map((x) => EventModel.fromServer(Map<String, dynamic>.from(x)))
                  .toList(),
              _location.city,
            ).take(6).toList()
          : const [];
    });
    if (!results[0].ok || !results[1].ok) return;
    Map<String, dynamic> card(Map raw, String category, IconData icon) => {
      'title': raw['name']?.toString() ?? '',
      'category': category,
      // Shop: its category; service: who provides it.
      'subtitle': category == 'Services'
          ? (raw['provider_name']?.toString() ??
                (raw['category'] as Map?)?['name']?.toString() ??
                'Service')
          : ((raw['category'] as Map?)?['name']?.toString() ?? 'Shop'),
      'distance': _distanceOrCity(raw),
      'rating': (double.tryParse(raw['rating']?.toString() ?? '') ?? 0)
          .toStringAsFixed(1),
      'icon': icon,
      'raw': Map<String, dynamic>.from(raw),
    };
    final shops = (results[0].data['shops'] as List? ?? [])
        .take(8)
        .map((x) => card(x as Map, 'Near Shops', LucideIcons.store))
        .toList();
    final services = (results[1].data['services'] as List? ?? [])
        .take(8)
        .map((x) => card(x as Map, 'Services', LucideIcons.hammer))
        .toList();
    setState(() {
      _nearShops = shops;
      _nearServices = services;
    });
  }

  /// The signed-in user's first name (null when not logged in).
  String? _firstName;

  /// "Good evening, Karan" — or the plain welcome when no one is logged in.
  String get _greeting {
    final h = DateTime.now().hour;
    final part = h < 12
        ? 'Good morning'
        : h < 17
        ? 'Good afternoon'
        : 'Good evening';
    final name = (_firstName ?? '').trim();
    return name.isEmpty ? 'Welcome to Passwala' : '$part, $name';
  }

  Future<void> _loadName() async {
    final user = await ApiService().getCurrentUser();
    final full = user?['displayName']?.toString().trim() ?? '';
    if (!mounted || full.isEmpty) return;
    setState(() => _firstName = full.split(RegExp(r'\s+')).first);
  }

  List<Map<String, dynamic>> _nearShops = const [];
  List<Map<String, dynamic>> _nearServices = const [];

  void _showNotificationSheet() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
  }

  void _openLocationSelector() {
    showLocationPicker(context);
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final isDesktop = mediaQuery.size.width > 600 && !isSite(context);

    Widget screenContent;
    if (_selectedNavIndex == 0) {
      screenContent = _buildHomeTab();
    } else {
      screenContent = _buildPlaceholderTab(_selectedNavIndex);
    }

    Widget body = Scaffold(
      backgroundColor: Colors.transparent,
      body: _selectedNavIndex == 0
          ? AnnotatedRegion<SystemUiOverlayStyle>(
              value: PassTheme.bars,
              child: screenContent,
            )
          : SafeArea(child: screenContent),
      bottomNavigationBar: const AppBottomNav(current: AppTab.home),
    );

    if (!isDesktop) {
      return body;
    }

    // Centered mobile mock frame on desktop screens
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Center(
        child: Container(
          width: 410,
          height: 870,
          margin: const EdgeInsets.symmetric(vertical: 24),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(38),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 36,
                offset: const Offset(0, 16),
              ),
            ],
            border: Border.all(color: AppColors.border, width: 8),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: body,
          ),
        ),
      ),
    );
  }

  Widget _buildHomeTab() {
    final topInset = MediaQuery.of(context).padding.top;

    return CustomScrollView(
      physics: const ClampingScrollPhysics(),
      slivers: [
        if (isSite(context))
          SliverToBoxAdapter(child: _buildSiteHero())
        else
        SliverPersistentHeader(
          pinned: true,
          delegate: _HomeHeaderDelegate(
            topInset: topInset,
            top: Column(
              children: [
                _buildTopHeader(),
                const SizedBox(height: 10),
                _buildLocationSelector(),
              ],
            ),
            search: _buildSearchBar(),
            rings: [
              Positioned(top: -70, right: -50, child: Floating(distance: 7, child: _buildHeaderRing(210))),
              Positioned(bottom: -90, left: -60, child: Floating(distance: 9, duration: const Duration(seconds: 5), child: _buildHeaderRing(190, color: AppColors.glow))),
            ],
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 28),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              const FadeSlideIn(child: FestivalGreetingCard()),
              if (FeatureFlags.showRider) const FadeSlideIn(index: 1, child: RideHeroCard()),
              const SizedBox(height: 22),
              // Events lead the page: Passwala's main focus.
              FadeSlideIn(index: 2, child: _buildEventsSpotlight()),
              const SizedBox(height: 26),
              FadeSlideIn(index: 3, child: _buildServicesSection()),
              const SizedBox(height: 26),
              // Near Shop (2nd priority), then Service (3rd).
              if (_nearShops.isNotEmpty) ...[
                FadeSlideIn(
                  index: 4,
                  child: _buildNearRail(
                    title: 'Shops near you',
                    subtitle: 'Local stores, nearest first.',
                    items: _nearShops,
                    viewAll: const NearbyShopsScreen(),
                    keyName: 'shops',
                  ),
                ),
                const SizedBox(height: 26),
              ],
              if (_nearServices.isNotEmpty) ...[
                FadeSlideIn(
                  index: 5,
                  child: _buildNearRail(
                    title: 'Services near you',
                    subtitle: 'Trusted local professionals.',
                    items: _nearServices,
                    viewAll: const ServicesScreen(),
                    keyName: 'services',
                  ),
                ),
                const SizedBox(height: 26),
              ],
              FadeSlideIn(index: 6, child: _buildQuickDiscoverySection()),
              if (isSite(context)) const SiteFooter(),
            ]),
          ),
        ),
      ],
    );
  }

  /// The top of the website's home page: headline, search and a picture.
  Widget _buildSiteHero() => Container(
    margin: const EdgeInsets.fromLTRB(16, 24, 16, 0),
    padding: const EdgeInsets.fromLTRB(40, 28, 24, 28),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      gradient: AppColors.nightGradient,
      borderRadius: BorderRadius.circular(28),
    ),
    child: Row(
      children: [
        Expanded(
          flex: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _greeting,
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              const FittedBox(fit: BoxFit.scaleDown, child: SiteHeadline()),
              const SizedBox(height: 22),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: _buildSearchBar(),
              ),
            ],
          ),
        ),
        const SizedBox(width: 24),
        const Expanded(
          flex: 2,
          child: Center(
            child: Image3D('home_hero_3d', width: 300, height: 260),
          ),
        ),
      ],
    ),
  );

  /// A soft light behind the header (peach or aqua).
  Widget _buildHeaderRing(double size, {Color color = AppColors.violetDeep}) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color.withValues(alpha: 0.55),
              color.withValues(alpha: 0.0),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopHeader() {
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Image.asset(
            'assets/images/passwala_p_logo.png',
            fit: BoxFit.contain,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Gets a little smaller instead of being cut on narrow phones.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  _greeting,
                  maxLines: 1,
                  style: GoogleFonts.poppins(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    height: 1.3,
                  ),
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  'Discover more. Experience more.',
                  maxLines: 1,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.lime,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Semantics(
          button: true,
          label: 'Language',
          child: Material(
            color: Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              key: const Key('home-language'),
              onTap: () => showLanguageSheet(context),
              borderRadius: BorderRadius.circular(14),
              child: const SizedBox(
                width: 46,
                height: 46,
                child: Icon(
                  Icons.translate_rounded,
                  color: AppColors.textPrimary,
                  size: 22,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Semantics(
          button: true,
          label: 'Notifications',
          child: Material(
            color: Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              onTap: _showNotificationSheet,
              borderRadius: BorderRadius.circular(14),
              child: const SizedBox(
                width: 46,
                height: 46,
                child: Icon(
                  LucideIcons.bell,
                  color: AppColors.textPrimary,
                  size: 24,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLocationSelector() {
    return InkWell(
      onTap: _openLocationSelector,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            const Icon(
              LucideIcons.mapPin,
              color: AppColors.lime,
              size: 20,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                _location.isDetecting && !_location.hasLocation
                    ? 'Finding your location...'
                    : _selectedLocation,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 2),
            const Icon(
              LucideIcons.chevronDown,
              color: AppColors.textPrimary,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Pressable(scale: 0.98, child: Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const GlobalSearchScreen())),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          child: Row(
            children: [
              const Icon(
                LucideIcons.search,
                color: AppColors.primary,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Search shops, services, events...',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ));
  }

  Widget _buildSectionTitle(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
            height: 1.3,
          ),
        ),
        Text(
          subtitle,
          style: GoogleFonts.poppins(
            fontSize: 12.5,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildServicesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle(
          'Explore Services',
          'Everything around your neighbourhood.',
        ),
        const SizedBox(height: 14),
        GridView.builder(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: _mainServices.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: 136,
          ),
          itemBuilder: (context, index) {
            final category = _mainServices[index];

            return PopIn(index: index, child: Tilt3D(child: Material(
              color: AppColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: PassColor(0xFFCDEBEC, 0xFF385152)),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => category['screen'] as Widget,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    category['art'] != null
                        ? Floating(
                            distance: 3.5,
                            duration: Duration(milliseconds: 2200 + 350 * (index % 4)),
                            child: ServiceIllustration(
                              art: category['art'] as ServiceArt,
                            ),
                          )
                        : PasswalaServiceIcon(
                            icon: category['icon'] as IconData,
                          ),
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          category['title'] as String,
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                    if (category['tagline'] != null)
                      Text(
                        category['tagline'] as String,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 10.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            )));
          },
        ),
      ],
    );
  }

  void _openEvents() => Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => const EventsHomeScreen()));

  void _openEvent(EventModel e, {String? tag}) => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) =>
          EventDetailsScreen(event: e, location: e.city ?? _selectedLocation, heroTag: tag),
    ),
  );

  /// Events spotlight: the next event as a big banner plus a poster rail.
  /// With no published events it is a single entry card to the Events hub.
  Widget _buildEventsSpotlight() {
    final events = _homeEvents;
    if (events == null || events.isEmpty) return _buildFeaturedBanner();
    final lead = events.first;
    final rest = events.skip(1).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: _buildSectionTitle(
                'Events near you',
                'Concerts, festivals, workshops and tours.',
              ),
            ),
            TextButton(
              key: const Key('home-events-all'),
              onPressed: _openEvents,
              style: TextButton.styleFrom(foregroundColor: AppColors.primary),
              child: Text(
                'View all',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        EventHeroCard(
          event: lead,
          posterHeight: 250,
          heroTag: 'home-lead-${lead.id}',
          onTap: () => _openEvent(lead, tag: 'home-lead-${lead.id}'),
        ),
        if (rest.isNotEmpty && isSite(context)) ...[
          const SizedBox(height: 20),
          SiteRow(
            count: rest.length,
            builder: (_, i, width) => EventPosterCard(
              event: rest[i],
              width: width,
              heroTag: 'home-rail-${rest[i].id}',
              onTap: () => _openEvent(rest[i], tag: 'home-rail-${rest[i].id}'),
            ),
          ),
        ] else if (rest.isNotEmpty) ...[
          const SizedBox(height: 16),
          SizedBox(
            height: 262,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: rest.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (_, i) => EventPosterCard(
                event: rest[i],
                width: 160,
                heroTag: 'home-rail-${rest[i].id}',
                onTap: () =>
                    _openEvent(rest[i], tag: 'home-rail-${rest[i].id}'),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFeaturedBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primaryGradientStart,
            AppColors.primaryGradientEnd,
          ],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Events in your city',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Concerts, festivals, workshops and tours.',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: _openEvents,
                  style: ElevatedButton.styleFrom(
                    shadowColor: const Color(0x14000000),
                    elevation: 4,
                    backgroundColor: AppColors.surface,
                    foregroundColor: AppColors.primaryDark,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 10,
                    ),
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    'Explore events',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          const SizedBox(width: 130, height: 140, child: Image3D('home_hero_3d', width: 130, height: 140)),
        ],
      ),
    );
  }

  void _openPopular(Map<String, dynamic> item) {
    final raw = item['raw'] as Map<String, dynamic>;
    final page = item['category'] == 'Services'
        ? ServiceDetailsScreen(provider: ServiceProvider.fromServer(raw))
        : ShopDetailsScreen(shop: ShopItem.fromServer(raw));
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  /// "Shops near you" / "Services near you": real listings, photo when the
  /// business has one, rating only when real reviews exist.
  Widget _buildNearRail({
    required String title,
    required String subtitle,
    required List<Map<String, dynamic>> items,
    required Widget viewAll,
    required String keyName,
  }) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: _buildSectionTitle(title, subtitle)),
            TextButton(
              key: Key('home-$keyName-all'),
              onPressed: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => viewAll)),
              style: TextButton.styleFrom(foregroundColor: AppColors.primary),
              child: Text(
                'View all',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (isSite(context))
          SiteRow(
            count: items.length,
            height: 206,
            builder: (_, i, width) => _nearCard(items[i], width),
          )
        else
        SizedBox(
          height: 206,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) => _nearCard(items[i], 196),
          ),
        ),
      ],
    );
  }

  Widget _nearCard(Map<String, dynamic> item, double width) {
      final raw = item['raw'] as Map<String, dynamic>;
      final image = raw['image_url']?.toString();
      final reviews = (raw['rating_count'] as num?)?.toInt() ?? 0;
      return Pressable(
        child: GestureDetector(
          onTap: () => _openPopular(item),
          child: Container(
            width: width,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 104,
                  width: double.infinity,
                  child: image != null && image.startsWith('http')
                      ? PassNetImage(
                          image,
                          fit: BoxFit.cover,
                          cacheWidth: 400,
                          errorBuilder: (_, _, _) =>
                              _railArt(item['icon'] as IconData),
                        )
                      : _railArt(item['icon'] as IconData),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item['title'] as String,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item['subtitle'] as String,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          if ((item['distance'] as String).isNotEmpty) ...[
                            const Icon(
                              LucideIcons.mapPin,
                              size: 13,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 3),
                            Flexible(
                              child: Text(
                                item['distance'] as String,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                          ],
                          const Spacer(),
                          if (reviews > 0) ...[
                            const Icon(
                              Icons.star_rounded,
                              size: 15,
                              color: Color(0xFFF2A516),
                            ),
                            Text(
                              '${item['rating']} ($reviews)',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
  }

  /// Soft orange art when a business has no photo.
  Widget _railArt(IconData icon) => Container(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppColors.lightOrange, PassColor(0xFFBFE9EB, 0xFF223435)],
      ),
    ),
    child: Center(child: PasswalaServiceIcon(icon: icon, size: 44)),
  );

  Widget _buildQuickDiscoverySection() {
    // Personal shortcuts: different from "Explore Services" above.
    void open(Widget screen) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionTitle(
          'Your Shortcuts',
          'Your orders, saved items and Passwala Pay.',
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _buildDiscoveryCard(
                title: 'My Bookings',
                icon: LucideIcons.ticketCheck,
                color: const PassColor(0xFF2A66B8, 0xFF82ABE3),
                onTap: () => open(const BookingsScreen()),
              ),
            ),
            const SizedBox(width: 8),

            Expanded(
              child: _buildDiscoveryCard(
                title: 'Saved',
                icon: LucideIcons.heart,
                color: const PassColor(0xFFB92E63, 0xFFE184A8),
                onTap: () => open(const SavedItemsScreen()),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildDiscoveryCard(
                title: 'Passwala Pay',
                icon: LucideIcons.wallet,
                color: const PassColor(0xFF0B7F56, 0xFF79ECC3),
                onTap: () => open(const WalletScreen()),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDiscoveryCard({
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Pressable(child: GestureDetector(
      onTap: onTap,
      child: Container(
        height: 112,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border, width: 1.1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            const SizedBox(height: 16),
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Center(
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    height: 1.2,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    ));
  }

  /// Placeholder View for Secondary Bottom Nav Tabs (Explore, Bookings, Profile)
  Widget _buildPlaceholderTab(int index) {
    final titles = ['', 'Explore Passwala', 'My Bookings', 'My Profile'];
    final descriptions = [
      '',
      'Discover curated local shops, trending deals and happenings around your city.',
      (FeatureFlags.showRides ||
              FeatureFlags.showCommunity ||
              FeatureFlags.showMovies)
          ? 'Track your active rides, event passes, movie tickets and service appointments in one place.'
          : 'Track your event passes, orders and service appointments in one place.',
      'Manage your Passwala account details, saved addresses, preferences and security.',
    ];
    final icons = [
      LucideIcons.house,
      LucideIcons.compass,
      Icons.bookmark_border_rounded,
      LucideIcons.user,
    ];

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 74,
              height: 74,
              decoration: const BoxDecoration(
                color: AppColors.lightOrange,
                shape: BoxShape.circle,
              ),
              child: Icon(icons[index], size: 36, color: AppColors.primary),
            ),
            const SizedBox(height: 20),
            Text(
              titles[index],
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              descriptions[index],
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 13.5,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _HomeHeaderDelegate extends SliverPersistentHeaderDelegate {
  final double topInset;
  final Widget top;
  final Widget search;
  final List<Widget> rings;

  _HomeHeaderDelegate({
    required this.topInset,
    required this.top,
    required this.search,
    required this.rings,
  });

  static const double _topBlock = 112;
  static const double _searchBlock = 54;
  static const double _gap = 14;

  @override
  double get maxExtent => topInset + _gap + _topBlock + _searchBlock + 22;

  @override
  double get minExtent => topInset + 10 + _searchBlock + 12;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final range = maxExtent - minExtent;
    final t = (shrinkOffset / range).clamp(0.0, 1.0);

    return Container(
      clipBehavior: Clip.antiAlias,
      // Passwala NOIR: midnight navy with violet and cyan light.
      decoration: BoxDecoration(
        gradient: AppColors.nightGradient,
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(30 - 12 * t),
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.35 * t),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        children: [
          ...rings,
          Positioned(
            left: 16,
            right: 16,
            top: topInset + _gap - shrinkOffset,
            height: _topBlock,
            child: Opacity(
              opacity: (1 - t * 1.6).clamp(0.0, 1.0),
              child: IgnorePointer(ignoring: t > 0.5, child: top),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 12 + 10 * (1 - t),
            height: _searchBlock,
            child: search,
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _HomeHeaderDelegate old) => true;
}
