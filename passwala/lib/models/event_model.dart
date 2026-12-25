import 'package:flutter/material.dart';
import '../constants/feature_flags.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Event category definition for Passwala Events & Shows
class EventCategoryItem {
  final String title;
  final String description;
  final IconData icon;

  const EventCategoryItem({
    required this.title,
    required this.description,
    required this.icon,
  });

  static const List<EventCategoryItem> categories = [
    EventCategoryItem(
      title: 'Music',
      description:
          'Live concerts, acoustic gigs, classical recitals, and music festivals.',
      icon: LucideIcons.music,
    ),
    EventCategoryItem(
      title: 'Food',
      description:
          'Food truck fests, gourmet tasting, baking popups, and street food carnivals.',
      icon: Icons.restaurant_rounded,
    ),
    EventCategoryItem(
      title: 'Sports',
      description:
          'Local marathons, cricket tournaments, football leagues, and fitness meets.',
      icon: Icons.sports_soccer_rounded,
    ),
    EventCategoryItem(
      title: 'Education',
      description:
          'Seminars, academic expos, career guidance, and student conferences.',
      icon: LucideIcons.graduationCap,
    ),
    EventCategoryItem(
      title: 'Business',
      description:
          'Startup pitch days, networking meetups, trade expos, and summits.',
      icon: Icons.business_center_rounded,
    ),
    EventCategoryItem(
      title: 'Cultural',
      description:
          'Art exhibitions, theatrical plays, folk heritage shows, and dance recitals.',
      icon: Icons.palette_rounded,
    ),
    EventCategoryItem(
      title: 'Family',
      description:
          'Kids carnivals, magic shows, family fun fairs, and weekend entertainment.',
      icon: Icons.family_restroom_rounded,
    ),
    EventCategoryItem(
      title: 'Entertainment',
      description: FeatureFlags.showMovies
          ? 'Standup comedy, open mics, movie trivia nights, and magic performances.'
          : 'Standup comedy, open mics, trivia nights, and magic performances.',
      icon: LucideIcons.drama,
    ),
    EventCategoryItem(
      title: 'Workshops',
      description:
          'Pottery classes, coding bootcamps, photography walks, and creative skills.',
      icon: LucideIcons.hammer,
    ),
    EventCategoryItem(
      title: 'Community',
      description:
          'Society gatherings, charity fundraisers, book clubs, and eco drives.',
      icon: LucideIcons.users,
    ),
  ];

  static EventCategoryItem findByTitle(String title) {
    return categories.firstWhere(
      (c) => c.title.toLowerCase() == title.toLowerCase(),
      orElse: () => categories[0],
    );
  }
}

/// The three event formats Passwala supports (app_events.event_type).
enum EventType { single, multiDay, tour }

extension EventTypeX on EventType {
  static EventType parse(Object? v) => switch (v?.toString()) {
    'multi_day' => EventType.multiDay,
    'tour' => EventType.tour,
    _ => EventType.single,
  };

  String get apiValue => switch (this) {
    EventType.single => 'single',
    EventType.multiDay => 'multi_day',
    EventType.tour => 'tour',
  };

  String get label => switch (this) {
    EventType.single => 'Single event',
    EventType.multiDay => 'Multi-day',
    EventType.tour => 'Tour',
  };

  IconData get icon => switch (this) {
    EventType.single => LucideIcons.calendarDays,
    EventType.multiDay => LucideIcons.calendarRange,
    EventType.tour => LucideIcons.mapPinned,
  };
}

/// Where an event is in time, from its real dates only.
enum EventPhase { upcoming, ongoing, past }

/// Event Data Model
class EventModel {
  final String? id;
  final String title;
  final String category;
  final String description;
  final String? coverImageUrl;
  final String? venue;
  final String? city;
  /// Ticket types (price + seats). Empty = single price event.
  final List<EventTicketOption> tickets;
  /// Dates for multi-day or tour events. Empty = one date (startDateTime).
  final List<EventDateOption> dates;
  final DateTime? startDateTime;
  final DateTime? endDateTime;
  final String? organizerName;
  final String? organizerContact;
  final double? price; // null if not specified, 0.0 for free
  final String currency;
  final bool isFree;
  final int? availableSeats;
  final List<String> tags;
  final bool isFavourite;
  final EventType eventType;

  /// Every date of the event, past ones included (details page only).
  final List<EventDateOption> allDates;
  final DateTime? createdAt;

