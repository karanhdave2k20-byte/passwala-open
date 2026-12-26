import '../widgets/pass_toon.dart';
import '../widgets/motion.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/app_colors.dart';
import '../models/event_model.dart';
import '../services/api_service.dart';
import '../services/location_service.dart';
import 'event_categories_screen.dart';
import 'event_details_screen.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../widgets/web_frame.dart';
import '../widgets/site.dart';

/// Passwala – Screen 42: Event Listing Screen
///
/// Features:
/// 1. Dynamic Category Header Title & Description
/// 2. Search Field within events
/// 3. Filter Controls: Date (All, Today, Weekend, Month), Price (All, Free, Paid)
/// 4. Sort Controls: Upcoming, Recently Added, Price
/// 5. Responsive Event Cards (Displaying venue/date/price only when genuine data exists)
/// 6. Honest Empty State when no events are available for this category/city
/// 7. Navigation: Tapping an event opens Screen 43 (EventDetailsScreen)
/// 8. Responsive Desktop Wrapper (> 600px)
class EventListingScreen extends StatefulWidget {
  final EventCategoryItem? category;
  final String location;
  final List<EventModel>? initialEvents;

  /// Page title (e.g. "Trending now"); defaults to the category or "All Events".
  final String? title;

  /// Search text to start with (from the Events hub search box).
  final String? initialQuery;

  const EventListingScreen({
    super.key,
    this.category,
    required this.location,
    this.initialEvents,
    this.title,
    this.initialQuery,
  });

  @override
  State<EventListingScreen> createState() => _EventListingScreenState();
}

