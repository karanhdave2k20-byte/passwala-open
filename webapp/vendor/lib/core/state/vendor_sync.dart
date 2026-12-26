import 'dart:async';
import 'package:flutter/material.dart';
import '../services/notifier.dart';
import '../services/order_alerts.dart';
import '../../features/communications/data/models/vendor_notification.dart';
import '../../features/communications/data/vendor_communication_store.dart';

import '../../features/appointments/data/models/vendor_appointment_draft.dart';
import '../../features/appointments/data/vendor_appointment_store.dart';
import '../../features/attendees/data/models/vendor_attendee.dart';
import '../../features/attendees/data/vendor_attendee_store.dart';
import '../../features/account/data/vendor_account_store.dart';
import '../../features/finance/data/models/vendor_transaction.dart';
import '../../features/finance/data/vendor_finance_store.dart';
import '../../features/settings/data/vendor_settings_store.dart';
import '../../features/team/data/vendor_team_store.dart';
import '../../features/events/data/models/vendor_event_date.dart';
import '../../features/events/data/models/vendor_event_draft.dart';
import '../../features/events/data/vendor_event_store.dart';
import '../../features/tours/data/vendor_tour_store.dart';
import '../../features/orders/data/models/vendor_order.dart';
import '../../features/orders/data/vendor_order_store.dart';
import '../../features/product_catalog/data/models/vendor_product_draft.dart';
import '../../features/product_catalog/data/vendor_catalog_store.dart';
import '../../features/services/data/models/vendor_service_draft.dart';
import '../../features/services/data/vendor_service_store.dart';
import '../../features/ticket_orders/data/models/vendor_ticket_order.dart';
import '../../features/ticket_orders/data/vendor_ticket_order_store.dart';
import '../api/saved_replies.dart';
import '../api/vendor_api.dart';

/// Keeps the app's lists in step with the server. What a vendor saves here
/// goes into the same tables the Passwala customer app reads.
class VendorSync extends ChangeNotifier {
  VendorSync._() {
    _api.addListener(_onSessionChanged);
    SavedReplies.fresh.addListener(_onFresh);
  }
  static final VendorSync instance = VendorSync._();

  final _api = VendorApi.instance;

  Timer? _soon;

  /// The server woke up after saved lists were shown: load the real ones.
  void _onFresh() {
    _soon?.cancel();
    _soon = Timer(const Duration(milliseconds: 300), () {
      loading ? _onFresh() : loadAll();
    });
  }

  bool _wasLoggedIn = false;

  /// Any way the session ends (logout, account delete on the web, token
  /// expired) clears this vendor's data, so the next account starts empty.
  void _onSessionChanged() {
    final loggedIn = _api.isLoggedIn;
    if (_wasLoggedIn && !loggedIn) reset();
    if (loggedIn && !_wasLoggedIn) _startWatching();
    if (!loggedIn) _stopWatching();
    _wasLoggedIn = loggedIn;
    final p = _api.profile;
    if (loggedIn && p != null) _noteApproval(p).ignore();
  }

  Future<void>? _noting;

  /// Approved while the app is open: the phone rings and the bell keeps it.
  Future<void> _noteApproval(VendorProfile p) async {
    await _noting; // one after the other, so it never rings twice
    final work = OrderAlerts.noteApproval(p).then((rang) {
      if (!rang) return;
      VendorCommunicationStore.instance.addNotification(
        VendorNotificationItem(
          id: 'approved-${p.id}',
          category: NotificationCategory.account,
          title: OrderAlerts.approvedTitle,
          body: p.isRider
              ? OrderAlerts.approvedRiderBody
              : OrderAlerts.approvedBody,
          timestamp: DateTime.now(),
        ),
      );
    });
    _noting = work.catchError((_) {});
    await _noting;
  }

  // ------------------------------------------------- new order alerts
  Timer? _watch;

  /// Checks for new orders / bookings / ticket sales every 30 seconds and
  /// raises a phone notification for each new one.
  void _startWatching() {
    _watch?.cancel();
    _watch = Timer.periodic(const Duration(seconds: 30), (_) => _checkNew());
    Notifier.instance.requestPermission();
  }

  void _stopWatching() {
    _watch?.cancel();
    _watch = null;
  }

  Future<void> _checkNew() async {
    if (!_api.isLoggedIn || loading) return;
    try {
      final rows = await _api.orders();
      _applyOrders(rows);
      notifyListeners();
      _loadStats().then((_) => notifyListeners()).ignore();
    } catch (_) {}
  }

  /// Rings for rows not told before, also those that came while the app was
  /// closed. The first load of an account only remembers them.
  Future<void> _announceNew(List<Map<String, dynamic>> rows) async {
    final vendorId = _api.profile?.id;
    if (vendorId == null) return;
    final alerts = await OrderAlerts.takeNew(vendorId, rows);
    final store = VendorCommunicationStore.instance;
    for (final a in alerts) {
      if (!OrderAlerts.allowed(store.settings, a.row)) continue;
      Notifier.instance.show(a.title, a.body, id: a.id);
      store.addNotification(
        VendorNotificationItem(
          id: 'N-${a.row['id']}',
          category: switch (a.row['kind']) {
            'service' => NotificationCategory.appointments,
            'event' => NotificationCategory.events,
            _ => NotificationCategory.orders,
          },
          title: a.title,
          body: a.body,
          timestamp: DateTime.now(),
        ),
      );
    }
  }

  /// The vendor's shop (the first one), as the server sends it.
  Map<String, dynamic>? shop;

  /// Numbers for the dashboard header.
  Map<String, dynamic> stats = const {};

  bool loading = false;
  String? lastError;
  DateTime? lastLoaded;

  final Map<String, List<Map<String, dynamic>>> _categories = {};

  bool get hasShop => shop != null;
  String? get shopId => shop?['id'] as String?;
  String get shopCity => '${shop?['city'] ?? ''}';

