import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import '../../../../core/widgets/app_text_scale.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/state/vendor_sync.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../../core/widgets/trend_chart.dart';
import '../../../appointments/data/models/vendor_appointment_draft.dart';
import '../widgets/dashboard_record_list.dart';
import '../../../../core/widgets/app_background.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../appointments/data/vendor_appointment_store.dart';
import '../../../appointments/presentation/screens/vendor_appointments_screen.dart';
import '../../../services/data/vendor_service_store.dart';
import '../../../services/presentation/screens/vendor_add_service_screen.dart';
import '../../../services/presentation/screens/vendor_service_availability_screen.dart';
import '../../../services/presentation/screens/vendor_service_catalog_screen.dart';
import '../../../services/presentation/screens/vendor_service_pricing_screen.dart';
import '../../../vendor_registration/data/models/vendor_registration_draft.dart';
import '../widgets/dashboard_empty_state.dart';
import '../widgets/dashboard_preview_banner.dart';
import '../widgets/dashboard_quick_action_card.dart';
import '../widgets/dashboard_summary_card.dart';
import '../widgets/vendor_bottom_navigation.dart';
import '../widgets/vendor_tab_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:passwala_vendor/core/widgets/web_frame.dart';

/// SCREEN 28 – HOME / LOCAL SERVICES DASHBOARD
/// Dedicated operational hub preview for service contractors, trades, and doorstep professionals.
class VendorServiceDashboardScreen extends StatefulWidget {
  final VendorRegistrationDraft draft;

  const VendorServiceDashboardScreen({super.key, required this.draft});

  @override
  State<VendorServiceDashboardScreen> createState() =>
      _VendorServiceDashboardScreenState();
}

