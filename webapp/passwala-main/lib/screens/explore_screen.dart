import 'package:passwala/theme/pass_theme.dart';
import '../widgets/pass_toon.dart';
import '../widgets/depth3d.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../widgets/motion.dart';
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/feature_flags.dart';
import '../services/api_service.dart';
import '../services/saved_replies.dart';
import '../services/location_service.dart';
import '../widgets/location_picker_sheet.dart';
import '../constants/app_colors.dart';
import '../models/event_model.dart';
import 'event_details_screen.dart';
import 'global_search_screen.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../widgets/web_frame.dart';
import '../widgets/site.dart';

/// Passwala – Screen 10: Explore Screen
///
/// Features:
/// 1. Top Header:
///    - Title: "Explore"
///    - Subtitle: "Discover everything around you."
///    - Passwala branding (P logo)
///    - Location indicator with interactive selection bottom sheet
/// 2. Search Section:
///    - Prominent interactive search bar
///    - Placeholder: "Search shops, services, rides, events..."
///    - Search icon & Clear-text action button
/// 3. Service Categories:
///    - Section: "Explore Categories"
///    - 6 categories in responsive grid:
///      1. Near Shops (Storefront, #FF6B00)
///      2. Services (Build/Tools, #F59E0B)
///      3. Ride (Car, #FF8A24)
///      4. Connect (People/Chat, #EA580C)
///      5. Shows & Movies (Ticket, #EC4899)
///      6. Events (Celebration, #F59E0B)
/// 4. Quick Discovery:
///    - Section: "Discover Around You"
///    - 3 cards: Nearby Places, Popular Services, Upcoming Events
/// 5. Featured Discovery Banner:
///    - Title: "Discover More. Experience More."
///    - Description: "Find places, people and experiences around you."
///    - Button: "Start Exploring"
/// 6. Popular Searches:
///    - Section: "Popular Searches"
///    - Chips: Grocery Stores, Electricians, Plumbers, Events, Beauty Services
///    - Tapping populates search input directly without fake results
/// 7. Bottom Navigation:
///    - 4 tabs: Home, Explore (Active), Bookings, Profile
///    - Tapping Home returns cleanly to HomeScreen
/// 8. Responsive Design:
///    - SafeArea, CustomScrollView with a pinned search bar, desktop frame (> 600px)
class ExploreScreen extends StatefulWidget {
  final String? initialLocation;
  final VoidCallback? onHomeTap;

  const ExploreScreen({super.key, this.initialLocation, this.onHomeTap});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen>
    with ReloadWhenFresh {
  @override
  void reloadFresh() => _loadEvents();

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  late String _selectedLocation;
  final int _selectedNavIndex = 1; // Explore tab is index 1

  @override
  void initState() {
    super.initState();
    _selectedLocation = LocationService.instance.label;
    _loadEvents();
    _searchController.addListener(() {
      setState(() {});
    });
  }

  List<Map<String, dynamic>> _events = const [];

  Future<void> _loadEvents() async {
    final r = await ApiService().getEvents();
    if (!mounted || !r.ok) return;
    setState(() {
      _events = [
        for (final e in (r.data['events'] as List? ?? const []).whereType<Map>().take(6))
          Map<String, dynamic>.from(e),
      ];
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _openSearch() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GlobalSearchScreen(
          initialQuery: _searchController.text.isNotEmpty
              ? _searchController.text
              : null,
        ),
      ),
    );
  }

  Future<void> _openLocationSelector() async {
    final picked = await showLocationPicker(context);
    if (picked != null && mounted) {
      setState(() => _selectedLocation = LocationService.instance.label);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final isDesktop = mediaQuery.size.width > 600 && !isSite(context);

    Widget content;
    if (_selectedNavIndex == 1) {
      content = _buildExploreTab();
    } else {
      content = _buildPlaceholderTab(_selectedNavIndex);
    }

    Widget body = Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(child: content),
      bottomNavigationBar: const AppBottomNav(current: AppTab.explore),
    );

    if (!isDesktop) {
      return body;
    }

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

  /// 1. Main Explore Tab Body
  Widget _buildExploreTab() {
    const pad = EdgeInsets.symmetric(horizontal: 16);
    return CustomScrollView(
      physics: const ClampingScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: pad,
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(height: isSite(context) ? 28 : 12),
                _buildTopHeader(),
                const SizedBox(height: 6),
              ],
            ),
          ),
        ),

