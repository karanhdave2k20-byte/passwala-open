import 'package:passwala/constants/app_colors.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/feature_flags.dart';
import '../models/search_model.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class SearchFiltersScreen extends StatefulWidget {
  final SearchFilterConfig initialConfig;
  final List<String>? availableSubCategories;

  const SearchFiltersScreen({
    super.key,
    required this.initialConfig,
    this.availableSubCategories,
  });

  @override
  State<SearchFiltersScreen> createState() => _SearchFiltersScreenState();
}

class _SearchFiltersScreenState extends State<SearchFiltersScreen> {
  late String _category;
  String? _subCategory;
  late String _sortBy;
  late bool _openNowOnly;
  late bool _freeEventsOnly;

  final List<String> _categories = [
    'Shops',
    'Products',
    'Services',
    'Events',
    if (FeatureFlags.showMovies) 'Movies',
  ];

  @override
  void initState() {
    super.initState();
    _category = widget.initialConfig.category == 'All'
        ? 'Shops'
        : widget.initialConfig.category;
    _subCategory = widget.initialConfig.subCategory;
    _sortBy = widget.initialConfig.sortBy;
    _openNowOnly = widget.initialConfig.openNowOnly;
    _freeEventsOnly = widget.initialConfig.freeEventsOnly;

    // Reset sort if category doesn't support price sorting
    if (!_supportsPriceSorting(_category) &&
        (_sortBy == 'Price: Low to High' || _sortBy == 'Price: High to Low')) {
      _sortBy = 'Relevance';
    }
  }

  bool _supportsPriceSorting(String category) {
    return category == 'Products' ||
        category == 'Services' ||
        category == 'Events';
  }

  void _onCategoryChanged(String newCat) {
    setState(() {
      _category = newCat;
      _subCategory = null;
      if (!_supportsPriceSorting(newCat) &&
          (_sortBy == 'Price: Low to High' ||
              _sortBy == 'Price: High to Low')) {
        _sortBy = 'Relevance';
      }
      if (newCat != 'Shops') {
        _openNowOnly = false;
      }
      if (newCat != 'Events') {
        _freeEventsOnly = false;
      }
    });
  }

  void _resetAll() {
    setState(() {
      _subCategory = null;
      _sortBy = 'Relevance';
      _openNowOnly = false;
      _freeEventsOnly = false;
    });
  }

  SearchFilterConfig get _currentConfig => SearchFilterConfig(
    category: _category,
    subCategory: _subCategory,
    sortBy: _sortBy,
    openNowOnly: _openNowOnly,
    freeEventsOnly: _freeEventsOnly,
  );

