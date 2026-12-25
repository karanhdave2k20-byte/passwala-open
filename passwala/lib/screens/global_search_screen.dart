import 'package:passwala/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/feature_flags.dart';
import '../constants/app_colors.dart';
import '../models/search_model.dart';
import '../services/search_history_service.dart';
import 'community_home_screen.dart';
import 'events_home_screen.dart';
import 'movies_home_screen.dart';
import 'nearby_shops_screen.dart';
import 'recent_searches_screen.dart';
import 'rides_screen.dart';
import 'search_results_screen.dart';
import 'service_categories_screen.dart';
import 'shop_categories_screen.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Passwala – Screen 70: Global Search
///
/// Features:
/// 1. Header: "Search Passwala" with back action
/// 2. Large search input with search icon, clear button, and keyboard action
/// 3. Search category selector: All, Shops, Products, Services, Events, Movies
/// 4. Recent Searches section connected to in-memory SearchHistoryService
/// 5. Individual removal & Clear All with confirmation dialog
/// 6. "View All" link to Screen 73 (RecentSearchesScreen)
/// 7. Popular Categories section navigating to existing discovery screens
/// 8. Navigates cleanly to Screen 71 (SearchResultsScreen) on search
/// 9. Responsive desktop container wrapper
class GlobalSearchScreen extends StatefulWidget {
  final String? initialQuery;
  final String initialCategory;

  const GlobalSearchScreen({
    super.key,
    this.initialQuery,
    this.initialCategory = 'All',
  });

  @override
  State<GlobalSearchScreen> createState() => _GlobalSearchScreenState();
}

class _GlobalSearchScreenState extends State<GlobalSearchScreen> {
  late TextEditingController _searchController;
  late String _selectedCategory;

  final List<String> _categories = [
    'All',
    'Shops',
    'Products',
    'Services',
    'Events',
    if (FeatureFlags.showMovies) 'Movies',
  ];

