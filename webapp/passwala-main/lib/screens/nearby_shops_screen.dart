import 'package:passwala/theme/pass_theme.dart';
import '../widgets/depth3d.dart';
import '../widgets/motion.dart';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../services/location_service.dart';
import '../widgets/location_picker_sheet.dart';
import '../constants/app_colors.dart';
import '../constants/category_style.dart';
import '../controllers/saved_items_controller.dart';
import '../services/api_service.dart';
import '../services/saved_replies.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/near_radar_map.dart';
import 'package:latlong2/latlong.dart';
import 'shop_details_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../widgets/web_frame.dart';
import '../widgets/site.dart';

/// Passwala – Screen 13: Near Shops Screen
///
/// Features:
/// 1. Header Section:
///    - Title: "Near Shops"
///    - Subtitle: "Discover shops around your neighbourhood."
///    - Passwala branding (P logo) & back navigation
///    - Location selector with location pin, dropdown indicator & "Select your location"
/// 2. Search Shops Bar:
///    - "Search shops, products or categories..."
///    - Search icon, interactive text input, clear-text action
///    - Prepared for future search API integration without fabricated results
/// 3. Shop Categories:
///    - Horizontal scrollable category section with title "Shop Categories"
///    - 10 categories: Grocery, Fashion, Electronics, Pharmacy,
///      Bakery, Beauty, Stationery, Hardware, Other Shops
///    - Tinted background, interactive selection, selected state in Passwala orange (#FF6B00)
/// 4. Filter and Sort:
///    - Interactive filter chips: All Shops, Open Now, Nearest, Top Rated
///    - Active filter highlighted in #FF6B00
///    - UI state only, transparently displays data status notice without fake ratings
/// 5. Featured Shop Banner:
///    - Title: "Your Neighbourhood, Your Market"
///    - Subtitle: "Discover local shops and everything they offer."
///    - Button: "Explore Shops"
///    - Elegant orange gradient + custom vector shopping illustration
/// 6. Shop Listing Section:
///    - Title: "Shops Near You" & "Explore local businesses around your area."
///    - Reusable `ShopCard` widget and `ShopItem` data model
///    - Real API data only: when backend data is unavailable, renders premium empty state
/// 7. Shop Details Preview:
///    - Modal bottom sheet displaying verified metadata (name, image, category, address,
///      distance, opening hours, open/closed status, contact info, description)
/// 8. Location & Filter Bottom Sheet:
///    - Location section: Select Location, Search Area, Use Current Location (with permission explanation)
///    - Filter section: Shop Category, Open Now, Distance Range, Sorting Preference
///    - Clear All & Apply Filters actions
/// 9. Premium Empty State:
///    - Vector illustration (storefront & shopping bag in orange and white theme)
///    - "No Shops Available Yet" / "Select Your Location"
///    - Context-aware action buttons: "Select Location" / "Explore Other Categories"
/// 10. Bottom Navigation:
///    - Exactly 4 tabs: Home, Explore, Bookings, Profile
///    - Explore highlighted (index 1) as Near Shops is part of Discovery & Explore
///    - Navigates cleanly to HomeScreen, ExploreScreen, BookingsScreen, ProfileScreen
/// 11. Responsive Design:
///    - SafeArea, smooth scrolling, desktop mockup frame (> 600px)

// ==========================================
// DATA MODELS (API-READY)
// ==========================================

class ShopCategory {
  final String id;
  final String name;
  final IconData icon;

  const ShopCategory({
    required this.id,
    required this.name,
    required this.icon,
  });
}

class ShopItem {
  final String id;
  final String name;
  final String category;
  final String? imageUrl;
  final String? distance;
  final bool? isOpen;
  final double? rating;
  final int? reviewCount;
  final String? shortDescription;
  final String? address;
  final String? openingHours;
  final String? contactPhone;
  final String? contactEmail;
  final List<String>? availableServices;
  final bool isFavourite;
  final double? deliveryFee; // from the server, per order
  final double? latitude;
  final double? longitude;
  final double? serverDistanceKm; // worked out by the server for ?lat=&lng=

  /// Km from the selected location (null when either place is unknown).
  double? get distanceKm =>
      LocationService.instance.distanceKmTo(latitude, longitude) ??
      serverDistanceKm;

  /// "250 m" / "1.4 km" for small cards.
  String? get distanceShort {
    if (distance != null) return distance;
    final km = distanceKm;
    return km == null ? null : LocationService.formatKm(km);
  }

  String? get distanceText {
    if (distance != null) return distance;
    final km = distanceKm;
    return km == null ? null : '${LocationService.formatKm(km)} away';
  }

  const ShopItem({
    required this.id,
    required this.name,
    required this.category,
    this.imageUrl,
    this.distance,
    this.isOpen,
    this.rating,
    this.reviewCount,
    this.shortDescription,
    this.address,
    this.openingHours,
    this.contactPhone,
    this.contactEmail,
    this.availableServices,
    this.isFavourite = false,
    this.deliveryFee,
    this.latitude,
    this.longitude,
    this.serverDistanceKm,
  });

