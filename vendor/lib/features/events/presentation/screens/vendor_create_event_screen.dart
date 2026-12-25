import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'dart:convert';

import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import 'package:latlong2/latlong.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/api/vendor_api.dart';
import '../../../../core/i18n/app_i18n.dart';
import '../../../../core/state/vendor_account.dart';
import '../../../../core/state/vendor_sync.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../../core/widgets/app_background.dart';
import '../../../../core/widgets/form_section.dart';
import '../../../../core/widgets/pass_map.dart';
import '../../../../core/widgets/photo_picker.dart';
import '../../../vendor_registration/data/city_centres.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../vendor_registration/data/models/vendor_registration_draft.dart';
import '../../data/models/vendor_event_date.dart';
import '../../data/models/vendor_event_draft.dart';
import '../../data/vendor_event_store.dart';
import '../../../dashboard/presentation/widgets/vendor_tab_router.dart';

/// The three event formats (app_events.event_type).
enum WizardEventType { single, multiDay, tour }

extension on WizardEventType {
  String get api => switch (this) {
    WizardEventType.single => 'single',
    WizardEventType.multiDay => 'multi_day',
    WizardEventType.tour => 'tour',
  };
  String get title => switch (this) {
    WizardEventType.single => 'Single event',
    WizardEventType.multiDay => 'Multi-day / multi-session',
    WizardEventType.tour => 'Tour / travel',
  };
  String get hint => switch (this) {
    WizardEventType.single =>
      'One date and time. Concerts, workshops, seminars, college fests.',
    WizardEventType.multiDay =>
      'Several dates or sessions under one event. Festivals, expos, conferences.',
    WizardEventType.tour =>
      'Trips with departures. Day tours, weekend trips, group tours.',
  };
  IconData get icon => switch (this) {
    WizardEventType.single => LucideIcons.calendarDays,
    WizardEventType.multiDay => LucideIcons.calendarRange,
    WizardEventType.tour => LucideIcons.mapPinned,
  };
}

/// One date / session / departure.
class _Session {
  DateTime start;
  DateTime end;
  _Session(this.start, this.end);

  Map<String, dynamic> toJson() => {
    's': start.toIso8601String(),
    'e': end.toIso8601String(),
  };
  static _Session fromJson(Map m) => _Session(
    DateTime.parse(m['s'] as String),
    DateTime.parse(m['e'] as String),
  );
}

/// One ticket type: own price and seats.
class _TicketRow {
  final name = TextEditingController();
  final price = TextEditingController();
  final seats = TextEditingController();

  /// A pass valid for every date (multi-day / tour only).
  bool allDates = false;

  void dispose() {
    name.dispose();
    price.dispose();
    seats.dispose();
  }
}

/// CREATE EVENT — a 7-step wizard.
///
/// 1 Type · 2 Basics · 3 Schedule · 4 Location · 5 Tickets · 6 Extra info ·
/// 7 Preview & publish. Nothing reaches customers until "Publish": the event
/// is then created with its type, dates and ticket types in one go
/// ([VendorSync.publishNewEvent]). "Save draft" keeps the form on this phone.
class VendorCreateEventScreen extends StatefulWidget {
  final VendorRegistrationDraft? draft;

  /// Opens with this format already chosen (e.g. tour from the Tours tile).
  final WizardEventType? initialType;

  const VendorCreateEventScreen({super.key, this.draft, this.initialType});

  @override
  State<VendorCreateEventScreen> createState() =>
      _VendorCreateEventScreenState();
}

class _VendorCreateEventScreenState extends State<VendorCreateEventScreen> {
  static const _draftKey = 'vendor_event_wizard_draft_v1';
  static const _steps = [
    'Type',
    'Basics',
    'Schedule',
    'Location',
    'Tickets',
    'Extra info',
    'Preview',
  ];

  int _step = 0;
  bool _publishing = false;
  bool _restoredDraft = false;
  String? _error;

  // 1 type
  WizardEventType _type = WizardEventType.single;
  // 2 basics
  final _title = TextEditingController();
  final _short = TextEditingController();
  final _details = TextEditingController();
  final _organizer = TextEditingController();
  List<String> _categories = VendorEventStore.defaultEventCategories;
  String _category = VendorEventStore.defaultEventCategories.first;
  String? _photo;
  // 3 schedule
  late _Session _single;
  final List<_Session> _sessions = [];
  final _destination = TextEditingController();
  final _itinerary = TextEditingController();
  final _included = TextEditingController();
  final _excluded = TextEditingController();
  // 4 location
  EventVenueType _venueType = EventVenueType.indoor;
  final _venue = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  double? _lat;
  double? _lng;
  // 5 tickets + booking window (both optional)
  final List<_TicketRow> _tickets = [];
  DateTime? _bookingOpensAt;
  DateTime? _bookingClosesAt;

  /// Multi-day / tour: every ticket type gets its own seats on each date.
  bool _seatsPerDate = true;
  // 6 extra
  final _terms = TextEditingController();
  final _cancellation = TextEditingController();
  final _instructions = TextEditingController();
  final _age = TextEditingController();
  final _contact = TextEditingController();

