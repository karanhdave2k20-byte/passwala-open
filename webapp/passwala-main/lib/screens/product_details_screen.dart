import 'package:passwala/theme/pass_theme.dart';
import '../widgets/depth3d.dart';
import '../widgets/motion.dart';
import '../constants/feature_flags.dart';
import '../widgets/pass_anim.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/app_colors.dart';
import '../utils/quick_actions.dart';
import '../controllers/saved_items_controller.dart';
import '../services/api_service.dart';
import '../services/cart_service.dart';
import 'nearby_shops_screen.dart';
import 'product_listing_screen.dart';
import 'shop_details_screen.dart';
import 'shopping_cart_screen.dart';
import 'write_review_screen.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../widgets/web_frame.dart';

/// Passwala – Screen 18: Product Details Screen
///
/// Features:
/// 1. Product Image:
///    - Large image section with real image or Apple-inspired warm placeholder
///    - Floating back button, local favourite toggle, and share action
///    - Cart icon button in header with real-time cart badge
/// 2. Product Information:
///    - Product name, category badge, selling price, strikethrough original price
///    - Genuine discount pill, unit details, and availability status badge
/// 3. Quantity Selector:
///    - Minus / Plus controls with minimum constraint of 1
/// 4. Shop Information:
///    - Shop name, category, address, and interactive "View Shop" action linking to Screen 16
/// 5. About Product / Description:
///    - Clean typography with graceful fallback when description is missing
/// 6. Fixed Bottom Action Area:
///    - "Add to Cart" prominent primary orange button showing current subtotal
///    - Shared frontend cart integration via CartService
///    - SnackBar feedback with direct "View Cart" shortcut
/// 7. Responsive Desktop Wrapper:
///    - Max width constraint (480px) on wide displays
class ProductDetailsScreen extends StatefulWidget {
  final ProductItem product;
  final ShopItem? shop;
  final VoidCallback? onHomeTap;
  final VoidCallback? onExploreTap;
  final VoidCallback? onBookingsTap;
  final VoidCallback? onProfileTap;

  const ProductDetailsScreen({
    super.key,
    required this.product,
    this.shop,
    this.onHomeTap,
    this.onExploreTap,
    this.onBookingsTap,
    this.onProfileTap,
  });

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  late bool _isFavourite;
  int _quantity = 1;

  /// The shop that sells this product. Opened from Saved items or elsewhere
  /// without a shop, it is loaded from the server, since ordering needs it.
  ShopItem? _shop;
  bool _loadingShop = false;