  final List<Map<String, dynamic>> _popularCategories = const [
    {
      'title': 'Shops',
      'subtitle': 'Local stores & essentials',
      'icon': LucideIcons.store,
      'color': AppColors.primary,
      'screen': NearbyShopsScreen(),
    },
    {
      'title': 'Products',
      'subtitle': 'Discover products from nearby shops',
      'icon': LucideIcons.shoppingBag,
      'color': AppColors.primary,
      'screen': ShopCategoriesScreen(),
    },
    {
      'title': 'Services',
      'subtitle': 'Repairs, salon & home help',
      'icon': LucideIcons.wrench,
      'color': PassColor(0xFF9A5E00, 0xFFECBF79),
      'screen': ServiceCategoriesScreen(),
    },
    if (FeatureFlags.showRides)
      {
        'title': 'Rides',
        'subtitle': 'Cabs, autos & rentals',
        'icon': LucideIcons.car,
        'color': AppColors.primary,
        'screen': RidesScreen(),
      },
    if (FeatureFlags.showCommunity)
      {
        'title': 'Community',
        'subtitle': 'Neighbourhood chats & local groups',
        'icon': LucideIcons.users,
        'color': AppColors.primary,
        'screen': CommunityHomeScreen(),
      },
    {
      'title': 'Events',
      'subtitle': 'Festivals, music & sports',
      'icon': LucideIcons.partyPopper,
      'color': AppColors.primary,
      'screen': EventsHomeScreen(),
    },
    if (FeatureFlags.showMovies)
      {
        'title': 'Movies',
        'subtitle': 'Now showing & coming soon',
        'icon': LucideIcons.clapperboard,
        'color': AppColors.primary,
        'screen': MoviesHomeScreen(),
      },
  ];

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.initialQuery ?? '');
    _selectedCategory = widget.initialCategory;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _executeSearch(String query, {String? categoryOverride}) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;

    final targetCategory = categoryOverride ?? _selectedCategory;
    SearchHistoryService.instance.addSearch(trimmed, category: targetCategory);

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SearchResultsScreen(
          query: trimmed,
          initialCategory: targetCategory,
          filterConfig: SearchFilterConfig(category: targetCategory),
        ),
      ),
    );
  }

  void _confirmClearHistory() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Clear Recent Searches?',
          style: GoogleFonts.poppins(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        content: Text(
          'This will remove all your session search history. This action cannot be undone.',
          style: GoogleFonts.poppins(
            fontSize: 13.5,
            color: AppColors.textSecondary,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              'Cancel',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              SearchHistoryService.instance.clearHistory();
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(
              shadowColor: const Color(0x14000000),
              backgroundColor: const Color(0xFFC94F55),
              foregroundColor: AppColors.onAction,
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Text(
              'Clear All',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 600;

    final body = Scaffold(
      bottomNavigationBar: const AppBottomNav(current: AppTab.explore, followOrigin: true),
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,

        title: Text(
          'Search Passwala',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: AnimatedBuilder(
          animation: SearchHistoryService.instance,
          builder: (context, _) {
            final historyList = SearchHistoryService.instance.history;
            final recentItems = historyList.take(5).toList();

            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Search Bar Input
                  _buildSearchBar(),

                  const SizedBox(height: 16),

                  // Category Selector Chips
                  _buildCategoryChips(),

                  const SizedBox(height: 24),

                  // Recent Searches Section
                  if (recentItems.isNotEmpty) ...[
                    _buildRecentSearchesHeader(historyList.length),
                    const SizedBox(height: 8),
                    _buildRecentSearchesList(recentItems),
                    const SizedBox(height: 24),
                  ],

                  // Popular Categories
                  _buildPopularCategoriesSection(),

                  const SizedBox(height: 32),
                ],
              ),
            );
          },
        ),
      ),
    );

    if (isDesktop) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: Container(
            width: 410,
            height: 870,
            margin: const EdgeInsets.symmetric(vertical: 24),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(38),
              border: Border.all(color: AppColors.border, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: body,
          ),
        ),
      );
    }

    return body;
  }

  Widget _buildSearchBar() {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: AppColors.lightBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const SizedBox(width: 14),
          const Icon(LucideIcons.search, color: AppColors.primary, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _searchController,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onSubmitted: (val) => _executeSearch(val),
              style: GoogleFonts.poppins(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
              decoration: InputDecoration(
                hintText: _selectedCategory == 'All'
                    ? 'Search shops, products, services...'
                    : 'Search in $_selectedCategory...',
                hintStyle: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textMuted,
                ),
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
          if (_searchController.text.isNotEmpty)
            IconButton(
              icon: const Icon(
                LucideIcons.x,
                size: 18,
                color: AppColors.textSecondary,
              ),
              onPressed: () {
                _searchController.clear();
                setState(() {});
              },
            ),
          IconButton(
            icon: const Icon(
              LucideIcons.arrowRight,
              color: AppColors.primary,
              size: 20,
            ),
            onPressed: () => _executeSearch(_searchController.text),
            tooltip: tr('Search'),
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }

  Widget _buildCategoryChips() {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final cat = _categories[index];
          final isSelected = _selectedCategory == cat;

          return ChoiceChip(
            label: Text(
              cat,
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                color: isSelected ? AppColors.onPrimary : AppColors.textSecondary,
              ),
            ),
            selected: isSelected,
            selectedColor: AppColors.glow,
            backgroundColor: AppColors.lightBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(
                color: isSelected
                    ? AppColors.primary
                    : AppColors.border,
              ),
            ),
            showCheckmark: false,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            onSelected: (selected) {
              if (selected) {
                setState(() {
                  _selectedCategory = cat;
                });
              }
            },
          );
        },
      ),
    );
  }

  Widget _buildRecentSearchesHeader(int totalCount) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          'Recent Searches',
          style: GoogleFonts.poppins(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        Row(
          children: [
            if (totalCount > 5) ...[
              InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const RecentSearchesScreen(),
                    ),
                  );
                },
                child: Text(
                  'View All',
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
              const SizedBox(width: 14),
            ],
            InkWell(
              onTap: _confirmClearHistory,
              child: Text(
                'Clear All',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildRecentSearchesList(List<SearchHistoryItem> items) {
    return Column(
      children: items.map((item) {
        return InkWell(
          onTap: () {
            _searchController.text = item.query;
            _executeSearch(item.query, categoryOverride: item.category);
          },
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            child: Row(
              children: [
                const Icon(
                  LucideIcons.history,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.query,
                        style: GoogleFonts.poppins(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (item.category != 'All')
                        Text(
                          'in ${item.category}',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            color: AppColors.textMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(
                    LucideIcons.x,
                    size: 16,
                    color: AppColors.textMuted,
                  ),
                  onPressed: () {
                    SearchHistoryService.instance.removeByQuery(item.query);
                  },
                  tooltip: tr('Remove'),
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  padding: EdgeInsets.zero,
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPopularCategoriesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Popular Categories',
          style: GoogleFonts.poppins(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        Column(
          children: _popularCategories.map((cat) {
            final color = cat['color'] as Color;
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: AppColors.lightBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: ListTile(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => cat['screen'] as Widget),
                  );
                },
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                leading: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(cat['icon'] as IconData, color: color, size: 22),
                ),
                title: Text(
                  cat['title'] as String,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                subtitle: Text(
                  cat['subtitle'] as String,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
                trailing: const Icon(
                  LucideIcons.chevronRight,
                  size: 14,
                  color: AppColors.textMuted,
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}