  @override
  void initState() {
    super.initState();
    final start = DateTime.now().add(const Duration(days: 7));
    final at = DateTime(start.year, start.month, start.day, 18);
    _single = _Session(at, at.add(const Duration(hours: 3)));
    _type = widget.initialType ?? WizardEventType.single;
    _tickets.add(_TicketRow()..name.text = 'General');

    final d = widget.draft;
    if (d != null) {
      _organizer.text = d.businessName;
      _contact.text = d.businessContactMobile.isNotEmpty
          ? d.businessContactMobile
          : d.businessContactEmail;
    }
    final city = VendorApi.instance.profile?.city?.trim() ?? '';
    _city.text = city.isNotEmpty ? city : VendorSync.instance.shopCity.trim();

    VendorSync.instance
        .categoryNames('event', VendorEventStore.defaultEventCategories)
        .then((names) {
          if (!mounted || names.isEmpty) return;
          setState(() {
            _categories = names;
            if (!names.contains(_category)) {
              _category =
                  VendorSync.closestCategory(_category, names) ?? names.first;
            }
          });
        });
    _loadDraft();
  }

  @override
  void dispose() {
    for (final c in [
      _title,
      _short,
      _details,
      _organizer,
      _destination,
      _itinerary,
      _included,
      _excluded,
      _venue,
      _address,
      _city,
      _terms,
      _cancellation,
      _instructions,
      _age,
      _contact,
    ]) {
      c.dispose();
    }
    for (final t in _tickets) {
      t.dispose();
    }
    super.dispose();
  }

  // ------------------------------------------------------------------ draft
  Map<String, dynamic> _toJson() => {
    'type': _type.index,
    'title': _title.text,
    'short': _short.text,
    'details': _details.text,
    'organizer': _organizer.text,
    'category': _category,
    'photo': _photo,
    'single': _single.toJson(),
    'sessions': [for (final s in _sessions) s.toJson()],
    'destination': _destination.text,
    'itinerary': _itinerary.text,
    'included': _included.text,
    'excluded': _excluded.text,
    'venueType': _venueType.index,
    'venue': _venue.text,
    'address': _address.text,
    'city': _city.text,
    'lat': _lat,
    'lng': _lng,
    'perDate': _seatsPerDate,
    'opens': _bookingOpensAt?.toIso8601String(),
    'closes': _bookingClosesAt?.toIso8601String(),
    'tickets': [
      for (final t in _tickets)
        {
          'n': t.name.text,
          'p': t.price.text,
          's': t.seats.text,
          'a': t.allDates,
        },
    ],
    'terms': _terms.text,
    'cancellation': _cancellation.text,
    'instructions': _instructions.text,
    'age': _age.text,
    'contact': _contact.text,
  };

