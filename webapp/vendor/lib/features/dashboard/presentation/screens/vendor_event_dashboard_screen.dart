import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import '../../../../core/widgets/app_text_scale.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../../core/widgets/trend_chart.dart';
import '../../../../core/widgets/app_background.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../../core/state/vendor_sync.dart';
import '../../../events/data/models/vendor_event_draft.dart';
import '../../../events/data/vendor_event_store.dart';
import '../../../ticket_orders/data/models/vendor_ticket_order.dart';
import '../../../tours/data/vendor_tour_store.dart';
import '../../../tours/presentation/screens/vendor_tours_screen.dart';
import '../../../ticket_orders/data/vendor_ticket_order_store.dart';
import '../widgets/dashboard_record_list.dart';
import '../../../events/presentation/screens/vendor_create_event_screen.dart';
import '../../../events/presentation/screens/vendor_events_screen.dart';
import '../../../events/presentation/screens/vendor_ticket_categories_screen.dart';
import '../../../attendees/presentation/screens/vendor_attendees_screen.dart';
import '../../../ticket_orders/presentation/screens/vendor_ticket_orders_screen.dart';
import '../../../vendor_registration/data/models/vendor_registration_draft.dart';
import '../widgets/dashboard_empty_state.dart';
import '../widgets/dashboard_preview_banner.dart';
import '../widgets/dashboard_quick_action_card.dart';
import '../widgets/dashboard_summary_card.dart';
import '../widgets/vendor_bottom_navigation.dart';
import '../widgets/vendor_tab_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:passwala_vendor/core/widgets/web_frame.dart';

/// SCREEN 29 – EVENT ORGANIZER DASHBOARD
/// Dedicated operational hub preview for festival producers, event coordinators, and ticketed gatherings.
class VendorEventDashboardScreen extends StatefulWidget {
  final VendorRegistrationDraft draft;

  const VendorEventDashboardScreen({super.key, required this.draft});

  @override
  State<VendorEventDashboardScreen> createState() =>
      _VendorEventDashboardScreenState();
}

