import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'saved_replies.dart';
import '../constants/app_constants.dart';
import 'secure_client.dart';
import '../controllers/saved_items_controller.dart';

/// Result of an API call: [ok] is false when the server said no or could
/// not be reached, and [error] then holds a message to show the user.
class ApiResult {
  final bool ok;
  final int status;
  final Map<String, dynamic> data;
  final String? error;

  const ApiResult(this.ok, this.status, this.data, this.error);
}

/// Talks to the Passwala server's app API (server/apk/routes.js, /api/app).
class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  // The free online server sleeps when unused and needs up to ~60s to wake.
  static const _timeout = Duration(seconds: 70);

  final http.Client _client = createApiClient();
  String _baseUrl = AppConstants.defaultBaseUrl;
  String get baseUrl => _baseUrl;

  /// The server's web address (shared links such as `/e/{event id}`).
  static String get siteBaseUrl => ApiService()._baseUrl;

  /// For tests only: ignored in a release app.
  void setBaseUrl(String url) {
    if (kReleaseMode) return;
    _baseUrl = url;
  }

  // The login token lives in Android Keystore-backed encrypted storage,
  // never in plain SharedPreferences.
  static const _secure = FlutterSecureStorage();
  static const _tokenKey = 'authToken';
  static const _deviceKey = 'deviceId';

  /// A random id for this app install, sent as X-Device-Id. The server allows
  /// only one phone per account at a time, using this id.
  String? _deviceCache;
  Future<String> _deviceId() async {
    if (_deviceCache != null) return _deviceCache!;
    try {
      var id = await _secure.read(key: _deviceKey);
      if (id == null || id.isEmpty) {
        final rnd = Random.secure();
        id = List.generate(
          16,
          (_) => rnd.nextInt(256).toRadixString(16).padLeft(2, '0'),
        ).join();
        await _secure.write(key: _deviceKey, value: id);
      }
      return _deviceCache = id;
    } catch (_) {
      return '';
    }
  }
  String? _token;

  Future<String?> _getToken() async {
    if (_token != null) return _token;
    try {
      _token = await _secure.read(key: _tokenKey);
    } catch (e) {
      debugPrint('Secure storage read failed: $e');
    }
    return _token;
  }

  // ---------------------------------------------------------------------------
  //  Generic request helper
  // ---------------------------------------------------------------------------
  /// Public lists: they may show their saved copy while the server wakes up.
  static const _savable = {
    '/shops',
    '/services',
    '/events',
    '/events/trending',
    '/categories',
    '/festivals/today',
  };

  Future<ApiResult> request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
    Map<String, String>? headers,
  }) {
    Future<ApiResult> load() =>
        _request(method, path, body: body, query: query, headers: headers);
    // Typed searches and later pages are not worth keeping.
    final plain =
        method == 'GET' &&
        _savable.contains(path) &&
        !(query?.containsKey('q') ?? false) &&
        (query?['page'] ?? '1') == '1';
    if (!plain) return load();
    // A place moves by a few metres all the time: same list within ~1 km.
    final where = {
      ...?query,
      for (final k in const ['lat', 'lng'])
        if (query?[k] != null)
          k: (double.tryParse(query![k]!) ?? 0).toStringAsFixed(2),
    };
    return SavedReplies.get(
      '$path?$where',
      load: load,
      dataOf: (r) => r.ok ? r.data : null,
      saved: (d) => ApiResult(true, 200, d, null),
    );
  }

  Future<ApiResult> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
    Map<String, String>? headers,
  }) async {
    final uri = Uri.parse(
      '$_baseUrl/api/app$path',
    ).replace(queryParameters: (query == null || query.isEmpty) ? null : query);
    final token = await _getToken();
    final deviceId = await _deviceId();
    final allHeaders = {
      'Content-Type': 'application/json',
      ...?headers,
      if (token != null) 'Authorization': 'Bearer $token',
      if (deviceId.isNotEmpty) 'X-Device-Id': deviceId,
    };

    try {
      final req = http.Request(method, uri)..headers.addAll(allHeaders);
      if (body != null) req.body = jsonEncode(body);
      final streamed = await (kReleaseMode ? _client.send(req) : req.send()).timeout(_timeout);
      final res = await http.Response.fromStream(streamed);

      Map<String, dynamic> data = {};
      try {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic>) data = decoded;
      } catch (_) {}

      final ok = res.statusCode >= 200 && res.statusCode < 300;
      if (res.statusCode == 401 && token != null) {
        // Token expired, revoked or account removed: drop the session.
        await _clearLocalSession();
      }
      return ApiResult(
        ok,
        res.statusCode,
        data,
        ok
            ? null
            : (data['error']?.toString() ??
                  'Server error (${res.statusCode}). Please try again.'),
      );
    } on TimeoutException {
      return const ApiResult(
        false,
        0,
        {},
        'Server is starting up or your internet is slow. Please try again.',
      );
    } catch (e) {
      debugPrint('API $method $path failed: $e');
      return const ApiResult(
        false,
        0,
        {},
        'Could not reach Passwala server. Check your internet and try again.',
      );
    }
  }

  // ---------------------------------------------------------------------------
  //  Login (WhatsApp OTP)
  // ---------------------------------------------------------------------------
  /// [purpose] 'login' works only for a number that has an account (the
  /// reply has `code: NO_ACCOUNT` otherwise, e.g. after the account was
  /// deleted). 'signup' works only for a new number (`code: ACCOUNT_EXISTS`).
  /// For sign up, [email] is checked before any OTP is sent: the reply has
  /// `code: EMAIL_EXISTS` when another account already uses it.
  Future<Map<String, dynamic>> sendOtp(
    String phone, {
    String purpose = 'login',
    String? email,
  }) async {
    final clean = phone.replaceAll(RegExp(r'\D'), '');
    final cleanEmail = email?.trim();
    final r = await request(
      'POST',
      '/auth/send-otp',
      body: {
        'phone': clean,
        'purpose': purpose,
        if (cleanEmail != null && cleanEmail.isNotEmpty) 'email': cleanEmail,
      },
    );
    if (r.ok) return {'success': true, ...r.data};

    // Offline demo login only in debug builds, never in the release APK.
    if (kDebugMode && r.status == 0) {
      return {'success': true, 'provider': 'mock', 'otp': '123456'};
    }
    return {
      'success': false,
      'error': r.error,
      'code': r.data['code'],
      'recoverUntil': r.data['recoverUntil'],
    };
  }

  Future<Map<String, dynamic>> verifyOtp(
    String phone,
    String otp, {
    String? fullName,
    String purpose = 'login',
    bool replaceOtherDevice = false,
    bool recover = false,
  }) async {
    final clean = phone.replaceAll(RegExp(r'\D'), '');
    final r = await request(
      'POST',
      '/auth/verify-otp',
      body: {
        'phone': clean,
        'otp': otp.trim(),
        'purpose': purpose,
        if (replaceOtherDevice) 'replaceOtherDevice': true,
        if (recover) 'recover': true,
        if (fullName != null && fullName.trim().isNotEmpty)
          'fullName': fullName.trim(),
      },
    );
    if (r.ok && r.data['token'] != null && r.data['user'] != null) {
      await _saveToken(r.data['token'] as String);
      await saveUserSession(Map<String, dynamic>.from(r.data['user']));
      return {'success': true, ...r.data};
    }

    if (kDebugMode && r.status == 0 && otp.trim() == '123456') {
      final mockUser = {
        'id': 'usr_$clean',
        'phoneNumber': '+91$clean',
        'displayName': fullName ?? 'Passwala User',
      };
      await saveUserSession(mockUser);
      return {'success': true, 'user': mockUser};
    }
    return {
      'success': false,
      'error': r.error,
      'code': r.data['code'],
      'recoverUntil': r.data['recoverUntil'],
    };
  }

  /// Email + password login. Only for an existing account that has set a
  /// password in Profile. Returns {'success', 'error', 'status'}.
  Future<Map<String, dynamic>> loginWithEmail(
    String email,
    String password, {
    bool replaceOtherDevice = false,
    bool recover = false,
  }) async {
    final r = await request(
      'POST',
      '/auth/login-email',
      body: {
        'email': email.trim(),
        'password': password,
        if (replaceOtherDevice) 'replaceOtherDevice': true,
        if (recover) 'recover': true,
      },
    );
    if (r.ok && r.data['token'] != null && r.data['user'] != null) {
      await _saveToken(r.data['token'] as String);
      await saveUserSession(Map<String, dynamic>.from(r.data['user']));
      return {'success': true, ...r.data};
    }
    return {
      'success': false,
      'status': r.status,
      'error': r.error,
      'code': r.data['code'],
      'recoverUntil': r.data['recoverUntil'],
    };
  }

  /// Google login: sends Google's idToken, the server checks it and returns
  /// the same {token, user} as the OTP login. [purpose] 'login' never creates
  /// an account (the reply has `code: NO_ACCOUNT`); 'signup' does.
  Future<Map<String, dynamic>> loginWithGoogle(
    String idToken, {
    String purpose = 'login',
    bool replaceOtherDevice = false,
    bool recover = false,
  }) async {
    final r = await request(
      'POST',
      '/auth/google',
      body: {
        'idToken': idToken,
        'purpose': purpose,
        if (replaceOtherDevice) 'replaceOtherDevice': true,
        if (recover) 'recover': true,
      },
    );
    if (r.ok && r.data['token'] != null && r.data['user'] != null) {
      await _saveToken(r.data['token'] as String);
      await saveUserSession(Map<String, dynamic>.from(r.data['user']));
      return {'success': true, ...r.data};
    }
    return {
      'success': false,
      'status': r.status,
      'error': r.error,
      'code': r.data['code'],
      'recoverUntil': r.data['recoverUntil'],
    };
  }

  /// Mails a 6 digit code. With [email] (a new address) the code goes there
  /// and the profile keeps the old email until [verifyEmailCode] succeeds.
  Future<ApiResult> sendEmailCode({String? email}) => request(
    'POST',
    '/me/email/send-code',
    body: email == null ? null : {'email': email.trim()},
  );

  Future<ApiResult> verifyEmailCode(String code, {String? email}) async {
    final r = await request(
      'POST',
      '/me/email/verify',
      body: {'code': code.trim(), 'email': ?email?.trim()},
    );
    if (r.ok && r.data['user'] != null) {
      await saveUserSession(Map<String, dynamic>.from(r.data['user']));
    }
    return r;
  }

  /// Sets the password used for email login (needs an email on the profile).
  Future<ApiResult> setPassword(String password) async {
    final r = await request(
      'POST',
      '/me/password',
      body: {'password': password},
    );
    if (r.ok && r.data['user'] != null) {
      await saveUserSession(Map<String, dynamic>.from(r.data['user']));
    }
    return r;
  }

  // ---------------------------------------------------------------------------
  //  Profile
  // ---------------------------------------------------------------------------
  /// Fetches the latest profile from the server and updates the saved session.
  Future<Map<String, dynamic>?> refreshProfile() async {
    if (await _getToken() == null) return null;
    final r = await request('GET', '/me');
    if (!r.ok || r.data['user'] == null) return null;
    final user = Map<String, dynamic>.from(r.data['user']);
    await saveUserSession(user);
    return user;
  }

  /// Name only. Email and mobile change through a code to the new one:
  /// [sendEmailCode]/[verifyEmailCode] and [sendPhoneChangeOtp]/[verifyPhoneChange].
  Future<ApiResult> updateProfile({String? fullName}) async {
    final r = await request('PATCH', '/me', body: {'fullName': ?fullName});
    if (r.ok && r.data['user'] != null) {
      await saveUserSession(Map<String, dynamic>.from(r.data['user']));
    }
    return r;
  }

  /// WhatsApp OTP to a NEW mobile number. The number changes only after
  /// [verifyPhoneChange].
  Future<ApiResult> sendPhoneChangeOtp(String phone) =>
      request('POST', '/me/phone/send-otp', body: {'phone': phone});

  Future<ApiResult> verifyPhoneChange(String phone, String otp) async {
    final r = await request(
      'POST',
      '/me/phone/verify',
      body: {'phone': phone, 'otp': otp.trim()},
    );
    if (r.ok && r.data['user'] != null) {
      await saveUserSession(Map<String, dynamic>.from(r.data['user']));
    }
    return r;
  }

  /// Sends the code needed to delete the account: to the user's own
  /// WhatsApp, or to their verified email when there is no mobile.
  /// The reply has `via` ('whatsapp' | 'email') and a masked `to`.
  Future<ApiResult> sendDeleteAccountCode() =>
      request('POST', '/me/delete/send-code', body: const {});

  /// Deletes the account only if [code] (from [sendDeleteAccountCode]) is right.
  /// It is closed at once and erased 24 hours later; logging in before that
  /// can recover it (`code: ACCOUNT_DELETED`, then the login with recover).
  Future<ApiResult> deleteAccount(String code) async {
    final r = await request(
      'DELETE',
      '/me',
      body: {'confirm': 'DELETE', 'otp': code.trim()},
    );
    if (r.ok) await logout();
    return r;
  }

  Future<bool> hasServerSession() async => await _getToken() != null;

  DateTime? _lastWake;

  /// The free server sleeps when nobody uses it for a while and then needs
  /// 15-50 s to start. Calling this early (app start, login screen) lets it
  /// wake up while the user is still typing, so the OTP goes out quickly.
  /// Fire and forget: errors are ignored.
  void wakeServer() {
    final now = DateTime.now();
    if (_lastWake != null && now.difference(_lastWake!).inSeconds < 60) return;
    _lastWake = now;
    _client
        .get(Uri.parse('$_baseUrl/api/app/health'))
        .timeout(const Duration(seconds: 60))
        .then((_) {}, onError: (_) {});
  }

  // ---------------------------------------------------------------------------
  //  Addresses
  // ---------------------------------------------------------------------------
  Future<ApiResult> getAddresses() => request('GET', '/me/addresses');
  Future<ApiResult> addAddress(Map<String, dynamic> address) =>
      request('POST', '/me/addresses', body: address);
  Future<ApiResult> updateAddress(String id, Map<String, dynamic> changes) =>
      request('PATCH', '/me/addresses/$id', body: changes);
  Future<ApiResult> deleteAddress(String id) =>
      request('DELETE', '/me/addresses/$id');

  /// Returns the id of a saved address with the same text and PIN code,
  /// saving a new one when there is none. Throws a message on failure.
  Future<String> ensureAddress({
    required String fullAddress,
    required String postalCode,
    String? fullName,
    String? mobileNumber,
    String? houseFlat,
    String? streetArea,
    String? city,
    String? state,
    double? latitude,
    double? longitude,
  }) async {
    final saved = await getAddresses();
    if (!saved.ok) throw saved.error ?? 'Could not load your addresses.';
    for (final a in (saved.data['addresses'] as List? ?? [])) {
      if (a['full_address'] == fullAddress && a['postal_code'] == postalCode) {
        return a['id'].toString();
      }
    }
    final added = await addAddress({
      'label': 'Other',
      'fullAddress': fullAddress,
      'postalCode': postalCode,
      'fullName': fullName,
      'mobileNumber': mobileNumber,
      'houseFlat': houseFlat,
      'streetArea': streetArea,
      'city': city,
      'state': state,
      'latitude': ?latitude,
      'longitude': ?longitude,
    });
    if (!added.ok) throw added.error ?? 'Could not save the address.';
    return added.data['address']['id'].toString();
  }

  // ---------------------------------------------------------------------------
  //  Catalog
  // ---------------------------------------------------------------------------
  Map<String, String> _q(Map<String, Object?> m) => {
    for (final e in m.entries)
      if (e.value != null && e.value.toString().isNotEmpty)
        e.key: e.value.toString(),
  };

  Future<ApiResult> getCategories({String? kind}) =>
      request('GET', '/categories', query: _q({'kind': kind}));

  /// With lat/lng only shops within [radiusKm] come back, nearest first.
  Future<ApiResult> getShops({
    String? q,
    String? category,
    int page = 1,
    double? lat,
    double? lng,
    double? radiusKm,
  }) => request(
    'GET',
    '/shops',
    query: _q({
      'q': q,
      'category': category,
      'page': page,
      'lat': lat,
      'lng': lng,
      'radiusKm': radiusKm,
    }),
  );
  Future<ApiResult> getShop(String id) => request('GET', '/shops/$id');
  Future<ApiResult> getServices({
    String? q,
    String? category,
    int page = 1,
    String? city,
  }) => request(
    'GET',
    '/services',
    query: _q({'q': q, 'category': category, 'page': page, 'city': city}),
  );
  Future<ApiResult> getService(String id) => request('GET', '/services/$id');

  /// Festival greeting(s) for today, set in the admin panel.
  Future<ApiResult> getTodayFestivals() => request('GET', '/festivals/today');
  /// [when]: 'upcoming' (default, includes ongoing), 'past' or 'all'.
  /// [type]: 'single', 'multi_day' or 'tour'. [sort]: 'soon' or 'recent'.
  Future<ApiResult> getEvents({
    String? q,
    String? category,
    int page = 1,
    int? limit,
    String? city,
    String? when,
    String? type,
    String? sort,
  }) => request(
    'GET',
    '/events',
    query: _q({
      'q': q,
      'category': category,
      'page': page,
      'limit': limit,
      'city': city,
      'when': when,
      'type': type,
      'sort': sort,
    }),
  );

  /// Upcoming events ranked by tickets really booked in the last 30 days.
  /// Empty when nothing has been booked (never made up).
  Future<ApiResult> getTrendingEvents({String? city}) =>
      request('GET', '/events/trending', query: _q({'city': city}));
  Future<ApiResult> getEvent(String id) => request('GET', '/events/$id');
  Future<ApiResult> getProduct(String id) => request('GET', '/products/$id');
  Future<ApiResult> search(String q) =>
      request('GET', '/search', query: {'q': q});

  // ---------------------------------------------------------------------------
  //  Bookings, wallet, saved, reviews, notifications, support
  // ---------------------------------------------------------------------------
  /// Called after a booking is made or cancelled (the phone alert follows).
  static void Function()? onBookingChanged;

  Future<ApiResult> createBooking(Map<String, dynamic> booking) async {
    final r = await request('POST', '/bookings', body: booking);
    if (r.ok) onBookingChanged?.call();
    return r;
  }

  /// Offers of the admin this customer can still use.
  Future<ApiResult> getCoupons(String kind) =>
      request('GET', '/coupons', query: {'kind': kind});
  Future<ApiResult> checkCoupon(String code, String kind, double amount) =>
      request(
        'POST',
        '/coupons/check',
        body: {'code': code, 'kind': kind, 'amount': amount},
      );
  Future<ApiResult> getBookings({String? kind, String? status}) =>
      request('GET', '/bookings', query: _q({'kind': kind, 'status': status}));
  Future<ApiResult> getBooking(String id) => request('GET', '/bookings/$id');
  Future<ApiResult> cancelBooking(String id) async {
    final r = await request('POST', '/bookings/$id/cancel');
    if (r.ok) onBookingChanged?.call();
    return r;
  }

  // ---------------------------------------------------------------------------
  //  Rides and place search
  // ---------------------------------------------------------------------------
  Future<ApiResult> rideQuote(double pLat, double pLng, double dLat, double dLng) =>
      request(
        'GET',
        '/rides/quote',
        query: {
          'pickupLat': '$pLat',
          'pickupLng': '$pLng',
          'dropLat': '$dLat',
          'dropLng': '$dLng',
        },
      );
  Future<ApiResult> bookRide(Map<String, dynamic> body) =>
      request('POST', '/rides', body: body);
  Future<ApiResult> activeRide() => request('GET', '/rides/active');
  Future<ApiResult> getRide(String id) => request('GET', '/rides/$id');
  Future<ApiResult> cancelRide(String id, {String? reason}) =>
      request('POST', '/rides/$id/cancel', body: {'reason': ?reason});
  Future<ApiResult> rateRide(String id, int rating, {String? comment}) =>
      request('POST', '/rides/$id/rate', body: {'rating': rating, 'comment': ?comment});
  Future<ApiResult> rideHistory() => request('GET', '/rides');
  Future<ApiResult> searchPlaces(String q, {double? lat, double? lng}) =>
      request(
        'GET',
        '/places/search',
        query: {'q': q, 'lat': ?lat?.toString(), 'lng': ?lng?.toString()},
      );
  Future<ApiResult> reversePlace(double lat, double lng) => request(
    'GET',
    '/places/reverse',
    query: {'lat': '$lat', 'lng': '$lng'},
  );

  Future<ApiResult> getWallet() => request('GET', '/wallet');

  /// Starts adding money. The same [key] always gives the same payment, so a
  /// double tap or a retry never starts two.
  /// [payFor] says what the money is for (an event ticket, a completed
  /// service): the server books or pays it by itself once the money arrives.
  Future<ApiResult> startTopup(
    double amount,
    String key, {
    Map<String, dynamic>? payFor,
  }) => request(
    'POST',
    '/wallet/topup',
    body: {'amount': amount, 'payFor': ?payFor},
    headers: {'Idempotency-Key': key},
  );
  Future<ApiResult> getPayment(String id) => request('GET', '/payments/$id');
  Future<ApiResult> cancelPayment(String id) =>
      request('POST', '/payments/$id/cancel');
  /// "I have paid": the payment no longer runs out and Passwala checks the bank.
  Future<ApiResult> claimPaid(String id) =>
      request('POST', '/payments/$id/paid');

  /// Pays a completed service from the wallet balance.
  Future<ApiResult> payBooking(String id) =>
      request('POST', '/bookings/$id/pay');
  Future<ApiResult> submitUtr(String id, String utr) =>
      request('POST', '/payments/$id/utr', body: {'utr': utr});
  Future<ApiResult> sandboxPay(String id) =>
      request('POST', '/payments/$id/sandbox-pay');
  Future<ApiResult> lookupReceiver(String phone) =>
      request('GET', '/wallet/lookup', query: {'phone': phone});
  Future<ApiResult> sendMoney(String phone, double amount, String? note) =>
      request(
        'POST',
        '/wallet/transfer',
        body: {'phone': phone, 'amount': amount, 'note': ?note},
      );

  Future<ApiResult> getSaved() => request('GET', '/saved');
  Future<ApiResult> saveItem(String type, String id) =>
      request('POST', '/saved', body: {'itemType': type, 'itemId': id});
  Future<ApiResult> unsaveItem(String type, String id) =>
      request('DELETE', '/saved/$type/$id');

  Future<ApiResult> getReviews(String targetType, String targetId) => request(
    'GET',
    '/reviews',
    query: {'targetType': targetType, 'targetId': targetId},
  );
  Future<ApiResult> addReview(Map<String, dynamic> review) =>
      request('POST', '/reviews', body: review);

  Future<ApiResult> getNotifications() => request('GET', '/notifications');
  Future<ApiResult> markAllNotificationsRead() =>
      request('POST', '/notifications/read-all');

  Future<ApiResult> getSupportTickets() => request('GET', '/support/tickets');
  Future<ApiResult> createSupportTicket(String subject, String description) =>
      request(
        'POST',
        '/support/tickets',
        body: {'subject': subject, 'description': description},
      );

  // ---------------------------------------------------------------------------
  //  Session persistence
  // ---------------------------------------------------------------------------
  Future<void> _saveToken(String token) async {
    _token = token;
    await _secure.write(key: _tokenKey, value: token);
  }

  /// Log out every device signed in to this account (lost phone).
  Future<ApiResult> logoutAllDevices() async {
    final r = await request('POST', '/auth/logout-all');
    if (r.ok) await _clearLocalSession();
    return r;
  }

  Future<void> saveUserSession(Map<String, dynamic> user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('currentUser', jsonEncode(user));
    await prefs.setBool('isLoggedIn', true);
  }

  Future<Map<String, dynamic>?> getCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    final str = prefs.getString('currentUser');
    if (str != null) {
      try {
        return jsonDecode(str) as Map<String, dynamic>;
      } catch (_) {}
    }
    return null;
  }

  /// Logs out at once on this phone, then tells the server in the
  /// background. The app never waits for the server here: a sleeping or
  /// slow server must not make the user tap Log Out again and again.
  Future<void> logout() async {
    final token = await _getToken();
    await _clearLocalSession();
    if (token == null) return;
    unawaited(
      _client
          .post(
            Uri.parse('$_baseUrl/api/app/auth/logout'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(_timeout)
          .then<void>((_) {}, onError: (_) {}),
    );
  }

  Future<void> _clearLocalSession() async {
    _token = null;
    // Another account must not see this one's saved items.
    SavedItemsController.instance.resetLocal();
    try {
      await _secure.delete(key: _tokenKey);
    } catch (e) {
      debugPrint('Secure storage delete failed: $e');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('currentUser');
    await prefs.setBool('isLoggedIn', false);
  }

  Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('isLoggedIn') == true &&
        prefs.getString('currentUser') != null;
  }

  Future<bool> hasSeenOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('hasSeenOnboarding') == true;
  }

  Future<void> markOnboardingSeen() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('hasSeenOnboarding', true);
  }
}