class _VendorServiceDashboardScreenState
    extends State<VendorServiceDashboardScreen> {
  int _selectedAppointmentFilterIndex = 0;
  static const List<String> _filterNames = [
    'New Requests',
    'Confirmed',
    'In Progress',
    'Completed',
  ];
  static const List<AppointmentStatus> _filterStatus = [
    AppointmentStatus.pending,
    AppointmentStatus.confirmed,
    AppointmentStatus.inProgress,
    AppointmentStatus.completed,
  ];

  List<VendorAppointmentDraft> _queue(int i) => VendorAppointmentStore
      .instance
      .appointments
      .where((a) => a.status == _filterStatus[i])
      .toList();

  List<String> get _appointmentFilters => [
    for (var i = 0; i < _filterNames.length; i++)
      '${_filterNames[i]} (${_queue(i).length})',
  ];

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
        if (_queue(i).isNotEmpty) {
          _selectedAppointmentFilterIndex = i;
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
        : 'Your Service Business';
    final categoryLabel =
        draft.customBusinessCategory ?? draft.businessCategory;
    final providerName =
        draft.ownerDisplayName != null && draft.ownerDisplayName!.isNotEmpty
        ? draft.ownerDisplayName!
        : draft.ownerLegalName.isNotEmpty
        ? draft.ownerLegalName
        : 'Service Partner';

    return Scaffold(
      bottomNavigationBar: VendorBottomNavigation(
        currentIndex: 1,
        onTabSelected: (i) => openVendorTab(context, i, draft),
      ),
      appBar: AppBar(
        title: Text(
          'Services Hub',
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

                // Service Provider Profile Header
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
                          LucideIcons.wrench,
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
                              '$categoryLabel • $providerName',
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

                // Summary Cards without fake numbers
                Text(
                  'Appointments & Jobs Summary',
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
                      title: 'Total Services',
                      emptyValue: VendorServiceStore.instance.totalCount > 0
                          ? '${VendorServiceStore.instance.totalCount}'
                          : '--',
                      subtitle: VendorServiceStore.instance.totalCount > 0
                          ? '${VendorServiceStore.instance.activeCount} active drafts'
                          : 'No service items listed',
                      icon: LucideIcons.pencilRuler,
                    ),
                    DashboardSummaryCard(
                      title: 'New Requests',
                      emptyValue:
                          VendorAppointmentStore.instance.pendingCount > 0
                          ? '${VendorAppointmentStore.instance.pendingCount}'
                          : '--',
                      subtitle: VendorAppointmentStore.instance.pendingCount > 0
                          ? '${VendorAppointmentStore.instance.pendingCount} pending requests'
                          : 'No pending booking inquiries',
                      icon: LucideIcons.calendar,
                    ),
                    DashboardSummaryCard(
                      title: 'Upcoming Bookings',
                      emptyValue:
                          VendorAppointmentStore.instance.confirmedCount +
                                  VendorAppointmentStore
                                      .instance
                                      .inProgressCount >
                              0
                          ? '${VendorAppointmentStore.instance.confirmedCount + VendorAppointmentStore.instance.inProgressCount}'
                          : '--',
                      subtitle:
                          VendorAppointmentStore.instance.confirmedCount +
                                  VendorAppointmentStore
                                      .instance
                                      .inProgressCount >
                              0
                          ? '${VendorAppointmentStore.instance.confirmedCount} confirmed, ${VendorAppointmentStore.instance.inProgressCount} in progress'
                          : 'No scheduled client visits',
                      icon: LucideIcons.calendarCheck,
                    ),
                    DashboardSummaryCard(
                      title: 'Completed Jobs',
                      emptyValue:
                          VendorAppointmentStore.instance.completedCount > 0
                          ? '${VendorAppointmentStore.instance.completedCount}'
                          : '--',
                      subtitle:
                          VendorAppointmentStore.instance.completedCount > 0
                          ? 'Finished appointments'
                          : 'None completed yet',
                      icon: Icons.assignment_turned_in_outlined,
                      accentColor: PassColor(0xFF0B7F56, 0xFF79ECC3),
                    ),
                  ],
                ),

                const SizedBox(height: 22),

                // Real bookings per day (GET /stats).
                const VendorTrendCard(kind: TrendKind.services),
                const SizedBox(height: 22),

                // Service Management Preview Shortcuts
                Text(
                  'Service Catalog Management',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: VendorColors.primaryText,
                  ),
                ),
                const SizedBox(height: 10),

                DashboardQuickActionCard(
                  title: 'Add New Service',
                  subtitle: 'Define service title, duration & estimate',
                  icon: Icons.add_task_rounded,
                  isHighlight: true,
                  onTap: () {
                    Navigator.of(context)
                        .push(
                          MaterialPageRoute(
                            builder: (context) =>
                                VendorAddServiceScreen(draft: draft),
                          ),
                        )
                        .then((_) => setState(() {}));
                  },
                ),
                const SizedBox(height: 8),
                DashboardQuickActionCard(
                  title: 'Manage Service Offerings',
                  subtitle: 'Package tiers and visiting charges',
                  icon: Icons.medical_services_outlined,
                  onTap: () {
                    Navigator.of(context)
                        .push(
                          MaterialPageRoute(
                            builder: (context) =>
                                VendorServiceCatalogScreen(draft: draft),
                          ),
                        )
                        .then((_) => setState(() {}));
                  },
                ),
                const SizedBox(height: 8),
                DashboardQuickActionCard(
                  title: 'Custom Rate Cards & Pricing',
                  subtitle: 'Hourly, flat-rate, or inspection fees',
                  icon: LucideIcons.badgeIndianRupee,
                  onTap: () {
                    Navigator.of(context)
                        .push(
                          MaterialPageRoute(
                            builder: (context) =>
                                VendorServicePricingScreen(draft: draft),
                          ),
                        )
                        .then((_) => setState(() {}));
                  },
                ),
                const SizedBox(height: 8),
                DashboardQuickActionCard(
                  title: 'Availability & Working Slots',
                  subtitle: 'Configure daily visiting time windows',
                  icon: LucideIcons.clock,
                  onTap: () {
                    Navigator.of(context)
                        .push(
                          MaterialPageRoute(
                            builder: (context) =>
                                VendorServiceAvailabilityScreen(draft: draft),
                          ),
                        )
                        .then((_) => setState(() {}));
                  },
                ),

                const SizedBox(height: 22),

                // Appointment Queue Filter Tabs
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        'Client Appointments Queue',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: VendorColors.primaryText,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () {
                        Navigator.of(context)
                            .push(
                              MaterialPageRoute(
                                builder: (context) =>
                                    VendorAppointmentsScreen(draft: draft),
                              ),
                            )
                            .then((_) => setState(() {}));
                      },
                      child: Text(
                        'View All (Hub)',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: VendorColors.primaryOrange,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),

                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _appointmentFilters.asMap().entries.map((entry) {
                      final isSelected =
                          _selectedAppointmentFilterIndex == entry.key;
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
                                _selectedAppointmentFilterIndex = entry.key;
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
                    final rows = _queue(_selectedAppointmentFilterIndex)
                      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
                    if (rows.isEmpty) {
                      return const DashboardEmptyState(
                        icon: LucideIcons.calendarX,
                        title: 'No Appointments Found',
                        message:
                            'Service bookings from the Passwala customer app appear here.',
                      );
                    }
                    return DashboardRecordList(
                      records: [
                        for (final a in rows.take(5))
                          DashboardRecord(
                            title: a.customerDetails.customerName.isEmpty
                                ? 'Customer'
                                : a.customerDetails.customerName,
                            subtitle:
                                '${a.serviceDetails.serviceTitle} · ${shortWhen(a.appointmentDate)}',
                            trailing: a.totalPrice == null
                                ? '-'
                                : rupees(a.totalPrice!),
                            status: a.status.label,
                            statusColor: a.status.color,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    VendorAppointmentsScreen(draft: draft),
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
