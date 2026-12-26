import 'package:passwala/theme/pass_theme.dart';
import '../widgets/depth3d.dart';
import '../widgets/motion.dart';
import '../widgets/pass_anim.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../widgets/page_back.dart';
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/app_colors.dart';
import '../services/cart_service.dart';
import 'checkout_screen.dart';
import 'shop_categories_screen.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/split_bill_sheet.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Passwala – Screen 19: Shopping Cart Screen
///
/// Features:
/// 1. Cart Header:
///    - Back button, "My Cart" title, and item count badge only when items exist
///    - "Clear Cart" action button when items are present
/// 2. Cart Items List:
///    - Product thumbnail or placeholder, title, shop name, unit price
///    - Quantity increment / decrement controls with immediate state synchronization
///    - Delete / remove item button
///    - Item subtotal calculation
/// 3. Price Summary Section:
///    - Subtotal calculation based on actual cart items
///    - Delivery fee and tax notice ("Calculated at checkout") without fake charges
///    - Final calculated total
/// 4. Cart Actions:
///    - "Continue Shopping" secondary action
///    - "Proceed to Checkout" primary CTA button linking to Screen 20
/// 5. Clean Empty State:
///    - Heading: "Your Cart is Empty"
///    - Description: "Explore nearby shops and add products you love."
///    - Custom vector shopping illustration
///    - "Explore Shops" button routing to Screen 13 / 14
/// 6. Responsive Desktop Wrapper:
///    - Max width constraint (480px) on wide viewports
class ShoppingCartScreen extends StatefulWidget {
  final VoidCallback? onHomeTap;
  final VoidCallback? onExploreTap;
  final VoidCallback? onBookingsTap;
  final VoidCallback? onProfileTap;

  const ShoppingCartScreen({
    super.key,
    this.onHomeTap,
    this.onExploreTap,
    this.onBookingsTap,
    this.onProfileTap,
  });

  @override
  State<ShoppingCartScreen> createState() => _ShoppingCartScreenState();
}