  /// Tickets booked in the last 30 days (only on /events/trending).
  final int? recentTickets;

  /// 'draft' | 'published' | 'cancelled' (customers only see published,
  /// except a cancelled one inside their own booking).
  final String status;
  final DateTime? bookingOpensAt;
  final DateTime? bookingClosesAt;
  final String? terms;
  final String? cancellationPolicy;
  final String? instructions;
  final String? ageGuidance;
  final String? venueAddress;
  final double? latitude;
  final double? longitude;
  final bool isFeatured;
  // Tours
  final String? startLocation;
  final String? destination;
  final DateTime? returnsAt;
  final String? itinerary;
  final String? inclusions;
  final String? exclusions;

  const EventModel({
    this.status = 'published',
    this.bookingOpensAt,
    this.bookingClosesAt,
    this.terms,
    this.cancellationPolicy,
    this.instructions,
    this.ageGuidance,
    this.venueAddress,
    this.latitude,
    this.longitude,
    this.isFeatured = false,
    this.startLocation,
    this.destination,
    this.returnsAt,
    this.itinerary,
    this.inclusions,
    this.exclusions,
    this.eventType = EventType.single,
    this.allDates = const [],
    this.createdAt,
    this.recentTickets,
    this.id,
    required this.title,
    required this.category,
    required this.description,
    this.coverImageUrl,
    this.venue,
    this.city,
    this.startDateTime,
    this.endDateTime,
    this.organizerName,
    this.organizerContact,
    this.price,
    this.currency = '₹',
    this.isFree = false,
    this.availableSeats,
    this.tags = const [],
    this.isFavourite = false,
    this.tickets = const [],
    this.dates = const [],
  });

  /// From GET /api/app/events.
  factory EventModel.fromServer(Map<String, dynamic> e) {
    final price = double.tryParse(e['price']?.toString() ?? '') ?? 0;
    final category = e['category'] as Map<String, dynamic>?;
    return EventModel(
      id: e['id']?.toString(),
      title: e['title']?.toString() ?? '',
      category: category?['name']?.toString() ?? 'Event',
      description: e['description']?.toString() ?? '',
      coverImageUrl: e['cover_image_url']?.toString(),
      venue: e['venue']?.toString(),
      city: e['city']?.toString(),
      startDateTime: DateTime.tryParse(
        e['starts_at']?.toString() ?? '',
      )?.toLocal(),
      endDateTime: DateTime.tryParse(e['ends_at']?.toString() ?? '')?.toLocal(),
      organizerName: e['organizer_name']?.toString(),
      organizerContact: e['organizer_contact']?.toString(),
      price: price,
      currency: '₹',
      isFree: price == 0,
      availableSeats: e['available_seats'] as int?,
      tags: (e['tags'] as List? ?? []).map((t) => t.toString()).toList(),
      tickets: (e['tickets'] as List? ?? []).whereType<Map>().map((t) => EventTicketOption.fromServer(Map<String, dynamic>.from(t))).toList(),
      dates: (e['dates'] as List? ?? []).whereType<Map>().map((d) => EventDateOption.fromServer(Map<String, dynamic>.from(d))).toList(),
      allDates: (e['all_dates'] as List? ?? []).whereType<Map>().map((d) => EventDateOption.fromServer(Map<String, dynamic>.from(d))).toList(),
      eventType: EventTypeX.parse(e['event_type']),
      createdAt: DateTime.tryParse(e['created_at']?.toString() ?? '')?.toLocal(),
      recentTickets: (e['recent_tickets'] as num?)?.toInt(),
      status: e['status']?.toString() ?? 'published',
      bookingOpensAt: _time(e['booking_opens_at']),
      bookingClosesAt: _time(e['booking_closes_at']),
      terms: _str(e['terms']),
      cancellationPolicy: _str(e['cancellation_policy']),
      instructions: _str(e['instructions']),
      ageGuidance: _str(e['age_guidance']),
      venueAddress: _str(e['venue_address']),
      latitude: (e['latitude'] as num?)?.toDouble(),
      longitude: (e['longitude'] as num?)?.toDouble(),
      isFeatured: e['is_featured'] == true,
      startLocation: _str(e['start_location']),
      destination: _str(e['destination']),
      returnsAt: _time(e['returns_at']),
      itinerary: _str(e['itinerary']),
      inclusions: _str(e['inclusions']),
      exclusions: _str(e['exclusions']),
    );
  }

