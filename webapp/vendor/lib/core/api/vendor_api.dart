import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart' show XFile;
import '../services/secure_client.dart';
import 'saved_replies.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A problem the vendor should see, in plain words.
class VendorApiException implements Exception {
  final String message;
  final int? status;

  /// The server's whole reply (e.g. `code`, `ticket`), when there was one.
  final Map<String, dynamic> data;

  const VendorApiException(this.message, {this.status, this.data = const {}});

  String? get code => data['code'] as String?;

  @override
  String toString() => message;
}

/// The logged-in business account, as the server sends it.
class VendorProfile {
  final String id;
  final String phone;
  final String? email;
  final String name;
  final String businessName;

  /// "shop" | "service" | "event"
  final String vendorType;
  final String? gstNumber;
  final String? licenceNumber;
  final String? aadhaarLast4;

  /// Aadhaar checked from the UIDAI-signed QR on the card (not just typed).
  final bool aadhaarVerified;
  final String? aadhaarVerifiedName;

  /// Business address; null until one is saved.
  final String? addressLine;
  final String? city;
  final String? state;
  final String? pincode;
  final String status;
  final bool hasPassword;
  final bool emailVerified;

  /// Business photo (a link from [VendorApi.uploadPhoto]).
  final String? photoUrl;

  /// How much of the profile is filled (0-100) and which steps are missing:
  /// owner, business, address, identity, email, photo.
  final int profilePercent;
  final List<String> missingSteps;

  /// "incomplete" → "pending" (Passwala checks it) → "approved".
  final String approvalState;
  final DateTime? submittedAt;

  /// When a waiting account opens by itself if no admin approved it.
  final DateTime? autoApproveAt;

  /// "admin" | "auto" once approved.
  final String? approvedBy;
  final int autoApproveMinutes;

  /// Rider accounts only: "bike" | "auto" | "car", the number plate, and
  /// whether the rider is taking trips now.
  final String? vehicleType;
  final String? vehicleNumber;
  final bool riderOnline;

  /// Bank details on file (the account number is only the last 4 digits).
  final Map<String, dynamic>? bank;

  bool get isRider => vendorType == 'rider';
  bool get isApproved => approvalState == 'approved';
  bool get isWaiting => approvalState == 'pending';

  /// Home opens only with a 100% profile that Passwala has approved.
  bool get canOpenHome => isApproved && profilePercent >= 100;

  const VendorProfile({
    required this.id,
    required this.phone,
    this.email,
    required this.name,
    required this.businessName,
    required this.vendorType,
    this.gstNumber,
    this.licenceNumber,
    this.aadhaarLast4,
    this.aadhaarVerified = false,
    this.aadhaarVerifiedName,
    this.addressLine,
    this.city,
    this.state,
    this.pincode,
    this.status = 'active',
    this.hasPassword = false,
    this.emailVerified = false,
    this.photoUrl,
    this.profilePercent = 0,
    this.missingSteps = const [],
    this.approvalState = 'incomplete',
    this.submittedAt,
    this.autoApproveAt,
    this.approvedBy,
    this.autoApproveMinutes = 30,
    this.vehicleType,
    this.vehicleNumber,
    this.riderOnline = false,
    this.bank,
  });

