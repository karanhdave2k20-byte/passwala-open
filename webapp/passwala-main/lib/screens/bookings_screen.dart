import 'package:passwala/theme/pass_theme.dart';
import '../widgets/page_canvas.dart';
import '../widgets/depth3d.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/app_colors.dart';
import '../constants/category_style.dart';
import '../models/order_invoice_model.dart';
import '../services/api_service.dart';
import '../utils/format.dart';
import 'explore_screen.dart';
import 'order_invoice_screen.dart';
import '../widgets/app_bottom_nav.dart';
import 'event_eticket_screen.dart';
import '../models/event_ticket_model.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'wallet_actions.dart';
import '../widgets/web_frame.dart';
import '../widgets/site.dart';

/// Passwala – Screen 11: Bookings Screen
///
/// Features:
/// 1. Header Section:
///    - Title: "My Bookings"
///    - Subtitle: "Manage all your bookings in one place."
///    - Passwala 3D P Logo Mark
/// 2. Booking Overview Summary:
///    - 4 metrics: Upcoming (Orange), Ongoing (Blue), Completed (Green), Cancelled (Red)
///    - Dynamic counts reflecting the real data model (neutral empty counts)
///    - Tapping an overview card switches the active filter tab
/// 3. Booking Filter Tabs:
///    - All (default), Upcoming, Ongoing, Completed, Cancelled
///    - Smooth local state filtering
/// 4. Reusable Booking Model & Card:
///    - Supports 6 categories: Near Shops, Services, Ride, Connect, Shows & Movies, Events
///    - Reference ID, category icon, title, date, time, location, status badge
///    - Reusable data architecture ready for backend API records
/// 5. Status Indicators:
///    - Upcoming: Orange (#FF6B00)
///    - Ongoing: Blue (#2563EB)
///    - Completed: Green (#16A34A)
///    - Cancelled: Red (#DC2626)
/// 6. Premium Empty State:
///    - Custom vector calendar/ticket illustration
///    - "No Bookings Yet" + description
///    - "Explore Services" button routing to ExploreScreen
///    - Context-aware filter messages when filtered lists are empty
/// 7. Booking Details Interaction:
///    - Modal bottom sheet displaying verified record metadata
///    - Safe read-only details without fake cancellation/refund actions
/// 8. Fixed Bottom Navigation:
///    - 4 tabs: Home, Explore, Bookings (Active), Profile
///    - Seamless routing to Home and Explore without duplicate bars
/// 9. Responsive & Desktop Support:
///    - SafeArea, ClampingScrollPhysics, centered mock frame on > 600px screens

enum BookingCategoryType {
  nearShops,
  services,
  ride,
  connect,
  showsAndMovies,
  events,
}

enum BookingStatus { upcoming, ongoing, completed, cancelled }

class BookingItem {
  final String id;
  final String title;
  final BookingCategoryType category;
  final BookingStatus status;
  final String date;
  final String time;
  final String location;
  final String? note;
  final String? serverId; // booking id on the Passwala server
  final String? total;
  final bool canCancel;

  /// The server's booking, kept so an event booking can open its ticket.
  final Map<String, dynamic>? raw;

  const BookingItem({
    required this.id,
    required this.title,
    required this.category,
    required this.status,
    required this.date,
    required this.time,
    required this.location,
    this.note,
    this.serverId,
    this.total,
    this.canCancel = false,
    this.raw,
  });