  static DateTime? _time(Object? v) =>
      DateTime.tryParse(v?.toString() ?? '')?.toLocal();
  static String? _str(Object? v) {
    final s = v?.toString().trim() ?? '';
    return s.isEmpty ? null : s;
  }

  bool get isCancelled => status == 'cancelled';

  /// Booking has a start time that has not come yet.
  bool get bookingNotOpenYet =>
      bookingOpensAt != null && bookingOpensAt!.isAfter(DateTime.now());

  /// The organiser's booking deadline has passed.
  bool get bookingDeadlinePassed =>
      bookingClosesAt != null && !bookingClosesAt!.isAfter(DateTime.now());

  /// Upcoming, ongoing (started, not yet ended) or past — from real dates.
  EventPhase get phase {
    final now = DateTime.now();
    final start = startDateTime;
    final end = endDateTime ?? start;
    if (end != null && end.isBefore(now)) return EventPhase.past;
    if (start != null && start.isBefore(now)) return EventPhase.ongoing;
    return EventPhase.upcoming;
  }

  bool get isPast => phase == EventPhase.past;

  /// Every seat taken: the event's own count, or every ticket type.
  bool get soldOut =>
      availableSeats == 0 ||
      (tickets.isNotEmpty && _bookableTickets.every((t) => t.soldOut));

  /// Tickets that can still be bought: passes, shared tickets, and those of
  /// dates that are still ahead (when the dates are known).
  Iterable<EventTicketOption> get _bookableTickets {
    if (dates.isEmpty && allDates.isEmpty) return tickets;
    final open = dates.map((d) => d.id).toSet();
    final bookable = tickets.where(
      (t) => t.allDates || t.eventDateId == null || open.contains(t.eventDateId),
    );
    return bookable.isEmpty ? tickets : bookable;
  }

  /// Can a customer book right now? Past events never; an ongoing event only
  /// when it still has a later date (multi-day / tour).
  bool get canBook {
    if (isCancelled || status == 'draft') return false;
    if (soldOut || phase == EventPhase.past) return false;
    if (bookingNotOpenYet || bookingDeadlinePassed) return false;
    if (phase == EventPhase.ongoing) return dates.isNotEmpty;
    return true;
  }

  /// "Booking open", "Sold out", "Booking closed", "Ongoing", "Completed",
  /// "Cancelled", "Booking opens 12 Jan".
  String get statusLabel {
    if (isCancelled) return 'Cancelled';
    if (phase == EventPhase.past) return 'Completed';
    if (soldOut) return 'Sold out';
    if (bookingNotOpenYet) {
      const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      return 'Booking opens ${bookingOpensAt!.day} ${m[bookingOpensAt!.month - 1]}';
    }
    if (bookingDeadlinePassed) return 'Booking closed';
    if (phase == EventPhase.ongoing) {
      return dates.isNotEmpty ? 'Ongoing · Booking open' : 'Ongoing';
    }
    return 'Booking open';
  }

  /// The main booking action for this kind of event.
  String get bookingCta {
    if (isCancelled) return 'Event cancelled';
    if (phase == EventPhase.past) return 'Event completed';
    if (soldOut) return 'Sold out';
    if (bookingNotOpenYet) return statusLabel;
    if (!canBook) return 'Booking closed';
    return switch (eventType) {
      EventType.tour => dates.length > 1 ? 'Choose departure' : 'Book tour',
      EventType.multiDay => dates.length > 1 ? 'Select date' : 'Book tickets',
      EventType.single => 'Book tickets',
    };
  }

  /// "From ₹299" when ticket types have different prices.
  String get fromPriceDisplay {
    if (tickets.isEmpty) return priceDisplay;
    final cheapest = tickets.map((t) => t.price).reduce((a, b) => a < b ? a : b);
    if (cheapest == 0) return 'Free Entry';
    final same = tickets.every((t) => t.price == cheapest);
    final p = cheapest.toStringAsFixed(cheapest.truncateToDouble() == cheapest ? 0 : 2);
    return same ? '$currency$p' : 'From $currency$p';
  }

  String get priceDisplay {
    if (isFree || (price != null && price == 0)) {
      return 'Free Entry';
    }
    if (price != null) {
      return '$currency${price!.toStringAsFixed(price!.truncateToDouble() == price ? 0 : 2)}';
    }
    return 'Pricing to be announced';
  }

