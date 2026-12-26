import 'models/vendor_service_draft.dart';
import 'models/vendor_service_schedule.dart';

/// In-memory state store for Home & Local Service provider service drafts.
/// Starts with an empty collection according to the honest data policy.
class VendorServiceStore {
  // Singleton pattern for session-wide state retention
  static final VendorServiceStore instance = VendorServiceStore._internal();

  VendorServiceStore._internal() {
    _services = []; // Strictly empty: no fabricated mock services
    _weeklySchedule = List.from(ServiceDaySchedule.defaultWeek());
    _availabilityPreferences = const VendorServiceAvailabilityPreferences();
  }

  late List<VendorServiceDraft> _services;
  late List<ServiceDaySchedule> _weeklySchedule;
  late VendorServiceAvailabilityPreferences _availabilityPreferences;

  List<VendorServiceDraft> get services => List.unmodifiable(_services);
  List<ServiceDaySchedule> get weeklySchedule =>
      List.unmodifiable(_weeklySchedule);
  VendorServiceAvailabilityPreferences get availabilityPreferences =>
      _availabilityPreferences;

  // Honest metrics derived strictly from actual local draft records (starts at 0)
  int get totalCount => _services.length;
  int get activeCount => _services.where((s) => s.isActiveDraft).length;
  int get inactiveCount => _services.where((s) => !s.isActiveDraft).length;
  int get categoriesCount =>
      _services.map((s) => s.categoryName.trim().toLowerCase()).toSet().length;

  static const List<String> defaultServiceCategories = [
    'Plumbing Services',
    'Electrician & Wiring',
    'Cleaning Services',
    'AC Repair & Service',
    'Painting & Polishing',
    'Carpentry & Woodwork',
    'Home Appliance Repair',
    'Pest Control',
    'Salon & Personal Care',
    'Other Local Services',
  ];

  VendorServiceDraft? findServiceById(String id) {
    final matches = _services.where((s) => s.id == id);
    return matches.isNotEmpty ? matches.first : null;
  }

  void addService(VendorServiceDraft service) {
    _services.add(service);
  }

  void updateService(VendorServiceDraft updated) {
    final index = _services.indexWhere((s) => s.id == updated.id);
    if (index != -1) {
      _services[index] = updated;
    }
  }

  void deleteService(String id) {
    _services.removeWhere((s) => s.id == id);
  }

  void updateServicePricing(
    String id, {
    required ServicePricingType pricingType,
    double? priceAmount,
    String? pricingNotes,
    int? minimumDurationHours,
  }) {
    final index = _services.indexWhere((s) => s.id == id);
    if (index != -1) {
      final s = _services[index];
      _services[index] = s.copyWith(
        pricingType: pricingType,
        priceAmount: priceAmount,
        setPriceNull: priceAmount == null,
        pricingNotes: pricingNotes,
        minimumDurationHours: minimumDurationHours,
        updatedAt: DateTime.now(),
      );
    }
  }

  /// True once the vendor saved their own hours (or they came from the
  /// server). Until then the default week is not sent to customers.
  bool scheduleSet = false;

  void updateSchedule(
    List<ServiceDaySchedule> newSchedule,
    VendorServiceAvailabilityPreferences newPrefs,
  ) {
    _weeklySchedule = List.from(newSchedule);
    _availabilityPreferences = newPrefs;
    scheduleSet = true;
  }

  /// Hours from the server ({"mon": ["09:00", "18:00"], ...}).
  void scheduleFromServer(Map hours) {
    const keys = {
      'Monday': 'mon',
      'Tuesday': 'tue',
      'Wednesday': 'wed',
      'Thursday': 'thu',
      'Friday': 'fri',
      'Saturday': 'sat',
      'Sunday': 'sun',
    };
    String ampm(String hhmm) {
      final p = hhmm.split(':');
      var h = int.tryParse(p[0]) ?? 9;
      final m = p.length > 1 ? p[1] : '00';
      final pm = h >= 12;
      h = h % 12 == 0 ? 12 : h % 12;
      return '${h.toString().padLeft(2, '0')}:$m ${pm ? 'PM' : 'AM'}';
    }

    _weeklySchedule = [
      for (final d in ServiceDaySchedule.defaultWeek())
        hours[keys[d.dayName]] is List
            ? d.copyWith(
                isOpen: true,
                openingTime: ampm('${(hours[keys[d.dayName]] as List)[0]}'),
                closingTime: ampm('${(hours[keys[d.dayName]] as List)[1]}'),
              )
            : d.copyWith(isOpen: false),
    ];
    scheduleSet = true;
  }

  /// The week as the server wants it, or null when not set by the vendor.
  Map<String, List<String>>? workingHoursForServer() {
    if (!scheduleSet) return null;
    const keys = {
      'Monday': 'mon',
      'Tuesday': 'tue',
      'Wednesday': 'wed',
      'Thursday': 'thu',
      'Friday': 'fri',
      'Saturday': 'sat',
      'Sunday': 'sun',
    };
    String h24(String t) {
      final m = RegExp(r'(\d{1,2}):(\d{2})\s*([AaPp][Mm])?').firstMatch(t);
      if (m == null) return '09:00';
      var h = int.parse(m.group(1)!);
      final ap = m.group(3)?.toUpperCase();
      if (ap == 'PM' && h < 12) h += 12;
      if (ap == 'AM' && h == 12) h = 0;
      return '${h.toString().padLeft(2, '0')}:${m.group(2)}';
    }

    final out = <String, List<String>>{};
    for (final d in _weeklySchedule) {
      final key = keys[d.dayName];
      if (key == null || !d.isOpen) continue;
      out[key] = [h24(d.openingTime), h24(d.closingTime)];
    }
    return out;
  }

  /// Replaces everything with the list from the server.
  void replaceAll(List<VendorServiceDraft> items) {
    _services = List.of(items);
  }

  /// Adds or replaces one item (matched by id).
  void upsert(VendorServiceDraft item) {
    final i = _services.indexWhere((x) => x.id == item.id);
    if (i == -1) {
      _services.insert(0, item);
    } else {
      _services[i] = item;
    }
  }
}
