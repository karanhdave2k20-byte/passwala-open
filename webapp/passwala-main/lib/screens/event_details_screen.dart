import 'package:passwala/theme/pass_theme.dart';
import '../widgets/event_cards.dart';
import '../widgets/depth3d.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/app_colors.dart';
import '../utils/quick_actions.dart';
import '../services/api_service.dart';
import '../services/deep_links.dart';
import '../utils/format.dart';
import '../controllers/saved_items_controller.dart';
import '../models/event_model.dart';
import 'event_booking_screen.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../widgets/web_frame.dart';

/// Passwala – Event Details
///
/// Large poster, type and status, date/venue/organizer, the dates of a
/// multi-day event or the departures of a tour, ticket types with real seats
/// left, and a sticky booking button whose label depends on the event type.
/// Past, sold-out and closed events show no active booking button.
class EventDetailsScreen extends StatefulWidget {
  final EventModel event;
  final String location;

  const EventDetailsScreen({
    super.key,
    required this.event,
    required this.location,
    this.heroTag,
  });

  /// The tapped card's poster tag, so the poster flies into this page.
  final String? heroTag;

  @override
  State<EventDetailsScreen> createState() => _EventDetailsScreenState();
}

class _EventDetailsScreenState extends State<EventDetailsScreen> {
  late bool _isFavourite;

  /// Starts with the event that was tapped, then refreshed from the server
  /// so seats left and other details are current.
  late EventModel _event = widget.event;

  Future<void> _refresh() async {
    final id = _event.id ?? '';
    if (!RegExp(r'^[0-9a-f-]{36}$').hasMatch(id)) return;
    final r = await ApiService().getEvent(id);
    if (!mounted || !r.ok || r.data['event'] is! Map) return;
    setState(
      () => _event = EventModel.fromServer(
        Map<String, dynamic>.from(r.data['event'] as Map),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _refresh();
    _isFavourite =
        SavedItemsController.instance.isEventSaved(_event.id) ||
        _event.isFavourite;
  }

  void _toggleFavourite() {
    SavedItemsController.instance.toggleEvent(_event);
    setState(
      () =>
          _isFavourite = SavedItemsController.instance.isEventSaved(_event.id),
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _isFavourite
              ? 'Event saved to favourites.'
              : 'Event removed from favourites.',
          style: GoogleFonts.poppins(fontSize: 12.5),
        ),
        backgroundColor: AppColors.primaryDark,
        duration: const Duration(seconds: 1),
      ),
    );
  }

  void _shareEvent() {
    final e = _event;
    // The link opens this event in the Passwala app (or the event page
    // with a Play Store link when the app is not installed).
    QuickActions.share(
      [
        e.title,
        [
          if (e.startDateTime != null)
            '${Fmt.date(e.startDateTime)}, ${Fmt.time(e.startDateTime)}',
          if ((e.venue ?? '').isNotEmpty) e.venue!,
          if ((e.city ?? '').isNotEmpty) e.city!,
        ].join(' · '),
        if (e.id != null) DeepLinks.eventLink(e.id!),
      ].where((x) => x.trim().isNotEmpty).join('\n'),
    );
  }