  /// Builds a card from a booking returned by GET /api/app/bookings.
  factory BookingItem.fromServer(Map<String, dynamic> b) {
    final kind = b['kind'];
    final shop = b['shop'] as Map<String, dynamic>?;
    final service = b['service'] as Map<String, dynamic>?;
    final event = b['event'] as Map<String, dynamic>?;
    final address = b['address'] as Map<String, dynamic>?;

    final when = Fmt.parse(
      kind == 'shop_order' ? b['created_at'] : b['scheduled_at'],
    );
    final status = switch (b['status']) {
      'in_progress' => BookingStatus.ongoing,
      'completed' => BookingStatus.completed,
      'cancelled' => BookingStatus.cancelled,
      _ => BookingStatus.upcoming,
    };
    final Object? titleValue = switch (kind) {
      'shop_order' => shop?['name'],
      'service' => service?['name'],
      _ => event?['title'],
    };
    final Object? placeValue = switch (kind) {
      'event' => event?['venue'],
      _ => address?['full_address'] ?? shop?['address'],
    };
    final started =
        kind != 'shop_order' && when != null && when.isBefore(DateTime.now());

    return BookingItem(
      id: b['reference']?.toString() ?? '',
      serverId: b['id']?.toString(),
      title: titleValue?.toString() ?? 'Booking',
      category: kind == 'shop_order'
          ? BookingCategoryType.nearShops
          : kind == 'service'
          ? BookingCategoryType.services
          : BookingCategoryType.events,
      status: status,
      date: Fmt.date(when),
      time: Fmt.time(when),
      location: placeValue?.toString() ?? '-',
      note: kind == 'event'
          ? '${b['quantity']} ticket(s)'
          : b['notes']?.toString(),
      total: Fmt.rupees(b['total']),
      canCancel:
          (b['status'] == 'pending' || b['status'] == 'confirmed') && !started,
      raw: b,
    );
  }

  /// A completed service that is not paid yet: pay with UPI here, or in cash.
  bool get canPay =>
      raw?['kind'] == 'service' &&
      raw?['status'] == 'completed' &&
      raw?['payment_status'] == 'pending' &&
      Fmt.toDouble(raw?['total']) > 0;

  /// The customer paid with UPI; Passwala is checking the bank.
  bool get paymentChecking => canPay && raw?['payment_checking'] == true;

  String get categoryName {
    switch (category) {
      case BookingCategoryType.nearShops:
        return 'Near Shops';
      case BookingCategoryType.services:
        return 'Services';
      case BookingCategoryType.ride:
        return 'Ride';
      case BookingCategoryType.connect:
        return 'Connect';
      case BookingCategoryType.showsAndMovies:
        return 'Shows & Movies';
      case BookingCategoryType.events:
        return 'Events';
    }
  }

  // Each kind of booking has its own icon and colour (see CategoryStyle).
  CategoryStyle get _style {
    switch (category) {
      case BookingCategoryType.nearShops:
        return CategoryStyle.of('order');
      case BookingCategoryType.services:
        return CategoryStyle.of('service');
      case BookingCategoryType.ride:
        return CategoryStyle.of('ride');
      case BookingCategoryType.connect:
        return CategoryStyle.of('community');
      case BookingCategoryType.showsAndMovies:
        return CategoryStyle.of('movie');
      case BookingCategoryType.events:
        return CategoryStyle.of('event');
    }
  }

  IconData get categoryIcon => _style.icon;

  Color get categoryColor => _style.color;

  String get statusLabel {
    switch (status) {
      case BookingStatus.upcoming:
        // Shop orders and service bookings wait for the seller to accept.
        if (raw?['status'] == 'pending') {
          return category == BookingCategoryType.nearShops
              ? 'Waiting for shop'
              : 'Awaiting confirmation';
        }
        return category == BookingCategoryType.events ? 'Upcoming' : 'Confirmed';
      case BookingStatus.ongoing:
        return 'Ongoing';
      case BookingStatus.completed:
        return 'Completed';
      case BookingStatus.cancelled:
        return 'Cancelled';
    }
  }

  Color get statusColor {
    switch (status) {
      case BookingStatus.upcoming:
        return AppColors.primary;
      case BookingStatus.ongoing:
        return const PassColor(0xFF9A5E00, 0xFFECBF79);
      case BookingStatus.completed:
        return const PassColor(0xFF0B7F56, 0xFF79ECC3);
      case BookingStatus.cancelled:
        return const PassColor(0xFFC2343C, 0xFFDF868B);
    }
  }

  Color get statusBgColor {
    switch (status) {
      case BookingStatus.upcoming:
        return AppColors.lightOrange;
      case BookingStatus.ongoing:
        return const PassColor(0xFFFFF2DE, 0xFF3C2E18);
      case BookingStatus.completed:
        return const PassColor(0xFFE2F5EC, 0xFF21332B);
      case BookingStatus.cancelled:
        return const PassColor(0xFFFDEAEA, 0xFF391B1B);
    }
  }
}