  EventModel copyWith({
    String? id,
    String? title,
    String? category,
    String? description,
    String? coverImageUrl,
    String? venue,
    String? city,
    DateTime? startDateTime,
    DateTime? endDateTime,
    String? organizerName,
    String? organizerContact,
    double? price,
    String? currency,
    bool? isFree,
    int? availableSeats,
    List<String>? tags,
    bool? isFavourite,
    List<EventTicketOption>? tickets,
    List<EventDateOption>? dates,
  }) {
    return EventModel(
      id: id ?? this.id,
      title: title ?? this.title,
      category: category ?? this.category,
      description: description ?? this.description,
      coverImageUrl: coverImageUrl ?? this.coverImageUrl,
      venue: venue ?? this.venue,
      city: city ?? this.city,
      startDateTime: startDateTime ?? this.startDateTime,
      endDateTime: endDateTime ?? this.endDateTime,
      organizerName: organizerName ?? this.organizerName,
      organizerContact: organizerContact ?? this.organizerContact,
      price: price ?? this.price,
      currency: currency ?? this.currency,
      isFree: isFree ?? this.isFree,
      availableSeats: availableSeats ?? this.availableSeats,
      tags: tags ?? this.tags,
      isFavourite: isFavourite ?? this.isFavourite,
      tickets: tickets ?? this.tickets,
      dates: dates ?? this.dates,
      eventType: eventType,
      allDates: allDates,
      createdAt: createdAt,
      recentTickets: recentTickets,
      status: status,
      bookingOpensAt: bookingOpensAt,
      bookingClosesAt: bookingClosesAt,
      terms: terms,
      cancellationPolicy: cancellationPolicy,
      instructions: instructions,
      ageGuidance: ageGuidance,
      venueAddress: venueAddress,
      latitude: latitude,
      longitude: longitude,
      isFeatured: isFeatured,
      startLocation: startLocation,
      destination: destination,
      returnsAt: returnsAt,
      itinerary: itinerary,
      inclusions: inclusions,
      exclusions: exclusions,
    );
  }
}

/// Sorts events so the ones in [city] come first. Nothing is removed: an
/// event in another city is still listed (after the local ones).
List<EventModel> eventsCityFirst(List<EventModel> events, String? city) {
  final mine = (city ?? '').trim().toLowerCase();
  bool local(EventModel e) =>
      mine.isNotEmpty && (e.city ?? '').trim().toLowerCase() == mine;
  final sorted = List<EventModel>.from(events);
  sorted.sort((a, b) => (local(a) ? 0 : 1).compareTo(local(b) ? 0 : 1));
  return sorted;
}

/// One ticket type of an event: its own price and seats left.
class EventTicketOption {
  final String id;
  final String name;
  final double price;
  final int? availableSeats; // null = unlimited

  /// The date this ticket's seats belong to (null = shared by all dates).
  final String? eventDateId;

  /// A pass valid for every date of the event (no date to choose).
  final bool allDates;

  const EventTicketOption({
    required this.id,
    required this.name,
    required this.price,
    this.availableSeats,
    this.eventDateId,
    this.allDates = false,
  });

  bool get soldOut => availableSeats == 0;

  /// Can be bought for the date [dateId] (or with no date chosen).
  bool availableFor(String? dateId) =>
      allDates || eventDateId == null || eventDateId == dateId;

  factory EventTicketOption.fromServer(Map<String, dynamic> t) {
    return EventTicketOption(
      id: t['id'].toString(),
      name: t['name']?.toString() ?? 'Ticket',
      price: double.tryParse(t['price']?.toString() ?? '') ?? 0,
      availableSeats: t['available_seats'] as int?,
      eventDateId: t['event_date_id']?.toString(),
      allDates: t['valid_for'] == 'all',
    );
  }
}

/// One date of a multi-day or tour event.
class EventDateOption {
  final String id;
  final DateTime startsAt;
  final DateTime? endsAt;
  final String? venue;
  final String? city;

  const EventDateOption({
    required this.id,
    required this.startsAt,
    this.endsAt,
    this.venue,
    this.city,
  });

  bool get isPast => startsAt.isBefore(DateTime.now());

  factory EventDateOption.fromServer(Map<String, dynamic> d) {
    return EventDateOption(
      id: d['id'].toString(),
      startsAt:
          DateTime.tryParse(d['starts_at']?.toString() ?? '')?.toLocal() ??
          DateTime.now(),
      endsAt: DateTime.tryParse(d['ends_at']?.toString() ?? '')?.toLocal(),
      venue: d['venue']?.toString(),
      city: d['city']?.toString(),
    );
  }
}
