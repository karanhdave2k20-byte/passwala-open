import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import '../../../../core/widgets/app_text_scale.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../../core/widgets/app_background.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../vendor_registration/data/models/vendor_registration_draft.dart';
import '../../data/models/vendor_event_draft.dart';
import '../../data/vendor_event_store.dart';
import '../widgets/event_empty_state.dart';
import '../widgets/vendor_event_card.dart';
import 'vendor_create_event_screen.dart';
import 'vendor_edit_event_screen.dart';
import 'vendor_ticket_categories_screen.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../dashboard/presentation/widgets/vendor_tab_router.dart';

/// SCREEN 56 – EVENT LIST
/// Operational dashboard for viewing and managing event drafts.
class VendorEventsScreen extends StatefulWidget {
  final VendorRegistrationDraft? draft;

  const VendorEventsScreen({super.key, this.draft});

  @override
  State<VendorEventsScreen> createState() => _VendorEventsScreenState();
}

class _VendorEventsScreenState extends State<VendorEventsScreen> {
  final TextEditingController _searchController = TextEditingController();
  EventDraftStatus? _selectedStatusFilter;
  String _selectedCategoryFilter = 'All Categories';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<VendorEventDraft> get _filteredEvents {
    final store = VendorEventStore.instance;
    return store.events.where((e) {
      if (_selectedStatusFilter != null && e.status != _selectedStatusFilter) {
        return false;
      }

      final query = _searchController.text.trim().toLowerCase();
      if (query.isNotEmpty) {
        final matchesTitle = e.title.toLowerCase().contains(query);
        final matchesCat = e.category.toLowerCase().contains(query);
        final matchesVenue = (e.venueName ?? '').toLowerCase().contains(query);
        if (!matchesTitle && !matchesCat && !matchesVenue) return false;
      }

      if (_selectedCategoryFilter != 'All Categories' &&
          e.category != _selectedCategoryFilter) {
        return false;
      }

      return true;
    }).toList();
  }