  /// From GET /api/app/shops.
  factory ShopItem.fromServer(Map<String, dynamic> s) {
    // '08:00:00' -> '08:00'
    String? hm(Object? t) {
      final v = t?.toString() ?? '';
      return v.length >= 5 ? v.substring(0, 5) : null;
    }

    final opens = hm(s['opens_at']);
    final closes = hm(s['closes_at']);
    bool? isOpen;
    if (opens != null && closes != null) {
      final now = TimeOfDay.now();
      final n = now.hour * 60 + now.minute;
      int mins(String t) =>
          int.parse(t.substring(0, 2)) * 60 + int.parse(t.substring(3, 5));
      final from = mins(opens);
      final to = mins(closes);
      // A shop open past midnight (22:00 - 02:00) is open late OR early.
      isOpen = from == to
          ? true
          : from < to
          ? n >= from && n < to
          : n >= from || n < to;
    }
    final category = s['category'] as Map<String, dynamic>?;
    return ShopItem(
      id: s['id'].toString(),
      name: s['name']?.toString() ?? '',
      category: category?['name']?.toString() ?? 'Shop',
      imageUrl: s['image_url']?.toString(),
      isOpen: isOpen,
      // A rating is shown only once someone has reviewed the shop.
      rating: ((s['rating_count'] as num?) ?? 0) > 0
          ? double.tryParse(s['rating']?.toString() ?? '')
          : null,
      reviewCount: s['rating_count'] as int?,
      serverDistanceKm: double.tryParse(s['distance_km']?.toString() ?? ''),
      latitude: double.tryParse(s['latitude']?.toString() ?? ''),
      longitude: double.tryParse(s['longitude']?.toString() ?? ''),
      shortDescription: s['description']?.toString(),
      address: [
        s['address'],
        s['city'],
      ].where((x) => x != null && x.toString().isNotEmpty).join(', '),
      openingHours: opens != null && closes != null ? '$opens - $closes' : null,
      contactPhone: s['phone']?.toString(),
      deliveryFee: double.tryParse(s['delivery_fee']?.toString() ?? ''),
    );
  }

  factory ShopItem.fromJson(Map<String, dynamic> json) {
    return ShopItem(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      category: json['category'] as String? ?? '',
      imageUrl: json['image_url'] as String?,
      distance: json['distance'] as String?,
      isOpen: json['is_open'] as bool?,
      rating: (json['rating'] as num?)?.toDouble(),
      reviewCount: json['review_count'] as int?,
      shortDescription: json['short_description'] as String?,
      address: json['address'] as String?,
      openingHours: json['opening_hours'] as String?,
      contactPhone: json['contact_phone'] as String?,
      contactEmail: json['contact_email'] as String?,
      availableServices: (json['available_services'] as List<dynamic>?)
          ?.map((e) => e.toString())
          .toList(),
      isFavourite: json['is_favourite'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'category': category,
      if (imageUrl != null) 'image_url': imageUrl,
      if (distance != null) 'distance': distance,
      if (isOpen != null) 'is_open': isOpen,
      if (rating != null) 'rating': rating,
      if (reviewCount != null) 'review_count': reviewCount,
      if (shortDescription != null) 'short_description': shortDescription,
      if (address != null) 'address': address,
      if (openingHours != null) 'opening_hours': openingHours,
      if (contactPhone != null) 'contact_phone': contactPhone,
      if (contactEmail != null) 'contact_email': contactEmail,
      if (availableServices != null) 'available_services': availableServices,
      'is_favourite': isFavourite,
    };
  }
}

// ==========================================
// SCREEN IMPLEMENTATION
// ==========================================

class NearbyShopsScreen extends StatefulWidget {
  final String? initialLocation;
  final String? initialCategory;
  final VoidCallback? onHomeTap;
  final VoidCallback? onExploreTap;
  final VoidCallback? onBookingsTap;
  final VoidCallback? onProfileTap;

  const NearbyShopsScreen({
    super.key,
    this.initialLocation,
    this.initialCategory,
    this.onHomeTap,
    this.onExploreTap,
    this.onBookingsTap,
    this.onProfileTap,
  });

