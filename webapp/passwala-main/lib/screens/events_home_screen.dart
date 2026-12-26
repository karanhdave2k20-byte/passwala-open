import 'package:passwala/theme/pass_theme.dart';
import 'package:flutter/services.dart';
import 'dart:async';

import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:passwala/theme/pass_fonts.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../constants/app_colors.dart';
import '../i18n/app_i18n.dart';
import '../models/event_model.dart';
import '../services/api_service.dart';
import '../services/saved_replies.dart';
import '../services/location_service.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/event_cards.dart';
import '../widgets/location_picker_sheet.dart';
import 'event_categories_screen.dart';
import 'event_details_screen.dart';
import 'event_listing_screen.dart';
import 'event_passes_screen.dart';
import '../widgets/web_frame.dart';
import '../widgets/site.dart';

/// Passwala Events — the main focus of the app.
///
/// One Events hub (replaces the older Events list and Events home pages).
/// Every section comes from real server data and is hidden when it is empty:
///  • Don't miss      – banner carousel of the soonest upcoming events
///  • Formats         – All / Single-day / Multi-day / Tours (event_type)
///  • Trending now    – ranked by tickets really booked (last 30 days)
///  • Near you        – upcoming events in the customer's city
///  • This week       – starting in the next 7 days
///  • Categories
///  • Upcoming events – filtered by the chosen format
///  • Tours & trips
///  • Recently added  – newest published events
///  • Past events     – completed events (no booking buttons)
class EventsHomeScreen extends StatefulWidget {
  final String? initialLocation;

  const EventsHomeScreen({super.key, this.initialLocation});

  @override
  State<EventsHomeScreen> createState() => _EventsHomeScreenState();
}