  Future<void> _loadShop() async {
    if (_loadingShop ||
        !RegExp(r'^[0-9a-f-]{36}$').hasMatch(widget.product.id)) {
      return;
    }
    setState(() => _loadingShop = true);
    final r = await ApiService().getProduct(widget.product.id);
    if (!mounted) return;
    final product = r.ok ? r.data['product'] : null;
    final raw = product is Map ? product['shop'] : null;
    setState(() {
      _loadingShop = false;
      if (raw is Map) {
        _shop = ShopItem.fromServer(Map<String, dynamic>.from(raw));
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _shop = widget.shop;
    if (_shop == null) _loadShop();
    _isFavourite =
        SavedItemsController.instance.isProductSaved(widget.product.id) ||
        widget.product.isFavourite;
  }

  void _toggleFavourite() {
    SavedItemsController.instance.toggleProduct(widget.product);
    setState(() {
      _isFavourite = SavedItemsController.instance.isProductSaved(
        widget.product.id,
      );
    });

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _isFavourite
              ? '${widget.product.name} added to favourites'
              : '${widget.product.name} removed from favourites',
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: AppColors.onAction,
          ),
        ),
        backgroundColor: AppColors.action,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _handleShare() {
    final p = widget.product;
    QuickActions.share(
      [
        p.name,
        '₹${p.price.toStringAsFixed(0)}${p.unit == null ? '' : ' / ${p.unit}'}',
        if (_shop != null) 'at ${_shop!.name}',
        'Find it on the Passwala app.',
      ].join('\n'),
    );
  }

  void _incrementQuantity() {
    // Never more than the shop has (when it counts stock).
    if (_quantity >= widget.product.maxQuantity) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Only ${widget.product.maxQuantity} available.',
            style: GoogleFonts.poppins(fontSize: 13, color: AppColors.onAction),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    setState(() {
      _quantity++;
    });
  }

  void _decrementQuantity() {
    if (_quantity > 1) {
      setState(() {
        _quantity--;
      });
    }
  }

  void _openCart() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ShoppingCartScreen(
          onHomeTap: widget.onHomeTap,
          onExploreTap: widget.onExploreTap,
          onBookingsTap: widget.onBookingsTap,
          onProfileTap: widget.onProfileTap,
        ),
      ),
    );
  }

  void _addToCart() {
    if (!widget.product.isAvailable) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'This product is out of stock.',
            style: GoogleFonts.poppins(fontSize: 13, color: AppColors.onAction),
          ),
          backgroundColor: AppColors.action,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (_shop == null) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _loadingShop
                ? 'Loading the shop for this product, please try again in a moment.'
                : 'Could not load the shop for this product. Check your internet and try again.',
            style: GoogleFonts.poppins(fontSize: 13, color: AppColors.onAction),
          ),
          backgroundColor: AppColors.action,
          behavior: SnackBarBehavior.floating,
        ),
      );
      _loadShop();
      return;
    }
    CartService.instance.addItem(
      widget.product,
      shop: _shop,
      quantity: _quantity,
    );
    // The product flies from the Add button up to the cart icon.
    final size = MediaQuery.of(context).size;
    final top = MediaQuery.of(context).padding.top;
    playPassAnimOverlay(
      context,
      'add_to_cart',
      orElse: () => flyToCart(
        context,
        from: Offset(size.width * 0.68, size.height - 60),
        to: Offset(size.width - 44, top + 34),
      ),
    );

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(
              Icons.check_circle_rounded,
              color: AppColors.onAction,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Added $_quantity item${_quantity > 1 ? "s" : ""} to cart',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.onAction,
                ),
              ),
            ),
          ],
        ),
        action: SnackBarAction(
          label: 'View Cart',
          textColor: const PassColor(0xFF9A5E00, 0xFFECBF79),
          onPressed: _openCart,
        ),
        backgroundColor: AppColors.action,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _viewShopDetails() {
    if (_shop != null) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ShopDetailsScreen(
            shop: _shop!,
            onHomeTap: widget.onHomeTap,
            onExploreTap: widget.onExploreTap,
            onBookingsTap: widget.onBookingsTap,
            onProfileTap: widget.onProfileTap,
          ),
        ),
      );
    }
  }

  /// The website's page: details on the left, the main facts and the button
  /// on the right.
  Widget _site() => SiteDetails(
    left: [
      ClipRRect(borderRadius: BorderRadius.circular(24), child: _buildProductImageSection()),
      const SizedBox(height: 20),
      _buildDescriptionSection(),
      const SizedBox(height: 16),
      _buildProductReviewAction(),
      const SizedBox(height: 16),
    ],
    right: [
      _buildProductBasicInfo(),
      const SizedBox(height: 16),
      ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: _buildBottomActionArea(),
      ),
      const SizedBox(height: 16),
      if (FeatureFlags.showBuying) _buildQuantitySelectorSection(),
      const SizedBox(height: 16),
      _buildShopInfoSection(),
      const SizedBox(height: 16),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth > 600 && !isSite(context);

        Widget content = Scaffold(
          bottomNavigationBar: const AppBottomNav(current: AppTab.explore, followOrigin: true),
          backgroundColor: Colors.transparent,
          body: isSite(context) ? _site() : Stack(
            children: [
              // Scrollable Content
              Positioned.fill(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: 110),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // STEP 2: PRODUCT IMAGE & TOP BAR
                      _buildProductImageSection(),

                      // STEP 3: PRODUCT BASIC INFO
                      _buildProductBasicInfo(),

                      const SizedBox(height: 16),

                      // STEP 4: QUANTITY SELECTOR
                      if (FeatureFlags.showBuying) _buildQuantitySelectorSection(),

                      const SizedBox(height: 16),

                      // STEP 5: SHOP INFORMATION
                      _buildShopInfoSection(),

                      const SizedBox(height: 16),

                      // STEP 7: ABOUT PRODUCT / DESCRIPTION
                      _buildDescriptionSection(),

                      const SizedBox(height: 16),
                      _buildProductReviewAction(),

                      const SizedBox(height: 32),
                    ],
                  ),
                ),
              ),

              // STEP 6: FIXED BOTTOM ACTION AREA
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: _buildBottomActionArea(),
              ),
            ],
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
  // STEP 2: PRODUCT IMAGE SECTION
  // ==========================================

  Widget _buildProductImageSection() {
    final hasImage =
        widget.product.imageUrl != null &&
        widget.product.imageUrl!.trim().isNotEmpty;

    return Stack(
      children: [
        // Product Image or Placeholder
        Container(
          width: double.infinity,
          height: 320,
          color: AppColors.lightBg,
          child: hasImage
              ? PassNetImage(
                  widget.product.imageUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) =>
                      _buildImagePlaceholder(),
                )
              : _buildImagePlaceholder(),
        ),

        // Gradient overlay
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  AppColors.background.withValues(alpha: 0.45),
                  AppColors.background.withValues(alpha: 0),
                  AppColors.background.withValues(alpha: 0.25),
                ],
                stops: const [0.0, 0.4, 1.0],
              ),
            ),
          ),
        ),

        // Top Navigation Bar
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  const Spacer(),

                  // Favourite Button
                  HeartBurst(active: _isFavourite, child: _buildFloatingButton(
                    icon: _isFavourite
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    iconColor: _isFavourite
                        ? const PassColor(0xFFC2343C, 0xFFDF868B)
                        : AppColors.textPrimary,
                    onTap: _toggleFavourite,
                  )),

                  const SizedBox(width: 10),

                  // Share Button
                  _buildFloatingButton(
                    icon: LucideIcons.share2,
                    onTap: _handleShare,
                  ),

                  const SizedBox(width: 10),

                  // Cart Button with Live Badge
                  Visibility(visible: FeatureFlags.showBuying, child: ListenableBuilder(
                    listenable: CartService.instance,
                    builder: (context, _) {
                      final count = CartService.instance.totalItemCount;
                      return Stack(
                        clipBehavior: Clip.none,
                        children: [
                          _buildFloatingButton(
                            icon: LucideIcons.shoppingBag,
                            onTap: _openCart,
                          ),
                          if (count > 0)
                            Positioned(
                              top: -2,
                              right: -2,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: const BoxDecoration(
                                  color: AppColors.glow,
                                  shape: BoxShape.circle,
                                ),
                                constraints: const BoxConstraints(
                                  minWidth: 18,
                                  minHeight: 18,
                                ),
                                child: Center(
                                  child: Text(
                                    count > 99 ? '99+' : count.toString(),
                                    style: GoogleFonts.poppins(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.onPrimary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  )),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildImagePlaceholder() {
    return Container(
      color: AppColors.lightOrange.withValues(alpha: 0.6),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.surface,
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.3),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Center(
                child: Icon(
                  LucideIcons.package,
                  size: 38,
                  color: AppColors.primary,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              widget.product.category.isNotEmpty
                  ? widget.product.category
                  : 'Passwala Product',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFloatingButton({
    required IconData icon,
    Color iconColor = AppColors.textPrimary,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.surface.withValues(alpha: 0.92),
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.25),
              width: 1,
            ),
          ),
          child: Icon(icon, size: 20, color: iconColor),
        ),
      ),
    );
  }

  // ==========================================
  // STEP 3: PRODUCT BASIC INFO
  // ==========================================

  Widget _buildProductBasicInfo() {
    final hasOriginalPrice =
        widget.product.originalPrice != null &&
        widget.product.originalPrice! > widget.product.price;
    final hasDiscount =
        widget.product.discountPercent != null &&
        widget.product.discountPercent! > 0;
    final hasUnit =
        widget.product.unit != null && widget.product.unit!.trim().isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: const BoxDecoration(
        color: Colors.transparent,
        border: Border(bottom: BorderSide(color: AppColors.border, width: 1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row: Category Badge & Availability Pill
          Row(
            children: [
              if (widget.product.category.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.lightOrange,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    widget.product.category,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ),

              const SizedBox(width: 8),

              // Availability status
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: widget.product.isAvailable
                      ? const PassColor(0xFFE2F5EC, 0xFF21332B)
                      : const PassColor(0xFFFDEAEA, 0xFF391B1B),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: widget.product.isAvailable
                            ? const Color(0xFF2A855D)
                            : const Color(0xFFC94F55),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      !widget.product.isAvailable
                          ? 'Out of Stock'
                          : widget.product.stockNote ?? 'In Stock',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: widget.product.isAvailable
                            ? const PassColor(0xFF0A7480, 0xFF79E0EC)
                            : const PassColor(0xFFC2343C, 0xFFDF868B),
                      ),
                    ),
                  ],
                ),
              ),

              const Spacer(),

              // Genuine Discount badge
              if (hasDiscount)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.glow,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${widget.product.discountPercent}% OFF',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.onPrimary,
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 12),

          // Product Name
          Text(
            widget.product.name,
            style: GoogleFonts.poppins(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
              height: 1.25,
            ),
          ),

          // Unit info
          if (hasUnit) ...[
            const SizedBox(height: 4),
            Text(
              widget.product.unit!,
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.textSecondary,
              ),
            ),
          ],

          const SizedBox(height: 14),

          // Prices
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                '₹${widget.product.price.toStringAsFixed(widget.product.price.truncateToDouble() == widget.product.price ? 0 : 2)}',
                style: GoogleFonts.poppins(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              if (hasOriginalPrice) ...[
                const SizedBox(width: 10),
                Text(
                  '₹${widget.product.originalPrice!.toStringAsFixed(0)}',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textMuted,
                    decoration: TextDecoration.lineThrough,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  // ==========================================
  // STEP 4: QUANTITY SELECTOR
  // ==========================================

  Widget _buildQuantitySelectorSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Quantity',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    'Select units to add',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // Minus button
            InkWell(
              onTap: _decrementQuantity,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: _quantity > 1
                      ? AppColors.lightBg
                      : AppColors.lightBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Icon(
                  LucideIcons.minus,
                  size: 18,
                  color: _quantity > 1
                      ? AppColors.textPrimary
                      : AppColors.textMuted,
                ),
              ),
            ),
            Container(
              constraints: const BoxConstraints(minWidth: 44),
              alignment: Alignment.center,
              child: Text(
                '$_quantity',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            // Plus button
            InkWell(
              onTap: _incrementQuantity,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.glow,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  LucideIcons.plus,
                  size: 18,
                  color: AppColors.onPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // STEP 5: SHOP INFORMATION SECTION
  // ==========================================

  Widget _buildShopInfoSection() {
    if (_shop == null) return const SizedBox.shrink();

    final shop = _shop!;
    final hasAddress = shop.address != null && shop.address!.trim().isNotEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.lightOrange,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Center(
                    child: Icon(
                      LucideIcons.store,
                      size: 22,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        shop.name,
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (shop.category.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          shop.category,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                // View Shop action button
                OutlinedButton(
                  onPressed: _viewShopDetails,
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.primary),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                  ),
                  child: Text(
                    'View Shop',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
            if (hasAddress) ...[
              const SizedBox(height: 12),
              const Divider(height: 1, color: AppColors.border),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(
                    LucideIcons.mapPin,
                    size: 14,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      shop.address!,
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
          ],
        ),
      ),
    );
  }

  // ==========================================
  // STEP 7: ABOUT PRODUCT / DESCRIPTION
  // ==========================================

  Widget _buildDescriptionSection() {
    final hasDescription =
        widget.product.description != null &&
        widget.product.description!.trim().isNotEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'About Product',
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              hasDescription
                  ? widget.product.description!
                  : 'Product description is not available yet.',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: hasDescription
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductReviewAction() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: SizedBox(
        width: double.infinity,
        height: 48,
        child: OutlinedButton.icon(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => WriteReviewScreen(
                  targetName: widget.product.name,
                  targetId: widget.product.id,
                  targetType: 'Product',
                ),
              ),
            );
          },
          icon: const Icon(
            LucideIcons.messageSquareText,
            size: 18,
            color: AppColors.primary,
          ),
          label: Text(
            'Write a Product Review',
            style: GoogleFonts.poppins(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: AppColors.primary),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            backgroundColor: AppColors.surface,
          ),
        ),
      ),
    );
  }

  // ==========================================
  // STEP 6: FIXED BOTTOM ACTION AREA
  // ==========================================

  Widget _buildBottomActionArea() {
    final subtotal = widget.product.price * _quantity;
    if (!FeatureFlags.showBuying) {
      // Near Shops only shows what the shop has: no buying here.
      return Container(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              Text(
                '₹${widget.product.price.toStringAsFixed(widget.product.price.truncateToDouble() == widget.product.price ? 0 : 2)}',
                style: GoogleFonts.poppins(fontSize: 22, fontWeight: FontWeight.w800),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  widget.product.isAvailable ? 'Available at this shop' : 'Out of stock right now',
                  style: GoogleFonts.poppins(fontSize: 12.5, color: AppColors.textSecondary),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: const Border(
          top: BorderSide(color: AppColors.border, width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            // Price info column
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Total Price',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),
                Text(
                  '₹${subtotal.toStringAsFixed(subtotal.truncateToDouble() == subtotal ? 0 : 2)}',
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),

            const SizedBox(width: 20),

            // Add to Cart Button
            Expanded(
              child: SizedBox(
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: _addToCart,
                  icon: const Icon(
                    LucideIcons.shoppingBag,
                    size: 18,
                    color: AppColors.onAction,
                  ),
                  label: Text(
                    'Add to Cart',
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    shadowColor: const Color(0x14000000),
                    backgroundColor: AppColors.action,
                    foregroundColor: AppColors.onAction,
                    elevation: 4,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
