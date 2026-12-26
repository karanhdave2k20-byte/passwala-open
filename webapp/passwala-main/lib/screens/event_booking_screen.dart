import 'package:passwala/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/app_colors.dart';
import '../models/event_model.dart';
import '../models/event_ticket_model.dart';
import '../services/api_service.dart';
import '../utils/format.dart';
import 'event_eticket_screen.dart';
import 'wallet_actions.dart';
import '../widgets/booking_success.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/coupon_box.dart';
import '../widgets/split_bill_sheet.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Passwala – Screen 44: Event Booking & Registration Preview Screen
///
/// Features:
/// 1. Header: "Event Registration" with back button
/// 2. Event Summary Card (Title, Category, Venue, City)
/// 3. Registration Form:
///    - Full Name (Required)
///    - Email Address (Required, formatted)
///    - Mobile Number (Required, 10 digits)
/// 4. Ticket Quantity Selector (Enabled conditionally when seats/pass limits exist)
/// 5. Price Summary Section (Displayed strictly when genuine pricing exists)
/// 6. Review Registration Details Preview
/// 7. Submit Action with Honest Disclaimer (Explaining backend booking is pending)
/// 8. Strict Rule: Never generates fake ticket IDs, QR codes, or payment confirmations
/// 9. Responsive Desktop Wrapper (> 600px)
class EventBookingScreen extends StatefulWidget {
  final EventModel event;
  final String location;

  const EventBookingScreen({
    super.key,
    required this.event,
    required this.location,
  });

  @override
  State<EventBookingScreen> createState() => _EventBookingScreenState();
}