  @override
  State<NearbyShopsScreen> createState() => _NearbyShopsScreenState();
}

typedef NearShopsScreen = NearbyShopsScreen;

class _NearbyShopsScreenState extends State<NearbyShopsScreen>
    with ReloadWhenFresh {
  @override
  void reloadFresh() => _loadShops();

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();

  late String _selectedLocation;
  int _selectedCategoryIndex = -1; // -1 represents all / no category filter
  int _selectedFilterIndex =
      0; // 0: All Shops, 1: Open Now, 2: Nearest, 3: Top Rated

  // Filter drawer/sheet temporary state
  bool _filterOpenNowOnly = false;
  String _filterDistanceRange = 'Any Distance';
  String _filterSortPreference = 'Nearest First';

  // 10 Specified Categories (Step 5)
  final List<ShopCategory> _categories = const [
    ShopCategory(
      id: 'grocery',
      name: 'Grocery',
      icon: LucideIcons.shoppingCart,
    ),
    ShopCategory(id: 'fashion', name: 'Fashion', icon: LucideIcons.shirt),
    ShopCategory(
      id: 'electronics',
      name: 'Electronics',
      icon: LucideIcons.monitorSmartphone,
    ),
    ShopCategory(
      id: 'pharmacy',
      name: 'Pharmacy',
      icon: LucideIcons.pill,
    ),
    ShopCategory(
      id: 'bakery',
      name: 'Bakery',
      icon: LucideIcons.croissant,
    ),
    ShopCategory(
      id: 'beauty',
      name: 'Beauty',
      icon: LucideIcons.sparkles,
    ),
    ShopCategory(
      id: 'stationery',
      name: 'Stationery',
      icon: LucideIcons.notebookPen,
    ),
    ShopCategory(
      id: 'hardware',
      name: 'Hardware',
      icon: LucideIcons.wrench,
    ),
    ShopCategory(
      id: 'other',
      name: 'Other Shops',
      icon: LucideIcons.store,
    ),
  ];

  // 4 Filter chips (Step 6)
  final List<String> _filterChips = const [
    'All Shops',
    'Open Now',
    'Nearest',
    'Top Rated',
  ];

  /// Backend shop items list.
  /// Strictly initialized as empty because backend API is not yet connected.
  /// Per STEP 8: "Use real API data only when available. Do not invent shop names,
  /// addresses, ratings, reviews, distances or opening hours. When backend data is
  /// unavailable, show the empty state instead of fabricated shop cards."
  List<ShopItem> _shops = [];
  bool _isLoadingShops = true;

  /// Shops within this distance of the selected location are shown.
  static const double nearbyRadiusKm = 15;

  Future<void> _loadShops() async {
    final here = LocationService.instance.current;
    final near = here != null && here.hasCoordinates;
    setState(() => _isLoadingShops = true);
    final r = await ApiService().getShops(
      lat: near ? here.latitude : null,
      lng: near ? here.longitude : null,
      radiusKm: near ? nearbyRadiusKm : null,
    );
    if (!mounted) return;
    setState(() {
      _isLoadingShops = false;
      if (r.ok) {
        _shops = (r.data['shops'] as List? ?? [])
            .map((x) => ShopItem.fromServer(Map<String, dynamic>.from(x)))
            .toList();
      }
    });
  }

  /// Shops matching the search box and the selected category.
  void _onLocationChanged() {
    if (!mounted) return;
    final label = LocationService.instance.label;
    if (label == _selectedLocation) return;
    setState(() => _selectedLocation = label);
    _loadShops(); // new place: show the shops near it
  }

  Future<void> _pickLocation() => showLocationPicker(context);

  /// Shop distance limit from the filter sheet, in km (null = any).
  double? get _maxKm => double.tryParse(
    RegExp(r'(\d+)').firstMatch(_filterDistanceRange)?.group(1) ?? '',
  );

  List<ShopItem> get _visibleShops {
    final list = _matchingShops;
    final openOnly = _filterOpenNowOnly || _selectedFilterIndex == 1;
    final maxKm = _maxKm;
    final filtered = list.where((s) {
      if (openOnly && s.isOpen != true) return false;
      final km = s.distanceKm;
      if (maxKm != null && km != null && km > maxKm) return false;
      return true;
    }).toList();

    int byDistance(ShopItem a, ShopItem b) => (a.distanceKm ?? double.infinity)
        .compareTo(b.distanceKm ?? double.infinity);
    int byRating(ShopItem a, ShopItem b) =>
        (b.rating ?? 0).compareTo(a.rating ?? 0);

    if (_selectedFilterIndex == 3) {
      filtered.sort(byRating);
    } else if (_selectedFilterIndex == 2) {
      filtered.sort(byDistance);
    } else if (_filterSortPreference == 'Top Rated') {
      filtered.sort(byRating);
    } else if (_filterSortPreference == 'Alphabetical') {
      filtered.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
    } else {
      filtered.sort(byDistance);
    }
    return filtered;
  }

  List<ShopItem> get _matchingShops {
    final q = _searchController.text.trim().toLowerCase();
    final cat = _selectedCategoryIndex == -1
        ? null
        : _categories[_selectedCategoryIndex].name.toLowerCase();
    return _shops.where((s) {
      if (q.isNotEmpty &&
          !s.name.toLowerCase().contains(q) &&
          !(s.shortDescription ?? '').toLowerCase().contains(q)) {
        return false;
      }
      if (cat != null &&
          !s.category.toLowerCase().contains(cat) &&
          !cat.contains(s.category.toLowerCase())) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  void initState() {
    super.initState();
    _selectedLocation = LocationService.instance.label;
    LocationService.instance.addListener(_onLocationChanged);
    if (widget.initialCategory != null) {
      final idx = _categories.indexWhere(
        (c) => c.name.toLowerCase() == widget.initialCategory!.toLowerCase(),
      );
      if (idx != -1) {
        _selectedCategoryIndex = idx;
      }
    }
    _searchController.addListener(() {
      setState(() {});
    });
    _loadShops();
  }

  @override
  void dispose() {
    LocationService.instance.removeListener(_onLocationChanged);
    _searchController.dispose();
    _searchFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // ==========================================
  // NAVIGATION HANDLERS (STEP 12 & 16)
  // ==========================================

  // ==========================================
  // BUILD METHOD (RESPONSIVE WRAPPER)
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final isDesktop = mediaQuery.size.width > 600 && !isSite(context);

    final content = Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header and search bar stay at the top; only the list scrolls.
            // On the website everything scrolls.
            if (!isSite(context)) Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // STEP 3: Header Section
                  _buildHeader(),
                  const SizedBox(height: 16),
                  // STEP 4: Search Shops Bar
                  _buildSearchBar(),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                controller: _scrollController,
                physics: const ClampingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isSite(context)) ...[
                      const SizedBox(height: 28),
                      _buildHeader(),
                      const SizedBox(height: 16),
                      _buildSearchBar(),
                    ],
                    const SizedBox(height: 22),

                    _buildHereCard(),
                    const SizedBox(height: 18),

                    // STEP 5: Shop Categories
                    _buildCategoriesSection(),

                    const SizedBox(height: 20),

                    // STEP 6: Filter and Sort
                    _buildFilterSection(),

                    const SizedBox(height: 20),

                    // STEP 7: Featured Shop Banner
                    _buildFeaturedBanner(),

                    const SizedBox(height: 24),

                    // STEP 8 & 11: Shop Listing Section & Empty State
                    _buildShopListingSection(),

                    if (isSite(context)) const SiteFooter(),
                    const SizedBox(height: 28),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const AppBottomNav(current: AppTab.explore, followOrigin: true),
    );

    if (!isDesktop) {
      return content;
    }

    // Centered mobile mock frame on desktop screens (> 600px)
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
            child: content,
          ),
        ),
      ),
    );
  }

  // ==========================================
  // STEP 3: HEADER SECTION
  // ==========================================

  Widget _buildHeader() {
    final hasSelectedLocation = _selectedLocation != 'Select your location';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top row: Brand Logo + Tune Action. No back button: Near Shops is a
        // main page, the bottom bar takes the user anywhere.
        if (!isSite(context)) Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                // Passwala Brand Mark (P logo)
                Image.asset(
                  'assets/images/passwala_p_logo.png',
                  width: 36,
                  height: 38,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.violetSoft, AppColors.secondary],
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Center(
                      child: Text(
                        'P',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w900,
                          fontSize: 20,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'PASSWALA',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),

            Row(
              children: [
                // Notification Icon
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.lightBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Center(
                    child: Icon(
                      LucideIcons.bell,
                      color: AppColors.textPrimary,
                      size: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // Filter button to open Bottom Sheet
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _showLocationAndFilterBottomSheet,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.lightOrange,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.2),
                      ),
                    ),
                    child: const Center(
                      child: Icon(
                        LucideIcons.slidersHorizontal,
                        color: AppColors.primary,
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),

        if (!isSite(context)) const SizedBox(height: 16),

        // Screen Title & Subtitle
        Text(
          'Near Shops',
          style: GoogleFonts.poppins(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Discover shops around you.',
          style: GoogleFonts.poppins(
            fontSize: 13.5,
            color: AppColors.textSecondary,
          ),
        ),

        if (!isSite(context)) const SizedBox(height: 12),

        // Location Selector Bar (the website has it in its menu)
        if (!isSite(context)) GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _pickLocation,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.lightBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  LucideIcons.mapPin,
                  size: 16,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    _selectedLocation,
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: hasSelectedLocation
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: hasSelectedLocation
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  LucideIcons.chevronDown,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // STEP 4: SEARCH SHOPS
  // ==========================================

  bool _refreshingHere = false;

  /// "You are here": the exact spot from the phone's GPS (geolocation), its
  /// address (reverse geocoding), the distance limit (geofence) and how many
  /// shops fall inside it (geospatial search). Shops are sorted by distance.
  Widget _buildHereCard() {
    final here = LocationService.instance.current;
    final acc = LocationService.instance.lastAccuracyM;
    final gps = here?.fromGps == true && here!.hasCoordinates;
    final maxKm = _maxKm;
    final visible = _visibleShops;
    final inside = visible.length;
    const radii = ['Within 1 km', 'Within 2 km', 'Within 5 km', 'Within 10 km', 'Any Distance'];

    // No point to centre on yet: ask for the location instead of a blank map.
    if (here == null || !here.hasCoordinates) {
      return Container(
        key: const Key('near-here'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [AppColors.lightOrange, AppColors.surface]),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const PassColor(0xFFCDEBEC, 0xFF385152)),
        ),
        child: Row(
          children: [
            const Icon(LucideIcons.radar, color: AppColors.primary, size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Turn on your location to see the shops around you on the map.',
                style: GoogleFonts.poppins(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              key: const Key('near-refresh'),
              onPressed: _refreshHere,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.action,
                foregroundColor: AppColors.onAction,
                shape: const StadiumBorder(),
              ),
              child: const Text('Locate me'),
            ),
          ],
        ),
      );
    }

    final center = LatLng(here.latitude!, here.longitude!);
    final radarShops = [
      for (final s in visible)
        if (s.latitude != null && s.longitude != null)
          RadarShop(
            id: s.id,
            name: s.name,
            point: LatLng(s.latitude!, s.longitude!),
            distanceKm: s.distanceKm,
            isOpen: s.isOpen,
          ),
    ];
    final nearestKm = visible.isEmpty ? null : visible.first.distanceKm;

    Widget glass({required Widget child, EdgeInsets? padding}) => Container(
      padding: padding ?? const EdgeInsets.fromLTRB(10, 8, 6, 8),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 14, offset: const Offset(0, 4)),
        ],
      ),
      child: child,
    );

    return Container(
      key: const Key('near-here'),
      height: 340,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const PassColor(0xFFCDEBEC, 0xFF385152), width: 1.2),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 20, offset: const Offset(0, 8)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: NearRadarMap(
              center: center,
              radiusKm: maxKm,
              shops: radarShops,
              onShopTap: _openShopById,
            ),
          ),
          // Top: where you are
          Positioned(
            left: 10,
            right: 10,
            top: 10,
            child: glass(
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: const BoxDecoration(color: AppColors.lightOrange, shape: BoxShape.circle),
                    child: const Icon(LucideIcons.locateFixed, size: 17, color: AppColors.primary),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          gps
                              ? 'You are here${acc != null ? ' · ±${acc.round()} m' : ''}'
                              : 'Your area',
                          style: GoogleFonts.poppins(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.primary),
                        ),
                        Text(
                          here.fullText.isEmpty ? 'Selected location' : here.fullText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(fontSize: 12.5, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                  _refreshingHere
                      ? const Padding(
                          padding: EdgeInsets.all(10),
                          child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2)),
                        )
                      : IconButton(
                          key: const Key('near-refresh'),
                          tooltip: tr('Find my exact location'),
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(LucideIcons.refreshCw, size: 18, color: AppColors.primary),
                          onPressed: _refreshHere,
                        ),
                  IconButton(
                    key: const Key('near-map-full'),
                    tooltip: tr('Full map'),
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(LucideIcons.maximize2, size: 18, color: AppColors.textPrimary),
                    onPressed: () => _openFullMap(center, radarShops),
                  ),
                ],
              ),
            ),
          ),
          // Bottom: distance + how many shops are inside
          Positioned(
            left: 10,
            right: 10,
            bottom: 10,
            child: glass(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const Icon(LucideIcons.radar, size: 15, color: AppColors.primary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          _isLoadingShops
                              ? 'Scanning for shops near you…'
                              : inside == 0
                              ? 'No shops ${maxKm == null ? 'near you' : 'within ${maxKm.round()} km'} yet'
                              : '$inside shop${inside == 1 ? '' : 's'} ${maxKm == null ? 'near you' : 'within ${maxKm.round()} km'}'
                                    '${nearestKm != null ? ' · nearest ${LocationService.formatKm(nearestKm)}' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: AppColors.lightBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        for (final r in radii)
                          Expanded(
                            child: GestureDetector(
                              key: Key('near-radius-$r'),
                              onTap: () => setState(() => _filterDistanceRange = r),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: const EdgeInsets.symmetric(vertical: 7),
                                decoration: BoxDecoration(
                                  color: _filterDistanceRange == r ? AppColors.glow : Colors.transparent,
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  r == 'Any Distance' ? 'Any' : r.replaceFirst('Within ', ''),
                                  style: GoogleFonts.poppins(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: _filterDistanceRange == r ? AppColors.onPrimary : AppColors.textPrimary,
                                  ),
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
          ),
        ],
      ),
    );
  }

  Future<void> _refreshHere() async {
    setState(() => _refreshingHere = true);
    await LocationService.instance.detect();
    if (!mounted) return;
    setState(() => _refreshingHere = false);
    _loadShops();
  }

  void _openShopById(String id) {
    final shop = _shops.where((s) => s.id == id).firstOrNull;
    if (shop == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ShopDetailsScreen(shop: shop)),
    );
  }

  /// The same radar, full screen, so the user can pan and zoom.
  void _openFullMap(LatLng center, List<RadarShop> shops) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,
            title: Text(
              'Shops on the map',
              style: GoogleFonts.poppins(fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ),
          bottomNavigationBar: const AppBottomNav(current: AppTab.explore, followOrigin: true),
          body: NearRadarMap(
            center: center,
            radiusKm: _maxKm,
            shops: shops,
            interactive: true,
            onShopTap: _openShopById,
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.lightBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _searchFocusNode.hasFocus
              ? AppColors.primary
              : AppColors.border,
          width: _searchFocusNode.hasFocus ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        focusNode: _searchFocusNode,
        style: GoogleFonts.poppins(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
        decoration: InputDecoration(
          hintText: 'Search shops or products...',
          hintStyle: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w400,
            color: AppColors.textMuted,
          ),
          prefixIcon: const Icon(
            LucideIcons.search,
            color: AppColors.primary,
            size: 21,
          ),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(
                    LucideIcons.x,
                    color: AppColors.textMuted,
                    size: 18,
                  ),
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

  // ==========================================
  // STEP 5: SHOP CATEGORIES
  // ==========================================

  Widget _buildCategoriesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Shop Categories',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            if (_selectedCategoryIndex != -1)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _selectedCategoryIndex = -1),
                child: Text(
                  'Show All',
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),

        // Horizontal Category Scroll
        SizedBox(
          height: 94,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: _categories.length,
            separatorBuilder: (context, index) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final cat = _categories[index];
              final isSelected = _selectedCategoryIndex == index;

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  setState(() {
                    if (_selectedCategoryIndex == index) {
                      _selectedCategoryIndex = -1; // toggle off
                    } else {
                      _selectedCategoryIndex = index;
                    }
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 82,
                  padding: const EdgeInsets.symmetric(
                    vertical: 10,
                    horizontal: 6,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.lightOrange
                        : AppColors.lightBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.border,
                      width: isSelected ? 1.6 : 1.0,
                    ),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ]
                        : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Builder(
                        builder: (_) {
                          final style = CategoryStyle.of(cat.name);
                          return Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: isSelected ? style.color : style.tint,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              style.icon,
                              size: 20,
                              color: isSelected ? AppColors.textPrimary : style.color,
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                      Text(
                        cat.name,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: isSelected
                              ? FontWeight.w800
                              : FontWeight.w600,
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // ==========================================
  // STEP 6: FILTER AND SORT
  // ==========================================

  Widget _buildFilterSection() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        children: List.generate(_filterChips.length, (index) {
          final isSelected = _selectedFilterIndex == index;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                setState(() => _selectedFilterIndex = index);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.glow : AppColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.border,
                    width: 1.0,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.08),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (index == 1) ...[
                      Container(
                        width: 7,
                        height: 7,
                        margin: const EdgeInsets.only(right: 6),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.surface
                              : const Color(0xFF2A855D),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                    Text(
                      _filterChips[index],
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w600,
                        color: isSelected
                            ? AppColors.onPrimary
                            : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  // ==========================================
  // STEP 7: FEATURED SHOP BANNER
  // ==========================================

  Widget _buildFeaturedBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.violetSoft, AppColors.violetDeep],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Background shopping vector elements
          Positioned(
            right: -10,
            bottom: -16,
            child: Opacity(
              opacity: 0.16,
              child: SizedBox(
                width: 120,
                height: 120,
                child: CustomPaint(painter: _ShopBannerIllustrationPainter()),
              ),
            ),
          ),

          // Banner Content
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Badge
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      LucideIcons.store,
                      color: AppColors.textPrimary,
                      size: 13,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Local Marketplaces',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // Title
              Text(
                'Discover Local Shops',
                style: GoogleFonts.poppins(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 4),

              // Description
              Text(
                'Find what you need around your neighbourhood.',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 14),

              // Explore Shops Button
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  _searchFocusNode.requestFocus();
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Explore Shops',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        LucideIcons.arrowRight,
                        size: 14,
                        color: AppColors.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================
  // STEP 8 & 11: SHOP LISTING SECTION & EMPTY STATE
  // ==========================================

  Widget _buildShopListingSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Title & Subtitle
        Text(
          'Shops Near You',
          style: GoogleFonts.poppins(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Explore local businesses around your area.',
          style: GoogleFonts.poppins(
            fontSize: 12.5,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 16),

        // If backend shop list is empty, show the premium Empty State (Step 11)
        if (_isLoadingShops)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          )
        else if (_visibleShops.isEmpty)
          _buildEmptyState()
        else
          // Reusable Shop Cards (Step 8)
          SiteList(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _visibleShops.length,
            gap: 14,
            itemBuilder: (context, index) {
              final shop = _visibleShops[index];
              return ShopCard(
                shop: shop,
                // A website opens the page; the phone shows a quick look.
                onTap: () => isSite(context)
                    ? Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ShopDetailsScreen(shop: shop),
                        ),
                      )
                    : _showShopDetailsSheet(shop),
              );
            },
          ),
      ],
    );
  }

  // ==========================================
  // STEP 11: PREMIUM EMPTY STATE
  // ==========================================

  Widget _buildEmptyState() {
    final isLocationUnset = _selectedLocation == 'Select your location';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 34),
      decoration: BoxDecoration(
        color: AppColors.lightBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Storefront & Shopping Bag Vector Illustration
          const Image3D('icon_store', width: 130, height: 130),
          const SizedBox(height: 20),

          // Heading
          Text(
            isLocationUnset ? 'Select Your Location' : 'No Shops Available Yet',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),

          // Description
          Text(
            isLocationUnset
                ? 'Choose your neighbourhood to discover nearby shops, grocery stores, pharmacies and more.'
                : 'No Passwala shops within ${nearbyRadiusKm.round()} km of $_selectedLocation yet. Try another location, or check again soon.',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: AppColors.textSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 22),

          // Button
          SizedBox(
            height: 46,
            child: ElevatedButton.icon(
              onPressed: () {
                if (isLocationUnset) {
                  _pickLocation();
                } else {
                  // Reset filters and category selection
                  setState(() {
                    _selectedCategoryIndex = -1;
                    _selectedFilterIndex = 0;
                    _searchController.clear();
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Filters reset. You can browse categories above or select another location.',
                        style: GoogleFonts.poppins(fontSize: 12.5),
                      ),
                      backgroundColor: AppColors.action,
                      duration: const Duration(seconds: 2),
                    ),
                  );
                }
              },
              icon: Icon(
                isLocationUnset
                    ? LucideIcons.mapPin
                    : LucideIcons.store,
                size: 17,
              ),
              label: Text(
                isLocationUnset
                    ? 'Select Location'
                    : 'Explore Other Categories',
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: ElevatedButton.styleFrom(
                shadowColor: const Color(0x14000000),
                backgroundColor: AppColors.action,
                foregroundColor: AppColors.onAction,
                padding: const EdgeInsets.symmetric(horizontal: 22),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // STEP 9: SHOP DETAILS PREVIEW BOTTOM SHEET
  // ==========================================

  void _showShopDetailsSheet(ShopItem shop) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.82,
          ),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Drag Handle
              const SizedBox(height: 12),
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.lightBg,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Shop Image or Placeholder Vector
                      Container(
                        width: double.infinity,
                        height: 160,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: CategoryStyle.of(shop.category).gradient,
                          ),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child:
                            shop.imageUrl != null && shop.imageUrl!.isNotEmpty
                            ? ClipRRect(
                                borderRadius: BorderRadius.circular(16),
                                child: PassNetImage(
                                  shop.imageUrl!,
                                  fit: BoxFit.cover,
                                  cacheWidth: 800,
                                  errorBuilder: (context, error, stackTrace) =>
                                      Center(
                                        child: Icon(
                                          CategoryStyle.of(shop.category).icon,
                                          size: 56,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                ),
                              )
                            : Center(
                                child: Icon(
                                  CategoryStyle.of(shop.category).icon,
                                  size: 56,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                      ),
                      const SizedBox(height: 16),

                      // Category Badge & Status
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.lightOrange,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              shop.category,
                              style: GoogleFonts.poppins(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          if (shop.isOpen != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: shop.isOpen!
                                    ? const Color(0xFF2A855D).withValues(alpha: 0.1)
                                    : const Color(0xFFC94F55).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                shop.isOpen! ? 'Open Now' : 'Closed',
                                style: GoogleFonts.poppins(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: shop.isOpen!
                                      ? const PassColor(0xFF0B7F56, 0xFF79ECC3)
                                      : const PassColor(0xFFC2343C, 0xFFDF868B),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Shop Name
                      Text(
                        shop.name,
                        style: GoogleFonts.poppins(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),

                      // Rating & Distance (if available)
                      Row(
                        children: [
                          if (shop.rating != null) ...[
                            const Icon(
                              Icons.star_rounded,
                              size: 18,
                              color: Color(0xFFF2A516),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              shop.rating!.toStringAsFixed(1),
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            if (shop.reviewCount != null) ...[
                              const SizedBox(width: 4),
                              Text(
                                '(${shop.reviewCount} reviews)',
                                style: GoogleFonts.poppins(
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                            const SizedBox(width: 12),
                          ],
                          if (shop.distanceText != null) ...[
                            const Icon(
                              LucideIcons.navigation,
                              size: 14,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              shop.distanceText!,
                              style: GoogleFonts.poppins(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Description
                      if (shop.shortDescription != null &&
                          shop.shortDescription!.isNotEmpty) ...[
                        Text(
                          'About this shop',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          shop.shortDescription!,
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      // Address
                      if (shop.address != null && shop.address!.isNotEmpty) ...[
                        _buildDetailItem(
                          LucideIcons.mapPin,
                          'Address',
                          shop.address!,
                        ),
                        const SizedBox(height: 12),
                      ],

                      // Opening Hours
                      if (shop.openingHours != null &&
                          shop.openingHours!.isNotEmpty) ...[
                        _buildDetailItem(
                          LucideIcons.clock,
                          'Opening Hours',
                          shop.openingHours!,
                        ),
                        const SizedBox(height: 12),
                      ],

                      // Contact Info
                      if (shop.contactPhone != null &&
                          shop.contactPhone!.isNotEmpty) ...[
                        _buildDetailItem(
                          LucideIcons.phone,
                          'Phone',
                          shop.contactPhone!,
                        ),
                        const SizedBox(height: 12),
                      ],

                      // Available Services (Step 10)
                      if (shop.availableServices != null &&
                          shop.availableServices!.isNotEmpty) ...[
                        Text(
                          'Available Services',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: shop.availableServices!.map((service) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.lightBg,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                service,
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 16),
                      ],

                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),

              // Close Button
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ShopDetailsScreen(shop: shop),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      shadowColor: const Color(0x14000000),
                      backgroundColor: AppColors.action,
                      foregroundColor: AppColors.onAction,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 4,
                    ),
                    child: Text(
                      'View Shop & Products',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDetailItem(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.poppins(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ==========================================
  // STEP 10: LOCATION AND FILTER BOTTOM SHEET
  // ==========================================

  void _showLocationAndFilterBottomSheet() {
    final areaController = TextEditingController();
    int tempCategoryIndex = _selectedCategoryIndex;
    bool tempOpenNow = _filterOpenNowOnly;
    String tempDistance = _filterDistanceRange;
    String tempSort = _filterSortPreference;

    final distanceOptions = [
      'Within 2 km',
      'Within 5 km',
      'Within 10 km',
      'Any Distance',
    ];
    final sortOptions = ['Nearest First', 'Top Rated', 'Alphabetical'];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final bottomInset = (!kIsWeb && Platform.isIOS)
                ? MediaQuery.viewInsetsOf(ctx).bottom
                : 0.0;
            return Padding(
              padding: EdgeInsets.only(bottom: bottomInset),
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.88,
                ),
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 12),
                    // Drag Handle
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.lightBg,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Header with Title & Reset Action
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Location & Filters',
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              setSheetState(() {
                                areaController.clear();
                                tempCategoryIndex = -1;
                                tempOpenNow = false;
                                tempDistance = 'Any Distance';
                                tempSort = 'Nearest First';
                              });
                            },
                            child: Text(
                              'Clear All',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),
                    const Divider(height: 1, color: AppColors.border),

                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 16,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // SECTION: LOCATION
                            Text(
                              'Select Location',
                              style: GoogleFonts.poppins(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),

                            // Area Search Field
                            TextField(
                              controller: areaController,
                              style: GoogleFonts.poppins(fontSize: 13),
                              decoration: InputDecoration(
                                hintText:
                                    'Search area, neighbourhood or landmark...',
                                hintStyle: GoogleFonts.poppins(
                                  fontSize: 13,
                                  color: AppColors.textMuted,
                                ),
                                prefixIcon: const Icon(
                                  LucideIcons.search,
                                  color: AppColors.primary,
                                  size: 20,
                                ),
                                filled: true,
                                fillColor: AppColors.lightBg,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: const BorderSide(
                                    color: AppColors.border,
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: const BorderSide(
                                    color: AppColors.border,
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: const BorderSide(
                                    color: AppColors.primary,
                                    width: 1.5,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),

                            // Use Current Location Action (with permission notice)
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                Navigator.of(ctx).pop();
                                _pickLocation();
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.lightOrange,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: AppColors.primary.withValues(
                                      alpha: 0.3,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      LucideIcons.locateFixed,
                                      size: 18,
                                      color: AppColors.primary,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Use Current Location',
                                            style: GoogleFonts.poppins(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.primary,
                                            ),
                                          ),
                                          Text(
                                            'Find shops near you with GPS',
                                            style: GoogleFonts.poppins(
                                              fontSize: 11,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(
                                      LucideIcons.chevronRight,
                                      size: 20,
                                      color: AppColors.primary,
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: 20),
                            const Divider(height: 1, color: AppColors.border),
                            const SizedBox(height: 18),

                            // SECTION: CATEGORY FILTER
                            Text(
                              'Shop Category',
                              style: GoogleFonts.poppins(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: List.generate(_categories.length, (
                                idx,
                              ) {
                                final cat = _categories[idx];
                                final isSelected = tempCategoryIndex == idx;
                                return ChoiceChip(
                                  label: Text(cat.name),
                                  selected: isSelected,
                                  selectedColor: AppColors.glow,
                                  backgroundColor: AppColors.lightBg,
                                  labelStyle: GoogleFonts.poppins(
                                    fontSize: 12,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: isSelected
                                        ? AppColors.onPrimary
                                        : AppColors.textPrimary,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    side: BorderSide(
                                      color: isSelected
                                          ? AppColors.primary
                                          : AppColors.border,
                                    ),
                                  ),
                                  showCheckmark: false,
                                  onSelected: (selected) {
                                    setSheetState(() {
                                      tempCategoryIndex = selected ? idx : -1;
                                    });
                                  },
                                );
                              }),
                            ),

                            const SizedBox(height: 20),

                            // SECTION: OPEN NOW TOGGLE
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.lightBg,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AppColors.border,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.access_time_filled_rounded,
                                        size: 18,
                                        color: PassColor(0xFF0B7F56, 0xFF79ECC3),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Open Now Only',
                                        style: GoogleFonts.poppins(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Switch(
                                    value: tempOpenNow,
                                    activeThumbColor: AppColors.onAction,
                                    activeTrackColor: AppColors.glow,
                                    onChanged: (val) {
                                      setSheetState(() => tempOpenNow = val);
                                    },
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 20),

                            // SECTION: DISTANCE RANGE
                            Text(
                              'Distance Range',
                              style: GoogleFonts.poppins(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: distanceOptions.map((opt) {
                                final isSelected = tempDistance == opt;
                                return ChoiceChip(
                                  label: Text(opt),
                                  selected: isSelected,
                                  selectedColor: AppColors.glow,
                                  backgroundColor: AppColors.lightBg,
                                  labelStyle: GoogleFonts.poppins(
                                    fontSize: 12,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: isSelected
                                        ? AppColors.onPrimary
                                        : AppColors.textPrimary,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    side: BorderSide(
                                      color: isSelected
                                          ? AppColors.primary
                                          : AppColors.border,
                                    ),
                                  ),
                                  showCheckmark: false,
                                  onSelected: (selected) {
                                    if (selected) {
                                      setSheetState(() => tempDistance = opt);
                                    }
                                  },
                                );
                              }).toList(),
                            ),

                            const SizedBox(height: 20),

                            // SECTION: SORTING PREFERENCE
                            Text(
                              'Sorting Preference',
                              style: GoogleFonts.poppins(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: sortOptions.map((opt) {
                                final isSelected = tempSort == opt;
                                return ChoiceChip(
                                  label: Text(opt),
                                  selected: isSelected,
                                  selectedColor: AppColors.glow,
                                  backgroundColor: AppColors.lightBg,
                                  labelStyle: GoogleFonts.poppins(
                                    fontSize: 12,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: isSelected
                                        ? AppColors.onPrimary
                                        : AppColors.textPrimary,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                    side: BorderSide(
                                      color: isSelected
                                          ? AppColors.primary
                                          : AppColors.border,
                                    ),
                                  ),
                                  showCheckmark: false,
                                  onSelected: (selected) {
                                    if (selected) {
                                      setSheetState(() => tempSort = opt);
                                    }
                                  },
                                );
                              }).toList(),
                            ),

                            const SizedBox(height: 24),
                          ],
                        ),
                      ),
                    ),

                    // Apply Filters Button
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 16,
                        ),
                        child: SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: ElevatedButton(
                            onPressed: () {
                              final typedArea = areaController.text.trim();
                              if (typedArea.isNotEmpty) _searchArea(typedArea);
                              setState(() {
                                _selectedCategoryIndex = tempCategoryIndex;
                                _filterOpenNowOnly = tempOpenNow;
                                _filterDistanceRange = tempDistance;
                                _filterSortPreference = tempSort;
                              });
                              Navigator.of(ctx).pop();
                            },
                            style: ElevatedButton.styleFrom(
                              shadowColor: const Color(0x14000000),
                              backgroundColor: AppColors.action,
                              foregroundColor: AppColors.onAction,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              elevation: 4,
                            ),
                            child: Text(
                              'Apply Filters',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// Looks up an area typed in the filter sheet and makes it the location.
  Future<void> _searchArea(String text) async {
    final messenger = ScaffoldMessenger.of(context);
    final found = await LocationService.instance.search(text);
    if (found != null) {
      await LocationService.instance.set(found);
    } else {
      messenger.showSnackBar(
        SnackBar(
          content: Text('Could not find "$text". Try a city or pincode.'),
        ),
      );
    }
  }

  // ==========================================
  // STEP 12: BOTTOM NAVIGATION BAR (4 TABS)
  // ==========================================
}

// ==========================================
// REUSABLE SHOP CARD WIDGET (STEP 8)
// ==========================================

class ShopCard extends StatelessWidget {
  final ShopItem shop;
  final VoidCallback onTap;

  const ShopCard({super.key, required this.shop, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Shop Image or Placeholder
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: CategoryStyle.of(shop.category).tint,
                borderRadius: BorderRadius.circular(14),
              ),
              child: shop.imageUrl != null && shop.imageUrl!.isNotEmpty
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: PassNetImage(
                        shop.imageUrl!,
                        fit: BoxFit.cover,
                        // Decode a small copy: keeps the list scrolling smooth.
                        cacheWidth: 240,
                        errorBuilder: (context, error, stackTrace) => Center(
                          child: Icon(
                            CategoryStyle.of(shop.category).icon,
                            size: 32,
                            color: CategoryStyle.of(shop.category).color,
                          ),
                        ),
                      ),
                    )
                  : Center(
                      child: Icon(
                        CategoryStyle.of(shop.category).icon,
                        size: 32,
                        color: CategoryStyle.of(shop.category).color,
                      ),
                    ),
            ),
            const SizedBox(width: 14),

            // Shop Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          shop.name,
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (shop.isOpen != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: shop.isOpen!
                                    ? const Color(0xFF2A855D).withValues(alpha: 0.1)
                                    : const Color(0xFFC94F55).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                shop.isOpen! ? 'Open' : 'Closed',
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: shop.isOpen!
                                      ? const PassColor(0xFF0B7F56, 0xFF79ECC3)
                                      : const PassColor(0xFFC2343C, 0xFFDF868B),
                                ),
                              ),
                            ),
                          const SizedBox(width: 6),
                          ListenableBuilder(
                            listenable: SavedItemsController.instance,
                            builder: (context, _) {
                              final isSaved =
                                  SavedItemsController.instance.isShopSaved(
                                    shop.id,
                                  ) ||
                                  shop.isFavourite;
                              return GestureDetector(
                                onTap: () => SavedItemsController.instance
                                    .toggleShop(shop),
                                child: HeartBurst(
                                  active: isSaved,
                                  child: Icon(
                                    isSaved
                                        ? Icons.favorite_rounded
                                        : Icons.favorite_border_rounded,
                                    size: 18,
                                    color: isSaved
                                        ? const PassColor(0xFFC2343C, 0xFFDF868B)
                                        : AppColors.textMuted,
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),

                  // Category & Distance
                  Text(
                    '${shop.category}${shop.distance != null ? ' • ${shop.distance}' : ''}',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),

                  if (shop.address != null && shop.address!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      shop.address!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],

                  if (shop.shortDescription != null &&
                      shop.shortDescription!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      shop.shortDescription!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],

                  const SizedBox(height: 8),

                  // Rating & View Action
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (shop.rating != null) ...[
                              const Icon(
                                Icons.star_rounded,
                                size: 15,
                                color: Color(0xFFF2A516),
                              ),
                              const SizedBox(width: 3),
                              Text(
                                shop.rating!.toStringAsFixed(1),
                                style: GoogleFonts.poppins(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            if (shop.distanceShort != null) ...[
                              const Icon(
                                LucideIcons.navigation,
                                size: 13,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 2),
                              Flexible(
                                child: Text(
                                  shop.distanceShort!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.poppins(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Row(
                        children: [
                          Text(
                            'View Shop',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(width: 3),
                          const Icon(
                            LucideIcons.chevronRight,
                            size: 11,
                            color: AppColors.primary,
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// CUSTOM VECTOR PAINTERS (STEP 7 & STEP 11)
// ==========================================

/// Custom Vector Painter for Featured Shop Banner (Step 7)
class _ShopBannerIllustrationPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    // Stylized shopping bag
    final bagRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        size.width * 0.25,
        size.height * 0.35,
        size.width * 0.5,
        size.height * 0.55,
      ),
      const Radius.circular(8),
    );
    canvas.drawRRect(bagRect, paint);

    // Handle
    final handlePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(size.width * 0.5, size.height * 0.35),
        width: size.width * 0.26,
        height: size.height * 0.28,
      ),
      3.14159,
      3.14159,
      false,
      handlePaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

