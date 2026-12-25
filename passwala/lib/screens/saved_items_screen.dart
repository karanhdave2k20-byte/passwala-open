import 'package:passwala/theme/pass_theme.dart';
import 'package:passwala/constants/app_colors.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/feature_flags.dart';
import '../controllers/saved_items_controller.dart';
import 'explore_screen.dart';
import 'saved_events_movies_screen.dart';
import 'saved_products_screen.dart';
import 'saved_services_screen.dart';
import 'saved_shops_screen.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../widgets/anim_kit.dart';

class SavedItemsScreen extends StatefulWidget {
  const SavedItemsScreen({super.key});

  @override
  State<SavedItemsScreen> createState() => _SavedItemsScreenState();
}

class _SavedItemsScreenState extends State<SavedItemsScreen> {
  // Saved Items usually accessed under Profile / Personal tab
  String _selectedTab =
      'All'; // 'All', 'Shops', 'Products', 'Services', 'Events', 'Movies'

  @override
  void initState() {
    super.initState();
    SavedItemsController.instance.addListener(_onControllerChanged);
    SavedItemsController.instance.loadFromServer();
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    SavedItemsController.instance.removeListener(_onControllerChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 600;

    final controller = SavedItemsController.instance;
    final shopsCount = controller.savedShops.length;
    final productsCount = controller.savedProducts.length;
    final servicesCount = controller.savedServices.length;
    final eventsCount = controller.savedEvents.length;
    final moviesCount = controller.savedMovies.length;
    final totalCount = controller.totalCount;

    Widget body = Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 20,

        title: Text(
          'Saved Items',
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: AppColors.lightBg, height: 1),
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Notice Banner
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.lightOrange,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const PassColor(0xFFCDEBEC, 0xFF385152)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      LucideIcons.info,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Saved items are kept in your Passwala account.',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          height: 1.4,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Subtitle & Total Count
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Your Wishlist',
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Everything you love, all in one place.',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.lightOrange,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$totalCount saved',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // Filter Tabs (All, Shops, Products, Services, Events, Movies)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children:
                      [
                        'All',
                        'Shops',
                        'Products',
                        'Services',
                        'Events',
                        if (FeatureFlags.showMovies) 'Movies',
                      ].map((tab) {
                        final isSelected = _selectedTab == tab;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8.0),
                          child: FilterChip(
                            selected: isSelected,
                            label: Text(tab),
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
                              borderRadius: BorderRadius.circular(16),
                            ),
                            onSelected: (selected) {
                              setState(() => _selectedTab = tab);
                            },
                          ),
                        );
                      }).toList(),
                ),
              ),

              const SizedBox(height: 20),

              // Category Cards Grid / Overview
              Text(
                'Browse by Category',
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),

              Column(
                children: [
                  if (_selectedTab == 'All' || _selectedTab == 'Shops')
                    _buildCategoryCard(
                      icon: LucideIcons.store,
                      title: 'Shops & Stores',
                      count: shopsCount,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const SavedShopsScreen(),
                          ),
                        );
                      },
                    ),
                  if (_selectedTab == 'All' || _selectedTab == 'Products')
                    _buildCategoryCard(
                      icon: LucideIcons.shoppingBag,
                      title: 'Products & Groceries',
                      count: productsCount,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const SavedProductsScreen(),
                          ),
                        );
                      },
                    ),
                  if (_selectedTab == 'All' || _selectedTab == 'Services')
                    _buildCategoryCard(
                      icon: LucideIcons.hammer,
                      title: 'Home & Professional Services',
                      count: servicesCount,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const SavedServicesScreen(),
                          ),
                        );
                      },
                    ),
                  if (_selectedTab == 'All' || _selectedTab == 'Events')
                    _buildCategoryCard(
                      icon: LucideIcons.partyPopper,
                      title: 'Events & Experiences',
                      count: eventsCount,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const SavedEventsMoviesScreen(
                              initialTabIndex: 0,
                            ),
                          ),
                        );
                      },
                    ),
                  if (FeatureFlags.showMovies &&
                      (_selectedTab == 'All' || _selectedTab == 'Movies'))
                    _buildCategoryCard(
                      icon: LucideIcons.clapperboard,
                      title: 'Movies & Entertainment',
                      count: moviesCount,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const SavedEventsMoviesScreen(
                              initialTabIndex: 1,
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),

              const SizedBox(height: 24),

              // Recently Saved Section OR Clean Empty State
              if (totalCount == 0)
                _buildOverallEmptyState()
              else
                _buildRecentlySavedSection(controller),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const AppBottomNav(current: AppTab.profile),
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

  Widget _buildCategoryCard({
    required IconData icon,
    required String title,
    required int count,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.lightOrange,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: AppColors.primary, size: 22),
        ),
        title: Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        subtitle: Text(
          '$count items saved',
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
        ),
        trailing: const Icon(
          LucideIcons.chevronRight,
          size: 15,
          color: AppColors.textMuted,
        ),
      ),
    );
  }

  Widget _buildOverallEmptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          const EmptyIllustration(icon: LucideIcons.heart, size: 120),
          const SizedBox(height: 18),
          Text(
            'No Saved Items Yet',
            style: GoogleFonts.poppins(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Explore neighborhood stores, home services, and city events, and tap the heart icon to save your favourites for quick access.',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              height: 1.45,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: 170,
            height: 44,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const ExploreScreen(),
                  ),
                );
              },
              icon: const Icon(LucideIcons.compass, size: 18),
              label: Text(
                'Explore Now',
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              style: ElevatedButton.styleFrom(
                shadowColor: const Color(0x14000000),
                backgroundColor: AppColors.action,
                foregroundColor: AppColors.onAction,
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentlySavedSection(SavedItemsController controller) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Recently Saved in Session',
          style: GoogleFonts.poppins(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        // Display sample preview of actual saved items across categories
        ...controller.savedShops
            .take(2)
            .map(
              (shop) => _buildPreviewCard(
                category: 'Shop',
                title: shop.name,
                subtitle: shop.category,
                icon: LucideIcons.store,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const SavedShopsScreen(),
                    ),
                  );
                },
              ),
            ),
        ...controller.savedProducts
            .take(2)
            .map(
              (prod) => _buildPreviewCard(
                category: 'Product',
                title: prod.name,
                subtitle:
                    '₹${prod.price.toStringAsFixed(0)} • ${prod.category}',
                icon: LucideIcons.shoppingBasket,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const SavedProductsScreen(),
                    ),
                  );
                },
              ),
            ),
        ...controller.savedServices
            .take(2)
            .map(
              (serv) => _buildPreviewCard(
                category: 'Service',
                title: serv.name,
                subtitle: serv.serviceCategory,
                icon: LucideIcons.hammer,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const SavedServicesScreen(),
                    ),
                  );
                },
              ),
            ),
        ...controller.savedEvents
            .take(2)
            .map(
              (ev) => _buildPreviewCard(
                category: 'Event',
                title: ev.title,
                subtitle: ev.category,
                icon: LucideIcons.partyPopper,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          const SavedEventsMoviesScreen(initialTabIndex: 0),
                    ),
                  );
                },
              ),
            ),
        if (FeatureFlags.showMovies)
          ...controller.savedMovies
              .take(2)
              .map(
                (mov) => _buildPreviewCard(
                  category: 'Movie',
                  title: mov.title,
                  subtitle: mov.genre,
                  icon: LucideIcons.clapperboard,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) =>
                            const SavedEventsMoviesScreen(initialTabIndex: 1),
                      ),
                    );
                  },
                ),
              ),
      ],
    );
  }

  Widget _buildPreviewCard({
    required String category,
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: InkWell(
        onTap: onTap,
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.lightOrange,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          category,
                          style: GoogleFonts.poppins(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          title,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              LucideIcons.chevronRight,
              size: 14,
              color: AppColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}
