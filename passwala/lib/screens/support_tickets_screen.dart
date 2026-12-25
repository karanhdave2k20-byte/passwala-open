import 'package:passwala/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../widgets/pass_toon.dart';
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/app_colors.dart';
import '../models/support_ticket_model.dart';
import '../services/api_service.dart';
import '../utils/format.dart';
import 'contact_support_screen.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Passwala – Screen 113: Support Ticket History
///
/// Interface for reviewing customer assistance requests, grievance tickets,
/// and resolution histories.
///
/// STRICT RULES:
/// - Only displays verified genuine support tickets (session empty by default).
/// - Zero fabricated ticket numbers, synthetic agent names, or dummy resolution logs.
/// - Connects to Screen 114 for support assistant chat preview.
class SupportTicketsScreen extends StatefulWidget {
  final List<SupportTicketModel>? initialTickets;

  const SupportTicketsScreen({super.key, this.initialTickets});

  @override
  State<SupportTicketsScreen> createState() => _SupportTicketsScreenState();
}

class _SupportTicketsScreenState extends State<SupportTicketsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  final List<String> _tabs = ['All', 'Open', 'In Progress', 'Resolved'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabs.length, vsync: this);
    if (widget.initialTickets == null) _loadFromServer();
  }

  List<SupportTicketModel>? _serverTickets;

  Future<void> _loadFromServer() async {
    final api = ApiService();
    if (!await api.hasServerSession()) return;
    final r = await api.getSupportTickets();
    if (!mounted || !r.ok) return;
    setState(() {
      _serverTickets = (r.data['tickets'] as List? ?? []).map((raw) {
        final t = Map<String, dynamic>.from(raw);
        return SupportTicketModel(
          ticketId: t['reference']?.toString() ?? '',
          subject: t['subject']?.toString() ?? '',
          category: 'General',
          description: t['description']?.toString() ?? '',
          status: switch (t['status']) {
            'in_progress' => 'In Progress',
            'resolved' => 'Resolved',
            _ => 'Open',
          },
          createdAt: Fmt.parse(t['created_at']) ?? DateTime.now(),
          lastUpdated: Fmt.parse(t['updated_at']),
        );
      }).toList();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  List<SupportTicketModel> _getTickets(String tab) {
    final all =
        widget.initialTickets ?? _serverTickets ?? SupportTicketSession.tickets;
    if (tab == 'All') return all;
    return all
        .where((t) => t.status.toLowerCase() == tab.toLowerCase())
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 600;

    final content = Scaffold(
      bottomNavigationBar: const AppBottomNav(current: AppTab.profile),
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,

        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Support Requests',
              style: GoogleFonts.poppins(
                color: AppColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              'Ticket History & Audit',
              style: GoogleFonts.poppins(
                color: AppColors.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(
              LucideIcons.messageCircle,
              color: AppColors.primary,
            ),
            tooltip: tr('Live Support Assistant'),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ContactSupportScreen()),
              );
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textSecondary,
          indicatorColor: AppColors.primary,
          indicatorWeight: 3,
          labelStyle: GoogleFonts.poppins(
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
          unselectedLabelStyle: GoogleFonts.poppins(
            fontWeight: FontWeight.w500,
            fontSize: 13,
          ),
          tabs: _tabs.map((tab) => Tab(text: tab)).toList(),
        ),
      ),
      body: Column(
        children: [
          // Integration Notice
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: AppColors.lightOrange,
            child: Row(
              children: [
                const Icon(
                  LucideIcons.headset,
                  size: 18,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Support tickets are processed by verified Passwala customer care coordinators.',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: AppColors.primary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Tab Content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: _tabs.map((tab) {
                final list = _getTickets(tab);
                if (list.isEmpty) {
                  return _buildEmptyState(tab);
                }
                return _buildTicketList(list);
              }).toList(),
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
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(38),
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

  Widget _buildEmptyState(String tabName) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const PassToon(Toon.tiko, size: 124),
            const SizedBox(height: 20),
            Text(
              tabName == 'All' ? 'No Support Requests' : 'No $tabName Support Requests',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'You have not raised any support request yet. When you do, it will appear here with its status.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const ContactSupportScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.add_comment_outlined, size: 16),
              label: const Text('Raise a support request'),
              style: ElevatedButton.styleFrom(
                shadowColor: const Color(0x14000000),
                elevation: 4,
                backgroundColor: AppColors.action,
                foregroundColor: AppColors.onAction,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTicketList(List<SupportTicketModel> list) {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: list.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final ticket = list[index];

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Ticket #${ticket.ticketId}',
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: ticket.status.toLowerCase() == 'open'
                          ? AppColors.lightOrange
                          : ticket.status.toLowerCase() == 'in progress'
                          ? const PassColor(0xFFFFF2DE, 0xFF3C2E18)
                          : const PassColor(0xFFE2F5EC, 0xFF21332B),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      ticket.status,
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: ticket.status.toLowerCase() == 'open'
                            ? AppColors.primary
                            : ticket.status.toLowerCase() == 'in progress'
                            ? const PassColor(0xFF9A5E00, 0xFFECBF79)
                            : const PassColor(0xFF0A7480, 0xFF79E0EC),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              Text(
                ticket.subject,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                ticket.description,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                  height: 1.35,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 10),

              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.lightBg,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      ticket.category,
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${ticket.createdAt.day}/${ticket.createdAt.month}/${ticket.createdAt.year}',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