  /// Clears every piece of this vendor's data (logout, account delete).
  void reset() {
    shop = null;
    stats = const {};
    lastLoaded = null;
    lastError = null;
    _categories.clear();
    serviceCities.clear();
    VendorCatalogStore.instance.replaceAll(const []);
    VendorServiceStore.instance.replaceAll(const []);
    VendorEventStore.instance.clear();
    VendorTourStore.instance.clear();
    VendorOrderStore.instance.replaceAll(const []);
    VendorAppointmentStore.instance.replaceAll(const []);
    VendorTicketOrderStore.instance.clear();
    VendorAttendeeStore.instance.clear();
    VendorFinanceStore.instance.clear();
    VendorCommunicationStore.instance.clear();
    _stopWatching();
    VendorSettingsStore.instance.clear();
    VendorTeamStore.instance.clear();
    VendorAccountStore.instance.clear();
    notifyListeners();
  }

  /// Loads shop, products, services, events, orders and numbers.
  /// Parts that fail keep their old data; the first problem is kept in
  /// [lastError].
  Future<void> loadAll() async {
    if (!_api.isLoggedIn || loading) return;
    if (_watch == null) _startWatching();
    loading = true;
    lastError = null;
    // Not at once: pages start this load while they are being built.
    scheduleMicrotask(notifyListeners);
    String? firstError;
    Future<void> part(Future<void> Function() f) async {
      try {
        await f();
      } on VendorApiException catch (e) {
        firstError ??= e.message;
      } catch (e) {
        firstError ??= 'Could not load your data. Pull down to try again.';
      }
    }

    await Future.wait([
      part(_loadShop).then((_) => part(_loadProducts)),
      part(_loadServices),
      part(_loadEvents),
      part(_loadOrders),
      part(_loadStats),
      part(_loadWallet),
    ]);
    loading = false;
    lastError = firstError;
    lastLoaded = DateTime.now();
    notifyListeners();
  }

  Future<void> _loadShop() async {
    final shops = await _api.shops();
    final active = shops.where((s) => s['is_active'] != false).toList();
    shop = active.isNotEmpty
        ? active.first
        : (shops.isNotEmpty ? shops.first : null);
  }

  Future<void> _loadProducts() async {
    final id = shopId;
    if (id == null) {
      VendorCatalogStore.instance.replaceAll(const []);
      return;
    }
    final rows = await _api.shopProducts(id);
    VendorCatalogStore.instance.replaceAll(
      rows.map(_productFromServer).toList(),
    );
  }

  Future<void> _loadServices() async {
    final rows = await _api.services();
    VendorServiceStore.instance.replaceAll(
      rows
          .where((r) => r['is_active'] != false)
          .map(_serviceFromServer)
          .toList(),
    );
  }

  Future<void> _loadEvents() async {
    final rows = await _api.events();
    VendorEventStore.instance.replaceAll(rows.map(_eventFromServer).toList());
  }

  Future<void> _loadOrders() async {
    final rows = await _api.orders();
    _applyOrders(rows);
  }

  /// Earnings: sales credited to this business and its withdrawals.
  Future<void> _loadWallet() async {
    final w = await _api.wallet();
    final items = <VendorTransaction>[];
    List<Map<String, dynamic>> rows(dynamic v) => v is List
        ? v.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList()
        : const [];

    for (final t in rows(w['transactions'])) {
      if (t['type'] != 'sale') continue; // withdrawals come from 'payouts'
      final booking = t['booking'] as Map?;
      items.add(
        VendorTransaction(
          id: '${t['id']}',
          referenceId: '${booking?['reference'] ?? t['id']}',
          type: switch (booking?['kind']) {
            'event' => TransactionType.eventTicketEarnings,
            'service' => TransactionType.serviceEarnings,
            _ => TransactionType.orderEarnings,
          },
          status: TransactionStatus.completed,
          amount: _num(t['amount']) ?? 0,
          timestamp: (_date(t['created_at']) ?? DateTime.now()).toLocal(),
          relatedReference: booking?['reference']?.toString(),
        ),
      );
    }
    for (final p in rows(w['payouts'])) {
      items.add(
        VendorTransaction(
          id: '${p['id']}',
          referenceId: '${p['reference']}',
          type: TransactionType.payout,
          status: switch (p['status']) {
            'paid' => TransactionStatus.completed,
            'rejected' => TransactionStatus.failed,
            _ => TransactionStatus.processing,
          },
          amount: _num(p['amount']) ?? 0,
          timestamp: (_date(p['created_at']) ?? DateTime.now()).toLocal(),
          notes: [
            'To ${p['upi_id']}',
            if (p['utr'] != null) 'UTR ${p['utr']}',
            if (p['note'] != null) '${p['note']}',
          ].join(' · '),
        ),
      );
    }
    items.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    VendorFinanceStore.instance.replaceAll(
      items,
      balance: _num(w['balance']) ?? 0,
      min: _num(w['minPayout']),
    );
  }

  /// Reloads earnings only (after a withdrawal request).
  Future<void> reloadWallet() async {
    try {
      await _loadWallet();
    } catch (_) {}
    notifyListeners();
  }

  /// Asks to withdraw to a UPI ID; throws [VendorApiException] with the reason.
  Future<void> requestPayout(double amount, String upiId) async {
    await _api.requestPayout(amount, upiId);
    await reloadWallet();
  }

  Future<void> _loadStats() async {
    stats = await _api.dashboard();
  }

  void _applyOrders(List<Map<String, dynamic>> rows) {
    _announceNew(rows).ignore();
    final shopOrders = <VendorOrder>[];
    final appointments = <VendorAppointmentDraft>[];
    final tickets = <VendorTicketOrder>[];
    final attendees = <VendorAttendee>[];
    for (final r in rows) {
      switch (r['kind']) {
        case 'service':
          appointments.add(_appointmentFromServer(r));
          break;
        case 'event':
          tickets.add(_ticketFromServer(r));
          attendees.add(_attendeeFromServer(r));
          break;
        default:
          shopOrders.add(_orderFromServer(r));
      }
    }
    VendorOrderStore.instance.replaceAll(shopOrders);
    VendorAppointmentStore.instance.replaceAll(appointments);
    VendorTicketOrderStore.instance.replaceAll(tickets);
    VendorAttendeeStore.instance.replaceAll(attendees);
  }

