import 'package:passwala/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../widgets/pass_toon.dart';
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/app_colors.dart';
import '../models/event_ticket_model.dart';
import '../utils/format.dart';
import '../widgets/event_cards.dart';
import '../services/api_service.dart';
import 'event_eticket_screen.dart';
import 'events_home_screen.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Screen 91 – My Event Passes
///
/// Features:
/// 1. Top bar with back button & "My Event Passes".
/// 2. Tabs: Upcoming, Past, Cancelled.
/// 3. Event pass cards displaying genuine session passes.
/// 4. View Ticket action navigating to Screen 90 (Event E-Ticket).
/// 5. Honest empty states for each tab (defaults to empty list).
/// 6. Passes are loaded from the user's event bookings on the server.
/// 7. Responsive desktop container wrapper (> 600px).
class EventPassesScreen extends StatefulWidget {
  final List<EventTicketModel>? initialPasses;

  const EventPassesScreen({super.key, this.initialPasses});

  @override
  State<EventPassesScreen> createState() => _EventPassesScreenState();
}

class _EventPassesScreenState extends State<EventPassesScreen> {
  String _selectedTab = 'Upcoming';
  final List<String> _tabs = ['Upcoming', 'Past', 'Cancelled'];

  late List<EventTicketModel> _passes;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _passes = widget.initialPasses ?? [];
    if (widget.initialPasses == null) _load();
  }

  /// Event bookings from the server, newest first.
  Future<void> _load() async {
    final api = ApiService();
    if (!await api.hasServerSession()) return;
    if (mounted) setState(() => _loading = true);
    final r = await api.getBookings(kind: 'event');
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (r.ok) {
        _passes = [
          for (final b in (r.data['bookings'] as List? ?? const []))
            if (b is Map) ticketFromBooking(Map<String, dynamic>.from(b)),
        ];
      }
    });
  }

  List<EventTicketModel> get _filteredPasses {
    return _passes
        .where((p) => p.status.toLowerCase() == _selectedTab.toLowerCase())
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 600;
    final currentList = _filteredPasses;

    final Widget content = Scaffold(
      bottomNavigationBar: const AppBottomNav(current: AppTab.bookings),
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: true,
        backgroundColor: Colors.transparent,
        elevation: 0,

        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'My Tickets',
              style: GoogleFonts.poppins(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            Text(
              'Passes & Registrations',
              style: GoogleFonts.poppins(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: AppColors.lightBg, height: 1),
        ),
      ),
      body: Column(
        children: [
          // Integration Notice Banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: AppColors.lightOrange,
            child: Row(
              children: [
                const Icon(
                  LucideIcons.info,
                  size: 16,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Tickets you book appear here. Open a ticket and show its QR code at the entry.',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Tab Selector Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: _tabs.map((tab) {
                final isSelected = _selectedTab == tab;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: InkWell(
                      onTap: () => setState(() => _selectedTab = tab),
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
                          tab,
                          style: GoogleFonts.poppins(
                            fontSize: 12.5,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          const Divider(height: 1, color: AppColors.border),

          // Pass List or Empty State
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  )
                : currentList.isEmpty
                ? _buildEmptyState()
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: currentList.length,
                    separatorBuilder: (ctx, i) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final pass = currentList[index];
                      return _buildPassCard(pass);
                    },
                  ),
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
            child: content,
          ),
        ),
      );
    }

    return content;
  }

  Widget _buildPassCard(EventTicketModel pass) {
    final event = pass.event;
    final title = event?.title ?? 'Event Registration';
    final venue = event?.venue ?? 'Venue to be announced';
    final when = pass.sessionAt ?? event?.startDateTime;
    final (statusText, statusColor, statusBg) = switch (pass.status) {
      'Cancelled' => ('Cancelled', const PassColor(0xFFC2343C, 0xFFDF868B), const PassColor(0xFFFDEAEA, 0xFF391B1B)),
      'Past' => (
        pass.checkedInAt != null ? 'Attended' : 'Completed',
        AppColors.textSecondary,
        AppColors.lightBg,
      ),
      _ => (
        pass.checkedInAt != null ? 'Entry used' : 'Confirmed',
        const PassColor(0xFF0B7F56, 0xFF79ECC3),
        const PassColor(0xFFE2F5EC, 0xFF21332B),
      ),
    };

    return InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => EventETicketScreen(ticket: pass)),
      ),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (event != null)
              SizedBox(
                width: 92,
                height: 132,
                child: EventPoster(
                  event: event,
                  cacheWidth: 280,
                  dim: pass.status != 'Upcoming',
                ),
              ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        EventPill(
                          label: statusText,
                          color: statusColor,
                          background: statusBg,
                        ),
                        const Spacer(),
                        Text(
                          pass.id ?? '',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textSecondary,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      when == null
                          ? 'Date to be announced'
                          : '${Fmt.date(when)}, ${Fmt.time(when)}',
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      venue,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(
                          LucideIcons.ticket,
                          size: 14,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '${pass.ticketType ?? 'Ticket'} × ${pass.ticketQuantity}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        if (pass.status == 'Upcoming')
                          const Icon(
                            LucideIcons.qrCode,
                            size: 16,
                            color: AppColors.textPrimary,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    String message;
    String subtitle;
    if (_selectedTab == 'Upcoming') {
      message = 'No Upcoming Event Passes';
      subtitle =
          'When you register for concerts, workshops, or festivals, your digital entry passes will appear here.';
    } else if (_selectedTab == 'Past') {
      message = 'No Past Event Passes';
      subtitle =
          'Completed events and previous registrations will be archived here.';
    } else {
      message = 'No Cancelled Passes';
      subtitle = 'Cancelled or refunded event tickets will be listed here.';
    }

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const PassToon(Toon.tiko, size: 124),
            const SizedBox(height: 18),
            Text(
              message,
              style: GoogleFonts.poppins(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 22),
            ElevatedButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const EventsHomeScreen()),
                );
              },
              style: ElevatedButton.styleFrom(
                shadowColor: const Color(0x14000000),
                backgroundColor: AppColors.action,
                foregroundColor: AppColors.onAction,
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 12,
                ),
              ),
              child: Text(
                'Explore Events',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