  Future<void> _loadDraft() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_draftKey);
      if (raw == null || !mounted) return;
      final m = jsonDecode(raw) as Map<String, dynamic>;
      setState(() {
        _type =
            widget.initialType ??
            WizardEventType.values[(m['type'] as int?) ?? 0];
        _title.text = m['title'] ?? '';
        _short.text = m['short'] ?? '';
        _details.text = m['details'] ?? '';
        _organizer.text = m['organizer'] ?? _organizer.text;
        _category = m['category'] ?? _category;
        _photo = m['photo'];
        if (m['single'] is Map) _single = _Session.fromJson(m['single']);
        _sessions
          ..clear()
          ..addAll([
            for (final s in (m['sessions'] as List? ?? []))
              _Session.fromJson(s),
          ]);
        _destination.text = m['destination'] ?? '';
        _itinerary.text = m['itinerary'] ?? '';
        _included.text = m['included'] ?? '';
        _excluded.text = m['excluded'] ?? '';
        _venueType = EventVenueType.values[(m['venueType'] as int?) ?? 0];
        _venue.text = m['venue'] ?? '';
        _address.text = m['address'] ?? '';
        _city.text = (m['city'] as String?)?.isNotEmpty == true
            ? m['city']
            : _city.text;
        _lat = (m['lat'] as num?)?.toDouble();
        _lng = (m['lng'] as num?)?.toDouble();
        _seatsPerDate = m['perDate'] != false;
        _bookingOpensAt = DateTime.tryParse(m['opens'] ?? '');
        _bookingClosesAt = DateTime.tryParse(m['closes'] ?? '');
        final rows = (m['tickets'] as List? ?? []);
        if (rows.isNotEmpty) {
          for (final t in _tickets) {
            t.dispose();
          }
          _tickets
            ..clear()
            ..addAll([
              for (final r in rows)
                _TicketRow()
                  ..name.text = r['n'] ?? ''
                  ..price.text = r['p'] ?? ''
                  ..seats.text = r['s'] ?? ''
                  ..allDates = r['a'] == true,
            ]);
        }
        _terms.text = m['terms'] ?? '';
        _cancellation.text = m['cancellation'] ?? '';
        _instructions.text = m['instructions'] ?? '';
        _age.text = m['age'] ?? '';
        _contact.text = m['contact'] ?? _contact.text;
        _restoredDraft = true;
      });
    } catch (_) {
      // An unreadable draft is ignored.
    }
  }

  Future<void> _saveDraft() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_draftKey, jsonEncode(_toJson()));
    if (mounted) {
      showVendorMessage(
        context,
        'Draft saved on this phone. It is not visible to customers.',
        error: false,
      );
    }
  }

  Future<void> _discardDraft() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_draftKey);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => VendorCreateEventScreen(
          draft: widget.draft,
          initialType: widget.initialType,
        ),
      ),
    );
  }

  // ------------------------------------------------------------- validation
  String? _validate(int step) {
    final soon = DateTime.now().add(const Duration(hours: 1));
    switch (step) {
      case 1:
        if (_title.text.trim().length < 3) {
          return 'Give the event a name (at least 3 letters).';
        }
        if (_short.text.trim().isEmpty) return 'Add a one-line summary.';
        if (_details.text.trim().length < 20) {
          return 'Add a full description (at least 20 letters).';
        }
        if (_organizer.text.trim().length < 2) return 'Add the organiser name.';
        if ((_photo ?? '').isEmpty) return 'Add a poster / cover image.';
        return null;
      case 2:
        if (_type == WizardEventType.single) {
          if (_single.start.isBefore(soon)) {
            return 'The event must start at least 1 hour from now.';
          }
          if (!_single.end.isAfter(_single.start)) {
            return 'The end must be after the start.';
          }
          return null;
        }
        if (_sessions.isEmpty) {
          return _type == WizardEventType.tour
              ? 'Add at least one departure.'
              : 'Add at least one date or session.';
        }
        if (_sessions.length > 60) return 'Add up to 60 dates.';
        for (final s in _sessions) {
          if (s.start.isBefore(soon)) {
            return 'Every date must be at least 1 hour from now.';
          }
          if (!s.end.isAfter(s.start)) {
            return _type == WizardEventType.tour
                ? 'Each return must be after its departure.'
                : 'Each session must end after it starts.';
          }
        }
        if (_type == WizardEventType.tour &&
            _destination.text.trim().length < 2) {
          return 'Add the destination of the tour.';
        }
        if (_type == WizardEventType.tour) {
          if (_itinerary.text.trim().length < 5) return 'Add the itinerary.';
          if (_included.text.trim().isEmpty) return 'Write what is included.';
          if (_excluded.text.trim().isEmpty) {
            return 'Write what is not included.';
          }
        }
        return null;
      case 3:
        if (_city.text.trim().length < 2) return 'Add the city.';
        if (_type == WizardEventType.tour && _venue.text.trim().length < 3) {
          return 'Add the starting point (where the tour leaves from).';
        }
        if (_type != WizardEventType.tour &&
            _venueType.requiresPhysicalAddress &&
            _venue.text.trim().length < 3) {
          return 'Add the venue name.';
        }
        if (_needsAddress && _address.text.trim().length < 5) {
          return 'Add the full address.';
        }
        return null;
      case 4:
        if (_tickets.isEmpty) return 'Add at least one ticket type.';
        if (_tickets.length > 10) return 'Add up to 10 ticket types.';
        final names = <String>{};
        for (final t in _tickets) {
          final n = t.name.text.trim();
          if (n.isEmpty) return 'Every ticket type needs a name.';
          if (!names.add(n.toLowerCase())) {
            return 'Two ticket types are named "$n".';
          }
          if (t.price.text.trim().isEmpty) {
            return '$n: enter the price (0 = free).';
          }
          final p = double.tryParse(t.price.text.trim());
          if (p == null || p < 0 || p > 100000) {
            return '$n: enter a price from 0 (free) to 1,00,000.';
          }
          final s = t.seats.text.trim();
          if (s.isNotEmpty) {
            final seats = int.tryParse(s);
            if (seats == null || seats < 1 || seats > 100000) {
              return '$n: seats must be 1 or more (or empty for no limit).';
            }
          }
        }
        if (_type != WizardEventType.single && _seatsPerDate) {
          final passes = _tickets.where((t) => t.allDates).length;
          final rows = (_tickets.length - passes) * _sessions.length + passes;
          if (rows > 120) {
            return 'Too many ticket types for this many dates. Use fewer types or turn off separate seats per date.';
          }
        }
        final now = DateTime.now();
        final lastEnd = _scheduleList.last.end;
        if (_bookingClosesAt != null) {
          if (!_bookingClosesAt!.isAfter(now)) {
            return 'Booking close time must be in the future.';
          }
          if (_bookingClosesAt!.isAfter(lastEnd)) {
            return 'Booking must close before the event ends.';
          }
        }
        if (_bookingOpensAt != null &&
            _bookingClosesAt != null &&
            !_bookingOpensAt!.isBefore(_bookingClosesAt!)) {
          return 'Booking must open before it closes.';
        }
        return null;
      case 5:
        if (_instructions.text.trim().isEmpty) {
          return 'Add the important instructions.';
        }
        if (_age.text.trim().isEmpty) return 'Add the age guidance.';
        if (_terms.text.trim().isEmpty) return 'Add the terms & conditions.';
        if (_cancellation.text.trim().isEmpty) {
          return 'Add the cancellation policy.';
        }
        if (_contact.text.trim().length < 5) {
          return 'Add a contact number or email.';
        }
        return null;
    }
    return null;
  }

  /// Online events have no address; everything else needs one.
  bool get _needsAddress =>
      _type == WizardEventType.tour || _venueType.requiresPhysicalAddress;

  void _next() {
    final problem = _validate(_step);
    setState(() => _error = problem);
    if (problem != null) return;
    if (_step < _steps.length - 1) setState(() => _step++);
  }

  void _back() {
    if (_step == 0) {
      Navigator.of(context).maybePop();
    } else {
      setState(() {
        _error = null;
        _step--;
      });
    }
  }

  // ---------------------------------------------------------------- publish
  static String _clock(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '${h.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')} '
        '${d.hour < 12 ? 'AM' : 'PM'}';
  }

  List<_Session> get _scheduleList => _type == WizardEventType.single
      ? [_single]
      : (List.of(_sessions)..sort((a, b) => a.start.compareTo(b.start)));

  /// Event information saved in its own columns (shown on the event page).
  Map<String, dynamic> _extraFields() {
    String? v(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    final list = _scheduleList;
    return {
      'terms': v(_terms),
      'cancellationPolicy': v(_cancellation),
      'bookingOpensAt': _bookingOpensAt?.toUtc().toIso8601String(),
      'bookingClosesAt': _bookingClosesAt?.toUtc().toIso8601String(),
      if (_lat != null && _lng != null) ...{
        'latitude': _lat,
        'longitude': _lng,
      },
      if (_type == WizardEventType.tour) ...{
        'startLocation': v(_venue),
        'destination': v(_destination),
        'returnsAt': list.last.end.toUtc().toIso8601String(),
        'itinerary': v(_itinerary),
        'inclusions': v(_included),
        'exclusions': v(_excluded),
      },
    };
  }

  Future<void> _publish() async {
    for (var s = 1; s <= 5; s++) {
      final problem = _validate(s);
      if (problem != null) {
        setState(() {
          _step = s;
          _error = problem;
        });
        return;
      }
    }
    final list = _scheduleList;
    final first = list.first.start;
    final last = list.last.end;
    final venue = _venue.text.trim();
    final draft = VendorEventDraft(
      id: 'new',
      title: _title.text.trim(),
      category: _category,
      shortDescription: _short.text.trim(),
      detailedDescription: _details.text.trim(),
      startDate: DateTime(first.year, first.month, first.day),
      endDate: DateTime(last.year, last.month, last.day),
      startTime: _clock(first),
      endTime: _clock(last),
      venueType: _type == WizardEventType.tour
          ? EventVenueType.outdoor
          : _venueType,
      venueName: venue.isEmpty ? null : venue,
      address: _address.text.trim().isEmpty ? null : _address.text.trim(),
      city: _city.text.trim(),
      organizerName: _organizer.text.trim().isEmpty
          ? null
          : _organizer.text.trim(),
      eventInstructions: _instructions.text.trim().isEmpty
          ? null
          : _instructions.text.trim(),
      ageGuidance: _age.text.trim().isEmpty ? null : _age.text.trim(),
      contactDetails: _contact.text.trim().isEmpty
          ? null
          : _contact.text.trim(),
      status: EventDraftStatus.scheduled,
      createdAt: DateTime.now(),
    );
    final place = [
      venue,
      _address.text.trim(),
    ].where((x) => x.isNotEmpty).join(', ');
    final dates = _type == WizardEventType.single
        ? <VendorEventDate>[]
        : [
            for (var i = 0; i < list.length; i++)
              VendorEventDate(
                id: 'new-$i',
                eventId: 'new',
                startsAt: list[i].start,
                endsAt: list[i].end,
                venue: place,
                city: _city.text.trim(),
              ),
          ];
    final tickets = [
      for (final t in _tickets)
        (
          name: t.name.text.trim(),
          price: double.tryParse(t.price.text.trim()) ?? 0,
          seats: int.tryParse(t.seats.text.trim()),
          allDates: _type != WizardEventType.single && t.allDates,
        ),
    ];

    setState(() {
      _publishing = true;
      _error = null;
    });
    try {
      await VendorSync.instance.publishNewEvent(
        draft: draft,
        eventType: _type.api,
        dates: dates,
        tickets: tickets,
        photo: _photo,
        extra: _extraFields(),
        seatsPerDate: _type != WizardEventType.single && _seatsPerDate,
      );
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_draftKey);
      if (!mounted) return;
      showVendorMessage(
        context,
        '"${draft.title}" is published. Customers can book it now.',
        error: false,
      );
      Navigator.of(context).pop(true);
    } on VendorApiException catch (e) {
      if (mounted) {
        setState(() => _error = 'Not published: ${e.message}');
      }
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  // ------------------------------------------------------------------- build
  @override
  Widget build(BuildContext context) {
    final last = _step == _steps.length - 1;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: Text(
          'Create event',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
        ),
        actions: [
          TextButton.icon(
            key: const Key('event-wizard-save-draft'),
            onPressed: _publishing ? null : _saveDraft,
            icon: const Icon(LucideIcons.save, size: 16),
            label: Text(
              'Save draft',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      body: AppBackground(
        showAmbientGlow: false,
        color: formPageColor,
        child: Column(
          children: [
            _stepper(),
            if (_restoredDraft)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.history,
                      size: 14,
                      color: VendorColors.secondaryText,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Your saved draft was restored.',
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          color: VendorColors.secondaryText,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _discardDraft,
                      child: Text(
                        'Start over',
                        style: GoogleFonts.poppins(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: ResponsiveLayout(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 4,
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_error != null) _errorBox(_error!),
                      switch (_step) {
                        0 => _typeStep(),
                        1 => _basicsStep(),
                        2 => _scheduleStep(),
                        3 => _locationStep(),
                        4 => _ticketsStep(),
                        5 => _extraStep(),
                        _ => _previewStep(),
                      },
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: VendorNav(
        1,
        form: true,
        above: FormBottomBar(
          secondaryLabel: _step == 0 ? 'Cancel' : 'Back',
          secondaryIcon: LucideIcons.arrowLeft,
          onSecondary: _publishing ? null : _back,
          primaryLabel: last
              ? (_publishing ? 'Publishing…' : 'Publish event')
              : 'Next: ${_steps[_step + 1]}',
          primaryIcon: last
              ? Icons.rocket_launch_rounded
              : LucideIcons.arrowRight,
          onPrimary: last ? _publish : _next,
          loading: _publishing,
        ),
      ),
    );
  }

  Widget _stepper() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Step ${_step + 1} of ${_steps.length} · ${_steps[_step]}',
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: VendorColors.primaryOrange,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < _steps.length; i++)
                Expanded(
                  child: Container(
                    height: 5,
                    margin: EdgeInsets.only(
                      right: i == _steps.length - 1 ? 0 : 4,
                    ),
                    decoration: BoxDecoration(
                      color: i <= _step
                          ? VendorColors.glow
                          : VendorColors.accentOrange,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _errorBox(String text) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const PassColor(0xFFFDEAEA, 0xFF391B1B),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const PassColor(0xFFF2C4C6, 0xFF573234)),
    ),
    child: Row(
      children: [
        const Icon(
          LucideIcons.circleAlert,
          size: 16,
          color: PassColor(0xFFC2343C, 0xFFDF868B),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              color: const PassColor(0xFFC2343C, 0xFFDF868B),
            ),
          ),
        ),
      ],
    ),
  );

  // --------------------------------------------------------------- 1 · type
  Widget _typeStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(
          'What kind of event is it?',
          'This decides how customers pick dates and tickets.',
        ),
        for (final t in WizardEventType.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: InkWell(
              key: Key('event-wizard-type-${t.api}'),
              onTap: () => setState(() => _type = t),
              borderRadius: BorderRadius.circular(18),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _type == t
                      ? VendorColors.lightOrange
                      : VendorColors.cardBg,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: _type == t
                        ? VendorColors.primaryOrange
                        : VendorColors.border,
                    width: _type == t ? 1.6 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _type == t
                            ? VendorColors.glow
                            : VendorColors.lightOrange,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        t.icon,
                        color: _type == t
                            ? VendorColors.onPrimary
                            : VendorColors.primaryOrange,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.title,
                            style: GoogleFonts.poppins(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            t.hint,
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: VendorColors.secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_type == t)
                      const Icon(
                        Icons.check_circle_rounded,
                        color: VendorColors.primaryOrange,
                      ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  // ------------------------------------------------------------- 2 · basics
  Widget _basicsStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading('Basic details', 'What customers see first.'),
        _label('Event name *'),
        _field(
          _title,
          'e.g. Sunburn Arena Ahmedabad',
          key: 'event-wizard-title',
        ),
        _label('Category *'),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: VendorColors.cardBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: VendorColors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _categories.contains(_category)
                  ? _category
                  : _categories.first,
              isExpanded: true,
              items: [
                for (final c in _categories)
                  DropdownMenuItem(
                    value: c,
                    child: Text(c, style: GoogleFonts.poppins(fontSize: 13)),
                  ),
              ],
              onChanged: (v) => setState(() => _category = v ?? _category),
            ),
          ),
        ),
        _label('One-line summary *'),
        _field(
          _short,
          'e.g. Three nights of live EDM by the riverfront',
          key: 'event-wizard-summary',
        ),
        _label('Full description *'),
        _field(_details, 'Performers, programme, what to expect…', lines: 4),
        _label('Organiser name *'),
        _field(_organizer, 'Shown to customers as the organiser'),
        _label('Poster / cover image *'),
        InkWell(
          onTap: () async {
            final path = await pickVendorPhoto(context, title: 'Event poster');
            if (path != null) setState(() => _photo = path);
          },
          borderRadius: BorderRadius.circular(14),
          child: Container(
            height: (_photo ?? '').isNotEmpty ? 190 : 96,
            width: double.infinity,
            decoration: BoxDecoration(
              color: VendorColors.cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: VendorColors.border),
            ),
            clipBehavior: Clip.antiAlias,
            child: (_photo ?? '').isNotEmpty
                ? LocalPhoto(path: _photo!)
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        LucideIcons.imagePlus,
                        color: VendorColors.primaryOrange,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Add a poster (tall images look best)',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: VendorColors.primaryOrange,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  // ----------------------------------------------------------- 3 · schedule
  Future<DateTime?> _pickDateTime(DateTime initial) async {
    final now = DateTime.now();
    final day = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(now) ? now : initial,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (day == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null) return null;
    return DateTime(day.year, day.month, day.day, time.hour, time.minute);
  }

  String _fmt(DateTime d) {
    const m = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${d.day} ${m[d.month - 1]} ${d.year}, ${_clock(d)}';
  }

  Widget _whenPill(
    String label,
    DateTime value,
    ValueChanged<DateTime> onPicked,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(label),
        InkWell(
          onTap: () async {
            final v = await _pickDateTime(value);
            if (v != null) setState(() => onPicked(v));
          },
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: VendorColors.cardBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: VendorColors.border),
            ),
            child: Row(
              children: [
                const Icon(
                  LucideIcons.calendarClock,
                  size: 16,
                  color: VendorColors.primaryOrange,
                ),
                const SizedBox(width: 8),
                Text(_fmt(value), style: GoogleFonts.poppins(fontSize: 13)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _scheduleStep() {
    if (_type == WizardEventType.single) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _heading('When is it?', 'Times are in India time (IST).'),
          _whenPill('Starts *', _single.start, (v) {
            final length = _single.end.difference(_single.start);
            _single.start = v;
            _single.end = v.add(
              length.isNegative ? const Duration(hours: 3) : length,
            );
          }),
          _whenPill('Ends *', _single.end, (v) => _single.end = v),
        ],
      );
    }
    final tour = _type == WizardEventType.tour;
    final sorted = _scheduleList;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(
          tour ? 'Departures' : 'Dates & sessions',
          tour
              ? 'Add each departure with its return. Customers pick one when booking.'
              : 'Add each day or session. Customers pick one when booking.',
        ),
        for (final s in sorted)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: VendorColors.cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: VendorColors.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${tour ? 'Departs' : 'Starts'}: ${_fmt(s.start)}',
                        style: GoogleFonts.poppins(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${tour ? 'Returns' : 'Ends'}: ${_fmt(s.end)}',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: VendorColors.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: tr('Edit'),
                  icon: const Icon(LucideIcons.pencil, size: 18),
                  onPressed: () => _editSession(s),
                ),
                IconButton(
                  tooltip: tr('Remove'),
                  icon: const Icon(
                    LucideIcons.trash2,
                    size: 18,
                    color: PassColor(0xFFC2343C, 0xFFDF868B),
                  ),
                  onPressed: () => setState(() => _sessions.remove(s)),
                ),
              ],
            ),
          ),
        OutlinedButton.icon(
          key: const Key('event-wizard-add-session'),
          onPressed: () => _editSession(null),
          icon: const Icon(LucideIcons.plus, size: 18),
          label: Text(tour ? 'Add departure' : 'Add date / session'),
        ),
        if (tour) ...[
          const SizedBox(height: 18),
          _label('Destination *'),
          _field(_destination, 'e.g. Saputara hill station'),
          _label('Itinerary *'),
          _field(_itinerary, 'Day 1: … Day 2: …', lines: 4),
          _label('Included *'),
          _field(_included, 'e.g. AC bus, breakfast, guide', lines: 2),
          _label('Not included *'),
          _field(_excluded, 'e.g. Lunch, entry tickets', lines: 2),
        ],
      ],
    );
  }

  Future<void> _editSession(_Session? s) async {
    final base =
        s ??
        (_sessions.isEmpty
            ? _Session(_single.start, _single.end)
            : _Session(
                _scheduleList.last.start.add(const Duration(days: 1)),
                _scheduleList.last.end.add(const Duration(days: 1)),
              ));
    final start = await _pickDateTime(base.start);
    if (start == null || !mounted) return;
    final length = base.end.difference(base.start);
    final end = await _pickDateTime(
      start.add(length.isNegative ? const Duration(hours: 3) : length),
    );
    if (end == null) return;
    setState(() {
      if (s == null) {
        _sessions.add(_Session(start, end));
      } else {
        s.start = start;
        s.end = end;
      }
    });
  }

  // ----------------------------------------------------------- 4 · location
  Widget _locationStep() {
    final tour = _type == WizardEventType.tour;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(
          tour ? 'Starting point' : 'Where is it?',
          'Customers use this to find you.',
        ),
        if (!tour) ...[
          _label('Venue format'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final vt in EventVenueType.values)
                ChoiceChip(
                  label: Text(vt.label),
                  selected: _venueType == vt,
                  selectedColor: VendorColors.lightOrange,
                  onSelected: (_) => setState(() => _venueType = vt),
                ),
            ],
          ),
        ],
        _label(
          tour
              ? 'Pick-up / starting point *'
              : 'Venue name${_venueType.requiresPhysicalAddress ? ' *' : ''}',
        ),
        _field(
          _venue,
          tour ? 'e.g. Paldi bus stand' : 'e.g. GMDC Ground',
          key: 'event-wizard-venue',
        ),
        _label(_needsAddress ? 'Full address *' : 'Full address'),
        _field(_address, 'Street, area, landmark', lines: 2),
        _label('City *'),
        _field(_city, 'e.g. Ahmedabad', key: 'event-wizard-city'),
        _label('Map pin'),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _pickPin,
                icon: Icon(
                  _lat == null
                      ? LucideIcons.mapPinPlus
                      : LucideIcons.mapPinCheck,
                  size: 18,
                ),
                label: Text(
                  _lat == null
                      ? 'Pin the location on the map'
                      : 'Pinned (${_lat!.toStringAsFixed(4)}, ${_lng!.toStringAsFixed(4)})',
                ),
              ),
            ),
            if (_lat != null)
              IconButton(
                tooltip: tr('Remove pin'),
                icon: const Icon(LucideIcons.x, size: 18),
                onPressed: () => setState(() => _lat = _lng = null),
              ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'Customers get a "Map" button that opens directions to this pin.',
            style: GoogleFonts.poppins(
              fontSize: 11.5,
              color: VendorColors.secondaryText,
            ),
          ),
        ),
      ],
    );
  }

  /// Map sheet: starts at the venue found by search (or the city centre);
  /// tap the map to move the pin.
  Future<void> _pickPin() async {
    var start = _lat != null ? LatLng(_lat!, _lng!) : null;
    if (start == null) {
      final query = [
        _venue.text.trim(),
        _city.text.trim(),
      ].where((x) => x.isNotEmpty).join(', ');
      if (query.length >= 3) {
        try {
          final found = await VendorApi.instance.searchPlaces(query);
          if (found.isNotEmpty) {
            final lat = (found.first['lat'] as num?)?.toDouble();
            final lng = (found.first['lng'] as num?)?.toDouble();
            if (lat != null && lng != null) start = LatLng(lat, lng);
          }
        } catch (_) {}
      }
      final centre = cityCentre(_city.text);
      start ??= LatLng(centre?.$1 ?? 23.0225, centre?.$2 ?? 72.5714);
    }
    if (!mounted) return;
    var pin = start;
    final picked = await showModalBottomSheet<LatLng>(
      context: context,
      isScrollControlled: true,
      backgroundColor: VendorColors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.75,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Text(
                  'Tap the map where the event is',
                  style: GoogleFonts.poppins(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Expanded(
                child: PassMap(
                  center: pin,
                  zoom: 15,
                  padding: const EdgeInsets.all(40),
                  markers: [PassMarker(pin, PassMarkerKind.pickup)],
                  onTap: (p) => setSheet(() => pin = p),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(ctx, pin),
                      child: const Text('Use this pin'),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _lat = picked.latitude;
        _lng = picked.longitude;
      });
    }
  }

  // ------------------------------------------------------------ 5 · tickets
  Widget _ticketsStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(
          _type == WizardEventType.tour ? 'Price & seats' : 'Tickets',
          'Each ticket type has its own price and seats. Leave seats empty for no limit.',
        ),
        for (var i = 0; i < _tickets.length; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: VendorColors.cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: VendorColors.border),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _field(
                        _tickets[i].name,
                        'Ticket name, e.g. VIP',
                        key: 'event-wizard-ticket-name-$i',
                      ),
                    ),
                    if (_tickets.length > 1)
                      IconButton(
                        tooltip: tr('Remove'),
                        icon: const Icon(
                          LucideIcons.trash2,
                          size: 18,
                          color: PassColor(0xFFC2343C, 0xFFDF868B),
                        ),
                        onPressed: () =>
                            setState(() => _tickets.removeAt(i).dispose()),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _field(
                        _tickets[i].price,
                        'Price ₹ (0 = free)',
                        number: true,
                        key: 'event-wizard-ticket-price-$i',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _field(
                        _tickets[i].seats,
                        'Seats (empty = no limit)',
                        number: true,
                      ),
                    ),
                  ],
                ),
                if (_type != WizardEventType.single)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: VendorColors.primaryOrange,
                    value: _tickets[i].allDates,
                    onChanged: (v) =>
                        setState(() => _tickets[i].allDates = v ?? false),
                    title: Text(
                      _type == WizardEventType.tour
                          ? 'Pass for all departures'
                          : 'Pass valid for all dates',
                      style: GoogleFonts.poppins(fontSize: 12.5),
                    ),
                  ),
              ],
            ),
          ),
        if (_tickets.length < 10)
          OutlinedButton.icon(
            onPressed: () => setState(() => _tickets.add(_TicketRow())),
            icon: const Icon(LucideIcons.plus, size: 18),
            label: const Text('Add ticket type'),
          ),
        if (_type != WizardEventType.single) ...[
          const SizedBox(height: 8),
          SwitchListTile(
            key: const Key('event-wizard-seats-per-date'),
            contentPadding: EdgeInsets.zero,
            value: _seatsPerDate,
            activeThumbColor: VendorColors.onAction,
            onChanged: (v) => setState(() => _seatsPerDate = v),
            title: Text(
              _type == WizardEventType.tour
                  ? 'Separate seats for each departure'
                  : 'Separate seats for each date',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              _seatsPerDate
                  ? 'Seats above are for each date (e.g. 100 seats = 100 on every day).'
                  : 'Seats above are shared by all dates together.',
              style: GoogleFonts.poppins(
                fontSize: 11.5,
                color: VendorColors.secondaryText,
              ),
            ),
          ),
        ],
        const SizedBox(height: 18),
        _heading(
          'Booking window',
          'Optional. Without it, booking is open until the event starts.',
        ),
        _optionalWhen(
          'Booking opens',
          'Opens now',
          _bookingOpensAt,
          (v) => _bookingOpensAt = v,
          key: 'event-wizard-booking-opens',
        ),
        _optionalWhen(
          'Booking closes (deadline)',
          'Until the event starts',
          _bookingClosesAt,
          (v) => _bookingClosesAt = v,
          key: 'event-wizard-booking-closes',
        ),
      ],
    );
  }

  Widget _optionalWhen(
    String label,
    String emptyText,
    DateTime? value,
    void Function(DateTime?) set, {
    String? key,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(label),
        Row(
          children: [
            Expanded(
              child: InkWell(
                key: key == null ? null : Key(key),
                onTap: () async {
                  final v = await _pickDateTime(
                    value ?? DateTime.now().add(const Duration(days: 1)),
                  );
                  if (v != null) setState(() => set(v));
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: VendorColors.cardBg,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: VendorColors.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        LucideIcons.hourglass,
                        size: 16,
                        color: VendorColors.primaryOrange,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        value == null ? emptyText : _fmt(value),
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          color: value == null
                              ? VendorColors.secondaryText
                              : VendorColors.primaryText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (value != null)
              IconButton(
                tooltip: tr('Clear'),
                icon: const Icon(LucideIcons.x, size: 18),
                onPressed: () => setState(() => set(null)),
              ),
          ],
        ),
      ],
    );
  }

  // -------------------------------------------------------------- 6 · extra
  Widget _extraStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading(
          'Additional information',
          'Customers read this before they book. Tap a suggestion to fill it in.',
        ),
        _label('Important instructions *'),
        _field(
          _instructions,
          'e.g. Gates open 1 hour early. Carry an ID.',
          lines: 2,
          key: 'event-wizard-instructions',
        ),
        _suggest(_instructions, const [
          'Gates open 1 hour early. Carry an ID.',
        ]),
        _label('Age guidance *'),
        _field(_age, 'e.g. 18+ only / All ages', key: 'event-wizard-age'),
        _suggest(_age, const ['All ages', '5+ years', '18+ only']),
        _label('Terms & conditions *'),
        _field(
          _terms,
          'Entry rules, refunds of add-ons, etc.',
          lines: 3,
          key: 'event-wizard-terms',
        ),
        _suggest(_terms, const [
          'Entry only with a valid ticket QR. One scan per ticket.',
        ]),
        _label('Cancellation policy *'),
        _field(
          _cancellation,
          'e.g. Free cancellation until 24 hours before.',
          lines: 2,
          key: 'event-wizard-cancellation',
        ),
        _suggest(_cancellation, const [
          'Customers can cancel until the event starts and get their money back.',
        ]),
        _label('Contact number or email *'),
        _field(
          _contact,
          'For customer questions',
          key: 'event-wizard-contact',
        ),
      ],
    );
  }

  /// One-tap answers under a field.
  Widget _suggest(TextEditingController c, List<String> options) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        for (final o in options)
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => c.text = tr(o)),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: VendorColors.lightOrange,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                o,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: VendorColors.primaryOrange,
                ),
              ),
            ),
          ),
      ],
    ),
  );

  // ------------------------------------------------------------ 7 · preview
  Widget _previewStep() {
    final list = _scheduleList;
    Widget row(String k, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              k,
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: VendorColors.secondaryText,
              ),
            ),
          ),
          Expanded(
            child: Text(
              v,
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _heading('Preview', 'Check everything. Use Back to change anything.'),
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Container(
            height: 180,
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: VendorColors.primaryGradient,
            ),
            child: (_photo ?? '').isNotEmpty
                ? LocalPhoto(path: _photo!)
                : Icon(
                    _type.icon,
                    size: 64,
                    color: Colors.white.withValues(alpha: 0.5),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          _title.text.trim(),
          style: GoogleFonts.poppins(fontSize: 19, fontWeight: FontWeight.w800),
        ),
        Text(
          _short.text.trim(),
          style: GoogleFonts.poppins(
            fontSize: 12.5,
            color: VendorColors.secondaryText,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: VendorColors.cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: VendorColors.border),
          ),
          child: Column(
            children: [
              row('Type', _type.title),
              row('Category', _category),
              row(
                _type == WizardEventType.tour ? 'Departures' : 'When',
                list.map((s) => _fmt(s.start)).join('\n'),
              ),
              if (_type == WizardEventType.tour)
                row('Destination', _destination.text.trim()),
              row(
                _type == WizardEventType.tour ? 'Starts from' : 'Venue',
                [
                  _venue.text.trim(),
                  _city.text.trim(),
                ].where((x) => x.isNotEmpty).join(', '),
              ),
              row(
                'Tickets',
                _tickets
                    .map((t) {
                      final p = double.tryParse(t.price.text.trim()) ?? 0;
                      final seats = t.seats.text.trim();
                      return '${t.name.text.trim()} · ${p == 0 ? 'Free' : '₹${p.toStringAsFixed(p == p.roundToDouble() ? 0 : 2)}'}'
                          '${seats.isEmpty ? '' : ' · $seats seats'}';
                    })
                    .join('\n'),
              ),
              if (_bookingClosesAt != null)
                row('Book before', _fmt(_bookingClosesAt!)),
              if (_bookingOpensAt != null)
                row('Booking opens', _fmt(_bookingOpensAt!)),
              if (_type != WizardEventType.single)
                row(
                  'Seats',
                  _seatsPerDate
                      ? 'Separate for each date'
                      : 'Shared by all dates',
                ),
              row('Payment', 'Online by Paytm / UPI'),
              if (_lat != null) row('Map pin', 'Added'),
              if (_organizer.text.trim().isNotEmpty)
                row('Organiser', _organizer.text.trim()),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: VendorColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            'When you publish, the event appears in the Passwala app with these '
            'dates and tickets. Changing dates or seats later never cancels '
            'tickets already sold.',
            style: GoogleFonts.poppins(
              fontSize: 11.5,
              color: VendorColors.secondaryText,
            ),
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------- helpers
  Widget _heading(String title, String hint) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: FormSectionHeader(title: '${_step + 1}. ${tr(title)}', subtitle: hint),
  );

  Widget _label(String t) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 6),
    child: Text(
      t,
      style: GoogleFonts.poppins(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: VendorColors.primaryText,
      ),
    ),
  );

  Widget _field(
    TextEditingController c,
    String hint, {
    int lines = 1,
    bool number = false,
    String? key,
  }) {
    return TextField(
      key: key == null ? null : Key(key),
      controller: c,
      maxLines: lines,
      keyboardType: number
          ? const TextInputType.numberWithOptions(decimal: true)
          : (lines > 1 ? TextInputType.multiline : TextInputType.text),
      style: GoogleFonts.poppins(fontSize: 13),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.poppins(
          fontSize: 12.5,
          color: VendorColors.tertiaryText,
        ),
        filled: true,
        fillColor: VendorColors.cardBg,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: VendorColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: VendorColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(
            color: VendorColors.primaryOrange,
            width: 1.4,
          ),
        ),
      ),
    );
  }
}