  // ------------------------------------------------------------ categories
  /// Passwala's categories of one kind ("shop" | "service" | "event").
  Future<List<Map<String, dynamic>>> categories(String kind) async {
    final cached = _categories[kind];
    if (cached != null && cached.isNotEmpty) return cached;
    final rows = await _api.categories(kind);
    _categories[kind] = rows;
    return rows;
  }

  /// Category names for a picker; [fallback] when the server can't be reached.
  Future<List<String>> categoryNames(String kind, List<String> fallback) async {
    try {
      final rows = await categories(kind);
      final names = rows.map((r) => '${r['name']}').toList();
      return names.isEmpty ? fallback : names;
    } catch (_) {
      return fallback;
    }
  }

  /// Category names already loaded (no network); [fallback] if none yet.
  List<String> cachedCategoryNames(String kind, List<String> fallback) {
    final rows = _categories[kind];
    if (rows == null || rows.isEmpty) return fallback;
    return rows.map((r) => '${r['name']}').toList();
  }

  /// The name in [names] closest to [want]: the same name, else the one that
  /// shares the most words ("AC Repair & Service" → "AC Repair",
  /// "Cleaning Services" → "Home Cleaning"). Short words like "AC" count;
  /// filler words ("and", "services", "home", "local") do not. Null when
  /// nothing matches, so the caller never silently picks a wrong category.
  static String? closestCategory(String want, List<String> names) {
    final w = want.trim().toLowerCase();
    if (w.isEmpty) return null;
    for (final n in names) {
      if (n.toLowerCase() == w) return n;
    }
    const filler = {
      'and', 'the', 'for', 'service', 'services', 'home', 'local', 'other',
      'repairs', 'work', 'works', 'care',
    };
    Set<String> stems(String s) => s
        .toLowerCase()
        .split(RegExp(r'[^a-z]+'))
        .where((x) => x.length >= 2 && !filler.contains(x))
        .map((x) => x.length > 4 ? x.substring(0, 4) : x)
        .toSet();
    final wanted = stems(w);
    String? best;
    var bestScore = 0;
    for (final n in names) {
      final score = stems(n).intersection(wanted).length;
      if (score > bestScore) {
        best = n;
        bestScore = score;
      }
    }
    return best;
  }

  /// The server category closest to [name] (see [closestCategory]).
  Future<String> categoryIdFor(String kind, String name) async {
    final rows = await categories(kind);
    if (rows.isEmpty) {
      throw const VendorApiException('No categories found. Please try again.');
    }
    final names = [for (final r in rows) '${r['name']}'];
    final match = closestCategory(name, names) ??
        names.firstWhere(
          (n) => n.toLowerCase().contains('other'),
          orElse: () => throw VendorApiException(
            'Choose a category for "$name" from the list.',
          ),
        );
    return '${rows.firstWhere((r) => '${r['name']}' == match)['id']}';
  }

  // ------------------------------------------------------------------ shop
  /// Creates the shop, or updates it when there is one. [body] uses the
  /// server's field names (name, categoryId, address, city, ...).
  Future<Map<String, dynamic>> saveShop(Map<String, dynamic> body) async {
    final photo = body['imageUrl'];
    if (photo is String) body['imageUrl'] = await _api.uploadPhoto(photo);
    final saved = shopId == null
        ? await _api.createShop(body)
        : await _api.updateShop(shopId!, body);
    shop = saved;
    notifyListeners();
    _loadStats().then((_) => notifyListeners()).ignore();
    return saved;
  }

  // -------------------------------------------------------------- products
  Future<VendorProductDraft> saveProduct(
    VendorProductDraft p, {
    bool isNew = false,
  }) async {
    final id = shopId;
    if (id == null) {
      throw const VendorApiException(
        'Add your shop first, then add products to it.',
      );
    }
    final body = <String, dynamic>{
      'name': p.productName,
      'description': p.description.isEmpty ? null : p.description,
      'unit': p.unit.label,
      'price': p.sellingPrice,
      'mrp': (p.mrp != null && p.mrp! >= p.sellingPrice) ? p.mrp : null,
      'imageUrl': await _api.uploadPhoto(p.imagePath),
      'inStock':
          p.isAvailable && (p.stockQuantity == null || p.stockQuantity! > 0),
      // Saved on the server (before: only on this phone).
      'stockQty': p.stockQuantity,
      'reorderLevel': p.reorderThreshold,
      'category': p.categoryName.trim().isEmpty ? null : p.categoryName.trim(),
      'brand': (p.brandName ?? '').trim().isEmpty ? null : p.brandName!.trim(),
    };
    final row = isNew
        ? await _api.createProduct(id, body)
        : await _api.updateProduct(p.id, body);
    final saved = _productFromServer(row, local: p);
    VendorCatalogStore.instance.upsert(saved);
    notifyListeners();
    return saved;
  }

  Future<void> deleteProduct(String id) async {
    await _api.deleteProduct(id);
    VendorCatalogStore.instance.deleteProduct(id);
    notifyListeners();
  }

  /// Sends a stock / price change made on this phone to the server.
  Future<void> pushProduct(String id) async {
    final p = VendorCatalogStore.instance.findProductById(id);
    if (p == null) return;
    await saveProduct(p);
  }

  VendorProductDraft _productFromServer(
    Map<String, dynamic> r, {
    VendorProductDraft? local,
  }) {
    final id = '${r['id']}';
    final old = local ?? VendorCatalogStore.instance.findProductById(id);
    final unitText = '${r['unit'] ?? ''}'.toLowerCase();
    final unit = ProductUnit.values.firstWhere(
      (u) => u.label.toLowerCase() == unitText,
      orElse: () => old?.unit ?? ProductUnit.piece,
    );
    return VendorProductDraft(
      id: id,
      productName: '${r['name'] ?? ''}',
      description: '${r['description'] ?? ''}',
      categoryName:
          (r['category'] as String?) ??
          old?.categoryName ??
          '${(shop?['category'] as Map?)?['name'] ?? 'General'}',
      brandName: (r['brand'] as String?) ?? old?.brandName,
      sellingPrice: _num(r['price']) ?? 0,
      mrp: _num(r['mrp']),
      unit: unit,
      variants: old?.variants,
      imagePath: (r['image_url'] as String?) ?? old?.imagePath,
      isAvailable: r['in_stock'] != false,
      draftStatus: ProductDraftStatus.draft,
      createdAt: _date(r['created_at']) ?? DateTime.now(),
      updatedAt: _date(r['updated_at']) ?? DateTime.now(),
      // Orders change the stock on the server, so the server's count wins.
      stockQuantity: r.containsKey('stock_qty')
          ? (r['stock_qty'] as num?)?.toInt()
          : old?.stockQuantity,
      reorderThreshold: r.containsKey('reorder_level')
          ? (r['reorder_level'] as num?)?.toInt()
          : old?.reorderThreshold,
      costPrice: old?.costPrice,
      adjustmentHistory: old?.adjustmentHistory ?? const [],
    );
  }

