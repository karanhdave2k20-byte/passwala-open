import 'package:passwala/theme/pass_theme.dart';
import 'package:passwala/constants/app_colors.dart';
import '../widgets/depth3d.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Passwala – Screen 83: Partner Orders & Request Manager
///
/// Features:
/// 1. Category tabs tailored to partner type (Shop, Service, Event)
/// 2. Status filter tabs: New, Accepted, In Progress, Completed
/// 3. Zero fabricated orders, customers, or earnings
/// 4. Empty state with clear activation disclaimer
/// 5. Ride requests strictly excluded
/// 6. Responsive desktop container wrapper
class PartnerOrdersScreen extends StatefulWidget {
  final String
  partnerType; // 'Shop / Retail Business', 'Home / Local Service Provider', 'Event Organizer'

  const PartnerOrdersScreen({
    super.key,
    this.partnerType = 'Shop / Retail Business',
  });

  @override
  State<PartnerOrdersScreen> createState() => _PartnerOrdersScreenState();
}

class _PartnerOrdersScreenState extends State<PartnerOrdersScreen> {
  String _selectedStatus = 'New';
  final List<String> _statuses = [
    'New',
    'Accepted',
    'In Progress',
    'Completed',
  ];

  bool get _isShop => widget.partnerType == 'Shop / Retail Business';
  bool get _isService => widget.partnerType == 'Home / Local Service Provider';
  bool get _isEvent => widget.partnerType == 'Event Organizer';

  // In-memory list strictly empty by default (no fabricated orders)
  final List<Map<String, dynamic>> _orders = [];

  String get _moduleTitle {
    if (_isShop) return 'Store Orders';
    if (_isService) return 'Service Requests';
    if (_isEvent) return 'Event Registrations';
    return 'Incoming Requests';
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 600;

    final body = Scaffold(
      bottomNavigationBar: const AppBottomNav(current: AppTab.bookings),
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,

        title: Text(
          _moduleTitle,
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Preview Disclaimer Banner
          Container(
            color: const PassColor(0xFFFFF2DE, 0xFF3C2E18),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                const Icon(
                  LucideIcons.info,
                  size: 18,
                  color: PassColor(0xFF9A5E00, 0xFFECBF79),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Preview Mode: Real-time orders and notifications will be activated after official partner verification.',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: const PassColor(0xFF9A5E00, 0xFFECBF79),
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Status Filter Tabs
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children:
                  _statuses
                      .map((status) {
                        final isSelected = _selectedStatus == status;
                        return Expanded(
                          child: InkWell(
                            onTap: () =>
                                setState(() => _selectedStatus = status),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.lightOrange
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.primary
                                      : AppColors.border,
                                ),
                              ),
                              child: Text(
                                status,
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  fontWeight: isSelected
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: isSelected
                                      ? AppColors.primary
                                      : AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        );
                      })
                      .expand((w) => [w, const SizedBox(width: 8)])
                      .toList()
                    ..removeLast(),
            ),
          ),

          const Divider(height: 1, color: AppColors.border),

          // Order Records or Honest Empty State
          Expanded(
            child: _orders.isEmpty ? _buildEmptyState() : _buildOrdersList(),
          ),
        ],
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

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const PassMascot(mood: MascotMood.sad, size: 96),
            const SizedBox(height: 20),
            Text(
              'No $_selectedStatus ${_isShop ? 'Orders' : (_isService ? 'Requests' : 'Registrations')}',
              style: GoogleFonts.poppins(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _isShop
                  ? 'Incoming customer orders will appear here once your store profile is live and connected.'
                  : (_isService
                        ? 'Appointment bookings and service enquiries will appear here once your account is live.'
                        : 'Ticket bookings and attendee registrations will appear here once your event is published.'),
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Text(
                '0 active requests in queue',
                style: GoogleFonts.poppins(
                  fontSize: 12,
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

  Widget _buildOrdersList() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _orders.length,
      itemBuilder: (context, index) {
        return Container();
      },
    );
  }
}