  factory VendorProfile.fromJson(Map<String, dynamic> j) => VendorProfile(
    id: '${j['id']}',
    phone: '${j['phone'] ?? ''}',
    email: j['email'] as String?,
    name: '${j['name'] ?? ''}',
    businessName: '${j['businessName'] ?? ''}',
    vendorType: '${j['vendorType'] ?? 'shop'}',
    gstNumber: j['gstNumber'] as String?,
    licenceNumber: j['licenceNumber'] as String?,
    aadhaarLast4: j['aadhaarLast4'] as String?,
    aadhaarVerified: j['aadhaarVerified'] == true,
    aadhaarVerifiedName: j['aadhaarVerifiedName'] as String?,
    addressLine: (j['address'] as Map?)?['addressLine'] as String?,
    city: (j['address'] as Map?)?['city'] as String?,
    state: (j['address'] as Map?)?['state'] as String?,
    pincode: (j['address'] as Map?)?['pincode'] as String?,
    status: '${j['status'] ?? 'active'}',
    hasPassword: j['hasPassword'] == true,
    emailVerified: j['emailVerified'] == true,
    photoUrl: j['photoUrl'] as String?,
    profilePercent:
        ((j['profile'] as Map?)?['percent'] as num?)?.round() ?? 0,
    missingSteps: [
      for (final s in ((j['profile'] as Map?)?['missing'] as List?) ?? const [])
        '$s',
    ],
    // Never guess "approved": without the server's word the account waits.
    approvalState: '${(j['approval'] as Map?)?['state'] ?? 'incomplete'}',
    submittedAt: DateTime.tryParse(
      '${(j['approval'] as Map?)?['submittedAt'] ?? ''}',
    ),
    autoApproveAt: DateTime.tryParse(
      '${(j['approval'] as Map?)?['autoApproveAt'] ?? ''}',
    ),
    approvedBy: (j['approval'] as Map?)?['approvedBy'] as String?,
    autoApproveMinutes:
        ((j['approval'] as Map?)?['autoApproveMinutes'] as num?)?.round() ?? 30,
    vehicleType: (j['rider'] as Map?)?['vehicleType'] as String?,
    vehicleNumber: (j['rider'] as Map?)?['vehicleNumber'] as String?,
    riderOnline: (j['rider'] as Map?)?['online'] == true,
    bank: ((j['rider'] as Map?)?['bank'] as Map?)?.cast<String, dynamic>(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'phone': phone,
    'email': email,
    'name': name,
    'businessName': businessName,
    'vendorType': vendorType,
    'gstNumber': gstNumber,
    'licenceNumber': licenceNumber,
    'aadhaarLast4': aadhaarLast4,
    'aadhaarVerified': aadhaarVerified,
    'aadhaarVerifiedName': aadhaarVerifiedName,
    'address': addressLine == null
        ? null
        : {
            'addressLine': addressLine,
            'city': city,
            'state': state,
            'pincode': pincode,
          },
    'status': status,
    'hasPassword': hasPassword,
    'emailVerified': emailVerified,
    'photoUrl': photoUrl,
    'profile': {'percent': profilePercent, 'missing': missingSteps},
    'approval': {
      'state': approvalState,
      'submittedAt': submittedAt?.toIso8601String(),
      'autoApproveAt': autoApproveAt?.toIso8601String(),
      'approvedBy': approvedBy,
      'autoApproveMinutes': autoApproveMinutes,
    },
    'rider': isRider
        ? {
            'vehicleType': vehicleType,
            'vehicleNumber': vehicleNumber,
            'online': riderOnline,
            'bank': bank,
          }
        : null,
  };
}

/// Talks to the Passwala vendor server (vendor/backend, on Render).
/// Keeps the login on this phone so the app opens straight to the dashboard.
class VendorApi extends ChangeNotifier {
  VendorApi._();
  static final VendorApi instance = VendorApi._();

  static const String productionBaseUrl =
      'https://passwala-vendor-api.onrender.com/api/vendor';

  /// Build-time override, e.g. a server on your PC:
  /// flutter run --dart-define=VENDOR_API_URL=http://192.168.1.5:5060/api/vendor
  static const String _override = String.fromEnvironment('VENDOR_API_URL');

  static DateTime? _lastWake;

  /// The free server sleeps when unused and needs 15-50 s to start. Call
  /// this early (app start) so it is awake by the time the vendor asks for
  /// an OTP. Fire and forget: errors are ignored.
  static void wakeServer() {
    final now = DateTime.now();
    if (_lastWake != null && now.difference(_lastWake!).inSeconds < 60) return;
    _lastWake = now;
    instance.client
        .get(Uri.parse('$baseUrl/health'))
        .timeout(const Duration(seconds: 60))
        .then((_) {}, onError: (_) {});
  }

  /// A release app always talks to the real server: no build option or
  /// saved value can point it somewhere else.
  /// The web app is served by its own server (backend/src/web.js), so there it
  /// is the address the site was opened from.
  static String get baseUrl => (!kReleaseMode && _override.isNotEmpty)
      ? _override
      : kIsWeb
      ? '${Uri.base.origin}/api/vendor'
      : productionBaseUrl;

  static const _tokenKey = 'vendor_token';
  static const _profileKey = 'vendor_profile';

  // Render's free plan sleeps when idle; the first call can take ~50 s.
  static const _timeout = Duration(seconds: 70);