  // -------------------------------------------------------------- services
  /// City saved on the server for each service (the local model has none).
  final Map<String, String> serviceCities = {};

  /// City to show/edit for a service: its saved city, else the shop's.
  String cityForService(String id) => serviceCities[id] ?? shopCity;

  Future<VendorServiceDraft> saveService(
    VendorServiceDraft s, {
    String? city,
    bool isNew = false,
  }) async {
    city = (city ?? cityForService(s.id)).trim();
    if (city.isEmpty) {
      throw const VendorApiException('Add the city where you work.');
    }
    // Included / not included have their own columns now.
    final description = [
      s.shortDescription,
      if ((s.detailedDescription ?? '').isNotEmpty) s.detailedDescription!,
    ].where((x) => x.trim().isNotEmpty).join('\n\n');
    final body = <String, dynamic>{
      'name': s.serviceName,
      'description': description.isEmpty ? null : description,
      'categoryId': await categoryIdFor('service', s.categoryName),
      'basePrice': s.priceAmount ?? 0,
      'durationMin': s.serviceDurationMinutes,
      'city': city,
      'imageUrl': await _api.uploadPhoto(s.imagePath),
      'isActive': s.isActiveDraft,
      // Saved on the server and shown to customers (before: phone only).
      'pricingType': switch (s.pricingType) {
        ServicePricingType.fixedPrice => 'fixed',
        ServicePricingType.startingFrom => 'starting_from',
        ServicePricingType.hourlyRate => 'hourly',
        ServicePricingType.customQuote => 'quote',
      },
      'serviceLocation': switch (s.serviceLocationType) {
        ServiceLocationType.atCustomerLocation => 'customer',
        ServiceLocationType.atBusinessLocation => 'provider',
        ServiceLocationType.both => 'both',
      },
      'inclusions': (s.inclusions ?? '').trim().isEmpty ? null : s.inclusions!.trim(),
      'exclusions': (s.exclusions ?? '').trim().isEmpty ? null : s.exclusions!.trim(),
      // The business address (from the profile) where the provider works.
      if (_businessAddress() != null) 'address': _businessAddress(),
      if (VendorServiceStore.instance.workingHoursForServer() != null)
        'workingHours': VendorServiceStore.instance.workingHoursForServer(),
    };
    final row = isNew
        ? await _api.createService(body)
        : await _api.updateService(s.id, body);
    final saved = _serviceFromServer(row, local: s);
    VendorServiceStore.instance.upsert(saved);
    notifyListeners();
    return saved;
  }

  /// "Shop 4, Sahjanand Complex, CG Road, Ahmedabad 380009" from the profile.
  String? _businessAddress() {
    final p = VendorApi.instance.profile;
    if (p == null) return null;
    final s = [p.addressLine, p.city, p.pincode]
        .where((x) => (x ?? '').trim().isNotEmpty)
        .join(', ');
    return s.length >= 5 ? s : null;
  }

  /// Saves the weekly working hours on every service of this vendor, so
  /// customers can only book inside them.
  Future<void> pushWorkingHours() async {
    final hours = VendorServiceStore.instance.workingHoursForServer();
    for (final s in VendorServiceStore.instance.services) {
      await _api.updateService(s.id, {'workingHours': hours});
    }
  }

  /// Sends the latest local copy of a service (after a price change).
  Future<void> pushService(String id) async {
    final s = VendorServiceStore.instance.findServiceById(id);
    if (s != null) await saveService(s);
  }

  Future<void> deleteService(String id) async {
    await _api.deleteService(id);
    VendorServiceStore.instance.deleteService(id);
    notifyListeners();
  }

  VendorServiceDraft _serviceFromServer(
    Map<String, dynamic> r, {
    VendorServiceDraft? local,
  }) {
    final id = '${r['id']}';
    final old = local ?? VendorServiceStore.instance.findServiceById(id);
    final city = '${r['city'] ?? ''}';
    if (city.isNotEmpty) serviceCities[id] = city;
    // Working hours are saved on the server now: load them on a new phone.
    if (r['working_hours'] is Map && !VendorServiceStore.instance.scheduleSet) {
      VendorServiceStore.instance.scheduleFromServer(r['working_hours'] as Map);
    }
    final serverPricing = switch (r['pricing_type']) {
      'starting_from' => ServicePricingType.startingFrom,
      'hourly' => ServicePricingType.hourlyRate,
      'quote' => ServicePricingType.customQuote,
      'fixed' => ServicePricingType.fixedPrice,
      _ => null,
    };
    final serverPlace = switch (r['service_location']) {
      'provider' => ServiceLocationType.atBusinessLocation,
      'both' => ServiceLocationType.both,
      'customer' => ServiceLocationType.atCustomerLocation,
      _ => null,
    };
    return VendorServiceDraft(
      id: id,
      serviceName: '${r['name'] ?? ''}',
      categoryName:
          '${(r['category'] as Map?)?['name'] ?? old?.categoryName ?? 'Service'}',
      shortDescription: old?.shortDescription ?? '${r['description'] ?? ''}',
      detailedDescription: old?.detailedDescription,
      serviceDurationMinutes: (r['duration_min'] as num?)?.toInt(),
      serviceLocationType:
          serverPlace ??
          old?.serviceLocationType ??
          ServiceLocationType.atCustomerLocation,
      pricingType:
          serverPricing ?? old?.pricingType ?? ServicePricingType.fixedPrice,
      priceAmount: _num(r['base_price']),
      pricingNotes: old?.pricingNotes,
      minimumDurationHours: old?.minimumDurationHours,
      preparationRequirements: old?.preparationRequirements,
      inclusions: (r['inclusions'] as String?) ?? old?.inclusions,
      exclusions: (r['exclusions'] as String?) ?? old?.exclusions,
      imagePath: (r['image_url'] as String?) ?? old?.imagePath,
      isActiveDraft: r['is_active'] != false,
      createdAt: _date(r['created_at']) ?? DateTime.now(),
      updatedAt: _date(r['updated_at']) ?? DateTime.now(),
    );
  }

