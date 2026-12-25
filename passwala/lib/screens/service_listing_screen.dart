import '../widgets/depth3d.dart';
import '../widgets/motion.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../widgets/page_back.dart';
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../services/location_service.dart';
import '../constants/app_colors.dart';
import '../services/api_service.dart';
import '../services/saved_replies.dart';
import 'service_categories_screen.dart';
import 'service_details_screen.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Passwala – Reusable Service Provider Model
extension _Let<T> on T {
  R let<R>(R Function(T) f) => f(this);
}

class ServiceProvider {
  final String id;
  final String name;
  final String serviceCategory;
  final String? description;
  final String? imageUrl;
  final String? address;
  final String? distance;
  final double? rating;
  final int? reviewCount;
  final double? startingPrice;
  final String? priceUnit;
  final bool? isAvailable;
  final bool isVerified;
  final String? contactPhone;
  final String? workingHours;
  final List<String>? servicesOffered;
  final bool isFavourite;

  const ServiceProvider({
    required this.id,
    required this.name,
    required this.serviceCategory,
    this.description,
    this.imageUrl,
    this.address,
    this.distance,
    this.rating,
    this.reviewCount,
    this.startingPrice,
    this.priceUnit,
    this.isAvailable,
    this.isVerified = false,
    this.contactPhone,
    this.workingHours,
    this.servicesOffered,
    this.isFavourite = false,
    this.latitude,
    this.longitude,
    this.priceMax,
    this.inclusions,
    this.exclusions,
    this.serviceLocation,
    this.hours,
  });

  final double? latitude;
  final double? longitude;

  /// Top of the price range (null = one price).
  final double? priceMax;
  final String? inclusions;
  final String? exclusions;

  /// 'customer' (at your place), 'provider' (at theirs) or 'both'.
  final String? serviceLocation;

  /// {"mon": ["09:00", "18:00"], ...} — a missing day is closed.
  final Map<String, List<String>>? hours;

  static const _dayKeys = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
  static const _dayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  /// "09:00" → "9:00 AM"
  static String _ampm(String hhmm) {
    final p = hhmm.split(':');
    final h = int.tryParse(p[0]) ?? 0;
    final m = p.length > 1 ? p[1] : '00';
    return '${h % 12 == 0 ? 12 : h % 12}:$m ${h < 12 ? 'AM' : 'PM'}';
  }

  /// "Mon–Fri 9:00 AM – 6:00 PM\nSat 10:00 AM – 2:00 PM\nSun closed"
  static String? hoursText(Map<String, List<String>>? hours) {
    if (hours == null || hours.isEmpty) return null;
    final lines = <String>[];
    var i = 0;
    while (i < 7) {
      final span = hours[_dayKeys[i]];
      var j = i;
      while (j + 1 < 7 &&
          (hours[_dayKeys[j + 1]]?.join('-') ?? 'x') == (span?.join('-') ?? 'x')) {
        j++;
      }
      final days = i == j ? _dayShort[i] : '${_dayShort[i]}–${_dayShort[j]}';
      lines.add(
        span == null
            ? '$days closed'
            : '$days ${_ampm(span[0])} – ${_ampm(span[1])}',
      );
      i = j + 1;
    }
    return lines.join('\n');
  }

  /// Is the time [t] inside the working hours? True when no hours are set.
  bool opensAt(DateTime t) {
    final h = hours;
    if (h == null || h.isEmpty) return true;
    final span = h[_dayKeys[t.weekday - 1]];
    if (span == null) return false;
    int mins(String s) {
      final p = s.split(':');
      return (int.tryParse(p[0]) ?? 0) * 60 + (int.tryParse(p.length > 1 ? p[1] : '0') ?? 0);
    }

    final now = t.hour * 60 + t.minute;
    return now >= mins(span[0]) && now < mins(span[1]);
  }