  String? _token;
  VendorProfile? _profile;

  /// Network client; tests swap in a fake one.
  @visibleForTesting
  http.Client client = createApiClient();

  String? get token => _token;
  VendorProfile? get profile => _profile;
  bool get isLoggedIn => _token != null && _profile != null;

  // The login token lives in Android Keystore-backed encrypted storage,
  // never in plain SharedPreferences.
  static const _secure = FlutterSecureStorage();
  static const _deviceKey = 'device_id';

  /// Random id for this install, sent as X-Device-Id. One phone per business
  /// account at a time is enforced with it.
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

  Future<String?> _readToken(SharedPreferences prefs) async {
    final old = prefs.getString(_tokenKey);
    try {
      final saved = await _secure.read(key: _tokenKey);
      if (saved != null) return saved;
      if (old != null) {
        // Older app versions kept it in plain storage: move it.
        await _secure.write(key: _tokenKey, value: old);
        await prefs.remove(_tokenKey);
      }
    } catch (_) {
      // Secure storage not available: keep working with the old copy.
    }
    return old;
  }

  /// Reads the saved login. Call once at start-up.
  Future<void> restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _token = await _readToken(prefs);
      final raw = prefs.getString(_profileKey);
      if (raw != null) {
        _profile = VendorProfile.fromJson(
          jsonDecode(raw) as Map<String, dynamic>,
        );
      }
      if (_profile == null) _token = null;
    } catch (_) {
      _token = null;
      _profile = null;
    }
  }

  Future<void> _saveSession(String token, VendorProfile profile) async {
    _token = token;
    _profile = profile;
    notifyListeners();
    try {
      await _secure.write(key: _tokenKey, value: token);
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_profileKey, jsonEncode(profile.toJson()));
    } catch (_) {}
  }

  Future<void> _saveProfile(VendorProfile profile) async {
    _profile = profile;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_profileKey, jsonEncode(profile.toJson()));
    } catch (_) {}
  }

  Future<void> clearSession() async {
    _token = null;
    _profile = null;
    notifyListeners();
    await SavedReplies.clear();
    try {
      await _secure.delete(key: _tokenKey);
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_tokenKey);
      await prefs.remove(_profileKey);
    } catch (_) {}
  }

  // ------------------------------------------------------------------ core
  /// The vendor's own lists: they may show their saved copy while the server
  /// wakes up. Orders and money never do.
  static final _savable = RegExp(
    r'^/(shops|services|events|dashboard|shops/[^/]+/products)$',
  );

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
    bool auth = true,
  }) async {
    Future<Map<String, dynamic>> load() =>
        _request(method, path, body: body, query: query, auth: auth);
    if (method == 'GET' && _savable.hasMatch(path) && _profile != null) {
      return SavedReplies.get(
        '${_profile!.id}$path?${query ?? ''}',
        load: load,
        dataOf: (d) => d,
        saved: (d) => d,
      );
    }
    // A change makes the saved lists old.
    if (method != 'GET' && isLoggedIn) await SavedReplies.clear();
    return load();
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
    bool auth = true,
  }) async {
    var uri = Uri.parse('$baseUrl$path');
    if (query != null && query.isNotEmpty) {
      uri = uri.replace(queryParameters: query);
    }
    final deviceId = await _deviceId();
    final headers = <String, String>{
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
      if (auth && _token != null) 'Authorization': 'Bearer $_token',
      if (deviceId.isNotEmpty) 'X-Device-Id': deviceId,
    };

    http.Response res;
    try {
      final encoded = body == null ? null : jsonEncode(body);
      switch (method) {
        case 'GET':
          res = await client.get(uri, headers: headers).timeout(_timeout);
          break;
        case 'POST':
          res = await client
              .post(uri, headers: headers, body: encoded)
              .timeout(_timeout);
          break;
        case 'PATCH':
          res = await client
              .patch(uri, headers: headers, body: encoded)
              .timeout(_timeout);
          break;
        case 'PUT':
          res = await client
              .put(uri, headers: headers, body: encoded)
              .timeout(_timeout);
          break;
        case 'DELETE':
          res = await client
              .delete(uri, headers: headers, body: encoded)
              .timeout(_timeout);
          break;
        default:
          throw ArgumentError(method);
      }
    } on TimeoutException {
      throw const VendorApiException(
        'The server is taking too long. Please check your internet and try again.',
      );
    } on SocketException {
      throw const VendorApiException(
        'No internet connection. Please check your network and try again.',
      );
    } on http.ClientException {
      throw const VendorApiException(
        'Could not reach the server. Please try again.',
      );
    }

    Map<String, dynamic> data;
    try {
      final decoded = jsonDecode(res.body);
      data = decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    } catch (_) {
      data = <String, dynamic>{};
    }

    final ok = res.statusCode >= 200 && res.statusCode < 300;
    if (ok && data['success'] != false) return data;

    if (res.statusCode == 401 && auth && _token != null) {
      await clearSession();
    }
    final msg = data['error'] ?? data['message'];
    throw VendorApiException(
      msg is String && msg.isNotEmpty
          ? msg
          : 'Something went wrong (${res.statusCode}). Please try again.',
      status: res.statusCode,
      data: data,
    );
  }

  List<Map<String, dynamic>> _list(dynamic v) => v is List
      ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : const [];

  Map<String, dynamic> _map(dynamic v) =>
      v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

  // ------------------------------------------------------------------ auth
  /// Sends a WhatsApp OTP. [purpose] is "login" or "register".
  /// For sign-up, [registration] is checked before the OTP goes out.
  Future<void> sendOtp(
    String phone, {
    String purpose = 'login',
    Map<String, dynamic>? registration,
    String? vendorType,
  }) async {
    await _send(
      'POST',
      '/auth/send-otp',
      auth: false,
      body: {
        'phone': phone,
        'purpose': purpose,
        'registration': ?registration,
        'vendorType': ?vendorType,
      },
    );
  }

  /// Checks the OTP; logs in (or creates the account when [registration]
  /// is given) and saves the login on this phone.
  Future<VendorProfile> verifyOtp(
    String phone,
    String otp, {
    Map<String, dynamic>? registration,
    bool replaceOtherDevice = false,
    bool recover = false,
  }) async {
    final data = await _send(
      'POST',
      '/auth/verify-otp',
      auth: false,
      body: {
        'phone': phone,
        'otp': otp,
        'registration': ?registration,
        if (replaceOtherDevice) 'replaceOtherDevice': true,
        if (recover) 'recover': true,
      },
    );
    final profile = VendorProfile.fromJson(_map(data['vendor']));
    await _saveSession('${data['token']}', profile);
    return profile;
  }

  Future<VendorProfile> loginWithEmail(
    String email,
    String password, {
    bool replaceOtherDevice = false,
    bool recover = false,
  }) async {
    final data = await _send(
      'POST',
      '/auth/login-email',
      auth: false,
      body: {
        'email': email,
        'password': password,
        if (replaceOtherDevice) 'replaceOtherDevice': true,
        if (recover) 'recover': true,
      },
    );
    final profile = VendorProfile.fromJson(_map(data['vendor']));
    await _saveSession('${data['token']}', profile);
    return profile;
  }

  Future<void> logout() async {
    try {
      if (_token != null) {
        await _send('POST', '/auth/logout').timeout(const Duration(seconds: 8));
      }
    } catch (_) {
      // Logged out on this phone either way.
    }
    await clearSession();
  }

  /// Sends the delete-account code on WhatsApp; returns the masked number.
  Future<String> sendDeleteCode() async {
    final data = await _send('POST', '/me/delete/send-code');
    return '${data['to'] ?? 'your number'}';
  }

  /// Deletes the business account (needs the WhatsApp code). It is closed at
  /// once and erased 24 hours later; logging in before that can recover it.
  Future<void> deleteAccount(String otp) async {
    await _send('DELETE', '/me', body: {'otp': otp});
    await clearSession();
  }

  // --------------------------------------------------------------- profile
  Future<VendorProfile> refreshProfile() async {
    final data = await _send('GET', '/me');
    final vendor = _map(data['vendor']);
    if (vendor.isEmpty) {
      throw const VendorApiException('Something went wrong. Please try again.');
    }
    final p = VendorProfile.fromJson(vendor);
    await _saveProfile(p);
    return p;
  }

  Future<VendorProfile> updateProfile(Map<String, dynamic> patch) async {
    final data = await _send('PATCH', '/me', body: patch);
    final p = VendorProfile.fromJson(_map(data['vendor']));
    await _saveProfile(p);
    return p;
  }

  // ------------------------------------------------------------- rider
  /// Rider accounts: go online or offline. Returns the updated profile.
  Future<VendorProfile> setRiderOnline(bool online) async {
    final data = await _send('POST', '/rider/online', body: {'online': online});
    final p = VendorProfile.fromJson(_map(data['vendor']));
    await _saveProfile(p);
    return p;
  }

  /// Rider accounts: today's numbers and whether trips are live yet.
  Future<Map<String, dynamic>> riderMe() => _send('GET', '/rider/me');

  /// Real places that match the typed text (for the business location map).
  Future<List<Map<String, dynamic>>> searchPlaces(
    String q, {
    double? lat,
    double? lng,
  }) async => _list(
    (await _send(
      'GET',
      '/places/search',
      query: {'q': q, 'lat': ?lat?.toString(), 'lng': ?lng?.toString()},
    ))['places'],
  );

  /// The address of a tapped point.
  Future<Map<String, dynamic>> reversePlace(double lat, double lng) async =>
      Map<String, dynamic>.from(
        (await _send(
              'GET',
              '/places/reverse',
              query: {'lat': '$lat', 'lng': '$lng'},
            ))['place']
            as Map,
      );

  /// Rider accounts: finished and cancelled trips.
  Future<List<Map<String, dynamic>>> riderTrips() async =>
      _list((await _send('GET', '/rider/trips'))['trips']);

  /// Open ride requests for this rider's vehicle, nearest first.
  Future<List<Map<String, dynamic>>> riderRequests({
    double? lat,
    double? lng,
  }) async => _list(
    (await _send(
      'GET',
      '/rider/requests',
      query: {'lat': ?lat?.toString(), 'lng': ?lng?.toString()},
    ))['requests'],
  );

  /// The ride this rider is doing now, or null.
  Future<Map<String, dynamic>?> riderActive() async {
    final r = (await _send('GET', '/rider/active'))['ride'];
    return r is Map ? Map<String, dynamic>.from(r) : null;
  }

  Future<Map<String, dynamic>> riderAccept(String rideId) async =>
      _map((await _send('POST', '/rider/rides/$rideId/accept', body: {}))['ride']);

  /// [status] is "arrived", "started" (with the customer's [otp]) or "completed".
  Future<Map<String, dynamic>> riderRideStatus(
    String rideId,
    String status, {
    String? otp,
  }) async => _map(
    (await _send(
      'POST',
      '/rider/rides/$rideId/status',
      body: {'status': status, 'otp': ?otp},
    ))['ride'],
  );

  /// Rider plans to choose from, the plan running now, and where to pay.
  Future<Map<String, dynamic>> riderPlans() => _send('GET', '/rider/plans');

  /// Asks for a plan. The rider pays Passwala by UPI; the admin then starts it.
  Future<void> riderChoosePlan(String planId, {String? utr}) async {
    await _send('POST', '/rider/plan', body: {'planId': planId, 'utr': ?utr});
  }

  /// Changes the bank account (the full number is needed again).
  Future<VendorProfile> riderChangeBank(Map<String, dynamic> bank) async {
    final data = await _send('PATCH', '/rider/bank', body: bank);
    final p = VendorProfile.fromJson(_map(data['vendor']));
    await _saveProfile(p);
    return p;
  }

  /// Gives a ride back before the trip starts.
  Future<void> riderLeaveRide(String rideId) async {
    await _send('POST', '/rider/rides/$rideId/cancel', body: {});
  }

  // ------------------------------------------------- several businesses
  /// All businesses under this login (the first one and the added ones).
  Future<List<VendorAccountInfo>> accounts() async {
    final data = await _send('GET', '/accounts');
    return _list(data['accounts']).map(VendorAccountInfo.fromJson).toList();
  }

  /// Adds another business (shop, service or event). Returns its id; switch to
  /// it with [switchAccount]. It still needs its photo and a submit, then it
  /// opens by admin approval or by itself after the waiting time.
  Future<String> addBusiness({
    required String vendorType,
    required String businessName,
    required String addressLine,
    required String city,
    String? state,
    required String pincode,
  }) async {
    final data = await _send(
      'POST',
      '/accounts',
      body: {
        'vendorType': vendorType,
        'businessName': businessName,
        'address': {
          'addressLine': addressLine,
          'city': city,
          'state': ?state,
          'pincode': pincode,
        },
      },
    );
    return '${_map(data['vendor'])['id']}';
  }

  /// Opens another of this login's businesses on this phone.
  /// Brings back an extra business that was deleted less than 24 hours ago.
  Future<void> recoverBusiness(String id) =>
      _send('POST', '/accounts/$id/recover');

  Future<VendorProfile> switchAccount(String id) async {
    final data = await _send('POST', '/accounts/$id/switch');
    final profile = VendorProfile.fromJson(_map(data['vendor']));
    await _saveSession('${data['token']}', profile);
    return profile;
  }

  /// Sends the finished (100%) profile to Passwala for approval.
  /// Verifies the owner's Aadhaar from the scanned Secure QR on the card.
  Future<VendorProfile> verifyAadhaarQr(String qr) async {
    final data = await _send('POST', '/me/aadhaar/qr', body: {'qr': qr});
    final p = VendorProfile.fromJson(_map(data['vendor']));
    await _saveProfile(p);
    return p;
  }

  Future<VendorProfile> submitProfile() async {
    final data = await _send('POST', '/me/submit');
    final p = VendorProfile.fromJson(_map(data['vendor']));
    await _saveProfile(p);
    return p;
  }

  Future<VendorProfile> setPassword(String password) async {
    final data = await _send(
      'POST',
      '/me/password',
      body: {'password': password},
    );
    final p = VendorProfile.fromJson(_map(data['vendor']));
    await _saveProfile(p);
    return p;
  }

  /// Mails a 6 digit code. With [email] (a new address) the code goes there
  /// and the account keeps the old email until [verifyEmailCode] succeeds.
  /// Returns the server's answer (a local test server includes the code).
  Future<Map<String, dynamic>> sendEmailCode({String? email}) => _send(
    'POST',
    '/me/email/send-code',
    body: email == null ? null : {'email': email.trim()},
  );

  Future<VendorProfile> verifyEmailCode(String code, {String? email}) async {
    final data = await _send(
      'POST',
      '/me/email/verify',
      body: {'code': code, 'email': ?email?.trim()},
    );
    final p = VendorProfile.fromJson(_map(data['vendor']));
    await _saveProfile(p);
    return p;
  }

  /// WhatsApp OTP to a NEW mobile number; it changes only after
  /// [verifyPhoneChange].
  Future<Map<String, dynamic>> sendPhoneChangeOtp(String phone) =>
      _send('POST', '/me/phone/send-otp', body: {'phone': phone});

  Future<VendorProfile> verifyPhoneChange(String phone, String otp) async {
    final data = await _send(
      'POST',
      '/me/phone/verify',
      body: {'phone': phone, 'otp': otp},
    );
    final p = VendorProfile.fromJson(_map(data['vendor']));
    await _saveProfile(p);
    return p;
  }

  // -------------------------------------------------------------- listings
  /// Passwala categories of one kind: "shop" | "service" | "event".
  Future<List<Map<String, dynamic>>> categories(String kind) async {
    final data = await _send('GET', '/categories', query: {'kind': kind});
    return _list(data['categories']);
  }

  Future<List<Map<String, dynamic>>> shops() async =>
      _list((await _send('GET', '/shops'))['shops']);

  Future<Map<String, dynamic>> createShop(Map<String, dynamic> body) async =>
      _map((await _send('POST', '/shops', body: body))['shop']);

  Future<Map<String, dynamic>> updateShop(
    String id,
    Map<String, dynamic> body,
  ) async => _map((await _send('PATCH', '/shops/$id', body: body))['shop']);

  Future<List<Map<String, dynamic>>> shopProducts(String shopId) async =>
      _list((await _send('GET', '/shops/$shopId/products'))['products']);

  Future<Map<String, dynamic>> createProduct(
    String shopId,
    Map<String, dynamic> body,
  ) async => _map(
    (await _send('POST', '/shops/$shopId/products', body: body))['product'],
  );

  Future<Map<String, dynamic>> updateProduct(
    String id,
    Map<String, dynamic> body,
  ) async =>
      _map((await _send('PATCH', '/products/$id', body: body))['product']);

  Future<void> deleteProduct(String id) async {
    await _send('DELETE', '/products/$id');
  }

  Future<List<Map<String, dynamic>>> services() async =>
      _list((await _send('GET', '/services'))['services']);

  Future<Map<String, dynamic>> createService(Map<String, dynamic> body) async =>
      _map((await _send('POST', '/services', body: body))['service']);

  Future<Map<String, dynamic>> updateService(
    String id,
    Map<String, dynamic> body,
  ) async =>
      _map((await _send('PATCH', '/services/$id', body: body))['service']);

  Future<void> deleteService(String id) async {
    await _send('DELETE', '/services/$id');
  }

  Future<List<Map<String, dynamic>>> events() async =>
      _list((await _send('GET', '/events'))['events']);

  Future<Map<String, dynamic>> createEvent(Map<String, dynamic> body) async =>
      _map((await _send('POST', '/events', body: body))['event']);

  Future<Map<String, dynamic>> updateEvent(
    String id,
    Map<String, dynamic> body,
  ) async => _map((await _send('PATCH', '/events/$id', body: body))['event']);

  /// Replaces the dates of a multi-day or tour event.
  Future<List<Map<String, dynamic>>> setEventDates(
    String eventId,
    List<Map<String, dynamic>> dates,
  ) async {
    final data = await _send(
      'PUT',
      '/events/$eventId/dates',
      body: {'dates': dates},
    );
    return (data['dates'] as List? ?? [])
        .map((t) => Map<String, dynamic>.from(t as Map))
        .toList();
  }

  /// Replaces the ticket types of an event (price and seats each).
  Future<List<Map<String, dynamic>>> setEventTickets(
    String eventId,
    List<Map<String, dynamic>> tickets,
  ) async {
    final data = await _send(
      'PUT',
      '/events/$eventId/tickets',
      body: {'tickets': tickets},
    );
    return (data['tickets'] as List? ?? [])
        .map((t) => Map<String, dynamic>.from(t as Map))
        .toList();
  }

  /// Removing an event cancels it: its tickets are cancelled and refunded.
  Future<void> deleteEvent(String id) async {
    await _send('DELETE', '/events/$id');
  }

  /// Cancels an event; every open ticket is cancelled and Passwala Pay
  /// payments are refunded. Returns the event.
  Future<Map<String, dynamic>> cancelEvent(String id, {String? reason}) async =>
      _map(
        (await _send(
          'POST',
          '/events/$id/cancel',
          body: {'reason': ?reason},
        ))['event'],
      );

  // ---------------------------------------------------------------- orders
  Future<List<Map<String, dynamic>>> orders() async =>
      _list((await _send('GET', '/orders', query: {'limit': '100'}))['orders']);

  /// [status]: confirmed | in_progress | completed | cancelled
  Future<Map<String, dynamic>> setOrderStatus(
    String id,
    String status, {
    String? reason,
  }) async => _map(
    (await _send(
      'PATCH',
      '/orders/$id/status',
      body: {'status': status, 'reason': ?reason},
    ))['order'],
  );

  /// A completed service was paid in cash.
  Future<Map<String, dynamic>> cashReceived(String id) async =>
      _map((await _send('POST', '/orders/$id/cash-received'))['order']);

  /// Real dashboard numbers: bookings per day (orders / services / tickets /
  /// revenue) and, per event, tickets sold, revenue and seats left.
  Future<Map<String, dynamic>> stats({int days = 30}) async =>
      _send('GET', '/stats', query: {'days': '$days'});

  /// Moves a service booking to a new time (customer is notified).
  Future<Map<String, dynamic>> rescheduleOrder(
    String id,
    DateTime when, {
    String? reason,
  }) async => _map(
    (await _send(
      'PATCH',
      '/orders/$id/reschedule',
      body: {
        'scheduledAt': when.toUtc().toIso8601String(),
        'reason': ?reason,
      },
    ))['order'],
  );

  // ------------------------------------------------------- event entry (QR)
  /// Today's festival (its colours are used in the app), or null.
  Future<Map<String, dynamic>?> todayFestival() async {
    final list = _list(
      (await _send('GET', '/festivals/today', auth: false))['festivals'],
    );
    return list.isEmpty ? null : list.first;
  }

  /// Looks at a ticket (QR text or Booking ID) without using it.
  Future<Map<String, dynamic>> lookupTicket(String code) async => _map(
    (await _send('POST', '/tickets/lookup', body: {'code': code}))['ticket'],
  );

  /// Lets the ticket holder in. Throws [VendorApiException] with `code`
  /// ALREADY_USED, CANCELLED or NOT_FOUND (and `data['ticket']` when known).
  Future<Map<String, dynamic>> checkInTicket(String code) async => _map(
    (await _send('POST', '/tickets/check-in', body: {'code': code}))['ticket'],
  );

  // ----------------------------------------------------------------- team
  Future<List<Map<String, dynamic>>> teamMembers() async =>
      _list((await _send('GET', '/team'))['members']);

  Future<Map<String, dynamic>> addTeamMember(Map<String, dynamic> body) async =>
      _map((await _send('POST', '/team', body: body))['member']);

  Future<Map<String, dynamic>> updateTeamMember(
    String id,
    Map<String, dynamic> body,
  ) async => _map((await _send('PATCH', '/team/$id', body: body))['member']);

  Future<void> removeTeamMember(String id) async {
    await _send('DELETE', '/team/$id');
  }

  Future<Map<String, dynamic>> dashboard() async =>
      _map((await _send('GET', '/dashboard'))['dashboard']);

  // ---------------------------------------------------------------- earnings
  /// Balance, history and withdrawals of this business (Passwala Pay).
  Future<Map<String, dynamic>> wallet() async =>
      _map(await _send('GET', '/wallet'));

  /// Asks to withdraw [amount] to the business's own UPI ID.
  Future<Map<String, dynamic>> requestPayout(
    double amount,
    String upiId,
  ) async => _map(
    await _send(
      'POST',
      '/wallet/payout',
      body: {'amount': amount, 'upiId': upiId},
    ),
  );

  // ---------------------------------------------------------------- photos
  /// Uploads a photo from this phone and returns its web link.
  /// Links (already uploaded) are returned as they are.
  Future<String?> uploadPhoto(String? pathOrUrl) async {
    if (pathOrUrl == null || pathOrUrl.isEmpty) return null;
    if (pathOrUrl.startsWith('http')) return pathOrUrl;
    final Uint8List bytes;
    if (kIsWeb) {
      // A photo picked in the browser: a blob: address.
      bytes = await XFile(pathOrUrl).readAsBytes();
    } else {
      final file = File(pathOrUrl);
      if (!file.existsSync()) return null;
      bytes = await file.readAsBytes();
    }
    if (bytes.length > 2 * 1024 * 1024) {
      throw const VendorApiException(
        'Photo is too large. Please use one under 2 MB.',
      );
    }
    final data = await _send(
      'POST',
      '/uploads',
      body: {'image': base64Encode(bytes)},
    );
    return data['url'] as String?;
  }
}