class BookingsScreen extends StatefulWidget {
  final VoidCallback? onHomeTap;
  final VoidCallback? onExploreTap;

  const BookingsScreen({super.key, this.onHomeTap, this.onExploreTap});

  @override
  State<BookingsScreen> createState() => _BookingsScreenState();
}

class _BookingsScreenState extends State<BookingsScreen> {
  // Filter tabs: 0: All, 1: Upcoming, 2: Ongoing, 3: Completed, 4: Cancelled
  int _selectedFilterIndex = 0;
  final int _selectedNavIndex = 2; // Bookings tab is index 2

  final List<String> _filters = const [
    'All',
    'Upcoming',
    'Ongoing',
    'Completed',
    'Cancelled',
  ];

  static const List<IconData> _filterIcons = [
    LucideIcons.layoutGrid,
    Icons.upcoming_rounded,
    LucideIcons.timer,
    Icons.task_alt_rounded,
    LucideIcons.calendarX,
  ];

  static const List<Color> _filterColors = [
    AppColors.primary,
    PassColor(0xFF2A66B8, 0xFF82ABE3),
    PassColor(0xFF9A5E00, 0xFFECBF79),
    PassColor(0xFF0B7F56, 0xFF79ECC3),
    PassColor(0xFFC2343C, 0xFFDF868B),
  ];