        // Search bar stays at the top while the page scrolls.
        SliverPersistentHeader(
          pinned: true,
          delegate: _PinnedSearchDelegate(
            height: 72,
            child: Container(
              color: Colors.transparent,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: _buildSearchSection(),
            ),
          ),
        ),

        SliverPadding(
          padding: pad,
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 10),
                FadeSlideIn(index: 1, child: _buildMoods()),
                const SizedBox(height: 24),
                FadeSlideIn(index: 2, child: _buildHappeningSoon()),
                if (isSite(context)) const SiteFooter(),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// STEP 3: Top Header
  Widget _buildTopHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Passwala P Logo Mark
            if (!isSite(context)) Image.asset(
              'assets/images/passwala_p_logo.png',
              width: 38,
              height: 42,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) => Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.glow,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Center(
                  child: Text(
                    'P',
                    style: TextStyle(
                      color: AppColors.onPrimary,
                      fontWeight: FontWeight.w900,
                      fontSize: 20,
                    ),
                  ),
                ),
              ),
            ),
            if (!isSite(context)) const SizedBox(width: 10),

            // Header Titles
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Explore',
                    style: GoogleFonts.poppins(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                      letterSpacing: -0.4,
                    ),
                  ),
                  Text(
                    'All around you.',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),

            // Location Indicator Button (the website has it in its menu)
            if (!isSite(context)) GestureDetector(
              onTap: _openLocationSelector,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: AppColors.lightOrange.withValues(alpha: 0.8),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      LucideIcons.mapPin,
                      color: AppColors.primary,
                      size: 15,
                    ),
                    const SizedBox(width: 4),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 95),
                      child: Text(
                        _selectedLocation,
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(
                      LucideIcons.chevronDown,
                      color: AppColors.textSecondary,
                      size: 16,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// STEP 4: Search Section
  Widget _buildSearchSection() {
    final hasQuery = _searchController.text.isNotEmpty;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      height: 52,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _searchFocusNode.hasFocus
              ? AppColors.primary
              : AppColors.border,
          width: _searchFocusNode.hasFocus ? 1.5 : 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: _searchFocusNode.hasFocus
                ? AppColors.primary.withValues(alpha: 0.22)
                : Colors.black.withValues(alpha: 0.04),
            blurRadius: _searchFocusNode.hasFocus ? 16 : 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        focusNode: _searchFocusNode,
        readOnly: true,
        onTap: _openSearch,
        style: GoogleFonts.poppins(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
        decoration: InputDecoration(
          hintText: 'Search shops, services, events...',
          hintStyle: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: AppColors.textMuted,
          ),
          prefixIcon: const Icon(
            LucideIcons.search,
            color: AppColors.textSecondary,
            size: 22,
          ),
          suffixIcon: hasQuery
              ? IconButton(
                  icon: const Icon(
                    LucideIcons.x,
                    size: 18,
                    color: AppColors.textSecondary,
                  ),
                  tooltip: tr('Clear'),
                  onPressed: () {
                    _searchController.clear();
                    setState(() {});
                  },
                )
              : null,
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 14,
          ),
        ),
      ),
    );
  }

  /// STEP 5: Service Categories Grid
  /// "What are you in the mood for?": one tap searches for it. Different from
  /// the Home grid, which opens whole sections.
  Widget _buildMoods() {
    final moods = <(String, String, Toon, Color, Color, String)>[
      ('Hungry', 'Tiffin, sweets, snacks', Toon.chai, const PassColor(0xFFFFF0D6, 0xFF3C2F18), const PassColor(0xFFFBD9A6, 0xFF3A2D1A), 'food'),
      ('Fix something', 'Plumber, electrician', Toon.pano, const PassColor(0xFFE2F7EC, 0xFF20342A), const PassColor(0xFFB5E6CF, 0xFF21332B), 'plumber'),
      ('Glow up', 'Salon, spa, mehendi', Toon.dil, const PassColor(0xFFFDE8F0, 0xFF391B27), const PassColor(0xFFF6C3D6, 0xFF371D27), 'salon'),
      ('Learn', 'Tutors and classes', Toon.shodhu, const PassColor(0xFFE4F0FE, 0xFF1A293A), const PassColor(0xFFB8D5F8, 0xFF1C2939), 'tutor'),
      ('Stock up', 'Grocery and daily needs', Toon.thelo, const PassColor(0xFFE2F7EC, 0xFF20342A), const PassColor(0xFFB5E6CF, 0xFF21332B), 'grocery'),
      ('Feel better', 'Pharmacy and clinics', Toon.davai, const PassColor(0xFFFDE8F0, 0xFF391B27), const PassColor(0xFFF6C3D6, 0xFF371D27), 'pharmacy'),
      ('Party time', 'Garba, concerts, shows', Toon.tiko, const PassColor(0xFFF8DCC6, 0xFF38281C), const PassColor(0xFFEFC3A0, 0xFF3A2A1E), 'event'),
      ('Get fit', 'Gym, yoga, sports', Toon.dumbo, const PassColor(0xFFE4F0FE, 0xFF1A293A), const PassColor(0xFFB8D5F8, 0xFF1C2939), 'gym'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('In the mood for...', style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary, letterSpacing: -0.3)),
        const SizedBox(height: 4),
        Text('Tap a mood and see what is near you.', style: GoogleFonts.poppins(fontSize: 12.5, color: AppColors.textSecondary)),
        const SizedBox(height: 12),
        GridView.builder(
          key: const Key('explore-moods'),
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: moods.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: isSite(context) ? 4 : 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            mainAxisExtent: 84,
          ),
          itemBuilder: (context, i) {
            final m = moods[i];
            return PopIn(
              index: i,
              child: Tilt3D(
                  child: GestureDetector(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => GlobalSearchScreen(initialQuery: m.$6)),
                  ),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [m.$4, m.$5]),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 10, offset: const Offset(0, 5))],
                    ),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          right: -4,
                          bottom: -10,
                          child: PassToon(m.$3, size: 62),
                        ),
                        Padding(padding: const EdgeInsets.only(right: 60), child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(m.$1, maxLines: 1, style: GoogleFonts.poppins(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppColors.textPrimary))),
                            Text(m.$2, maxLines: 2, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins(fontSize: 10.5, height: 1.25, color: AppColors.textSecondary)),
                          ],
                        )),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  /// Live upcoming events (only shown when there are some).
  Widget _buildHappeningSoon() {
    if (_events.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Happening Soon',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 112,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: _events.length,
            separatorBuilder: (context, index) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final e = _events[index];
              final when = DateTime.tryParse(e['starts_at']?.toString() ?? '')
                  ?.toLocal();
              const months = [
                'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
                'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
              ];
              final date = when == null
                  ? ''
                  : '${when.day} ${months[when.month - 1]}';
              return Tilt3D(
                  child: GestureDetector(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => EventDetailsScreen(
                      event: EventModel.fromServer(e),
                      location: _selectedLocation,
                    ),
                  ),
                ),
                child: Container(
                  width: 220,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.lightOrange,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        date,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                      Text(
                        e['title']?.toString() ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        e['venue']?.toString() ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ));
            },
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }


  /// Placeholder View for Secondary Tabs (Bookings, Profile)
  Widget _buildPlaceholderTab(int index) {
    final titles = ['', '', 'My Bookings', 'My Profile'];
    final descriptions = [
      '',
      '',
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

/// Keeps the Explore search bar pinned under the status bar.
class _PinnedSearchDelegate extends SliverPersistentHeaderDelegate {
  final double height;
  final Widget child;

  _PinnedSearchDelegate({required this.height, required this.child});

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.background,
        boxShadow: overlapsContent || shrinkOffset > 0
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ]
            : const [],
      ),
      child: child,
    );
  }

  // The search bar shows focus and text, so always rebuild.
  @override
  bool shouldRebuild(covariant _PinnedSearchDelegate oldDelegate) => true;
}