  /// From GET /api/app/services.
  factory ServiceProvider.fromServer(Map<String, dynamic> v) {
    final category = v['category'] as Map<String, dynamic>?;
    final minutes = v['duration_min'] as int?;
    final rawHours = v['working_hours'];
    final hours = rawHours is Map
        ? {
            for (final e in rawHours.entries)
              if (e.value is List && (e.value as List).length == 2)
                '${e.key}': [for (final x in e.value as List) '$x'],
          }
        : null;
    final pricing = v['pricing_type']?.toString();
    String? str(Object? x) {
      final s = x?.toString().trim() ?? '';
      return s.isEmpty ? null : s;
    }

    return ServiceProvider(
      id: v['id'].toString(),
      name: v['name']?.toString() ?? '',
      serviceCategory: category?['name']?.toString() ?? 'Other Services',
      description: v['description']?.toString(),
      imageUrl: v['image_url']?.toString(),
      // The provider's address when given, else just the city.
      address: [str(v['address']), str(v['city'])]
          .whereType<String>()
          .join(', ')
          .trim()
          .let((s) => s.isEmpty ? null : s),
      latitude: (v['latitude'] as num?)?.toDouble(),
      longitude: (v['longitude'] as num?)?.toDouble(),
      priceMax: double.tryParse(v['price_max']?.toString() ?? ''),
      inclusions: str(v['inclusions']),
      exclusions: str(v['exclusions']),
      serviceLocation: str(v['service_location']),
      hours: hours,
      workingHours: hoursText(hours),
      // A rating is shown only once someone has reviewed it.
      rating: ((v['rating_count'] as num?) ?? 0) > 0
          ? double.tryParse(v['rating']?.toString() ?? '')
          : null,
      reviewCount: v['rating_count'] as int?,
      startingPrice: double.tryParse(v['base_price']?.toString() ?? ''),
      priceUnit: switch (pricing) {
        'hourly' => 'per hour',
        'quote' => 'starting estimate, final price on inspection',
        'starting_from' =>
          minutes != null ? 'starting price (~$minutes min)' : 'starting price',
        _ => minutes != null ? 'per visit (~$minutes min)' : 'per visit',
      },
      isAvailable: v['is_active'] == true,
      contactPhone: v['provider_phone']?.toString(),
      servicesOffered: [
        if ((v['name']?.toString() ?? '').isNotEmpty) v['name'].toString(),
      ],
    );
  }

  ServiceProvider copyWith({
    String? id,
    String? name,
    String? serviceCategory,
    String? description,
    String? imageUrl,
    String? address,
    String? distance,
    double? rating,
    int? reviewCount,
    double? startingPrice,
    String? priceUnit,
    bool? isAvailable,
    bool? isVerified,
    String? contactPhone,
    String? workingHours,
    List<String>? servicesOffered,
    bool? isFavourite,
  }) {
    return ServiceProvider(
      id: id ?? this.id,
      name: name ?? this.name,
      serviceCategory: serviceCategory ?? this.serviceCategory,
      description: description ?? this.description,
      imageUrl: imageUrl ?? this.imageUrl,
      address: address ?? this.address,
      distance: distance ?? this.distance,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
      startingPrice: startingPrice ?? this.startingPrice,
      priceUnit: priceUnit ?? this.priceUnit,
      isAvailable: isAvailable ?? this.isAvailable,
      isVerified: isVerified ?? this.isVerified,
      contactPhone: contactPhone ?? this.contactPhone,
      workingHours: workingHours ?? this.workingHours,
      servicesOffered: servicesOffered ?? this.servicesOffered,
      isFavourite: isFavourite ?? this.isFavourite,
      latitude: latitude,
      longitude: longitude,
      priceMax: priceMax,
      inclusions: inclusions,
      exclusions: exclusions,
      serviceLocation: serviceLocation,
      hours: hours,
    );
  }
}

/// Passwala – Screen 25: Service Listing Screen
///
/// Features:
/// 1. Dynamic Category Header:
///    - Reflects the active category filter (e.g. "Home Cleaning Services" or "All Local Services")
///    - Location indicator with neighbourhood selector
/// 2. Search Field:
///    - Client-side search filtering across provider name and services
/// 3. Horizontally Scrollable Category Filter Chips:
///    - Real-time category selection with Passwala orange active state
/// 4. Sort and Filter Toolbar:
///    - Sort options: Recommended, Nearest, Highest Rated, Price: Low to High
/// 5. Provider Listing Cards:
///    - Image thumbnail or vector icon placeholder
///    - Name, service type, and verified badge
///    - Address, distance, and verified rating (only when supplied)
///    - Starting price with unit and availability status
/// 6. Clean Empty State:
///    - "No Service Providers Yet" with custom illustration
///    - "Explore Other Categories" action routing back to Screen 24
/// 7. Responsive Desktop Wrapper (> 600px)
class ServiceListingScreen extends StatefulWidget {
  final String? initialCategory;
  final String? initialLocation;
  final List<ServiceProvider>? initialProviders;
  final VoidCallback? onHomeTap;
  final VoidCallback? onExploreTap;
  final VoidCallback? onBookingsTap;
  final VoidCallback? onProfileTap;