  // Bookings from the Passwala server (empty until loaded).
  List<BookingItem> _bookings = const [];
  bool _isLoading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadBookings();
  }

  Future<void> _loadBookings() async {
    final api = ApiService();
    if (!await api.hasServerSession()) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }
    final r = await api.getBookings();
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _loadError = r.ok ? null : r.error;
      if (r.ok) {
        _bookings = (r.data['bookings'] as List? ?? [])
            .map((b) => BookingItem.fromServer(Map<String, dynamic>.from(b)))
            .toList();
      }
    });
  }

  bool _paying = false;

  /// Pays a completed service straight by Paytm / UPI.
  Future<void> _payBooking(BookingItem item) async {
    if (_paying) return;
    _paying = true;
    try {
      final total = Fmt.toDouble(item.raw!['total']);
      final way = await choosePayWay(
        context,
        total,
        onProblem: (m) => _say(m, ok: false),
      );
      if (way == null || !mounted) return;
      if (way == PayWay.balance) {
        final r = await ApiService().payBooking(item.serverId!);
        if (!mounted) return;
        _say(r.ok ? 'Payment done. Thank you!' : (r.error ?? 'Could not pay.'), ok: r.ok);
        return;
      }
      final p = await showPaySheet(
        context,
        amount: total,
        payFor: {'type': 'service', 'bookingId': item.serverId},
      );
      if (!mounted) return;
      if (p.bookingId != null) {
        _say('Payment done. Thank you!');
      } else if (p.checking) {
        _say('We are checking your payment. You will get a notification.');
      } else if (p.error != null) {
        _say(
          '${tr(p.error!)} ${tr('Your money is safe in your Passwala Pay balance.')}',
          ok: false,
        );
      }
    } finally {
      _paying = false;
      if (mounted) _loadBookings();
    }
  }

  void _say(String text, {bool ok = true}) =>
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: ok ? AppColors.raised : AppColors.error,
          content: Text(
            text,
            style: GoogleFonts.poppins(color: AppColors.onAction),
          ),
        ),
      );

  /// "Pay ₹499" for a completed service, or the note that it is being checked.
  Widget _payArea(BookingItem item, VoidCallback onPay) => item.paymentChecking
      ? Row(
          key: const Key('payment-checking'),
          children: [
            const Icon(LucideIcons.clock, size: 16, color: AppColors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Payment is being checked',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        )
      : Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 46,
              child: ElevatedButton.icon(
                key: const Key('pay-service'),
                onPressed: onPay,
                icon: const Icon(LucideIcons.qrCode, size: 18),
                label: FittedBox(
                  child: Text(
                    'Pay ${item.total} with Paytm / UPI',
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.action,
                  foregroundColor: AppColors.onAction,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Or pay the provider in cash.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        );

  Future<void> _cancelBooking(BookingItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: Text(
          'Cancel booking?',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Cancel ${item.title} (${item.id})? Online payments are refunded.',
          style: GoogleFonts.poppins(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dCtx).pop(true),
            child: const Text(
              'Cancel booking',
              style: TextStyle(color: PassColor(0xFFC2343C, 0xFFDF868B)),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final r = await ApiService().cancelBooking(item.serverId!);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: r.ok ? AppColors.raised : AppColors.error,
        content: Text(
          r.ok ? 'Booking cancelled.' : (r.error ?? 'Could not cancel.'),
          style: GoogleFonts.poppins(color: AppColors.onAction),
        ),
      ),
    );
    if (r.ok) _loadBookings();
  }

  List<BookingItem> get _filteredBookings {
    if (_selectedFilterIndex == 0) return _bookings;
    final targetStatus = BookingStatus.values[_selectedFilterIndex - 1];
    return _bookings.where((b) => b.status == targetStatus).toList();
  }

  int _countByStatus(BookingStatus status) {
    return _bookings.where((b) => b.status == status).length;
  }

  void _navigateToExplore() {
    if (widget.onExploreTap != null) {
      widget.onExploreTap!();
    } else {
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) =>
              const PageCanvas(child: ExploreScreen()),
          transitionsBuilder: (context, animation, secondaryAnimation, child) =>
              FadeTransition(opacity: animation, child: child),
          transitionDuration: const Duration(milliseconds: 200),
        ),
      );
    }
  }

  void _openBookingDetails(BookingItem item) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.lightBg,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Category & Status Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: item.categoryColor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          item.categoryIcon,
                          color: item.categoryColor,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        item.categoryName,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: item.statusBgColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      item.statusLabel,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: item.statusColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              Text(
                item.title,
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Reference ID: ${item.id}',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              const Divider(color: AppColors.border, height: 1),
              const SizedBox(height: 16),

              // Date & Time
              Row(
                children: [
                  const Icon(
                    LucideIcons.calendar,
                    size: 16,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    item.date,
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 16),
                  const Icon(
                    LucideIcons.clock,
                    size: 16,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    item.time,
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Location
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    LucideIcons.mapPin,
                    size: 16,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item.location,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.lightBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  item.serverId == null
                      ? 'Booking details are read-only.'
                      : 'Booking ID ${item.id}  •  Total ${item.total ?? '-'}\n'
                            '${item.canCancel ? 'You can cancel this booking before it starts.' : 'This booking can no longer be changed.'}',
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ),

              if (item.canPay) ...[
                const SizedBox(height: 14),
                _payArea(item, () {
                  Navigator.of(ctx).pop();
                  _payBooking(item);
                }),
              ],

              if (item.category == BookingCategoryType.nearShops) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _openInvoice(item);
                    },
                    icon: const Icon(
                      LucideIcons.receipt,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    label: Text(
                      'View Order Details',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.primary),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],

              if (item.category == BookingCategoryType.events &&
                  item.raw != null &&
                  item.status != BookingStatus.cancelled) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton.icon(
                    key: const Key('show-ticket-qr'),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => EventETicketScreen(
                            ticket: ticketFromBooking(item.raw!),
                          ),
                        ),
                      );
                    },
                    icon: const Icon(LucideIcons.qrCode, size: 20),
                    label: Text(
                      'Show ticket QR',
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

              if (item.canCancel && item.serverId != null) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _cancelBooking(item);
                    },
                    icon: const Icon(
                      LucideIcons.circleX,
                      size: 18,
                      color: PassColor(0xFFC2343C, 0xFFDF868B),
                    ),
                    label: Text(
                      'Cancel Booking',
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: const PassColor(0xFFC2343C, 0xFFDF868B),
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: PassColor(0xFFF2C4C6, 0xFF573234)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  style: ElevatedButton.styleFrom(
                    shadowColor: const Color(0x14000000),
                    elevation: 4,
                    backgroundColor: AppColors.action,
                    foregroundColor: AppColors.onAction,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    'Close',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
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

  /// Loads the order from the server and opens its summary.
  Future<void> _openInvoice(BookingItem item) async {
    final id = item.serverId;
    OrderInvoiceModel? invoice;
    if (id != null) {
      final r = await ApiService().getBooking(id);
      final b = r.ok ? r.data['booking'] : null;
      if (b is Map) {
        final shop = b['shop'] is Map ? b['shop'] as Map : const {};
        final paidBy = b['payment_method'] == 'wallet'
            ? 'Paid online'
            : 'Cash on delivery';
        final paid = b['payment_status']?.toString() ?? 'pending';
        invoice = OrderInvoiceModel(
          orderReference: b['reference']?.toString(),
          shopName: shop['name']?.toString() ?? item.title,
          shopAddress: shop['address']?.toString(),
          items: [
            for (final x in (b['items'] as List? ?? const []))
              if (x is Map)
                InvoiceItemRecord(
                  productName: x['product_name']?.toString() ?? 'Item',
                  quantity: int.tryParse('${x['quantity']}') ?? 1,
                  unitPrice: Fmt.toDouble(x['unit_price']),
                ),
          ],
          subtotal: Fmt.toDouble(b['subtotal']),
          deliveryCharge: Fmt.toDouble(b['delivery_fee']),
          discount: Fmt.toDouble(b['discount']) > 0
              ? Fmt.toDouble(b['discount'])
              : null,
          finalTotal: Fmt.toDouble(b['total']),
          paymentMethod: paidBy,
          paymentStatus: paid[0].toUpperCase() + paid.substring(1),
          orderDate: Fmt.parse(b['created_at']),
        );
      }
    }
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => OrderInvoiceScreen(invoice: invoice)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final isDesktop = mediaQuery.size.width > 600 && !isSite(context);

    Widget content;
    if (_selectedNavIndex == 2) {
      content = _buildBookingsTab();
    } else {
      content = _buildPlaceholderTab(_selectedNavIndex);
    }

    Widget body = Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(child: content),
      bottomNavigationBar: const AppBottomNav(current: AppTab.bookings),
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

  Widget _buildBookingsTab() {
    final list = _filteredBookings;

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _loadBookings,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: ClampingScrollPhysics(),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: isSite(context) ? 28 : 12),

            // STEP 3: Header Section
            _buildTopHeader(),

            const SizedBox(height: 18),

            // STEP 4: Booking Summary (Booking Overview)
            _buildBookingOverview(),

            const SizedBox(height: 20),

            // STEP 5: Booking Filter Tabs
            _buildFilterTabs(),

            const SizedBox(height: 18),

            // STEP 6, 7 & 8: Booking Cards List or Empty State
            if (_loadError != null) ...[
              _buildLoadError(),
              const SizedBox(height: 12),
            ],
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              )
            else if (list.isEmpty)
              _buildEmptyState()
            else
              SiteList(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: list.length,
                min: 420,
                itemBuilder: (context, index) => _buildBookingCard(list[index]),
              ),

            if (isSite(context)) const SiteFooter(),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildTopHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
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
        if (!isSite(context)) const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'My Bookings',
                style: GoogleFonts.poppins(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Manage all your bookings in one place.',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// STEP 4: Booking Overview (4 Summary Metric Cards)
  Widget _buildBookingOverview() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Booking Overview',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _buildOverviewCard(
                label: 'Upcoming',
                count: _countByStatus(BookingStatus.upcoming),
                icon: Icons.upcoming_rounded,
                color: const PassColor(0xFF2A66B8, 0xFF82ABE3),
                bgColor: const PassColor(0xFFE6F0FC, 0xFF1C2938),
                filterIndex: 1,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildOverviewCard(
                label: 'Ongoing',
                count: _countByStatus(BookingStatus.ongoing),
                icon: LucideIcons.timer,
                color: const PassColor(0xFF9A5E00, 0xFFECBF79),
                bgColor: const PassColor(0xFFFFF2DE, 0xFF3C2E18),
                filterIndex: 2,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildOverviewCard(
                label: 'Completed',
                count: _countByStatus(BookingStatus.completed),
                icon: Icons.task_alt_rounded,
                color: const PassColor(0xFF0B7F56, 0xFF79ECC3),
                bgColor: const PassColor(0xFFE2F5EC, 0xFF21332B),
                filterIndex: 3,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildOverviewCard(
                label: 'Cancelled',
                count: _countByStatus(BookingStatus.cancelled),
                icon: LucideIcons.calendarX,
                color: const PassColor(0xFFC2343C, 0xFFDF868B),
                bgColor: const PassColor(0xFFFDEAEA, 0xFF391B1B),
                filterIndex: 4,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildOverviewCard({
    required String label,
    required int count,
    required IconData icon,
    required Color color,
    required Color bgColor,
    required int filterIndex,
  }) {
    final isSelected = _selectedFilterIndex == filterIndex;

    return GestureDetector(
      onTap: () => setState(() => _selectedFilterIndex = filterIndex),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? color : AppColors.border,
            width: isSelected ? 1.5 : 1.1,
          ),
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
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
              child: Icon(icon, color: color, size: 17),
            ),
            const SizedBox(height: 8),
            Text(
              '$count',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: GoogleFonts.poppins(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// STEP 5: Booking Filter Tabs
  Widget _buildFilterTabs() {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: _filters.length,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final isSelected = _selectedFilterIndex == index;

          return GestureDetector(
            onTap: () => setState(() => _selectedFilterIndex = index),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected ? AppColors.glow : AppColors.lightBg,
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
                  Icon(
                    _filterIcons[index],
                    size: 15,
                    color: isSelected ? AppColors.onPrimary : _filterColors[index],
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _filters[index],
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: isSelected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: isSelected ? AppColors.onPrimary : AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// STEP 6 & 7: Reusable Booking Card
  Widget _buildBookingCard(BookingItem item) {
    return GestureDetector(
      onTap: () => _openBookingDetails(item),
      child: Container(
        padding: const EdgeInsets.all(14),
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
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Category + Status Badge
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: item.categoryColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    item.categoryIcon,
                    color: item.categoryColor,
                    size: 17,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  item.categoryName,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: item.statusBgColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    item.statusLabel,
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: item.statusColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Title & ID
            Text(
              item.title,
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'ID: ${item.id}',
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: AppColors.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),

            // Date, Time & Action
            Row(
              children: [
                const Icon(
                  LucideIcons.calendar,
                  size: 13,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 4),
                Text(
                  item.date,
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(width: 10),
                const Icon(
                  LucideIcons.clock,
                  size: 13,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 4),
                Text(
                  item.time,
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const Spacer(),
                Text(
                  'Details',
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 2),
                const Icon(
                  LucideIcons.chevronRight,
                  size: 10,
                  color: AppColors.primary,
                ),
              ],
            ),
            if (item.canPay) ...[
              const SizedBox(height: 12),
              _payArea(item, () => _payBooking(item)),
            ],
          ],
        ),
      ),
    );
  }

  /// STEP 8: Premium Empty State
  Widget _buildLoadError() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const PassColor(0xFFFDEAEA, 0xFF391B1B),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const PassColor(0xFFF2C4C6, 0xFF573234)),
      ),
      child: Row(
        children: [
          const Icon(
            LucideIcons.wifiOff,
            color: PassColor(0xFFC2343C, 0xFFDF868B),
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _loadError!,
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: const PassColor(0xFFC2343C, 0xFFDF868B),
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              setState(() => _isLoading = true);
              _loadBookings();
            },
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    final currentFilter = _filters[_selectedFilterIndex];
    final String emptyTitle = _selectedFilterIndex == 0
        ? 'No Bookings Yet'
        : 'No $currentFilter Bookings';
    final String emptySubtitle = _selectedFilterIndex == 0
        ? 'Your bookings will appear here once you book a service, event or experience.'
        : 'You do not have any $currentFilter bookings at the moment.';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Custom Vector Calendar Illustration
          const Image3D('empty_bookings', width: 150, height: 150),
          const SizedBox(height: 20),

          Text(
            emptyTitle,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            emptySubtitle,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 22),

          SizedBox(
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _navigateToExplore,
              icon: const Icon(Icons.travel_explore_rounded, size: 18),
              label: Text(
                'Explore Services',
                style: GoogleFonts.poppins(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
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

  /// Placeholder View for Profile Tab (Index 3)
  Widget _buildPlaceholderTab(int index) {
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
              child: const Icon(
                LucideIcons.user,
                size: 36,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'My Profile',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Manage your Passwala account details, saved addresses, preferences and security.',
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