/// One business under the logged-in login (see [VendorApi.accounts]).
class VendorAccountInfo {
  final String id;
  final String businessName;

  /// "shop" | "service" | "event"
  final String vendorType;
  final String? city;
  final bool isMain;
  final bool isCurrent;

  /// "incomplete" | "pending" | "approved"
  final String approval;
  final DateTime? autoApproveAt;

  /// Deleted, and can be recovered until this time (null = not deleted).
  final DateTime? recoverUntil;

  const VendorAccountInfo({
    required this.id,
    required this.businessName,
    required this.vendorType,
    this.city,
    required this.isMain,
    required this.isCurrent,
    required this.approval,
    this.autoApproveAt,
    this.recoverUntil,
  });

  factory VendorAccountInfo.fromJson(Map<String, dynamic> j) =>
      VendorAccountInfo(
        id: '${j['id']}',
        businessName: '${j['businessName'] ?? ''}',
        vendorType: '${j['vendorType'] ?? 'shop'}',
        city: j['city'] as String?,
        isMain: j['isMain'] == true,
        isCurrent: j['isCurrent'] == true,
        approval: '${j['approval'] ?? 'incomplete'}',
        autoApproveAt: j['autoApproveAt'] == null
            ? null
            : DateTime.tryParse('${j['autoApproveAt']}')?.toLocal(),
        recoverUntil: DateTime.tryParse('${j['recoverUntil'] ?? ''}')?.toLocal(),
      );
}