  void _showReportSheet() {
    final reasons = [
      'Event cancelled or fake listing',
      'Inappropriate or offensive content',
      'Incorrect venue or time information',
      'Misleading ticket pricing or scam',
      'Copyright violation',
    ];
    String? selectedReason;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.navySoft,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setSheetState) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Report Event',
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: _Tone.ink,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        LucideIcons.x,
                        color: _Tone.inkSoft,
                      ),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                Text(
                  'Help maintain accurate and safe event listings on Passwala.',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: _Tone.inkSoft,
                  ),
                ),
                const SizedBox(height: 16),
                ...reasons.map((r) {
                  final isChosen = selectedReason == r;
                  return InkWell(
                    onTap: () => setSheetState(() => selectedReason = r),
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Icon(
                            isChosen
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_off_rounded,
                            size: 20,
                            color: isChosen
                                ? AppColors.primary
                                : _Tone.inkMuted,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              r,
                              style: GoogleFonts.poppins(
                                fontSize: 13.5,
                                fontWeight: isChosen
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: _Tone.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: selectedReason == null
                        ? null
                        : () {
                            final messenger = ScaffoldMessenger.of(context);
                            Navigator.pop(ctx);
                            QuickActions.report(
                              messenger,
                              what: _event.title,
                              reason: selectedReason!,
                            );
                          },
                    style: ElevatedButton.styleFrom(
                      shadowColor: const Color(0x14000000),
                      elevation: 4,
                      backgroundColor: AppColors.error,
                      disabledBackgroundColor: _Tone.line,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      'Submit Report',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.onAction,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _navigateToBooking() async {
    if (!_event.canBook) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _event.isPast
                ? 'This event has ended.'
                : _event.soldOut
                ? 'Sorry, this event is sold out.'
                : 'Booking is closed for this event.',
            style: GoogleFonts.poppins(fontSize: 12.5),
          ),
          backgroundColor: AppColors.primaryDark,
        ),
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            EventBookingScreen(event: _event, location: widget.location),
      ),
    );
    _refresh();
  }

  // ------------------------------------------------------------------- layout
  @override
  Widget build(BuildContext context) {
    final e = _event;
    if (isSite(context)) return _site(e);
    return Scaffold(
      backgroundColor: Colors.transparent,
      bottomNavigationBar: const AppBottomNav(current: AppTab.events),
      body: Column(
        children: [
          Expanded(
            child: CustomScrollView(
              slivers: [
                _posterHeader(e),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                  sliver: SliverList.list(
                    children: [
                      _titleBlock(e),
                      const SizedBox(height: 16),
                      _infoCard(e),
                      ..._what(e),
                      const SizedBox(height: 22),
                      _tickets(e),
                      ..._more(e),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _bookingBar(e),
        ],
      ),
    );
  }

  /// The dates, and for a tour where it goes.
  List<Widget> _what(EventModel e) => [
    if (_scheduleDates(e).isNotEmpty) ...[
      const SizedBox(height: 22),
      _schedule(e),
    ],
    if (e.eventType == EventType.tour &&
        (e.destination != null ||
            e.itinerary != null ||
            e.inclusions != null ||
            e.exclusions != null)) ...[
      const SizedBox(height: 22),
      _tourDetails(e),
    ],
  ];

  /// Rules and the description.
  List<Widget> _more(EventModel e) => [
    for (final (title, body) in [
      ('Good to know', [
        if (e.instructions != null) e.instructions!,
        if (e.ageGuidance != null) 'Age: ${e.ageGuidance}',
      ].join('\n')),
      ('Cancellation policy', e.cancellationPolicy ?? ''),
      ('Terms & conditions', e.terms ?? ''),
    ])
      if (body.trim().isNotEmpty) ...[
        const SizedBox(height: 22),
        _textSection(title, body),
      ],
    if (e.description.trim().isNotEmpty) ...[
      const SizedBox(height: 22),
      _sectionTitle('About the event'),
      const SizedBox(height: 8),
      Text(
        e.description,
        style: GoogleFonts.poppins(
          fontSize: 13.5,
          color: _Tone.ink,
          height: 1.55,
        ),
      ),
    ],
    if (e.tags.isNotEmpty) ...[
      const SizedBox(height: 16),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final t in e.tags)
            EventPill(
              label: '#$t',
              color: _Tone.inkSoft,
              background: _Tone.panel,
            ),
        ],
      ),
    ],
  ];

  /// The website's page: the event on the left, tickets and Book on the right.
  Widget _site(EventModel e) => Scaffold(
    backgroundColor: Colors.transparent,
    bottomNavigationBar: const AppBottomNav(current: AppTab.events),
    body: SiteDetails(
        left: [
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: SizedBox(
              height: 420,
              child: CustomScrollView(
                physics: const NeverScrollableScrollPhysics(),
                slivers: [_posterHeader(e)],
              ),
            ),
          ),
          const SizedBox(height: 24),
          _titleBlock(e),
          ..._what(e),
          ..._more(e),
        ],
        right: [
          _infoCard(e),
          const SizedBox(height: 20),
          _tickets(e),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: _bookingBar(e),
          ),
        ],
    ),
  );

  Widget _posterHeader(EventModel e) {
    Widget circle(IconData icon, String tip, VoidCallback onTap, {Widget? child}) {
      return Padding(
        padding: const EdgeInsets.only(left: 8),
        child: Tooltip(
          message: tip,
          child: Material(
            color: AppColors.surface.withValues(alpha: 0.92),
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(9),
                child: child ?? Icon(icon, size: 19, color: _Tone.ink),
              ),
            ),
          ),
        ),
      );
    }

    return SliverAppBar(
      expandedHeight: isSite(context) ? 420 : 320,
      pinned: true,
      backgroundColor: AppColors.background,
      surfaceTintColor: Colors.transparent,
      automaticallyImplyLeading: false,
      leading: Padding(
        padding: const EdgeInsets.only(left: 8),
        child: circle(
          LucideIcons.arrowLeft,
          'Back',
          () => Navigator.of(context).maybePop(),
        ),
      ),
      actions: [
        circle(
          Icons.favorite_border_rounded,
          'Favourite',
          _toggleFavourite,
          child: HeartBurst(
            active: _isFavourite,
            child: Icon(
              _isFavourite
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              size: 19,
              color: _isFavourite ? AppColors.lime : _Tone.ink,
            ),
          ),
        ),
        circle(LucideIcons.share2, 'Share', _shareEvent),
        circle(LucideIcons.flag, 'Report', _showReportSheet),
        const SizedBox(width: 12),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            heroPoster(
              widget.heroTag,
              isSite(context)
                  ? EventPoster.whole(event: e)
                  : EventPoster(event: e, cacheWidth: 1080, dim: e.isPast),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, 0.35, 1],
                  colors: [
                    PassColor(0x66FFF6EE, 0x663E2A19),
                    Color(0x00FFF6EE),
                    PassColor(0x80FFF6EE, 0x803E2A19),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 20,
              bottom: 16,
              child: EventDateBadge(date: e.startDateTime),
            ),
          ],
        ),
      ),
    );
  }

  Widget _titleBlock(EventModel e) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            EventPill(
              label: e.category,
              color: AppColors.primaryDark,
              background: _Tone.tint,
            ),
            EventPill(
              label: e.eventType.label,
              icon: e.eventType.icon,
              color: _Tone.ink,
              background: _Tone.panel,
            ),
            EventPill.status(e),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          e.title,
          style: GoogleFonts.poppins(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            color: _Tone.ink,
            height: 1.2,
            letterSpacing: -0.3,
          ),
        ),
      ],
    );
  }

  String _whenText(EventModel e) {
    final s = e.startDateTime;
    if (s == null) return 'Date to be announced';
    final end = e.endDateTime;
    if (end == null) return '${Fmt.date(s)}, ${Fmt.time(s)}';
    if (DateUtils.isSameDay(s, end)) {
      return '${Fmt.date(s)}, ${Fmt.time(s)} – ${Fmt.time(end)}';
    }
    return '${Fmt.date(s)} – ${Fmt.date(end)}';
  }

  Widget _infoCard(EventModel e) {
    final hasVenue = (e.venue ?? '').trim().isNotEmpty;
    final hasPhone = (e.organizerContact ?? '').trim().isNotEmpty;
    Widget row(IconData icon, String label, String value, {Widget? action}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: _Tone.tint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 18, color: AppColors.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: _Tone.inkSoft,
                    ),
                  ),
                  Text(
                    value,
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: _Tone.ink,
                    ),
                  ),
                ],
              ),
            ),
            ?action,
          ],
        ),
      );
    }

    Widget smallAction(String label, VoidCallback onTap) => TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primary,
        padding: const EdgeInsets.symmetric(horizontal: 10),
      ),
      child: Text(
        label,
        style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: _Tone.panel,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _Tone.line),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          row(
            LucideIcons.calendarClock,
            e.eventType == EventType.tour ? 'Trip dates' : 'Date & time',
            _whenText(e),
          ),
          row(
            LucideIcons.mapPin,
            e.eventType == EventType.tour ? 'Starting point' : 'Venue',
            [
              if (e.eventType == EventType.tour && e.startLocation != null)
                e.startLocation!
              else if (hasVenue)
                e.venue!.trim(),
              if (e.venueAddress != null) e.venueAddress!,
              if ((e.city ?? '').trim().isNotEmpty) e.city!.trim(),
            ].join(', ').ifEmpty('Venue to be announced'),
            action: hasVenue || e.latitude != null
                ? smallAction(
                    'Map',
                    () => QuickActions.directions(
                      context,
                      latitude: e.latitude,
                      longitude: e.longitude,
                      address: [e.venue, e.venueAddress, e.city]
                          .whereType<String>()
                          .join(', '),
                    ),
                  )
                : null,
          ),
          if (e.bookingClosesAt != null && !e.isPast)
            row(
              LucideIcons.hourglass,
              e.bookingDeadlinePassed ? 'Booking closed on' : 'Book before',
              '${Fmt.date(e.bookingClosesAt)}, ${Fmt.time(e.bookingClosesAt)}',
            ),
          if (e.bookingNotOpenYet)
            row(
              LucideIcons.calendarClock,
              'Booking opens',
              '${Fmt.date(e.bookingOpensAt)}, ${Fmt.time(e.bookingOpensAt)}',
            ),
          if ((e.organizerName ?? '').trim().isNotEmpty)
            row(
              Icons.business_rounded,
              'Organised by',
              e.organizerName!.trim(),
              action: hasPhone
                  ? smallAction(
                      'Call',
                      () => QuickActions.call(context, e.organizerContact),
                    )
                  : null,
            ),
        ],
      ),
    );
  }

  /// Dates to show: every date (past ones greyed) when known.
  List<EventDateOption> _scheduleDates(EventModel e) =>
      e.allDates.isNotEmpty ? e.allDates : e.dates;

  Widget _schedule(EventModel e) {
    final dates = _scheduleDates(e);
    final title = e.eventType == EventType.tour ? 'Departures' : 'Dates & sessions';
    final hint = e.eventType == EventType.tour
        ? 'Choose your departure when you book.'
        : 'Each ticket is for the date you choose when booking.';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(title),
        Text(
          hint,
          style: GoogleFonts.poppins(fontSize: 11.5, color: _Tone.inkSoft),
        ),
        const SizedBox(height: 10),
        for (final d in dates)
          Opacity(
            opacity: d.isPast ? 0.45 : 1,
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _Tone.panel,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _Tone.line),
              ),
              child: Row(
                children: [
                  EventDateBadge(date: d.startsAt, compact: true),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          d.endsAt == null
                              ? Fmt.time(d.startsAt)
                              : DateUtils.isSameDay(d.startsAt, d.endsAt)
                              ? '${Fmt.time(d.startsAt)} – ${Fmt.time(d.endsAt)}'
                              : '${Fmt.time(d.startsAt)} → ${Fmt.date(d.endsAt)}',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: _Tone.ink,
                          ),
                        ),
                        if ((d.venue ?? '').isNotEmpty || (d.city ?? '').isNotEmpty)
                          Text(
                            [d.venue, d.city]
                                .whereType<String>()
                                .where((x) => x.isNotEmpty)
                                .join(', '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 11.5,
                              color: _Tone.inkSoft,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (d.isPast)
                    Text(
                      'Done',
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: _Tone.inkMuted,
                      ),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _tickets(EventModel e) {
    Widget line(String name, String price, String? seats, bool soldOut) {
      return Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: _Tone.panel,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _Tone.line),
        ),
        child: Row(
          children: [
            const Icon(LucideIcons.ticket, size: 18, color: AppColors.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: GoogleFonts.poppins(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: _Tone.ink,
                    ),
                  ),
                  if (seats != null)
                    Text(
                      seats,
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: soldOut ? AppColors.error : _Tone.inkSoft,
                      ),
                    ),
                ],
              ),
            ),
            Text(
              price,
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: soldOut ? _Tone.inkMuted : AppColors.primary,
                decoration: soldOut ? TextDecoration.lineThrough : null,
              ),
            ),
          ],
        ),
      );
    }

    String seatsText(int? left) => left == null
        ? 'Open seats'
        : left == 0
        ? 'Sold out'
        : '$left left';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(e.eventType == EventType.tour ? 'Tour price' : 'Tickets'),
        const SizedBox(height: 8),
        if (e.tickets.isEmpty)
          line(
            e.eventType == EventType.tour ? 'Per person' : 'Entry ticket',
            e.priceDisplay,
            e.isPast ? null : seatsText(e.availableSeats),
            e.availableSeats == 0,
          )
        else ...[
          // Passes and shared tickets first, then each date's own tickets.
          for (final t in e.tickets.where((t) => t.eventDateId == null))
            line(
              t.allDates ? '${t.name} · all dates' : t.name,
              t.price == 0 ? 'Free' : Fmt.rupees(t.price),
              e.isPast ? null : seatsText(t.availableSeats),
              t.soldOut,
            ),
          for (final d in _scheduleDates(e))
            if (e.tickets.any((t) => t.eventDateId == d.id)) ...[
              Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 6),
                child: Text(
                  '${Fmt.date(d.startsAt)}, ${Fmt.time(d.startsAt)}${d.isPast ? ' · done' : ''}',
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: d.isPast ? _Tone.inkMuted : _Tone.ink,
                  ),
                ),
              ),
              for (final t in e.tickets.where((t) => t.eventDateId == d.id))
                Opacity(
                  opacity: d.isPast ? 0.45 : 1,
                  child: line(
                    t.name,
                    t.price == 0 ? 'Free' : Fmt.rupees(t.price),
                    e.isPast || d.isPast ? null : seatsText(t.availableSeats),
                    t.soldOut,
                  ),
                ),
            ],
        ],
        if (e.dates.length > 1 &&
            e.tickets.isNotEmpty &&
            e.tickets.every((t) => t.eventDateId == null && !t.allDates))
          Text(
            'Seats are shared across all dates of this event.',
            style: GoogleFonts.poppins(fontSize: 11, color: _Tone.inkMuted),
          ),
      ],
    );
  }

  Widget _textSection(String title, String body) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _sectionTitle(title),
      const SizedBox(height: 6),
      Text(
        body,
        style: GoogleFonts.poppins(
          fontSize: 13,
          color: _Tone.ink,
          height: 1.5,
        ),
      ),
    ],
  );

  Widget _tourDetails(EventModel e) {
    Widget list(String title, String text, IconData icon, Color color) {
      final items = text
          .split(RegExp(r'[\n,]'))
          .map((x) => x.trim())
          .where((x) => x.isNotEmpty)
          .toList();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 12),
          Text(
            title,
            style: GoogleFonts.poppins(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          for (final i in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 16, color: color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(i, style: GoogleFonts.poppins(fontSize: 12.5)),
                  ),
                ],
              ),
            ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Tour details'),
        if (e.destination != null || e.returnsAt != null) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (e.destination != null)
                EventPill(
                  label: 'To ${e.destination}',
                  icon: LucideIcons.flag,
                  color: AppColors.primaryDark,
                  background: _Tone.tint,
                ),
              if (e.returnsAt != null)
                EventPill(
                  label: 'Back ${Fmt.date(e.returnsAt)}',
                  icon: LucideIcons.undo2,
                  color: _Tone.ink,
                  background: _Tone.panel,
                ),
            ],
          ),
        ],
        if (e.itinerary != null) ...[
          const SizedBox(height: 12),
          Text(
            'Itinerary',
            style: GoogleFonts.poppins(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            e.itinerary!,
            style: GoogleFonts.poppins(fontSize: 12.5, height: 1.5),
          ),
        ],
        if (e.inclusions != null)
          list('Included', e.inclusions!, LucideIcons.circleCheck, AppColors.success),
        if (e.exclusions != null)
          list('Not included', e.exclusions!, LucideIcons.circleX, AppColors.error),
      ],
    );
  }

  Widget _sectionTitle(String t) => Text(
    t,
    style: GoogleFonts.poppins(
      fontSize: 17,
      fontWeight: FontWeight.w800,
      color: _Tone.ink,
    ),
  );

  Widget _bookingBar(EventModel e) {
    final enabled = e.canBook;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      decoration: BoxDecoration(
        color: _Tone.bar,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        children: [
          if (!e.isPast)
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  e.eventType == EventType.tour ? 'Per person' : 'Tickets',
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: _Tone.inkSoft,
                  ),
                ),
                Text(
                  e.fromPriceDisplay,
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: _Tone.ink,
                  ),
                ),
              ],
            ),
          if (!e.isPast) const SizedBox(width: 16),
          Expanded(
            child: SizedBox(
              height: 52,
              child: ElevatedButton(
                key: const Key('event-book-cta'),
                onPressed: enabled ? _navigateToBooking : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.action,
                  disabledBackgroundColor: _Tone.line,
                  elevation: enabled ? 4 : 0,
                  shadowColor: const Color(0x14000000),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: Text(
                  e.bookingCta,
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: enabled ? AppColors.onAction : _Tone.inkSoft,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

/// Event details use the light Passwala AQUA look: white panels, dark ink.
class _Tone {
  static const ink = AppColors.textPrimary;
  static const inkSoft = AppColors.textSecondary;
  static const inkMuted = AppColors.textMuted;
  static const panel = AppColors.navySoft;
  static const bar = AppColors.navy;
  static const line = AppColors.navyLine;
  static const tint = AppColors.lightOrange;
}