class _EventBookingScreenState extends State<EventBookingScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _emailCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();

  int _ticketQuantity = 1;
  String? _ticketId;
  String? _eventDateId;

  /// Ticket types on sale for the chosen date (passes always).
  List<EventTicketOption> get _ticketsForDate => widget.event.tickets
      .where((t) => t.availableFor(_eventDateId))
      .toList();

  /// Chooses the first ticket with seats for the current date.
  void _pickFirstTicket() {
    final current = _selectedTicket;
    if (current != null && current.availableFor(_eventDateId) && !current.soldOut) {
      return;
    }
    _ticketId = _ticketsForDate
        .where((t) => !t.soldOut)
        .map((t) => t.id)
        .firstOrNull;
  }

  /// A pass for all dates needs no date.
  bool get _passChosen => _selectedTicket?.allDates == true;

  /// Up to 5 per booking, never more than the seats left.
  int get _maxTickets {
    final left = _selectedTicket?.availableSeats ?? widget.event.availableSeats;
    return left == null ? 5 : left.clamp(1, 5);
  }

  EventTicketOption? get _selectedTicket {
    for (final t in widget.event.tickets) {
      if (t.id == _ticketId) return t;
    }
    return null;
  }

  /// Price of one ticket: the chosen ticket type, else the event's price.
  double get _unitPrice => _selectedTicket?.price ?? widget.event.price ?? 0;

  String _formatDate(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year}  ${two(d.hour)}:${two(d.minute)}';
  }

  String? _validationError;
  bool _isBooking = false;

  @override
  void initState() {
    super.initState();
    if (widget.event.dates.isNotEmpty) {
      _eventDateId = widget.event.dates.first.id;
    }
    _pickFirstTicket();
    _prefillFromProfile();
  }

  /// Fill the attendee form with the signed-in user's details.
  Future<void> _prefillFromProfile() async {
    final user = await ApiService().getCurrentUser();
    if (user == null || !mounted) return;
    String v(String k) => user[k]?.toString() ?? '';
    setState(() {
      if (_nameCtrl.text.isEmpty) _nameCtrl.text = v('displayName');
      if (_emailCtrl.text.isEmpty && v('email') != 'null') {
        _emailCtrl.text = v('email');
      }
      if (_phoneCtrl.text.isEmpty) {
        final digits = v('phoneNumber').replaceAll(RegExp(r'\D'), '');
        _phoneCtrl.text = digits.length > 10
            ? digits.substring(digits.length - 10)
            : digits;
      }
    });
  }

  double get _total => _unitPrice * _ticketQuantity;

  AppliedCoupon? _coupon;

  /// What is really paid: the total minus the coupon.
  double get _toPay =>
      (_total - (_coupon?.discount ?? 0)).clamp(0, double.infinity).toDouble();

  /// Pays by Paytm / UPI, straight to Passwala's bank account. The server books
  /// the ticket by itself when the money arrives. Returns true only when the
  /// customer chose to pay from the balance: then the caller books it.
  Future<bool> _payOnline(Map<String, dynamic> booking) async {
    void problem(String text) {
      if (mounted) setState(() => _validationError = text);
    }

    final way = await choosePayWay(context, _toPay, onProblem: problem);
    if (way == null || !mounted) return false;
    if (way == PayWay.balance) return true;
    final paid = await showPaySheet(
      context,
      amount: _toPay,
      payFor: {'type': 'event', 'booking': booking},
    );
    if (!mounted) return false;
    if (paid.bookingId != null) {
      final r = await ApiService().getBooking(paid.bookingId!);
      if (!mounted) return false;
      if (r.ok) {
        _showBooked(Map<String, dynamic>.from(r.data['booking'] as Map));
      } else {
        problem('Your ticket is booked. See My Bookings.');
      }
    } else if (paid.checking) {
      problem(
        'We are checking your payment. Your ticket is booked by itself as '
        'soon as it is confirmed. Do not pay again: you will get a notification.',
      );
    } else if (paid.error != null) {
      problem(
        '${tr(paid.error!)} ${tr('Your money is safe in your Passwala Pay balance.')}',
      );
    } else {
      // Paid through a server that only adds the money: book with it.
      return paid.credited;
    }
    return false;
  }

  bool _paying = false;

  Future<void> _bookOnServer(String name, String email, String phone) async {
    if (_paying || _isBooking) return;
    final paid = _toPay > 0;
    final body = <String, dynamic>{
      'kind': 'event',
      'eventId': widget.event.id,
      'quantity': _ticketQuantity,
      if (_total > 0) 'paymentMethod': 'wallet',
      if (_total > 0) 'couponCode': ?_coupon?.code,
      'ticketId': ?_ticketId,
      if (!_passChosen) 'eventDateId': ?_eventDateId,
      'notes': 'Attendee: $name, $email, $phone',
    };
    if (paid) {
      _paying = true;
      try {
        if (!await _payOnline(body)) return;
      } finally {
        _paying = false;
      }
    }
    if (!mounted) return;
    setState(() => _isBooking = true);
    final r = await ApiService().createBooking(body);
    if (!mounted) return;
    setState(() => _isBooking = false);
    if (!r.ok) {
      setState(() => _validationError = r.error);
      return;
    }
    _showBooked(r.data['booking'] as Map<String, dynamic>);
  }

  /// Booked (the server confirmed it): success on Home, with the ticket.
  void _showBooked(Map<String, dynamic> booking) {
    final pass = EventTicketModel(
      id: booking['reference']?.toString(),
      sessionAt: Fmt.parse(booking['scheduled_at']),
      total: double.tryParse('${booking['total']}') ?? _toPay,
      event: widget.event,
      organizerName: widget.event.organizerName,
      organizerContact: widget.event.organizerContact,
      ticketType:
          booking['ticket_name']?.toString() ??
          _selectedTicket?.name ??
          (widget.event.isFree ? 'Free Pass' : 'General Admission'),
      ticketQuantity: _ticketQuantity,
      attendeeName: _nameCtrl.text.trim(),
      attendeeEmail: _emailCtrl.text.trim(),
      attendeePhone: _phoneCtrl.text.trim(),
      issuedAt: DateTime.now(),
      status: 'Upcoming',
      isPreview: false,
    );
    // Booked (the server confirmed it): go back to Home and celebrate there,
    // with the booking ID and a way straight to the ticket.
    final nav = Navigator.of(context);
    nav.popUntil((route) => route.isFirst);
    showBookingSuccess(
      nav.context,
      title: 'Ticket booked!',
      message:
          '${widget.event.title}\n$_ticketQuantity ticket${_ticketQuantity == 1 ? '' : 's'} · '
          'saved in My Bookings',
      reference: pass.id,
      onPrimary: () => nav.push(
        MaterialPageRoute(builder: (_) => EventETicketScreen(ticket: pass)),
      ),
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  void _handleSubmit() {
    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();

    if (name.isEmpty) {
      setState(
        () => _validationError = 'Please enter your full attendee name.',
      );
      return;
    }

    if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
      setState(() => _validationError = 'Please enter a valid email address.');
      return;
    }

    if (phone.isEmpty || phone.length < 10) {
      setState(
        () => _validationError = 'Please enter a valid 10-digit mobile number.',
      );
      return;
    }

    setState(() => _validationError = null);

    if (_isBooking) return;
    final eventId = widget.event.id ?? '';
    if (RegExp(r'^[0-9a-f-]{36}$').hasMatch(eventId)) {
      ApiService().hasServerSession().then((loggedIn) {
        if (!mounted) return;
        if (loggedIn) {
          _bookOnServer(name, email, phone);
        } else {
          setState(
            () => _validationError = 'Please log in with WhatsApp to book.',
          );
        }
      });
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        contentPadding: const EdgeInsets.all(24),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: const BoxDecoration(
                color: AppColors.lightOrange,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                LucideIcons.info,
                color: AppColors.primary,
                size: 34,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Not available online',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'This event is not listed on Passwala, so it cannot be booked here.\n\nNo ticket was issued and no payment was taken.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                icon: const Icon(LucideIcons.ticket, size: 18),
                label: Text(
                  'Close',
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                  shadowColor: const Color(0x14000000),
                  elevation: 4,
                  backgroundColor: AppColors.action,
                  foregroundColor: AppColors.onAction,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: OutlinedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.of(context).popUntil((route) => route.isFirst);
                },
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  'Back to Passwala Home',
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final isDesktop = mediaQuery.size.width > 600;

    Widget body = Scaffold(
      bottomNavigationBar: const AppBottomNav(current: AppTab.events),
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,

        title: Text(
          'Event Registration',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
            letterSpacing: -0.3,
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildEventSummaryCard(),
                      const SizedBox(height: 16),
                      if (_validationError != null)
                        _buildValidationErrorBanner(),
                      _buildRegistrationForm(),
                      const SizedBox(height: 16),
                      if (widget.event.dates.isNotEmpty && !_passChosen) ...[
                        _buildDatePicker(),
                        const SizedBox(height: 16),
                      ],
                      if (widget.event.tickets.isNotEmpty) ...[
                        _buildTicketPicker(),
                        const SizedBox(height: 16),
                      ],
                      _buildQuantitySelector(),
                      const SizedBox(height: 16),
                      if (_total > 0) ...[
                        CouponBox(
                          kind: 'event',
                          amount: _total,
                          applied: _coupon,
                          onChanged: (c) => setState(() => _coupon = c),
                        ),
                        const SizedBox(height: 16),
                      ],
                      _buildPriceSummary(),
                      const SizedBox(height: 16),
                      _buildReviewSummaryCard(),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
            _buildBottomActionBar(),
          ],
        ),
      ),
    );

    if (!isDesktop) return body;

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

  // 1. EVENT SUMMARY
  Widget _buildEventSummaryCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.lightBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: const BoxDecoration(
              color: AppColors.lightOrange,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              LucideIcons.armchair,
              color: AppColors.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(
                    widget.event.category,
                    style: GoogleFonts.poppins(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.event.title,
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.event.venue ?? widget.location,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildValidationErrorBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const PassColor(0xFFFDEAEA, 0xFF391B1B),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const PassColor(0xFFF2C4C6, 0xFF573234)),
      ),
      child: Row(
        children: [
          const Icon(
            LucideIcons.circleAlert,
            color: AppColors.error,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _validationError!,
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.error,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 2. REGISTRATION FORM
  Widget _buildRegistrationForm() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Attendee Information',
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _nameCtrl,
            onChanged: (_) {
              if (_validationError != null) {
                setState(() => _validationError = null);
              }
            },
            decoration: InputDecoration(
              labelText: 'Full Name *',
              labelStyle: GoogleFonts.poppins(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
              prefixIcon: const Icon(
                LucideIcons.user,
                size: 20,
                color: AppColors.primary,
              ),
              filled: true,
              fillColor: AppColors.inputBg,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.border),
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
          TextField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            onChanged: (_) {
              if (_validationError != null) {
                setState(() => _validationError = null);
              }
            },
            decoration: InputDecoration(
              labelText: 'Email Address *',
              labelStyle: GoogleFonts.poppins(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
              prefixIcon: const Icon(
                LucideIcons.mail,
                size: 20,
                color: AppColors.primary,
              ),
              filled: true,
              fillColor: AppColors.inputBg,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.border),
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
          TextField(
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            onChanged: (_) {
              if (_validationError != null) {
                setState(() => _validationError = null);
              }
            },
            decoration: InputDecoration(
              labelText: 'Mobile Number *',
              labelStyle: GoogleFonts.poppins(
                fontSize: 12.5,
                color: AppColors.textSecondary,
              ),
              prefixIcon: const Icon(
                LucideIcons.phone,
                size: 20,
                color: AppColors.primary,
              ),
              filled: true,
              fillColor: AppColors.inputBg,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: AppColors.border),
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
        ],
      ),
    );
  }

  // 3. QUANTITY SELECTOR
  Widget _choiceCard(String title, List<Widget> chips) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.lightBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: chips),
        ],
      ),
    );
  }

  /// Ticket types as ticket stubs: the chosen one lights up (brand border,
  /// lime edge and tick) with a small pop.
  Widget _buildTicketPicker() {
    return _choiceCard('Choose ticket', [
      for (final t in _ticketsForDate)
        _TicketStub(
          key: Key('ticket-option-${t.id}'),
          name: '${t.name}${t.allDates ? ' (all dates)' : ''}',
          price: '₹${t.price.toStringAsFixed(0)}',
          note: t.soldOut
              ? 'Sold out'
              : (t.availableSeats != null ? '${t.availableSeats} left' : 'Open seats'),
          selected: _ticketId == t.id,
          soldOut: t.soldOut,
          onTap: t.soldOut
              ? null
              : () => setState(() {
                  _ticketId = t.id;
                  if (_ticketQuantity > _maxTickets) {
                    _ticketQuantity = _maxTickets;
                  }
                }),
        ),
    ]);
  }

  Widget _buildDatePicker() {
    return _choiceCard(switch (widget.event.eventType) {
      EventType.tour => 'Choose departure',
      EventType.multiDay => 'Choose date / session',
      EventType.single => 'Choose date',
    }, [
      for (final d in widget.event.dates)
        ChoiceChip(
          label: Text(
            '${_formatDate(d.startsAt)}'
            '${d.city != null && d.city!.isNotEmpty ? ' · ${d.city}' : ''}',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          selected: _eventDateId == d.id,
          onSelected: (_) => setState(() {
            _eventDateId = d.id;
            // Each date may have its own ticket types and seats.
            _pickFirstTicket();
            if (_ticketQuantity > _maxTickets) _ticketQuantity = _maxTickets;
          }),
        ),
    ]);
  }

  Widget _buildQuantitySelector() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Attendee Passes',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline_rounded),
                    color: _ticketQuantity > 1
                        ? AppColors.primary
                        : AppColors.textMuted,
                    onPressed: _ticketQuantity > 1
                        ? () => setState(() => _ticketQuantity--)
                        : null,
                  ),
                  // The number slides up (more) or down (fewer).
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    transitionBuilder: (child, anim) => SlideTransition(
                      position: Tween(
                        begin: const Offset(0, 0.6),
                        end: Offset.zero,
                      ).animate(anim),
                      child: FadeTransition(opacity: anim, child: child),
                    ),
                    child: Text(
                      '$_ticketQuantity',
                      key: ValueKey(_ticketQuantity),
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const Key('ticket-more'),
                    icon: const Icon(LucideIcons.circlePlus),
                    color: _ticketQuantity < _maxTickets
                        ? AppColors.primary
                        : AppColors.textMuted,
                    onPressed: _ticketQuantity < _maxTickets
                        ? () => setState(() => _ticketQuantity++)
                        : null,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Seats are confirmed when you book. If the event is full, you will see a message.',
            style: GoogleFonts.poppins(
              fontSize: 11.5,
              color: AppColors.textSecondary,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  // 4. PRICE SUMMARY
  Widget _buildPriceSummary() {
    final hasPrice = _selectedTicket != null || widget.event.price != null;
    final isFree =
        widget.event.isFree ||
        (widget.event.price != null && widget.event.price == 0);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.lightBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Pricing Summary',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                isFree
                    ? 'Free'
                    : (hasPrice
                          ? Fmt.rupees(_toPay)
                          : 'To be confirmed'),
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            isFree
                ? 'This event has no registration or ticket fee.'
                : (hasPrice
                      ? '${_selectedTicket?.name ?? 'Base price'}: ₹${_unitPrice.toStringAsFixed(0)} × $_ticketQuantity${_coupon == null ? '' : ' − ${Fmt.rupees(_coupon!.discount)} (${_coupon!.code})'}.'
                      : 'The organiser has not set a ticket price yet.'),
            style: GoogleFonts.poppins(
              fontSize: 11.5,
              color: AppColors.textSecondary,
              height: 1.35,
            ),
          ),
          // One ticket is one person: nothing to split.
          if (!isFree && hasPrice && _toPay > 0 && _ticketQuantity >= 2) ...[
            const SizedBox(height: 12),
            SplitBillButton(
              amount: _toPay,
              people: _ticketQuantity,
              title: widget.event.title,
            ),
          ],
        ],
      ),
    );
  }

  // 5. REVIEW SUMMARY CARD
  Widget _buildReviewSummaryCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Before you book',
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _total > 0
                ? 'Pay directly with Paytm, PhonePe, GPay or any UPI app. Your ticket and QR code are in My Tickets as soon as the payment is confirmed. '
                      'If you cancel before the event starts, you get the money back in your Passwala Pay balance.'
                : 'Your booking ID is shown after booking and saved in My Tickets. You can cancel before the event starts.',
            style: GoogleFonts.poppins(
              fontSize: 11.5,
              color: AppColors.textSecondary,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  // 6. BOTTOM ACTION BAR
  Widget _buildBottomActionBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(
          top: BorderSide(color: AppColors.borderLight, width: 1.2),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            onPressed: _handleSubmit,
            style: ElevatedButton.styleFrom(
              shadowColor: const Color(0x14000000),
              backgroundColor: AppColors.action,
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    _isBooking
                        ? 'Booking…'
                        : _toPay > 0
                        ? 'Pay ${Fmt.rupees(_toPay)} with Paytm / UPI'
                        : 'Confirm Booking',
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.onAction,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  LucideIcons.arrowRight,
                  size: 18,
                  color: AppColors.onAction,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One ticket type, drawn as a ticket stub with a notch. Selected: brand
/// tint, lime edge, a tick, and a short pop.
class _TicketStub extends StatelessWidget {
  final String name;
  final String price;
  final String note;
  final bool selected;
  final bool soldOut;
  final VoidCallback? onTap;

  const _TicketStub({
    super.key,
    required this.name,
    required this.price,
    required this.note,
    required this.selected,
    required this.soldOut,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      label: '$name, $price, $note',
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedScale(
          scale: selected ? 1.0 : 0.97,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutBack,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            decoration: BoxDecoration(
              color: selected ? AppColors.violetTint : AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? AppColors.primary : AppColors.border,
                width: selected ? 1.6 : 1,
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 14,
                        offset: const Offset(0, 5),
                      ),
                    ]
                  : null,
            ),
            child: Opacity(
              opacity: soldOut ? 0.5 : 1,
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    width: 6,
                    height: 40,
                    decoration: BoxDecoration(
                      color: selected ? AppColors.glow : AppColors.border,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: GoogleFonts.poppins(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          note,
                          style: GoogleFonts.poppins(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: soldOut ? AppColors.error : AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    price,
                    style: GoogleFonts.poppins(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                    child: selected
                        ? Container(
                            key: const ValueKey('on'),
                            width: 24,
                            height: 24,
                            decoration: const BoxDecoration(
                              color: AppColors.glow,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.check_rounded, size: 16, color: AppColors.onLime),
                          )
                        : Container(
                            key: const ValueKey('off'),
                            width: 24,
                            height: 24,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.border, width: 1.5),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}