  // ---------------------------------------------------------------- events
  Future<VendorEventDraft> saveEvent(
    VendorEventDraft e, {
    bool isNew = false,
    double? ticketPrice,
    int? totalSeats,
    String? photo,
    bool? isActive,
    String? status,
    Map<String, dynamic>? extra,
  }) async {
    // Cancelling an existing event goes through the server's cancel route,
    // which also cancels and refunds every ticket sold for it.
    if (!isNew && e.status == EventDraftStatus.cancelled && status == null) {
      final row = await _api.cancelEvent(e.id);
      final saved = _eventFromServer(row, local: e);
      VendorEventStore.instance.upsert(saved);
      notifyListeners();
      return saved;
    }
    final starts = _combine(e.startDate, e.startTime);
    final ends = _combine(e.endDate, e.endTime);
    // Instructions, age guidance and the street address have their own
    // columns now, so they are no longer folded into the description.
    final description = [
      e.shortDescription,
      e.detailedDescription,
    ].where((x) => x.trim().isNotEmpty).join('\n\n');
    final venue = (e.venueName ?? '').trim().isNotEmpty
        ? e.venueName!.trim()
        : (e.address ?? '').trim();
    final city = (e.city ?? '').trim();
    if (city.isEmpty) {
      throw const VendorApiException('Add the city of the event.');
    }
    final body = <String, dynamic>{
      'title': e.title,
      'description': description.isEmpty ? null : description,
      'categoryId': await categoryIdFor('event', e.category),
      'venue': venue.isNotEmpty ? venue : (e.venueType.label),
      'city': city,
      'startsAt': starts.toUtc().toIso8601String(),
      'endsAt': ends.isAfter(starts) ? ends.toUtc().toIso8601String() : null,
      'price': ?ticketPrice,
      'totalSeats': ?totalSeats,
      if (photo != null) 'coverImageUrl': await _api.uploadPhoto(photo),
      // draft | published (the server keeps is_active in step with it)
      'status':
          status ??
          (isActive == null
              ? (e.status == EventDraftStatus.draft ? 'draft' : 'published')
              : (isActive ? 'published' : 'draft')),
      'venueAddress': (e.address ?? '').trim().isEmpty ? null : e.address!.trim(),
      'instructions': (e.eventInstructions ?? '').trim().isEmpty
          ? null
          : e.eventInstructions!.trim(),
      'ageGuidance': (e.ageGuidance ?? '').trim().isEmpty
          ? null
          : e.ageGuidance!.trim(),
      ...?extra,
      if ((e.organizerName ?? '').trim().length >= 2)
        'organizerName': e.organizerName!.trim(),
      if ((e.contactDetails ?? '').trim().length >= 5)
        'organizerContact': e.contactDetails!.trim(),
    };
    final row = isNew
        ? await _api.createEvent(body)
        : await _api.updateEvent(e.id, body);
    final saved = _eventFromServer(row, local: e);
    VendorEventStore.instance.upsert(saved);
    notifyListeners();
    return saved;
  }

  /// Publishes a new event in one go, never half-done: it is created hidden,
  /// then its type, dates and ticket types are saved, and only then is it
  /// switched on for customers. If a step fails it stays hidden (and is
  /// removed again), so customers never see an event without its tickets.
  Future<VendorEventDraft> publishNewEvent({
    required VendorEventDraft draft,
    required String eventType,
    required List<VendorEventDate> dates,
    required List<({String name, double price, int? seats, bool allDates})>
    tickets,
    String? photo,
    Map<String, dynamic>? extra,
    // true: each ticket type gets its own seats on every date.
    bool seatsPerDate = false,
  }) async {
    if (tickets.isEmpty) {
      throw const VendorApiException('Add at least one ticket type.');
    }
    final cheapest = tickets.map((t) => t.price).reduce((a, b) => a < b ? a : b);
    // Saved as a draft (hidden from customers) with its type and details.
    final hidden = await saveEvent(
      draft,
      isNew: true,
      ticketPrice: cheapest,
      photo: photo,
      status: 'draft',
      extra: {'eventType': eventType, ...?extra},
    );
    final id = hidden.id;
    try {
      (eventExtras[id] ??= {})['eventType'] = eventType;
      if (dates.isNotEmpty) await syncEventDates(id, dates);
      final savedDates = VendorEventStore.instance.datesFor(id)
        ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
      final perDate = seatsPerDate && savedDates.isNotEmpty;
      final saved = await _api.setEventTickets(id, [
        for (final t in tickets)
          if (t.allDates)
            // A pass for every date of the event.
            {'name': t.name, 'price': t.price, 'totalSeats': t.seats, 'validFor': 'all'}
          else if (perDate)
            // The same ticket type on each date, with its own seats.
            for (final d in savedDates)
              {'name': t.name, 'price': t.price, 'totalSeats': t.seats, 'eventDateId': d.id}
          else
            {'name': t.name, 'price': t.price, 'totalSeats': t.seats},
      ]);
      VendorEventStore.instance.replaceTicketCategories(id, [
        for (final s in saved) _ticketTypeFromServer(s, id, const []),
      ]);
      final row = await _api.updateEvent(id, {'status': 'published'});
      final live = _eventFromServer(row, local: draft);
      (eventExtras[id] ??= {})['eventType'] = eventType;
      VendorEventStore.instance.upsert(live);
      notifyListeners();
      return live;
    } catch (_) {
      // Not published: take the hidden event away again.
      try {
        await _api.deleteEvent(id);
      } catch (_) {}
      VendorEventStore.instance.deleteEvent(id);
      notifyListeners();
      rethrow;
    }
  }