  List<String> _getSubCategoriesForCategory(String cat) {
    if (widget.availableSubCategories != null &&
        widget.availableSubCategories!.isNotEmpty) {
      return ['All', ...widget.availableSubCategories!];
    }
    switch (cat) {
      case 'Shops':
        return [
          'All',
          'Grocery',
          'Fashion',
          'Electronics',
          'Pharmacy',
          'Bakery',
          'Beauty',
          'Hardware',
        ];
      case 'Products':
        return [
          'All',
          'Food',
          'Groceries',
          'Beverages',
          'Electronics',
          'Fashion',
          'Essentials',
        ];
      case 'Services':
        return [
          'All',
          'Home Cleaning',
          'Plumbing',
          'Electrician',
          'AC Repair',
          'Carpenter',
          'Painting',
          'Appliance Repair',
        ];
      case 'Events':
        return [
          'All',
          'Music',
          'Food',
          'Sports',
          'Education',
          'Business',
          'Cultural',
          'Family',
          'Community',
        ];
      case 'Movies':
        return [
          'All',
          'Action',
          'Comedy',
          'Drama',
          'Thriller',
          'Romance',
          'Horror',
          'Adventure',
          'Animation',
          'Sci-Fi',
        ];
      default:
        return ['All'];
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 600;
    final activeCount = _currentConfig.activeFilterCount;
    final subCategories = _getSubCategoriesForCategory(_category);

    Widget body = Scaffold(
      // The same bottom bar as Home, like every other page.
      bottomNavigationBar: const AppBottomNav(
        current: AppTab.explore,
        followOrigin: true,
      ),
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 20,
        leading: IconButton(
          icon: const Icon(
            LucideIcons.x,
            size: 22,
            color: AppColors.textPrimary,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Filters',
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: _resetAll,
            child: Text(
              'Reset All',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: AppColors.lightBg, height: 1),
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Search Category Selector
              _buildSectionTitle('Search Category'),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _categories.map((cat) {
                    final isSelected = _category == cat;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: FilterChip(
                        selected: isSelected,
                        label: Text(cat),
                        labelStyle: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isSelected
                              ? AppColors.onPrimary
                              : AppColors.textPrimary,
                        ),
                        backgroundColor: AppColors.surface,
                        selectedColor: AppColors.glow,
                        side: BorderSide(
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.border,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        onSelected: (selected) {
                          if (selected) {
                            _onCategoryChanged(cat);
                          }
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),

              const SizedBox(height: 24),

              // 2. Sub-Category / Genre
              _buildSectionTitle(
                _category == 'Movies' ? 'Genre' : '$_category Category',
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: subCategories.map((sub) {
                  final isSelected =
                      (_subCategory == null && sub == 'All') ||
                      (_subCategory == sub);
                  return ChoiceChip(
                    label: Text(sub),
                    selected: isSelected,
                    labelStyle: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: isSelected
                          ? AppColors.onPrimary
                          : AppColors.textPrimary,
                    ),
                    backgroundColor: AppColors.surface,
                    selectedColor: AppColors.glow,
                    side: BorderSide(
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.border,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    onSelected: (selected) {
                      if (selected) {
                        setState(() {
                          _subCategory = sub == 'All' ? null : sub;
                        });
                      }
                    },
                  );
                }).toList(),
              ),

              const SizedBox(height: 24),

              // 3. Category Specific Toggles
              if (_category == 'Shops') ...[
                _buildSectionTitle('Store Availability'),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Open Stores Only',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            'Show stores with confirmed open status',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      Switch.adaptive(
                        value: _openNowOnly,
                        activeTrackColor: AppColors.glow,
                        onChanged: (val) => setState(() => _openNowOnly = val),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ],

              if (_category == 'Events') ...[
                _buildSectionTitle('Admission Pricing'),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Free Events Only',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            'Show events with confirmed free admission',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      Switch.adaptive(
                        value: _freeEventsOnly,
                        activeTrackColor: AppColors.glow,
                        onChanged: (val) =>
                            setState(() => _freeEventsOnly = val),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ],

              // 4. Sort Options
              _buildSectionTitle('Sort Results By'),
              const SizedBox(height: 10),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    _buildSortTile('Relevance'),
                    const Divider(
                      height: 1,
                      indent: 16,
                      color: AppColors.border,
                    ),
                    _buildSortTile('Name A–Z'),
                    if (_supportsPriceSorting(_category)) ...[
                      const Divider(
                        height: 1,
                        indent: 16,
                        color: AppColors.border,
                      ),
                      _buildSortTile('Price: Low to High'),
                      const Divider(
                        height: 1,
                        indent: 16,
                        color: AppColors.border,
                      ),
                      _buildSortTile('Price: High to Low'),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 32),

              // Apply Filters Button
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context, _currentConfig);
                  },
                  style: ElevatedButton.styleFrom(
                    shadowColor: const Color(0x14000000),
                    backgroundColor: AppColors.action,
                    foregroundColor: AppColors.onAction,
                    elevation: 4,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    activeCount > 0
                        ? 'Apply Filters ($activeCount)'
                        : 'Apply Filters',
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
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

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: GoogleFonts.poppins(
        fontSize: 14.5,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
    );
  }

  Widget _buildSortTile(String sortOption) {
    final isSelected = _sortBy == sortOption;
    return ListTile(
      onTap: () => setState(() => _sortBy = sortOption),
      title: Text(
        sortOption,
        style: GoogleFonts.poppins(
          fontSize: 13.5,
          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          color: AppColors.textPrimary,
        ),
      ),
      trailing: Icon(
        isSelected
            ? Icons.radio_button_checked_rounded
            : Icons.radio_button_off_rounded,
        color: isSelected ? AppColors.primary : AppColors.textMuted,
        size: 20,
      ),
    );
  }
}