class _EventListingScreenState extends State<EventListingScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _selectedSort = 'Upcoming';
  String _selectedDateFilter = 'All';
  String _selectedPriceFilter = 'All';

  late List<EventModel> _events;

  @override
  void initState() {
    super.initState();
    // Strictly honest: empty list unless genuine event data is passed in
    _events = List.from(widget.initialEvents ?? []);
    _searchCtrl.text = widget.initialQuery ?? '';
    if (widget.initialEvents == null) _loadFromServer();
  }

  Future<void> _loadFromServer() async {
    final r = await ApiService().getEvents(limit: 50);
    if (!mounted || !r.ok) return;
    final wanted = widget.category?.title.toLowerCase();
    setState(() {
      _events = eventsCityFirst(
        (r.data['events'] as List? ?? [])
            .map((x) => EventModel.fromServer(Map<String, dynamic>.from(x)))
            .where((e) {
              if (wanted == null) return true;
              final c = e.category.toLowerCase();
              return c.contains(wanted) || wanted.contains(c);
            })
            .toList(),
        LocationService.instance.city,
      );
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _navigateToDetails(EventModel event) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            EventDetailsScreen(event: event, location: widget.location),
      ),
    );
  }

  void _navigateToAllCategories() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EventCategoriesScreen(location: widget.location),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final isDesktop = mediaQuery.size.width > 600 && !isSite(context);

    final title =
        widget.title ??
        (widget.category != null
            ? '${widget.category!.title} Events'
            : 'All Events');
    final query = _searchCtrl.text.toLowerCase().trim();

    final filteredEvents = _events.where((e) {
      if (query.isNotEmpty) {
        return e.title.toLowerCase().contains(query) ||
            e.description.toLowerCase().contains(query);
      }
      return true;
    }).toList();

    Widget body = Scaffold(
      bottomNavigationBar: const AppBottomNav(current: AppTab.events),
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,

        title: Text(
          title,
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(LucideIcons.slidersHorizontal, color: AppColors.textPrimary),
            tooltip: tr('Browse Categories'),
            onPressed: _navigateToAllCategories,
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 10,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeaderContextBanner(title),
                    const SizedBox(height: 14),
                    _buildSearchBar(),
                    const SizedBox(height: 12),
                    _buildFilterAndSortRow(),
                    const SizedBox(height: 16),
                    if (filteredEvents.isEmpty)
                      _buildEmptyState(title)
                    else
                      SiteGrid(
                        min: 300,
                        children: filteredEvents
                            .map((e) => _buildEventCard(e))
                            .toList(),
                      ),
                    if (isSite(context)) const SiteFooter(),
                  ],
                ),
              ),
            ),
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

  // 1. HEADER CONTEXT BANNER
  Widget _buildHeaderContextBanner(String title) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.lightBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: const BoxDecoration(
              color: AppColors.lightOrange,
              shape: BoxShape.circle,
            ),
            child: Icon(
              widget.category?.icon ?? LucideIcons.calendarCheck,
              color: AppColors.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Text(
                        widget.location,
                        style: GoogleFonts.poppins(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  widget.category?.description ??
                      'Showing upcoming and trending events in your city.',
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // 2. SEARCH BAR
  Widget _buildSearchBar() {
    return TextField(
      controller: _searchCtrl,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        hintText: 'Search within events...',
        hintStyle: GoogleFonts.poppins(
          fontSize: 13,
          color: AppColors.textMuted,
        ),
        prefixIcon: const Icon(
          LucideIcons.search,
          color: AppColors.primary,
          size: 20,
        ),
        suffixIcon: _searchCtrl.text.isNotEmpty
            ? IconButton(
                icon: const Icon(
                  LucideIcons.x,
                  size: 18,
                  color: AppColors.textMuted,
                ),
                onPressed: () {
                  _searchCtrl.clear();
                  setState(() {});
                },
              )
            : null,
        filled: true,
        fillColor: AppColors.inputBg,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
      ),
    );
  }

  // 3. FILTER & SORT CONTROLS
  Widget _buildFilterAndSortRow() {
    final sortOptions = ['Upcoming', 'Recently Added', 'Price'];
    final dateFilters = ['All', 'Today', 'This Weekend', 'This Month'];
    final priceFilters = ['All', 'Free', 'Paid'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Sort row
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Sort by:',
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: sortOptions.map((opt) {
                    final isSelected = _selectedSort == opt;
                    return Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: InkWell(
                        onTap: () => setState(() => _selectedSort = opt),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.glow
                                : AppColors.lightBg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isSelected
                                  ? AppColors.primary
                                  : AppColors.border,
                            ),
                          ),
                          child: Text(
                            opt,
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: isSelected
                                  ? AppColors.onPrimary
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Filter chips (Date + Price)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ...dateFilters.map((df) {
                final isSelected = _selectedDateFilter == df;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(df),
                    selected: isSelected,
                    onSelected: (_) => setState(() => _selectedDateFilter = df),
                    labelStyle: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.textSecondary,
                    ),
                    backgroundColor: AppColors.lightBg,
                    selectedColor: AppColors.lightOrange,
                    checkmarkColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.border,
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(width: 4),
              ...priceFilters.map((pf) {
                final isSelected = _selectedPriceFilter == pf;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text('Price: $pf'),
                    selected: isSelected,
                    onSelected: (_) =>
                        setState(() => _selectedPriceFilter = pf),
                    labelStyle: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isSelected
                          ? AppColors.primary
                          : AppColors.textSecondary,
                    ),
                    backgroundColor: AppColors.lightBg,
                    selectedColor: AppColors.lightOrange,
                    checkmarkColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(
                        color: isSelected
                            ? AppColors.primary
                            : AppColors.border,
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }

  // 4. EVENT CARD
  Widget _buildEventCard(EventModel event) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _navigateToDetails(event),
          borderRadius: BorderRadius.circular(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Cover banner
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
                child: Container(
                  height: 140,
                  width: double.infinity,
                  color: AppColors.lightBg,
                  child: event.coverImageUrl != null
                      ? PassNetImage(
                          event.coverImageUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              _buildImagePlaceholder(),
                        )
                      : _buildImagePlaceholder(),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.lightOrange,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            event.category,
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          event.priceDisplay,
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      event.title,
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      event.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                        height: 1.35,
                      ),
                    ),
                    if (event.venue != null || event.startDateTime != null) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          if (event.startDateTime != null) ...[
                            const Icon(
                              LucideIcons.calendar,
                              size: 14,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${event.startDateTime!.day}/${event.startDateTime!.month}/${event.startDateTime!.year}',
                              style: GoogleFonts.poppins(
                                fontSize: 11.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(width: 12),
                          ],
                          if (event.venue != null) ...[
                            const Icon(
                              LucideIcons.mapPin,
                              size: 14,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                event.venue!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.poppins(
                                  fontSize: 11.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildImagePlaceholder() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: AppColors.lightOrange,
              shape: BoxShape.circle,
            ),
            child: Icon(
              widget.category?.icon ?? LucideIcons.calendar,
              size: 28,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Event cover',
            style: GoogleFonts.poppins(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  // 5. EMPTY STATE
  Widget _buildEmptyState(String title) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          const PassToon(Toon.tiko, size: 124),
          const SizedBox(height: 18),
          Text(
            'No Events in $title',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'There are currently no listed events or shows in ${widget.location} for this category.\nCheck back soon as verified local organizers publish new schedules!',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              color: AppColors.textSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _navigateToAllCategories,
              icon: const Icon(
                LucideIcons.layoutGrid,
                color: AppColors.onAction,
                size: 18,
              ),
              label: Text(
                'Explore Categories',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.onAction,
                ),
              ),
              style: ElevatedButton.styleFrom(
                shadowColor: const Color(0x14000000),
                backgroundColor: AppColors.action,
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