  void _showEventPreviewModal(VendorEventDraft event) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: VendorColors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final start = event.startDate;
        final end = event.endDate;
        final dateStr = start.isAtSameMomentAs(end)
            ? '${start.day}/${start.month}/${start.year}'
            : '${start.day}/${start.month}/${start.year} – ${end.day}/${end.month}/${end.year}';

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: VendorColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: VendorColors.lightOrange,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      event.category,
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: VendorColors.primaryOrange,
                      ),
                    ),
                  ),
                  Text(
                    'Preview Only',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: VendorColors.secondaryText,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                event.title,
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: VendorColors.primaryText,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                event.shortDescription,
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  color: VendorColors.secondaryText,
                ),
              ),
              const Divider(height: 24, color: VendorColors.borderSubtle),
              _buildModalRow(
                icon: LucideIcons.calendarDays,
                label: 'Dates & Timings',
                value:
                    '$dateStr • ${event.startTime} - ${event.endTime} (${event.timezone})',
              ),
              const SizedBox(height: 8),
              _buildModalRow(
                icon: event.venueType.icon,
                label: 'Venue',
                value: event.venueType == EventVenueType.online
                    ? 'Online Stream'
                    : '${event.venueName ?? "To be announced"}${event.city != null ? ", ${event.city!}" : ""}',
              ),
              if (event.organizerName != null &&
                  event.organizerName!.isNotEmpty) ...[
                const SizedBox(height: 8),
                _buildModalRow(
                  icon: LucideIcons.idCard,
                  label: 'Organizer',
                  value: event.organizerName!,
                ),
              ],
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  Widget _buildModalRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: VendorColors.primaryOrange),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: VendorColors.secondaryText,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                value,
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: VendorColors.primaryText,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = VendorEventStore.instance;
    final filtered = _filteredEvents;

    final categories = <String>{'All Categories'};
    categories.addAll(VendorEventStore.defaultEventCategories);
    for (final e in store.events) {
      categories.add(e.category);
    }

    return Scaffold(
      bottomNavigationBar: const VendorNav(1),
      appBar: AppBar(
        title: Text(
          'My Events',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_box_rounded, size: 22),
            tooltip: tr('Create event'),
            onPressed: () {
              Navigator.of(context)
                  .push(
                    MaterialPageRoute(
                      builder: (context) =>
                          VendorCreateEventScreen(draft: widget.draft),
                    ),
                  )
                  .then((_) => setState(() {}));
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: AppBackground(
        showAmbientGlow: false,
        child: ResponsiveLayout(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Local Draft Banner

              // Summary Cards (Honest numbers derived from real local event drafts)
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                mainAxisExtent: tileHeight(context, 112),
                children: [
                  _buildSummaryTile(
                    title: 'Total Events',
                    count: store.totalEventsCount,
                    subtitle: 'Configured event drafts',
                    icon: Icons.event_note_outlined,
                    color: VendorColors.primaryOrange,
                  ),
                  _buildSummaryTile(
                    title: 'Draft Events',
                    count: store.draftEventsCount,
                    subtitle: 'In-progress listings',
                    icon: LucideIcons.notebookPen,
                    color: const PassColor(0xFF9A5E00, 0xFFECBF79),
                  ),
                  _buildSummaryTile(
                    title: 'Scheduled',
                    count: store.scheduledEventsCount,
                    subtitle: 'Confirmed dates',
                    icon: LucideIcons.calendarCheck,
                    color: VendorColors.primaryOrange,
                  ),
                  _buildSummaryTile(
                    title: 'Completed',
                    count: store.completedEventsCount,
                    subtitle: 'Finished festivals',
                    icon: Icons.check_circle_outline_rounded,
                    color: const PassColor(0xFF0B7F56, 0xFF79ECC3),
                  ),
                ],
              ),

              const SizedBox(height: 14),

              // Search Bar
              TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search by title, category, or venue...',
                  prefixIcon: const Icon(LucideIcons.search, size: 20),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(LucideIcons.x, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {});
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: VendorColors.cardBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: VendorColors.border),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                ),
                style: GoogleFonts.poppins(fontSize: 13),
              ),

              const SizedBox(height: 10),

              // Category Filter Dropdown
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: VendorColors.cardBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: VendorColors.border),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: categories.contains(_selectedCategoryFilter)
                        ? _selectedCategoryFilter
                        : 'All Categories',
                    isExpanded: true,
                    icon: const Icon(LucideIcons.chevronDown, size: 18),
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: VendorColors.primaryText,
                    ),
                    items: categories.map((cat) {
                      return DropdownMenuItem(value: cat, child: Text(cat));
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _selectedCategoryFilter = val);
                      }
                    },
                  ),
                ),
              ),

              const SizedBox(height: 10),

              // Status Filter Chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: const Text('All Statuses'),
                        selected: _selectedStatusFilter == null,
                        selectedColor: VendorColors.lightOrange,
                        backgroundColor: VendorColors.cardBg,
                        side: BorderSide(
                          color: _selectedStatusFilter == null
                              ? VendorColors.primaryOrange
                              : VendorColors.border,
                        ),
                        labelStyle: GoogleFonts.poppins(
                          fontSize: 11.5,
                          fontWeight: _selectedStatusFilter == null
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: _selectedStatusFilter == null
                              ? VendorColors.primaryOrange
                              : VendorColors.secondaryText,
                        ),
                        onSelected: (val) {
                          if (val) setState(() => _selectedStatusFilter = null);
                        },
                      ),
                    ),
                    ...EventDraftStatus.values.map((status) {
                      final isSelected = _selectedStatusFilter == status;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(status.label),
                          selected: isSelected,
                          selectedColor: status.color.withValues(alpha: 0.15),
                          backgroundColor: VendorColors.cardBg,
                          side: BorderSide(
                            color: isSelected
                                ? status.color
                                : VendorColors.border,
                          ),
                          labelStyle: GoogleFonts.poppins(
                            fontSize: 11.5,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: isSelected
                                ? status.color
                                : VendorColors.secondaryText,
                          ),
                          onSelected: (val) {
                            setState(() {
                              _selectedStatusFilter = val ? status : null;
                            });
                          },
                        ),
                      );
                    }),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // Events List or Empty State
              Expanded(
                child: filtered.isEmpty
                    ? SingleChildScrollView(
                        child: EventEmptyState(
                          onAddEvent: () {
                            Navigator.of(context)
                                .push(
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        VendorCreateEventScreen(
                                          draft: widget.draft,
                                        ),
                                  ),
                                )
                                .then((_) => setState(() {}));
                          },
                        ),
                      )
                    : ListView.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (context, index) =>
                            const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final event = filtered[index];
                          return VendorEventCard(
                            event: event,
                            onEdit: () {
                              Navigator.of(context)
                                  .push(
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          VendorEditEventScreen(
                                            eventId: event.id,
                                            draft: widget.draft,
                                          ),
                                    ),
                                  )
                                  .then((_) => setState(() {}));
                            },
                            onView: () => _showEventPreviewModal(event),
                            onTickets: () {
                              Navigator.of(context)
                                  .push(
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          VendorTicketCategoriesScreen(
                                            eventId: event.id,
                                          ),
                                    ),
                                  )
                                  .then((_) => setState(() {}));
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryTile({
    required String title,
    required int count,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: VendorColors.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: VendorColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: VendorColors.secondaryText,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 14, color: color),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            count.toString(),
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: VendorColors.primaryText,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              fontSize: 10.5,
              color: VendorColors.secondaryText,
            ),
          ),
        ],
      ),
    );
  }
}
