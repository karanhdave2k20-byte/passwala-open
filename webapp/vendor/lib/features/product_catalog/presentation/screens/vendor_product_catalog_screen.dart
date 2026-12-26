import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../../core/widgets/app_background.dart';
import '../../../../core/widgets/empty_illustration.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../vendor_registration/data/models/vendor_registration_draft.dart';
import '../../data/models/vendor_product_draft.dart';
import '../../data/vendor_catalog_store.dart';
import '../widgets/vendor_product_card.dart';
import 'vendor_add_product_screen.dart';
import 'vendor_edit_product_screen.dart';
import 'vendor_product_details_screen.dart';
import '../../../inventory/presentation/screens/vendor_inventory_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../dashboard/presentation/widgets/vendor_tab_router.dart';
import 'package:passwala_vendor/core/widgets/web_frame.dart';

/// SCREEN 31 – PRODUCT CATALOG
/// Central product listing and catalog management screen for Shop / Retail vendors.
class VendorProductCatalogScreen extends StatefulWidget {
  final VendorRegistrationDraft draft;

  const VendorProductCatalogScreen({super.key, required this.draft});

  @override
  State<VendorProductCatalogScreen> createState() =>
      _VendorProductCatalogScreenState();
}

class _VendorProductCatalogScreenState
    extends State<VendorProductCatalogScreen> {
  final TextEditingController _searchController = TextEditingController();
  int _selectedFilterIndex = 0;
  static const List<String> _filters = [
    'All Products',
    'Recently Added',
    'Drafts',
    'Inactive',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _navigateToAddProduct() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => VendorAddProductScreen(draft: widget.draft),
      ),
    );
    if (result == true && mounted) {
      setState(() {});
    }
  }

  void _navigateToProductDetails(VendorProductDraft product) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) =>
            VendorProductDetailsScreen(draft: widget.draft, product: product),
      ),
    );
    if (result == true && mounted) {
      setState(() {});
    }
  }

  void _navigateToEditProduct(VendorProductDraft product) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) =>
            VendorEditProductScreen(draft: widget.draft, product: product),
      ),
    );
    if (result == true && mounted) {
      setState(() {});
    }
  }

  List<VendorProductDraft> _getFilteredProducts() {
    final allProducts = VendorCatalogStore.instance.products;
    final query = _searchController.text.trim().toLowerCase();

    var list = allProducts;

    // Filter by Tab
    if (_selectedFilterIndex == 1) {
      // Recently added (sorted by createdAt desc)
      list = List.from(allProducts)
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    } else if (_selectedFilterIndex == 2) {
      // Drafts
      list = allProducts
          .where((p) => p.draftStatus == ProductDraftStatus.draft)
          .toList();
    } else if (_selectedFilterIndex == 3) {
      // Inactive
      list = allProducts
          .where((p) => p.draftStatus == ProductDraftStatus.inactive)
          .toList();
    }

    // Filter by Search Query
    if (query.isNotEmpty) {
      list = list.where((p) {
        final matchName = p.productName.toLowerCase().contains(query);
        final matchCategory = p.categoryName.toLowerCase().contains(query);
        final matchBrand = p.brandName?.toLowerCase().contains(query) ?? false;
        return matchName || matchCategory || matchBrand;
      }).toList();
    }

    return list;
  }

  @override
  Widget build(BuildContext context) {
    final businessTitle = widget.draft.businessName.isNotEmpty
        ? widget.draft.businessName
        : 'Retail Store';
    final filteredProducts = _getFilteredProducts();
    final totalDraftCount = VendorCatalogStore.instance.totalCount;

    return Scaffold(
      bottomNavigationBar: const VendorNav(1),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'My Products',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: VendorColors.primaryText,
              ),
            ),
            Text(
              '$businessTitle • $totalDraftCount ${totalDraftCount == 1 ? "Product" : "Products"}',
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: VendorColors.secondaryText,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.inventory_rounded,
              size: 22,
              color: VendorColors.primaryOrange,
            ),
            tooltip: tr('Inventory & Stock'),
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => VendorInventoryScreen(draft: widget.draft),
                ),
              );
              if (mounted) setState(() {});
            },
          ),
          IconButton(
            icon: const Icon(
              LucideIcons.circlePlus,
              size: 24,
              color: VendorColors.primaryOrange,
            ),
            tooltip: tr('Add Product'),
            onPressed: _navigateToAddProduct,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: AppBackground(
        showAmbientGlow: false,
        child: ResponsiveLayout(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Search Input Box
              Container(
                decoration: BoxDecoration(
                  color: VendorColors.cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: VendorColors.border),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.02),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (val) => setState(() {}),
                  style: GoogleFonts.poppins(fontSize: 13.5),
                  decoration: InputDecoration(
                    hintText: 'Search products by name or category...',
                    hintStyle: GoogleFonts.poppins(
                      fontSize: 13,
                      color: VendorColors.secondaryText,
                    ),
                    prefixIcon: const Icon(
                      LucideIcons.search,
                      size: 20,
                      color: VendorColors.secondaryText,
                    ),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(LucideIcons.x, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                            },
                          )
                        : null,
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // Filter Tabs
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _filters.asMap().entries.map((entry) {
                    final isSelected = _selectedFilterIndex == entry.key;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(entry.value),
                        selected: isSelected,
                        selectedColor: VendorColors.lightOrange,
                        backgroundColor: VendorColors.cardBg,
                        side: BorderSide(
                          color: isSelected
                              ? VendorColors.primaryOrange
                              : VendorColors.border,
                        ),
                        labelStyle: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isSelected
                              ? VendorColors.primaryOrange
                              : VendorColors.secondaryText,
                        ),
                        onSelected: (val) {
                          if (val) {
                            setState(() => _selectedFilterIndex = entry.key);
                          }
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),

              const SizedBox(height: 14),

              // Product List / Empty State
              Expanded(
                child: filteredProducts.isEmpty
                    ? _buildEmptyState()
                    : SiteList(
                        gap: 0,
                        itemCount: filteredProducts.length,
                        itemBuilder: (context, index) {
                          final p = filteredProducts[index];
                          return VendorProductCard(
                            product: p,
                            onTap: () => _navigateToProductDetails(p),
                            onEdit: () => _navigateToEditProduct(p),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: totalDraftCount > 0
          ? FloatingActionButton.extended(
              onPressed: _navigateToAddProduct,
              backgroundColor: VendorColors.action,
              icon: const Icon(LucideIcons.plus, color: VendorColors.onAction),
              label: Text(
                'Add Product',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w700,
                  color: VendorColors.onAction,
                ),
              ),
            )
          : null,
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const EmptyIllustration(
                icon: LucideIcons.shoppingBasket,
                accents: [
                  LucideIcons.tag,
                  LucideIcons.camera,
                  LucideIcons.indianRupee,
                  Icons.inventory_rounded,
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'No products yet',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: VendorColors.primaryText,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Add your products with a photo and price. Customers nearby will see them.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w400,
                  color: VendorColors.secondaryText,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 24),
              PrimaryButton(
                text: 'Add Your First Product',
                onPressed: _navigateToAddProduct,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