class _VendorEventDashboardScreenState
    extends State<VendorEventDashboardScreen> {
  int _selectedTicketTab = 0;

  // The queues are the real ticket order statuses (from the customer app).
  static const List<TicketOrderStatus> _tabStatuses = [
    TicketOrderStatus.confirmed, // customer bookings arrive confirmed
    TicketOrderStatus.pending,
    TicketOrderStatus.cancelled,
    TicketOrderStatus.refunded,
  ];

  List<VendorTicketOrder> _ordersIn(TicketOrderStatus s) =>
      VendorTicketOrderStore.instance.orders
          .where((o) => o.status == s)
          .toList();

  List<String> get _ticketTabs => [
    for (final s in _tabStatuses) '${s.label} (${_ordersIn(s).length})',
  ];

  /// Tickets sold = quantity of confirmed orders.
  int get _attendees => _ordersIn(
    TicketOrderStatus.confirmed,
  ).fold(0, (sum, o) => sum + o.quantity);

  /// Events by where they are in time, from their real dates and status.
  ({
    int drafts,
    int upcoming,
    int ongoing,
    int past,
    int cancelled,
    int published,
  })
  get _pipeline {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    var drafts = 0, upcoming = 0, ongoing = 0, past = 0, cancelled = 0;
    for (final e in VendorEventStore.instance.events) {
      switch (e.status) {
        case EventDraftStatus.draft:
          drafts++;
        case EventDraftStatus.cancelled:
          cancelled++;
        default:
          if (e.endDate.isBefore(today)) {
            past++;
          } else if (e.startDate.isAfter(today)) {
            upcoming++;
          } else {
            ongoing++;
          }
      }
    }
    return (
      drafts: drafts,
      upcoming: upcoming,
      ongoing: ongoing,
      past: past,
      cancelled: cancelled,
      published: upcoming + ongoing + past,
    );
  }

  /// Money from confirmed ticket bookings (all paid online with Passwala Pay).
  double get _revenue => _ordersIn(
    TicketOrderStatus.confirmed,
  ).fold(0.0, (sum, o) => sum + o.totalAmount);

  Widget _pipelinePanel() {
    final p = _pipeline;
    Widget stage(String label, int value, Color color) => Expanded(
      child: Column(
        children: [
          _CountUp(
            value: value.toDouble(),
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: VendorColors.secondaryText,
            ),
          ),
        ],
      ),
    );
    Widget money(
      String label,
      double value,
      IconData icon, {
      bool rupees = false,
    }) => Expanded(
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 16, color: VendorColors.primaryText),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _CountUp(
                  value: value,
                  prefix: rupees ? '₹' : '',
                  style: GoogleFonts.poppins(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: VendorColors.primaryText,
                  ),
                ),
                Text(
                  label,
                  style: GoogleFonts.poppins(
                    fontSize: 10.5,
                    color: VendorColors.secondaryText,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return Column(
      children: [
        // Sales: tickets sold and money taken, from real bookings only.
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: VendorColors.nightGradient,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              money('Tickets sold', _attendees.toDouble(), LucideIcons.ticket),
              money(
                'Ticket revenue',
                _revenue,
                LucideIcons.indianRupee,
                rupees: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        // Pipeline: where every event is right now.
        Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          decoration: BoxDecoration(
            color: VendorColors.cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: VendorColors.border),
          ),
          child: Row(
            children: [
              stage('Drafts', p.drafts, VendorColors.warning),
              stage('Upcoming', p.upcoming, VendorColors.primaryOrange),
              stage('Ongoing', p.ongoing, VendorColors.success),
              stage('Past', p.past, VendorColors.secondaryText),
              stage(
                'Cancelled',
                p.cancelled,
                const PassColor(0xFFC2343C, 0xFFDF868B),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    VendorSync.instance.addListener(_changed);
    // Fresh orders every time the Business tab opens.
    VendorSync.instance.loadAll();
  }

  @override
  void dispose() {
    VendorSync.instance.removeListener(_changed);
    super.dispose();
  }

  // Until the vendor taps a queue, show the first one that has something.
  bool _pickedTab = false;

  void _changed() {
    if (!mounted) return;
    setState(() {
      if (_pickedTab) return;
      for (var i = 0; i < 4; i++) {
        if (_ordersIn(_tabStatuses[i]).isNotEmpty) {
          _selectedTicketTab = i;
          break;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    final businessTitle = draft.businessName.isNotEmpty
        ? draft.businessName
        : 'Your Event Agency';
    final categoryLabel =
        draft.customBusinessCategory ?? draft.businessCategory;

    return Scaffold(
      bottomNavigationBar: VendorBottomNavigation(
        currentIndex: 1,
        onTabSelected: (i) => openVendorTab(context, i, draft),
      ),
      appBar: AppBar(
        title: Text(
          'Events & Festivals Hub',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
        ),
      ),
      body: AppBackground(
        showAmbientGlow: false,
        child: ResponsiveLayout(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Mandatory Read-Only Preview Banner
                DashboardPreviewBanner(status: draft.verificationStatus),

                // Organizer Profile Header
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: VendorColors.cardBg,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: VendorColors.border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: VendorColors.lightOrange,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          LucideIcons.tent,
                          size: 24,
                          color: VendorColors.primaryOrange,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              businessTitle,
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: VendorColors.primaryText,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$categoryLabel • ${draft.organizerType?.label ?? "Event Organization"}',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                color: VendorColors.secondaryText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // Summary Cards without fake numbers or sales figures
                Text(
                  'Event Operations Summary',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: VendorColors.primaryText,
                  ),
                ),
                const SizedBox(height: 10),

                GridView.count(
                  crossAxisCount: isSite(context) ? 4 : 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  mainAxisExtent: tileHeight(context, 112),
                  children: [
                    DashboardSummaryCard(
                      title: 'Total Events',
                      emptyValue: VendorEventStore.instance.totalEventsCount > 0
                          ? '${VendorEventStore.instance.totalEventsCount}'
                          : '--',
                      subtitle: VendorEventStore.instance.totalEventsCount > 0
                          ? '${VendorEventStore.instance.draftEventsCount} drafts, ${VendorEventStore.instance.scheduledEventsCount} scheduled'
                          : 'No events published yet',
                      icon: Icons.event_note_outlined,
                    ),
                    DashboardSummaryCard(
                      title: 'Ticket Orders',
                      emptyValue:
                          VendorTicketOrderStore.instance.totalOrdersCount > 0
                          ? '${VendorTicketOrderStore.instance.totalOrdersCount}'
                          : '--',
                      subtitle:
                          VendorTicketOrderStore.instance.totalOrdersCount > 0
                          ? '${VendorTicketOrderStore.instance.confirmedOrdersCount} confirmed, ${VendorTicketOrderStore.instance.pendingOrdersCount} pending'
                          : 'No ticket orders yet',
                      icon: LucideIcons.ticket,
                    ),
                    DashboardSummaryCard(
                      title: 'Ticket Tiers',
                      emptyValue:
                          VendorEventStore.instance.ticketCategories.isNotEmpty
                          ? '${VendorEventStore.instance.ticketCategories.length}'
                          : '--',
                      subtitle:
                          VendorEventStore.instance.ticketCategories.isNotEmpty
                          ? '${VendorEventStore.instance.ticketCategories.length} active tiers configured'
                          : 'Tiers not configured',
                      icon: LucideIcons.ticket,
                    ),
                    DashboardSummaryCard(
                      title: 'Total Attendees',
                      emptyValue: _attendees > 0 ? '$_attendees' : '--',
                      subtitle: _attendees > 0
                          ? 'Tickets sold (confirmed orders)'
                          : 'No tickets sold yet',
                      icon: Icons.group_outlined,
                      accentColor: PassColor(0xFF0B7F56, 0xFF79ECC3),
                    ),
                  ],
                ),

                const SizedBox(height: 14),
                _pipelinePanel(),
                const SizedBox(height: 10),
                // Real ticket sales per day and seats left per event.
                const VendorTrendCard(kind: TrendKind.tickets),
                const SizedBox(height: 10),
                const VendorEventSeatsCard(),

                const SizedBox(height: 22),

                // Event Management Preview Shortcuts
                Text(
                  'Event & Ticketing Management',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: VendorColors.primaryText,
                  ),
                ),
                const SizedBox(height: 10),

                DashboardQuickActionCard(
                  title: 'Create New Event',
                  subtitle: 'Publish schedule, venue, date & line-up',
                  icon: Icons.add_box_outlined,
                  isHighlight: true,
                  onTap: () {
                    Navigator.of(context)
                        .push(
                          MaterialPageRoute(
                            builder: (context) =>
                                VendorCreateEventScreen(draft: draft),
                          ),
                        )
                        .then((_) => setState(() {}));
                  },
                ),
                const SizedBox(height: 8),
                DashboardQuickActionCard(
                  title: 'Manage Created Events',
                  subtitle: 'Edit event details, banners & venue maps',
                  icon: LucideIcons.calendarCheck,
                  onTap: () {
                    Navigator.of(context)
                        .push(
                          MaterialPageRoute(
                            builder: (context) =>
                                VendorEventsScreen(draft: draft),
                          ),
                        )
                        .then((_) => setState(() {}));
                  },
                ),
                const SizedBox(height: 8),
                DashboardQuickActionCard(
                  title: 'Ticket Categories & Passes',
                  subtitle: 'General, VIP, Early Bird & Group passes',
                  icon: LucideIcons.layers,
                  onTap: () {
                    Navigator.of(context)
                        .push(
                          MaterialPageRoute(
                            builder: (context) =>
                                const VendorTicketCategoriesScreen(),
                          ),
                        )
                        .then((_) => setState(() {}));
                  },
                ),
                const SizedBox(height: 8),
                // Tours are events of type "tour": published to customers
                // with departures and seats, booked like any event.
                DashboardQuickActionCard(
                  title: 'Create a Tour',
                  subtitle: 'Departures, itinerary, per-person price & seats',
                  icon: LucideIcons.compass,
                  onTap: () {
                    Navigator.of(context)
                        .push(
                          MaterialPageRoute(
                            builder: (context) => VendorCreateEventScreen(
                              draft: draft,
                              initialType: WizardEventType.tour,
                            ),
                          ),
                        )
                        .then((_) => setState(() {}));
                  },
                ),
                // Tours saved by the old phone-only Tours screen (never shown
                // to customers) stay readable until re-created as tour events.
                if (VendorTourStore.instance.tours.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  DashboardQuickActionCard(
                    title: 'Old tours on this phone',
                    subtitle:
                        'Not visible to customers. Re-create them with "Create a Tour".',
                    icon: LucideIcons.archive,
                    onTap: () {
                      Navigator.of(context)
                          .push(
                            MaterialPageRoute(
                              builder: (context) => const VendorToursScreen(),
                            ),
                          )
                          .then((_) => setState(() {}));
                    },
                  ),
                ],
                const SizedBox(height: 8),
                DashboardQuickActionCard(
                  title: 'Ticket Orders & Sales',
                  subtitle: 'View booking passes, buyer contact & status',
                  icon: LucideIcons.receipt,
                  onTap: () {
                    Navigator.of(context)
                        .push(
                          MaterialPageRoute(
                            builder: (context) =>
                                const VendorTicketOrdersScreen(),
                          ),
                        )
                        .then((_) => setState(() {}));
                  },
                ),
                const SizedBox(height: 8),
                DashboardQuickActionCard(
                  title: 'Attendees & Check-in Desk',
                  subtitle: 'Guest directory & entry gate check-in station',
                  icon: LucideIcons.users,
                  onTap: () {
                    Navigator.of(context)
                        .push(
                          MaterialPageRoute(
                            builder: (context) => const VendorAttendeesScreen(),
                          ),
                        )
                        .then((_) => setState(() {}));
                  },
                ),

                const SizedBox(height: 22),

                // Ticket & Attendee Management Filter
                Text(
                  'Attendee Management',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: VendorColors.primaryText,
                  ),
                ),
                const SizedBox(height: 10),

                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _ticketTabs.asMap().entries.map((entry) {
                      final isSelected = _selectedTicketTab == entry.key;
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
                              setState(() {
                                _pickedTab = true;
                                _selectedTicketTab = entry.key;
                              });
                            }
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),

                const SizedBox(height: 12),

                Builder(
                  builder: (context) {
                    final status = _tabStatuses[_selectedTicketTab];
                    final rows = _ordersIn(status)
                      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
                    if (rows.isEmpty) {
                      return DashboardEmptyState(
                        icon: LucideIcons.ticket,
                        title: 'No ${status.label} Orders',
                        message:
                            'Ticket orders from the Passwala customer app appear here.',
                      );
                    }
                    return DashboardRecordList(
                      records: [
                        for (final o in rows.take(5))
                          DashboardRecord(
                            title:
                                '${o.customerName.isEmpty ? 'Customer' : o.customerName} · ${o.quantity} × ${o.ticketCategoryName.isEmpty ? 'Ticket' : o.ticketCategoryName}',
                            subtitle:
                                '${o.eventTitle} · ${shortWhen(o.createdAt)}',
                            trailing: rupees(o.totalAmount),
                            status: o.status.label,
                            statusColor: o.status.color,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    const VendorTicketOrdersScreen(),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),

                const SizedBox(height: 28),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A number that counts up when it first shows or changes (short and light:
/// one tween, no repeating animation).
class _CountUp extends StatelessWidget {
  const _CountUp({required this.value, required this.style, this.prefix = ''});

  final double value;
  final TextStyle style;
  final String prefix;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) {
        final whole = v.round();
        // Indian grouping: 1,23,456
        final s = whole.toString();
        final head = s.length > 3 ? s.substring(0, s.length - 3) : '';
        final tail = s.length > 3 ? s.substring(s.length - 3) : s;
        final grouped = head.isEmpty
            ? tail
            : '${head.replaceAllMapped(RegExp(r'(\d)(?=(\d\d)+$)'), (m) => '${m[1]},')},$tail';
        return Text('$prefix$grouped', style: style, maxLines: 1);
      },
    );
  }
}