class _EventsHomeScreenState extends State<EventsHomeScreen>
    with ReloadWhenFresh {
  @override
  void reloadFresh() => _load();

  final _searchCtrl = TextEditingController();
  final _heroCtrl = PageController(viewportFraction: 0.9);
  Timer? _heroTimer;
  int _heroIndex = 0;

  late String _currentLocation;

  /// null while loading.
  List<EventModel>? _upcoming;
  List<EventModel> _trending = const [];
  List<EventModel> _recent = const [];
  List<EventModel> _past = const [];
  String? _error;

  /// null = all formats.
  EventType? _format;

  @override
  void initState() {
    super.initState();
    _currentLocation = LocationService.instance.label;
    _load();
  }

  @override
  void dispose() {
    _heroTimer?.cancel();
    _heroCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  List<EventModel> _parse(ApiResult r) => r.ok
      ? (r.data['events'] as List? ?? [])
            .whereType<Map>()
            .map((x) => EventModel.fromServer(Map<String, dynamic>.from(x)))
            .toList()
      : <EventModel>[];

  Future<void> _load() async {
    final api = ApiService();
    final city = LocationService.instance.city;
    final results = await Future.wait([
      api.getEvents(limit: 50),
      api.getTrendingEvents(),
      api.getEvents(limit: 10, sort: 'recent'),
      api.getEvents(limit: 10, when: 'past'),
    ]);
    if (!mounted) return;
    setState(() {
      _error = results[0].ok ? null : results[0].error;
      _upcoming = eventsCityFirst(_parse(results[0]), null);
      _trending = eventsCityFirst(_parse(results[1]), city);
      _recent = _parse(results[2]);
      _past = _parse(results[3]);
    });
    _startHeroTimer();
  }

  void _startHeroTimer() {
    _heroTimer?.cancel();
    if (_heroEvents.length < 2) return;
    _heroTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted || !_heroCtrl.hasClients) return;
      final next = (_heroIndex + 1) % _heroEvents.length;
      _heroCtrl.animateToPage(
        next,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
      );
    });
  }

  // ------------------------------------------------------------ derived lists
  List<EventModel> get _all => _upcoming ?? const [];

  /// Soonest bookable events, those with a poster first.
  List<EventModel> get _heroEvents {
    final open = _all.where((e) => e.canBook || e.phase == EventPhase.upcoming);
    // Featured (set by Passwala) first, then those with a poster.
    final featured = open.where((e) => e.isFeatured);
    final withArt = open.where(
      (e) => !e.isFeatured && (e.coverImageUrl ?? '').isNotEmpty,
    );
    final rest = open.where(
      (e) => !e.isFeatured && (e.coverImageUrl ?? '').isEmpty,
    );
    return [...featured, ...withArt, ...rest].take(5).toList();
  }

  List<EventModel> get _nearYou {
    final city = (LocationService.instance.city ?? '').trim().toLowerCase();
    if (city.isEmpty) return const [];
    return _all
        .where((e) => (e.city ?? '').trim().toLowerCase() == city)
        .take(10)
        .toList();
  }

  List<EventModel> get _thisWeek {
    final now = DateTime.now();
    final end = now.add(const Duration(days: 7));
    return _all
        .where(
          (e) =>
              e.startDateTime != null &&
              e.startDateTime!.isAfter(now) &&
              e.startDateTime!.isBefore(end),
        )
        .take(10)
        .toList();
  }

  List<EventModel> _ofType(EventType t) =>
      _all.where((e) => e.eventType == t).toList();

  List<EventModel> get _filtered =>
      _format == null ? _all : _ofType(_format!);

  // --------------------------------------------------------------- navigation
  void _openEvent(EventModel event, {String? tag}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EventDetailsScreen(
          event: event,
          location: event.city ?? _currentLocation,
          heroTag: tag,
        ),
      ),
    );
  }

  void _openList(String title, List<EventModel> events) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EventListingScreen(
          location: _currentLocation,
          title: title,
          initialEvents: events,
        ),
      ),
    );
  }

  void _search(String q) {
    if (q.trim().isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => EventListingScreen(
          location: _currentLocation,
          initialQuery: q.trim(),
        ),
      ),
    );
  }

  Future<void> _pickLocation() async {
    final picked = await showLocationPicker(context);
    if (picked != null && mounted) {
      setState(() {
        _currentLocation = LocationService.instance.label;
        _upcoming = null;
      });
      _load();
    }
  }

  // -------------------------------------------------------------------- build
  @override
  Widget build(BuildContext context) {
    final loading = _upcoming == null;
    return Scaffold(
      backgroundColor: Colors.transparent,
      bottomNavigationBar: const AppBottomNav(current: AppTab.events),
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: PassTheme.bars,
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 28),
            children: [
              // Passwala NOIR: Events open on a midnight "stage".
              _stage([
                _topBar(),
                _searchRow(),
                if (loading)
                  const Padding(
                    padding: EdgeInsets.all(48),
                    child: Center(
                      child: CircularProgressIndicator(color: AppColors.lime),
                    ),
                  )
                else ...[
                  if (_heroEvents.isNotEmpty) _hero(),
                  _formatTabs(),
                ],
              ]),
              if (!loading) ...[
                if (_all.isEmpty) _emptyUpcoming(),
                if (_format == null) ...[
                  if (_trending.isNotEmpty)
                    _rail(
                      'Trending now',
                      'Most booked in the last 30 days',
                      _trending,
                      badge: (e) => e.recentTickets == null
                          ? null
                          : '${e.recentTickets} booked',
                    ),
                  if (_nearYou.isNotEmpty)
                    _rail(
                      'Events near you',
                      'In ${LocationService.instance.city}',
                      _nearYou,
                    ),
                  if (_thisWeek.isNotEmpty)
                    _rail('This week', 'Starting in the next 7 days', _thisWeek),
                  _categories(),
                ],
                if (_filtered.isNotEmpty) _upcomingList(),
                if (_format == null) ...[
                  if (_ofType(EventType.tour).isNotEmpty)
                    _rail(
                      'Tours & trips',
                      'Day trips, weekend getaways and group tours',
                      _ofType(EventType.tour),
                    ),
                  if (_ofType(EventType.multiDay).isNotEmpty)
                    _rail(
                      'Multi-day festivals',
                      'Pick the day or session you want',
                      _ofType(EventType.multiDay),
                    ),
                  if (_recent.isNotEmpty)
                    _rail('Recently added', 'Just published', _recent),
                ],
                if (_past.isNotEmpty && _format == null)
                  _rail(
                    'Past events',
                    'Completed — for a look back',
                    _past,
                    seeAll: () => _openList('Past events', _past),
                  ),
                if (_error != null) _errorNote(),
                if (isSite(context))
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: SiteFooter(),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// The navy stage at the top of the hub, with soft violet and cyan light.
  Widget _stage(List<Widget> children) {
    return Container(
      clipBehavior: Clip.antiAlias,
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top,
        bottom: 18,
      ),
      margin: isSite(context)
          ? const EdgeInsets.fromLTRB(16, 24, 16, 0)
          : EdgeInsets.zero,
      decoration: BoxDecoration(
        gradient: AppColors.nightGradient,
        borderRadius: isSite(context)
            ? BorderRadius.circular(28)
            : const BorderRadius.vertical(bottom: Radius.circular(30)),
      ),
      child: Stack(
        children: [
          Positioned(top: -90, right: -70, child: _glow(240, AppColors.violetDeep)),
          Positioned(top: 160, left: -110, child: _glow(220, AppColors.glow)),
          Column(mainAxisSize: MainAxisSize.min, children: children),
        ],
      ),
    );
  }

  Widget _glow(double size, Color color) => IgnorePointer(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [color.withValues(alpha: 0.38), color.withValues(alpha: 0)],
        ),
      ),
    ),
  );

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        children: [
          // No back button: Events is a main page; the bottom bar goes anywhere.
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Events',
                  style: GoogleFonts.poppins(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                    letterSpacing: -0.4,
                    height: 1.1,
                  ),
                ),
                if (!isSite(context)) InkWell(
                  onTap: _pickLocation,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        LucideIcons.mapPin,
                        size: 13,
                        color: AppColors.lime,
                      ),
                      const SizedBox(width: 3),
                      Flexible(
                        child: Text(
                          _currentLocation,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                      const Icon(
                        LucideIcons.chevronDown,
                        size: 14,
                        color: AppColors.textMuted,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _iconButton(
            LucideIcons.ticket,
            'My tickets',
            () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const EventPassesScreen()),
            ),
          ),
          const SizedBox(width: 8),
          _iconButton(
            LucideIcons.layoutGrid,
            'Categories',
            () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) =>
                    EventCategoriesScreen(location: _currentLocation),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconButton(IconData icon, String tooltip, VoidCallback onTap) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.navyLine),
          ),
          child: Icon(icon, size: 19, color: AppColors.textPrimary),
        ),
      ),
    );
  }

  Widget _searchRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: TextField(
        controller: _searchCtrl,
        textInputAction: TextInputAction.search,
        onSubmitted: _search,
        style: GoogleFonts.poppins(fontSize: 13.5, color: AppColors.textPrimary),
        cursorColor: AppColors.lime,
        decoration: InputDecoration(
          hintText: 'Search concerts, festivals, tours…',
          hintStyle: GoogleFonts.poppins(
            fontSize: 13,
            color: AppColors.textMuted,
          ),
          prefixIcon: const Icon(
            LucideIcons.search,
            color: AppColors.lime,
            size: 20,
          ),
          filled: true,
          fillColor: Colors.white.withValues(alpha: 0.08),
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: AppColors.navyLine),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: AppColors.lime, width: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _hero() {
    final events = _heroEvents;
    final trendingIds = _trending.map((e) => e.id).toSet();
    return Column(
      children: [
        _header("Don't miss", 'Coming up soon', null, dark: true),
        SizedBox(
          // The details panel grows with the text size, the poster stays.
          height: isSite(context)
              ? 340
              : 250 + MediaQuery.textScalerOf(context).scale(140),
          child: PageView.builder(
            controller: _heroCtrl,
            itemCount: events.length,
            onPageChanged: (i) => setState(() => _heroIndex = i),
            itemBuilder: (_, i) {
              final e = events[i];
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: EventHeroCard(
                  event: e,
                  heroTag: 'hub-hero-${e.id}',
                  kicker: e.isFeatured
                      ? 'Featured'
                      : trendingIds.contains(e.id)
                      ? 'Trending'
                      : null,
                  onTap: () => _openEvent(e, tag: 'hub-hero-${e.id}'),
                ),
              );
            },
          ),
        ),
        if (events.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (isSite(context)) _heroArrow(LucideIcons.chevronLeft, -1),
                for (var i = 0; i < events.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: i == _heroIndex ? 18 : 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: i == _heroIndex
                          ? AppColors.glow
                          : AppColors.navyLine,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                if (isSite(context)) _heroArrow(LucideIcons.chevronRight, 1),
              ],
            ),
          ),
      ],
    );
  }

  Widget _heroArrow(IconData icon, int step) => IconButton(
    onPressed: () {
      final count = _heroEvents.length;
      _heroCtrl.animateToPage(
        (_heroIndex + step + count) % count,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    },
    icon: Icon(icon, size: 20, color: AppColors.textPrimary),
  );

  Widget _formatTabs() {
    final tabs = <(EventType?, String, IconData, int)>[
      (null, 'All', LucideIcons.sparkles, _all.length),
      (
        EventType.single,
        'Single-day',
        EventType.single.icon,
        _ofType(EventType.single).length,
      ),
      (
        EventType.multiDay,
        'Multi-day',
        EventType.multiDay.icon,
        _ofType(EventType.multiDay).length,
      ),
      (
        EventType.tour,
        'Tours',
        EventType.tour.icon,
        _ofType(EventType.tour).length,
      ),
    ];
    return SizedBox(
      height: 58,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
        scrollDirection: Axis.horizontal,
        itemCount: tabs.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final (type, label, icon, count) = tabs[i];
          final selected = _format == type;
          return InkWell(
            key: Key('event-format-${type?.apiValue ?? 'all'}'),
            onTap: () => setState(() => _format = type),
            borderRadius: BorderRadius.circular(20),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: selected ? AppColors.glow : Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: selected ? AppColors.lime : AppColors.navyLine,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: 15,
                    color: selected ? AppColors.onLime : AppColors.cyan,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    count > 0 ? '$label · $count' : label,
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: selected ? AppColors.onLime : AppColors.textPrimary,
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

  Widget _header(
    String title,
    String? subtitle,
    VoidCallback? seeAll, {
    bool dark = false,
  }) {
    return Padding(
      padding: isSite(context)
          ? const EdgeInsets.fromLTRB(16, 26, 16, 12)
          : const EdgeInsets.fromLTRB(20, 22, 20, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: dark ? AppColors.textPrimary : AppColors.textPrimary,
                    letterSpacing: -0.2,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle,
                    style: GoogleFonts.poppins(
                      fontSize: 11.5,
                      color: dark ? AppColors.textMuted : AppColors.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          if (seeAll != null)
            InkWell(
              onTap: seeAll,
              child: Text(
                'View all',
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _rail(
    String title,
    String subtitle,
    List<EventModel> events, {
    String? Function(EventModel)? badge,
    VoidCallback? seeAll,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _header(
          title,
          subtitle,
          seeAll ?? (events.length > 3 ? () => _openList(title, events) : null),
        ),
        if (isSite(context))
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SiteRow(
              count: events.length,
              builder: (_, i, width) => EventPosterCard(
                event: events[i],
                width: width,
                badge: badge?.call(events[i]),
                heroTag: 'hub-$title-${events[i].id}',
                onTap: () =>
                    _openEvent(events[i], tag: 'hub-$title-${events[i].id}'),
              ),
            ),
          )
        else
        SizedBox(
          height: 300,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            scrollDirection: Axis.horizontal,
            itemCount: events.length,
            separatorBuilder: (_, _) => const SizedBox(width: 14),
            itemBuilder: (_, i) => EventPosterCard(
              event: events[i],
              badge: badge?.call(events[i]),
              heroTag: 'hub-$title-${events[i].id}',
              onTap: () => _openEvent(
                events[i],
                tag: 'hub-$title-${events[i].id}',
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _upcomingList() {
    final list = _filtered;
    final title = switch (_format) {
      null => 'Upcoming events',
      EventType.single => 'Single-day events',
      EventType.multiDay => 'Multi-day events',
      EventType.tour => 'Tours & trips',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _header(
          title,
          '${list.length} ${list.length == 1 ? 'event' : 'events'}',
          list.length > 6 ? () => _openList(title, list) : null,
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SiteGrid(
            children: [
              for (final e in list.take(6))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: EventRowCard(
                    event: e,
                    heroTag: 'hub-list-${e.id}',
                    onTap: () => _openEvent(e, tag: 'hub-list-${e.id}'),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _categories() {
    final categories = EventCategoryItem.categories;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _header('Popular categories', null, null),
        SizedBox(
          height: 92,
          child: ListView.separated(
            padding: EdgeInsets.symmetric(horizontal: isSite(context) ? 16 : 20),
            scrollDirection: Axis.horizontal,
            itemCount: categories.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, i) {
              final cat = categories[i];
              return InkWell(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => EventListingScreen(
                      category: cat,
                      location: _currentLocation,
                    ),
                  ),
                ),
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  width: 78,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: const BoxDecoration(
                          color: AppColors.lightOrange,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          cat.icon,
                          color: AppColors.primary,
                          size: 20,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        cat.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _emptyUpcoming() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.lightOrange,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            const Icon(
              LucideIcons.calendarX,
              color: AppColors.primary,
              size: 28,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'No upcoming events yet',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    'Events published by organisers will appear here.',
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
      ),
    );
  }

  Widget _errorNote() {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Text(
        'Could not load events: $_error. Pull down to try again.',
        style: GoogleFonts.poppins(fontSize: 12, color: AppColors.error),
      ),
    );
  }
}