class _ShoppingCartScreenState extends State<ShoppingCartScreen> {
  void _confirmClearCart() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Clear Cart',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        content: Text(
          'Are you sure you want to remove all items from your cart?',
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w400,
            color: AppColors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Cancel',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              CartService.instance.clear();
              Navigator.of(ctx).pop();
            },
            child: Text(
              'Clear All',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w700,
                color: const PassColor(0xFFC2343C, 0xFFDF868B),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _proceedToCheckout() {
    if (CartService.instance.isEmpty) return;

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CheckoutScreen(
          onHomeTap: widget.onHomeTap,
          onExploreTap: widget.onExploreTap,
          onBookingsTap: widget.onBookingsTap,
          onProfileTap: widget.onProfileTap,
        ),
      ),
    );
  }

  void _exploreShops() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ShopCategoriesScreen(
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
          bottomNavigationBar: const AppBottomNav(current: AppTab.bookings),
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: ListenableBuilder(
              listenable: CartService.instance,
              builder: (context, _) {
                final cart = CartService.instance;
                final items = cart.items;
                final isEmpty = items.isEmpty;

                return Column(
                  children: [
                    // STEP 9: CART HEADER
                    _buildCartHeader(items.length),

                    // STEP 10, 11 & 12: ITEMS LIST OR EMPTY STATE
                    Expanded(
                      child: isEmpty
                          ? _buildEmptyCart()
                          : SingleChildScrollView(
                              physics: const BouncingScrollPhysics(),
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                12,
                                16,
                                24,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Cart Items List
                                  ...List.generate(items.length, (index) {
                                    final cartItem = items[index];
                                    return Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 12,
                                      ),
                                      child: _CartItemCard(cartItem: cartItem),
                                    );
                                  }),

                                  const SizedBox(height: 12),

                                  // STEP 11: PRICE SUMMARY
                                  _buildPriceSummary(cart),
                                ],
                              ),
                            ),
                    ),

                    // STEP 13: CART ACTIONS BOTTOM BAR
                    if (!isEmpty) _buildCartActionsBottomBar(cart),
                  ],
                );
              },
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
  // STEP 9: CART HEADER
  // ==========================================

  Widget _buildCartHeader(int itemCount) {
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

          // Title & Item Count
          Expanded(
            child: Row(
              children: [
                Text(
                  'My Cart',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                if (itemCount > 0) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.lightOrange,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '$itemCount item${itemCount > 1 ? "s" : ""}',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Clear cart button
          if (itemCount > 0)
            InkWell(
              onTap: _confirmClearCart,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Text(
                  'Clear',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: const PassColor(0xFFC2343C, 0xFFDF868B),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ==========================================
  // STEP 11: PRICE SUMMARY
  // ==========================================

  Widget _buildPriceSummary(CartService cart) {
    final subtotal = cart.subtotal;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Order Summary',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 14),

          // Subtotal
          _buildSummaryRow(
            label: 'Subtotal (${cart.totalItemCount} items)',
            value:
                '₹${subtotal.toStringAsFixed(subtotal.truncateToDouble() == subtotal ? 0 : 2)}',
            isBold: false,
          ),

          const SizedBox(height: 10),

          // Delivery fee notice
          _buildSummaryRow(
            label: 'Delivery Fee',
            value: 'Calculated at checkout',
            valueColor: AppColors.textSecondary,
            isBold: false,
          ),

          const SizedBox(height: 10),

          // Taxes & Discounts notice
          _buildSummaryRow(
            label: 'Taxes & Discounts',
            value: 'Applicable at checkout',
            valueColor: AppColors.textSecondary,
            isBold: false,
          ),

          const SizedBox(height: 14),
          const Divider(height: 1, color: AppColors.border),
          const SizedBox(height: 14),

          // Final Total
          _buildSummaryRow(
            label: 'Estimated Total',
            value:
                '₹${subtotal.toStringAsFixed(subtotal.truncateToDouble() == subtotal ? 0 : 2)}',
            isBold: true,
            valueColor: AppColors.textPrimary,
            fontSize: 17,
          ),

          const SizedBox(height: 10),

          Text(
            'Final charges and delivery slots will be confirmed at checkout.',
            style: GoogleFonts.poppins(
              fontSize: 11,
              fontWeight: FontWeight.w400,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          SplitBillButton(amount: subtotal, title: 'Passwala cart'),
        ],
      ),
    );
  }

  Widget _buildSummaryRow({
    required String label,
    required String value,
    bool isBold = false,
    Color? valueColor,
    double fontSize = 14,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: fontSize,
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w400,
            color: isBold ? AppColors.textPrimary : AppColors.textSecondary,
          ),
        ),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: fontSize,
            fontWeight: isBold ? FontWeight.w800 : FontWeight.w500,
            color:
                valueColor ??
                (isBold ? AppColors.textPrimary : AppColors.textPrimary),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // STEP 12: EMPTY CART
  // ==========================================

  Widget _buildEmptyCart() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            PassAnim(
              'empty_cart',
              width: 160,
              height: 160,
              fallback: const Image3D('empty_cart', width: 170, height: 170),
            ),
            const SizedBox(height: 24),
            Text(
              'Your Cart is Empty',
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Explore nearby shops and add products you love.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w400,
                color: AppColors.textSecondary,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 28),
            ElevatedButton(
              onPressed: _exploreShops,
              style: ElevatedButton.styleFrom(
                shadowColor: const Color(0x14000000),
                backgroundColor: AppColors.action,
                foregroundColor: AppColors.onAction,
                elevation: 4,
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                'Explore Shops',
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // STEP 13: CART ACTIONS BOTTOM BAR
  // ==========================================

  Widget _buildCartActionsBottomBar(CartService cart) {
    final subtotal = cart.subtotal;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: const Border(
          top: BorderSide(color: AppColors.border, width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Continue Shopping link
          GestureDetector(
            onTap: () => Navigator.of(context).maybePop(),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Continue Shopping',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ),

          // Proceed to Checkout Button
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _proceedToCheckout,
              style: ElevatedButton.styleFrom(
                shadowColor: const Color(0x14000000),
                backgroundColor: AppColors.action,
                foregroundColor: AppColors.onAction,
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Proceed to Checkout',
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2,
                    ),
                  ),
                  Text(
                    '₹${subtotal.toStringAsFixed(subtotal.truncateToDouble() == subtotal ? 0 : 2)}',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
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
}

// ==========================================
// REUSABLE CART ITEM CARD (STEP 10)
// ==========================================

class _CartItemCard extends StatelessWidget {
  final CartItem cartItem;

  const _CartItemCard({required this.cartItem});

  @override
  Widget build(BuildContext context) {
    final product = cartItem.product;
    final shop = cartItem.shop;
    final hasImage =
        product.imageUrl != null && product.imageUrl!.trim().isNotEmpty;
    final subtotal = cartItem.subtotal;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Product Thumbnail
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: 72,
              height: 72,
              color: AppColors.lightBg,
              child: hasImage
                  ? PassNetImage(
                      product.imageUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          _buildThumbPlaceholder(),
                    )
                  : _buildThumbPlaceholder(),
            ),
          ),

          const SizedBox(width: 12),

          // Item Details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Product Title & Remove Button
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                          height: 1.25,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () {
                        CartService.instance.removeItem(product.id);
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: const Padding(
                        padding: EdgeInsets.all(2),
                        child: Icon(
                          LucideIcons.x,
                          size: 18,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),

                // Shop Name if available
                if (shop != null && shop.name.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    shop.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: AppColors.primary,
                    ),
                  ),
                ],

                // Unit Price
                const SizedBox(height: 4),
                Text(
                  '₹${product.price.toStringAsFixed(product.price.truncateToDouble() == product.price ? 0 : 2)} each',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                ),

                const SizedBox(height: 8),

                // Quantity Controls & Item Subtotal
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Quantity Pill
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.lightBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          InkWell(
                            onTap: () {
                              CartService.instance.updateQuantity(
                                product.id,
                                cartItem.quantity - 1,
                              );
                            },
                            borderRadius: const BorderRadius.horizontal(
                              left: Radius.circular(8),
                            ),
                            child: const Padding(
                              padding: EdgeInsets.all(6),
                              child: Icon(
                                LucideIcons.minus,
                                size: 16,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          Container(
                            constraints: const BoxConstraints(minWidth: 28),
                            alignment: Alignment.center,
                            child: Text(
                              '${cartItem.quantity}',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () {
                              CartService.instance.updateQuantity(
                                product.id,
                                cartItem.quantity + 1,
                              );
                            },
                            borderRadius: const BorderRadius.horizontal(
                              right: Radius.circular(8),
                            ),
                            child: const Padding(
                              padding: EdgeInsets.all(6),
                              child: Icon(
                                LucideIcons.plus,
                                size: 16,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Subtotal
                    Text(
                      '₹${subtotal.toStringAsFixed(subtotal.truncateToDouble() == subtotal ? 0 : 2)}',
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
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

  Widget _buildThumbPlaceholder() {
    return Container(
      color: AppColors.lightOrange.withValues(alpha: 0.5),
      child: const Center(
        child: Icon(
          LucideIcons.package,
          size: 24,
          color: AppColors.primary,
        ),
      ),
    );
  }
}

// ==========================================
// MINIMAL CART EMPTY ILLUSTRATION PAINTER
// ==========================================