  const ServiceListingScreen({
    super.key,
    this.initialCategory,
    this.initialLocation,
    this.initialProviders,
    this.onHomeTap,
    this.onExploreTap,
    this.onBookingsTap,
    this.onProfileTap,
  });

  @override
  State<ServiceListingScreen> createState() => _ServiceListingScreenState();
}

class _ServiceListingScreenState extends State<ServiceListingScreen>
    with ReloadWhenFresh {
  @override
  void reloadFresh() => _loadFromServer();

  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  late String _selectedCategory;
  late String _selectedLocation;
  String _selectedSort = 'Recommended';
  bool _onlyAvailable = false;

  late List<ServiceProvider> _allProviders;
  late List<ServiceProvider> _filteredProviders;

  /// "All" plus Passwala's real service categories (from the server), so a
  /// chip always matches the category vendors' services are saved under.
  /// Before: a fixed list with names the server does not have
  /// ("Carpenter", "Appliance Repair"...), which always came up empty.
  List<String> _categoryFilterChips = const [
    'All',
    'Home Cleaning',
    'Electrician',
    'Plumbing',
    'Beauty & Salon',
    'AC Repair',
    'Mobile Repair',
    'Carpentry',
    'Painting',
    'Pest Control',
  ];

  Future<void> _loadCategories() async {
    final r = await ApiService().getCategories(kind: 'service');
    if (!mounted || !r.ok) return;
    final names = [
      for (final c in (r.data['categories'] as List? ?? []))
        if ((c as Map)['name'] != null) '${c['name']}',
    ];
    if (names.isEmpty) return;
    setState(() {
      _categoryFilterChips = ['All', ...names];
      // Keep a category opened from a tile even if it is spelled differently.
      if (_selectedCategory != 'All' && !names.contains(_selectedCategory)) {
        _selectedCategory = names.firstWhere(
          (n) => n.toLowerCase() == _selectedCategory.toLowerCase(),
          orElse: () => _selectedCategory,
        );
      }
    });
    _applyFiltersAndSort();
  }

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory ?? 'All';
    _selectedLocation = LocationService.instance.label;

    // Strict rule: initial provider list is empty until backend APIs are active.
    _allProviders = widget.initialProviders != null
        ? List<ServiceProvider>.from(widget.initialProviders!)
        : <ServiceProvider>[];
    _filteredProviders = List.from(_allProviders);

    _searchController.addListener(_applyFiltersAndSort);
    _applyFiltersAndSort();
    if (widget.initialProviders == null) _loadFromServer();
    _loadCategories();
  }

  Future<void> _loadFromServer() async {
    final r = await ApiService().getServices(
      city: LocationService.instance.city,
    );
    if (!mounted || !r.ok) return;
    _allProviders = (r.data['services'] as List? ?? [])
        .map((x) => ServiceProvider.fromServer(Map<String, dynamic>.from(x)))
        .toList();
    _applyFiltersAndSort();
  }

  @override
  void dispose() {
    _searchController.removeListener(_applyFiltersAndSort);
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _applyFiltersAndSort() {
    final query = _searchController.text.trim().toLowerCase();

    setState(() {
      _filteredProviders = _allProviders.where((provider) {
        // Search query
        if (query.isNotEmpty) {
          final matchesName = provider.name.toLowerCase().contains(query);
          final matchesCat = provider.serviceCategory.toLowerCase().contains(
            query,
          );
          if (!matchesName && !matchesCat) return false;
        }

        // Category filter
        if (_selectedCategory != 'All' &&
            provider.serviceCategory.trim().toLowerCase() !=
                _selectedCategory.trim().toLowerCase()) {
          return false;
        }

        // Available only filter
        if (_onlyAvailable && provider.isAvailable != true) {
          return false;
        }

        return true;
      }).toList();

      // Sort logic
      switch (_selectedSort) {
        case 'Highest Rated':
          _filteredProviders.sort(
            (a, b) => (b.rating ?? 0.0).compareTo(a.rating ?? 0.0),
          );
          break;
        case 'Price: Low to High':
          _filteredProviders.sort(
            (a, b) =>
                (a.startingPrice ?? 0.0).compareTo(b.startingPrice ?? 0.0),
          );
          break;
        case 'Nearest':
        case 'Recommended':
        default:
          break;
      }
    });
  }

  void _openSortBottomSheet() {
    final sortOptions = [
      'Recommended',
      'Nearest',
      'Highest Rated',
      'Price: Low to High',
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.lightBg,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Sort Providers By',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              ...sortOptions.map((opt) {
                final isSelected = _selectedSort == opt;
                return InkWell(
                  onTap: () {
                    Navigator.of(context).pop();
                    setState(() {
                      _selectedSort = opt;
                    });
                    _applyFiltersAndSort();
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    margin: const EdgeInsets.only(bottom: 6),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.lightOrange
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Text(
                          opt,
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.textPrimary,
                          ),
                        ),
                        const Spacer(),
                        if (isSelected)
                          const Icon(
                            Icons.check_rounded,
                            size: 18,
                            color: AppColors.primary,
                          ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  void _navigateToDetails(ServiceProvider provider) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ServiceDetailsScreen(
          provider: provider,
          onHomeTap: widget.onHomeTap,
          onExploreTap: widget.onExploreTap,
          onBookingsTap: widget.onBookingsTap,
          onProfileTap: widget.onProfileTap,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth > 600;

        Widget content = Scaffold(
          bottomNavigationBar: const AppBottomNav(current: AppTab.explore, followOrigin: true),
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Column(
              children: [
                // 1. Header Section
                _buildHeader(),

                // 2. Search Bar
                _buildSearchBar(),

                // 3. Category Filter Chips
                _buildCategoryFilterChips(),

                // 4. Sort & Filter Toolbar
                _buildToolbar(),

                // 5. Providers List or 6. Clean Empty State
                Expanded(
                  child: _filteredProviders.isEmpty
                      ? _buildEmptyState()
                      : _buildProvidersList(),
                ),
              ],
            ),
          ),
        );

        if (isDesktop) {
          return Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 480),
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border.all(color: AppColors.border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 20,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: content,
            ),
          );
        }

        return content;
      },
    );
  }

  // ==========================================
  // 1. HEADER SECTION
  // ==========================================

  Widget _buildHeader() {
    final title = _selectedCategory == 'All'
        ? 'All Local Services'
        : '$_selectedCategory Services';

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: const BoxDecoration(
        color: Colors.transparent,
        border: Border(bottom: BorderSide(color: AppColors.border, width: 1)),
      ),
      child: Row(
        children: [
          // Back Button
          const PageBack(),

          // Titles & Location
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      LucideIcons.mapPin,
                      size: 12,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        _selectedLocation,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                          color: AppColors.textSecondary,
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
    );
  }

  // ==========================================
  // 2. SEARCH BAR
  // ==========================================

  Widget _buildSearchBar() {
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: AppColors.lightBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            const Icon(
              LucideIcons.search,
              size: 20,
              color: AppColors.textSecondary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _searchController,
                focusNode: _searchFocusNode,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: 'Search service providers...',
                  hintStyle: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: AppColors.textMuted,
                  ),
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
            if (_searchController.text.isNotEmpty)
              GestureDetector(
                onTap: () {
                  _searchController.clear();
                  _applyFiltersAndSort();
                },
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    color: AppColors.lightBg,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    LucideIcons.x,
                    size: 14,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // 3. CATEGORY FILTER CHIPS
  // ==========================================

  Widget _buildCategoryFilterChips() {
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.only(bottom: 12),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: _categoryFilterChips.map((cat) {
            final isSelected = _selectedCategory == cat;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: InkWell(
                onTap: () {
                  setState(() {
                    _selectedCategory = cat;
                  });
                  _applyFiltersAndSort();
                },
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.glow
                        : AppColors.lightBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.border,
                    ),
                  ),
                  child: Text(
                    cat,
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: isSelected
                          ? AppColors.onPrimary
                          : AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // ==========================================
  // 4. SORT & FILTER TOOLBAR
  // ==========================================

  Widget _buildToolbar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(
        color: Colors.transparent,
        border: Border(bottom: BorderSide(color: AppColors.border, width: 1)),
      ),
      child: Row(
        children: [
          // Sort Button
          Flexible(
            flex: 10,
            child: InkWell(
              onTap: _openSortBottomSheet,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: AppColors.lightBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      LucideIcons.arrowUpDown,
                      size: 16,
                      color: AppColors.textPrimary,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        _selectedSort,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      LucideIcons.chevronDown,
                      size: 16,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(width: 8),

          // Available now toggle
          InkWell(
            onTap: () {
              setState(() {
                _onlyAvailable = !_onlyAvailable;
              });
              _applyFiltersAndSort();
            },
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: _onlyAvailable
                    ? AppColors.lightOrange
                    : AppColors.lightBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _onlyAvailable
                      ? AppColors.primary
                      : AppColors.border,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _onlyAvailable
                          ? AppColors.glow
                          : const Color(0xFF2A855D),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Available Now',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _onlyAvailable
                          ? AppColors.primary
                          : AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const Spacer(),

          if (_allProviders.isNotEmpty)
            Flexible(
              flex: 10,
              child: Text(
                '${_filteredProviders.length} found',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ==========================================
  // 5. PROVIDERS LIST
  // ==========================================

  Widget _buildProvidersList() {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      physics: const BouncingScrollPhysics(),
      itemCount: _filteredProviders.length,
      separatorBuilder: (ctx, i) => const SizedBox(height: 12),
      itemBuilder: (ctx, i) {
        final provider = _filteredProviders[i];
        return _ServiceProviderCard(
          provider: provider,
          onTap: () => _navigateToDetails(provider),
        );
      },
    );
  }

  // ==========================================
  // 6. CLEAN EMPTY STATE
  // ==========================================

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const PassMascot(mood: MascotMood.sad, size: 96),
            const SizedBox(height: 20),
            Text(
              'No Service Providers Yet',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'We are currently onboarding verified local professionals in this category. Please check again soon.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(
                    builder: (_) => ServiceCategoriesScreen(
                      initialLocation: _selectedLocation,
                      onHomeTap: widget.onHomeTap,
                      onExploreTap: widget.onExploreTap,
                      onBookingsTap: widget.onBookingsTap,
                      onProfileTap: widget.onProfileTap,
                    ),
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                shadowColor: const Color(0x14000000),
                backgroundColor: AppColors.action,
                foregroundColor: AppColors.onAction,
                elevation: 4,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                'Explore Other Categories',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// REUSABLE SERVICE PROVIDER CARD
// ==========================================

class _ServiceProviderCard extends StatelessWidget {
  final ServiceProvider provider;
  final VoidCallback onTap;

  const _ServiceProviderCard({required this.provider, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final hasImage =
        provider.imageUrl != null && provider.imageUrl!.trim().isNotEmpty;
    final hasRating = provider.rating != null;
    final hasDistance =
        provider.distance != null && provider.distance!.isNotEmpty;
    final hasPrice = provider.startingPrice != null;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Provider Avatar / Image
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 72,
                height: 72,
                color: AppColors.lightBg,
                child: hasImage
                    ? PassNetImage(
                        provider.imageUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (ctx, err, st) =>
                            _buildAvatarPlaceholder(),
                      )
                    : _buildAvatarPlaceholder(),
              ),
            ),

            const SizedBox(width: 12),

            // Provider Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          provider.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (provider.isVerified) ...[
                        const SizedBox(width: 4),
                        const Icon(
                          LucideIcons.badgeCheck,
                          size: 16,
                          color: AppColors.primary,
                        ),
                      ],
                    ],
                  ),

                  const SizedBox(height: 2),

                  // Service Category Pill
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.lightOrange,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      provider.serviceCategory,
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                  ),

                  const SizedBox(height: 6),

                  // Rating and Distance row
                  Row(
                    children: [
                      if (hasRating) ...[
                        const Icon(
                          Icons.star_rounded,
                          size: 14,
                          color: Color(0xFFF2A516),
                        ),
                        const SizedBox(width: 2),
                        Text(
                          provider.rating!.toStringAsFixed(1),
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        if (provider.reviewCount != null) ...[
                          const SizedBox(width: 2),
                          Text(
                            '(${provider.reviewCount})',
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ],
                      if (hasRating && hasDistance) ...[
                        const SizedBox(width: 8),
                        const Text(
                          '•',
                          style: TextStyle(color: AppColors.textMuted),
                        ),
                        const SizedBox(width: 8),
                      ],
                      if (hasDistance) ...[
                        const Icon(
                          LucideIcons.mapPin,
                          size: 12,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          provider.distance!,
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),

                  const SizedBox(height: 6),

                  // Starting price
                  if (hasPrice)
                    Text(
                      'Starting at ₹${provider.startingPrice!.toStringAsFixed(0)}${provider.priceUnit != null ? " / ${provider.priceUnit}" : ""}',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAvatarPlaceholder() {
    return Container(
      color: AppColors.lightOrange.withValues(alpha: 0.6),
      child: const Center(
        child: Icon(LucideIcons.user, size: 32, color: AppColors.primary),
      ),
    );
  }
}