  Future<void> deleteEvent(String id) async {
    await _api.deleteEvent(id);
    VendorEventStore.instance.deleteEvent(id);
    notifyListeners();
  }

  /// Ticket price and seats of an event, as on the server.
  final Map<String, Map<String, dynamic>> eventExtras = {};

  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  );

  /// Sends this event's ticket types (price + seats each) to the server.
  /// The list sent is the whole set: types removed here are switched off there.
  Future<void> syncEventTickets(String eventId) async {
    final local = VendorEventStore.instance.getTicketCategoriesForEvent(
      eventId,
    );
    final saved = await _api.setEventTickets(eventId, [
      for (final t in local)
        {
          if (_uuid.hasMatch(t.id)) 'id': t.id,
          'name': t.categoryName,
          'price': t.price,
          'totalSeats': t.capacity,
          // Keep each type's date / pass setting when editing prices or seats.
          'eventDateId': t.eventDateId,
          'validFor': t.validFor,
        },
    ]);
    VendorEventStore.instance.replaceTicketCategories(
      eventId,
      saved.map((s) => _ticketTypeFromServer(s, eventId, local)).toList(),
    );
    notifyListeners();
  }

  /// Saves the event type: 'single', 'multi_day' or 'tour'.
  Future<void> saveEventType(String eventId, String type) async {
    await _api.updateEvent(eventId, {'eventType': type});
    (eventExtras[eventId] ??= {})['eventType'] = type;
    notifyListeners();
  }

  /// Sends the dates of this event. The list sent is the whole set.
  Future<void> syncEventDates(
    String eventId,
    List<VendorEventDate> dates,
  ) async {
    final saved = await _api.setEventDates(eventId, [
      for (final d in dates)
        {
          if (_uuid.hasMatch(d.id)) 'id': d.id,
          'startsAt': d.startsAt.toUtc().toIso8601String(),
          'endsAt': d.endsAt?.toUtc().toIso8601String(),
          'venue': d.venue,
          'city': d.city,
        },
    ]);
    VendorEventStore.instance.replaceDates(eventId, [
      for (final s in saved) _dateFromServer(s, eventId),
    ]);
    notifyListeners();
  }

  VendorEventDate _dateFromServer(Map<String, dynamic> s, String eventId) {
    return VendorEventDate(
      id: '${s['id']}',
      eventId: eventId,
      startsAt: (_date(s['starts_at']) ?? DateTime.now()).toLocal(),
      endsAt: _date(s['ends_at'])?.toLocal(),
      venue: '${s['venue'] ?? ''}',
      city: '${s['city'] ?? ''}',
    );
  }

  VendorTicketCategoryDraft _ticketTypeFromServer(
    Map<String, dynamic> s,
    String eventId,
    List<VendorTicketCategoryDraft> local,
  ) {
    final name = '${s['name']}';
    final old = local.where((t) => t.categoryName == name).firstOrNull;
    return VendorTicketCategoryDraft(
      id: '${s['id']}',
      eventId: eventId,
      eventDateId: s['event_date_id'] as String?,
      validFor: '${s['valid_for'] ?? 'date'}',
      categoryName: name,
      description: old?.description,
      price: _num(s['price'])?.toDouble() ?? 0,
      capacity: _num(s['total_seats'])?.toInt(),
      perCustomerLimit: old?.perCustomerLimit,
    );
  }

  VendorEventDraft _eventFromServer(
    Map<String, dynamic> r, {
    VendorEventDraft? local,
  }) {
    final id = '${r['id']}';
    if (r['tickets'] is List) {
      VendorEventStore.instance.replaceTicketCategories(id, [
        for (final t in r['tickets'] as List)
          _ticketTypeFromServer(
            Map<String, dynamic>.from(t as Map),
            id,
            VendorEventStore.instance.getTicketCategoriesForEvent(id),
          ),
      ]);
    }
    final old = local ?? VendorEventStore.instance.findEventById(id);
    final starts = (_date(r['starts_at']) ?? DateTime.now()).toLocal();
    final ends = (_date(r['ends_at']) ?? starts).toLocal();
    eventExtras[id] = {
      'price': _num(r['price']) ?? 0,
      'totalSeats': r['total_seats'],
      'availableSeats': r['available_seats'],
      'coverImageUrl': r['cover_image_url'],
      'eventType': r['event_type'] ?? 'single',
    };
    if (r['dates'] is List) {
      VendorEventStore.instance.replaceDates(id, [
        for (final d in r['dates'] as List)
          _dateFromServer(Map<String, dynamic>.from(d as Map), id),
      ]);
    }
    // status column (draft | published | cancelled); older servers only
    // have is_active.
    final serverStatus = r['status']?.toString();
    final active = r['is_active'] != false;
    final status = serverStatus == 'draft'
        ? EventDraftStatus.draft
        : serverStatus == 'cancelled' || !active
        ? EventDraftStatus.cancelled
        : ends.isBefore(DateTime.now())
        ? EventDraftStatus.completed
        : EventDraftStatus.scheduled;
    return VendorEventDraft(
      id: id,
      title: '${r['title'] ?? ''}',
      category:
          '${(r['category'] as Map?)?['name'] ?? old?.category ?? 'Other'}',
      shortDescription: old?.shortDescription ?? '${r['description'] ?? ''}',
      detailedDescription: old?.detailedDescription ?? '',
      startDate: DateTime(starts.year, starts.month, starts.day),
      endDate: DateTime(ends.year, ends.month, ends.day),
      startTime: _clock(starts),
      endTime: _clock(ends),
      venueType: old?.venueType ?? EventVenueType.indoor,
      venueName: old?.venueName ?? '${r['venue'] ?? ''}',
      address: old?.address ?? r['venue_address'] as String?,
      city: '${r['city'] ?? old?.city ?? ''}',
      locationDescription: old?.locationDescription,
      organizerName: '${r['organizer_name'] ?? old?.organizerName ?? ''}',
      eventInstructions: old?.eventInstructions ?? r['instructions'] as String?,
      ageGuidance: old?.ageGuidance ?? r['age_guidance'] as String?,
      contactDetails: '${r['organizer_contact'] ?? old?.contactDetails ?? ''}',
      status: status,
      createdAt: _date(r['created_at']) ?? DateTime.now(),
      updatedAt: _date(r['updated_at']),
    );
  }

  // ---------------------------------------------------------------- orders
  /// Moves a customer's order / booking on the server.
  /// [status]: confirmed | in_progress | completed | cancelled
  Future<void> setOrderStatus(
    String id,
    String status, {
    String? reason,
  }) async {
    final row = await _api.setOrderStatus(id, status, reason: reason);
    switch (row['kind']) {
      case 'service':
        VendorAppointmentStore.instance.upsert(_appointmentFromServer(row));
        break;
      case 'event':
        VendorTicketOrderStore.instance.upsert(_ticketFromServer(row));
        VendorAttendeeStore.instance.upsert(_attendeeFromServer(row));
        break;
      default:
        VendorOrderStore.instance.upsert(_orderFromServer(row));
    }
    notifyListeners();
    _loadStats().then((_) => notifyListeners()).ignore();
  }

  /// Marks a completed service as paid in cash.
  Future<void> cashReceived(String id) async {
    final row = await _api.cashReceived(id);
    VendorAppointmentStore.instance.upsert(_appointmentFromServer(row));
    notifyListeners();
    _loadStats().then((_) => notifyListeners()).ignore();
  }

  /// Moves a service booking to a new date and time on the server.
  Future<void> rescheduleAppointment(
    String id,
    DateTime when, {
    String? reason,
  }) async {
    final row = await _api.rescheduleOrder(id, when, reason: reason);
    VendorAppointmentStore.instance.upsert(_appointmentFromServer(row));
    notifyListeners();
  }

  String _customerName(Map<String, dynamic> r) {
    final c = r['customer'] as Map?;
    final a = r['address'] as Map?;
    final n = '${c?['full_name'] ?? a?['full_name'] ?? ''}'.trim();
    return n.isEmpty ? 'Customer' : n;
  }

  String _customerPhone(Map<String, dynamic> r) {
    final c = r['customer'] as Map?;
    final a = r['address'] as Map?;
    return '${c?['phone'] ?? a?['mobile_number'] ?? ''}';
  }

  String? _addressText(Map<String, dynamic> r) {
    final a = r['address'] as Map?;
    if (a == null) return null;
    final full = '${a['full_address'] ?? ''}'.trim();
    if (full.isNotEmpty) return full;
    final parts = [
      a['house_flat'],
      a['street_area'],
      a['landmark'],
      a['city'],
      a['postal_code'],
    ].where((x) => '${x ?? ''}'.trim().isNotEmpty).join(', ');
    return parts.isEmpty ? null : parts;
  }

  OrderPaymentStatus _payment(dynamic s) {
    switch (s) {
      case 'paid':
        return OrderPaymentStatus.paid;
      case 'refunded':
        return OrderPaymentStatus.refunded;
      case 'failed':
        return OrderPaymentStatus.failed;
      default:
        return OrderPaymentStatus.pending;
    }
  }

  /// The customer's note, and who pays the coupon part.
  static String? _notes(Map<String, dynamic> r) {
    final off = _num(r['discount']) ?? 0;
    final note = '${r['notes'] ?? ''}'.trim();
    final parts = [
      if (note.isNotEmpty) note,
      if (off > 0)
        'Coupon ₹${off.toStringAsFixed(off == off.roundToDouble() ? 0 : 2)}: Passwala pays this to your Passwala Pay when completed.',
    ];
    return parts.isEmpty ? null : parts.join(' | ');
  }

  VendorOrder _orderFromServer(Map<String, dynamic> r) {
    final status = switch (r['status']) {
      'confirmed' => OrderStatus.accepted,
      'in_progress' => OrderStatus.preparing,
      'completed' => OrderStatus.completed,
      'cancelled' => OrderStatus.cancelled,
      _ => OrderStatus.newOrder,
    };
    final items = (r['items'] is List ? r['items'] as List : const [])
        .whereType<Map>()
        .map(
          (i) => VendorOrderItem(
            productId: '${i['product_id'] ?? ''}',
            productName: '${i['product_name'] ?? 'Item'}',
            quantity: (i['quantity'] as num?)?.toInt() ?? 1,
            unitPrice: _num(i['unit_price']) ?? 0,
          ),
        )
        .toList();
    final address = _addressText(r);
    final total = _num(r['total']) ?? 0;
    final fee = _num(r['delivery_fee']) ?? 0;
    final itemsTotal = items.fold<double>(0, (s, i) => s + i.totalPrice);
    return VendorOrder(
      id: '${r['id']}',
      customerId: '${r['reference'] ?? ''}',
      customerName: _customerName(r),
      customerPhone: _customerPhone(r),
      items: items,
      status: status,
      paymentStatus: _payment(r['payment_status']),
      paymentMethod: _paymentLabel(r['payment_method']),
      fulfillmentMethod: address != null
          ? OrderFulfillmentMethod.localDelivery
          : OrderFulfillmentMethod.storePickup,
      deliveryAddress: address,
      deliveryFee: fee,
      // Discount shows as a negative extra so the total matches the customer's.
      taxAmount: double.parse((total - itemsTotal - fee).toStringAsFixed(2)),
      vendorNotes: _notes(r),
      preparationStatus: status == OrderStatus.preparing
          ? OrderPreparationStatus.inProgress
          : OrderPreparationStatus.notStarted,
      createdAt: (_date(r['created_at']) ?? DateTime.now()).toLocal(),
      updatedAt: (_date(r['updated_at']) ?? DateTime.now()).toLocal(),
    );
  }

  VendorAppointmentDraft _appointmentFromServer(Map<String, dynamic> r) {
    final status = switch (r['status']) {
      'confirmed' => AppointmentStatus.confirmed,
      'in_progress' => AppointmentStatus.inProgress,
      'completed' => AppointmentStatus.completed,
      'cancelled' => AppointmentStatus.cancelled,
      _ => AppointmentStatus.pending,
    };
    final service = r['service'] as Map?;
    final when =
        (_date(r['scheduled_at']) ?? _date(r['created_at']) ?? DateTime.now())
            .toLocal();
    return VendorAppointmentDraft(
      id: '${r['id']}',
      appointmentReference: '${r['reference'] ?? ''}',
      status: status,
      serviceDetails: AppointmentServiceDetails(
        serviceId: '${service?['id'] ?? ''}',
        serviceTitle: '${service?['name'] ?? 'Service'}',
        categoryName: '',
        pricingAmount: _num(r['total']),
      ),
      customerDetails: AppointmentCustomerDetails(
        customerName: _customerName(r),
        customerPhone: _customerPhone(r),
        serviceAddress: _addressText(r) ?? 'Address not given',
        specialInstructions: _notes(r),
      ),
      appointmentDate: DateTime(when.year, when.month, when.day),
      timeSlot: _clock(when),
      totalPrice: _num(r['total']),
      paymentStatus: _payment(r['payment_status']).label,
      createdAt: (_date(r['created_at']) ?? DateTime.now()).toLocal(),
      updatedAt: _date(r['updated_at'])?.toLocal(),
    );
  }

  VendorTicketOrder _ticketFromServer(Map<String, dynamic> r) {
    final event = r['event'] as Map?;
    final qty = (r['quantity'] as num?)?.toInt() ?? 1;
    final total = _num(r['total']) ?? 0;
    final status = switch (r['status']) {
      'cancelled' =>
        r['payment_status'] == 'refunded'
            ? TicketOrderStatus.refunded
            : TicketOrderStatus.cancelled,
      'pending' => TicketOrderStatus.pending,
      _ => TicketOrderStatus.confirmed,
    };
    return VendorTicketOrder(
      id: '${r['id']}',
      orderReference: '${r['reference'] ?? ''}',
      eventId: '${event?['id'] ?? ''}',
      eventTitle: '${event?['title'] ?? 'Event'}',
      ticketCategoryId: '${r['ticket_id'] ?? 'standard'}',
      ticketCategoryName: _ticketLabel(r),
      quantity: qty,
      unitPrice: qty > 0 ? total / qty : total,
      totalAmount: total,
      status: status,
      customerName: _customerName(r),
      customerPhone: _customerPhone(r),
      paymentStatus: _payment(r['payment_status']).label,
      createdAt: (_date(r['created_at']) ?? DateTime.now()).toLocal(),
      updatedAt: _date(r['updated_at'])?.toLocal(),
    );
  }

  /// "VIP · 12 Jan, 06:30 PM" — the ticket type and, for multi-day events
  /// and tours, the date / session that was booked.
  static String _ticketLabel(Map<String, dynamic> r) {
    final name = '${r['ticket_name'] ?? ''}'.trim();
    final date = _date((r['event_date'] as Map?)?['starts_at'])?.toLocal();
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    final when = date == null
        ? null
        : '${date.day} ${months[date.month - 1]}, ${_clock(date)}';
    return [
      name.isEmpty ? 'Ticket' : name,
      ?when,
    ].join(' · ');
  }

  /// One attendee row per ticket booking (one QR lets the whole group in).
  /// Check-in comes from the server (QR scan at the gate).
  VendorAttendee _attendeeFromServer(Map<String, dynamic> r) {
    final event = r['event'] as Map?;
    final qty = (r['quantity'] as num?)?.toInt() ?? 1;
    final checkedIn = _date(r['checked_in_at'])?.toLocal();
    return VendorAttendee(
      id: '${r['id']}',
      attendeeName: qty > 1
          ? '${_customerName(r)} (+${qty - 1})'
          : _customerName(r),
      attendeePhone: _customerPhone(r),
      orderId: '${r['id']}',
      orderReference: '${r['reference'] ?? ''}',
      eventId: '${event?['id'] ?? ''}',
      eventTitle: '${event?['title'] ?? 'Event'}',
      ticketCategoryId: '${r['ticket_id'] ?? 'standard'}',
      ticketCategoryName: _ticketLabel(r),
      passNumber: '${r['reference'] ?? ''}',
      checkInStatus: r['status'] == 'cancelled'
          ? AttendeeCheckInStatus.cancelled
          : checkedIn != null
          ? AttendeeCheckInStatus.checkedIn
          : AttendeeCheckInStatus.notCheckedIn,
      checkInTimestamp: checkedIn,
      eventStartsAt: _date(
        (r['event_date'] as Map?)?['starts_at'] ??
            r['scheduled_at'] ??
            event?['starts_at'],
      )?.toLocal(),
      createdAt: (_date(r['created_at']) ?? DateTime.now()).toLocal(),
      updatedAt: _date(r['updated_at'])?.toLocal(),
    );
  }

  // --------------------------------------------------------------- helpers
  static String _paymentLabel(dynamic m) {
    switch (m) {
      case 'cash':
        return 'Cash';
      case 'wallet':
        return 'Wallet';
      case 'upi':
        return 'UPI';
      case 'card':
        return 'Card';
      default:
        return '${m ?? 'Cash'}';
    }
  }

  static double? _num(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    return double.tryParse('$v');
  }

  static DateTime? _date(dynamic v) =>
      v == null ? null : DateTime.tryParse('$v');

  /// 18:30 → "06:30 PM"
  static String _clock(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final m = d.minute.toString().padLeft(2, '0');
    return '${h.toString().padLeft(2, '0')}:$m ${d.hour < 12 ? 'AM' : 'PM'}';
  }

  /// Date + "06:30 PM" → local date-time.
  static DateTime _combine(DateTime day, String time) {
    var hour = 18, minute = 0;
    final m = RegExp(
      r'^(\d{1,2}):(\d{2})\s*([AaPp][Mm])?$',
    ).firstMatch(time.trim());
    if (m != null) {
      hour = int.parse(m.group(1)!);
      minute = int.parse(m.group(2)!);
      final ap = m.group(3)?.toUpperCase();
      if (ap == 'PM' && hour < 12) hour += 12;
      if (ap == 'AM' && hour == 12) hour = 0;
    }
    return DateTime(day.year, day.month, day.day, hour, minute);
  }
}
