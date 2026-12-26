import '../models/saved_address_model.dart';
import 'api_service.dart';

/// The logged-in user's own name, mobile and saved addresses, used to fill
/// forms so nothing has to be typed twice.
class MyDetails {
  final String name;
  final String phone; // 10 digits, or empty
  final List<AddressItem> addresses; // the default address comes first

  const MyDetails({this.name = '', this.phone = '', this.addresses = const []});

  /// Last 10 digits of any phone text, or '' when it has fewer.
  static String tenDigits(Object? raw) {
    final d = (raw ?? '').toString().replaceAll(RegExp(r'\D'), '');
    return d.length < 10 ? '' : d.substring(d.length - 10);
  }

  /// The profile saved on this phone. Needs no internet.
  static Future<MyDetails> profile() async {
    final user = await ApiService().getCurrentUser();
    if (user == null) return const MyDetails();
    return MyDetails(
      name: (user['displayName'] ?? user['name'] ?? '').toString().trim(),
      phone: tenDigits(user['phoneNumber'] ?? user['phone']),
    );
  }

  /// Saved addresses from the server. Empty when logged out or offline.
  static Future<List<AddressItem>> savedAddresses() async {
    final api = ApiService();
    if (!await api.hasServerSession()) return const [];
    final r = await api.getAddresses();
    if (!r.ok) return const [];
    return (r.data['addresses'] as List? ?? [])
        .map((a) => AddressItem.fromServer(Map<String, dynamic>.from(a as Map)))
        .toList();
  }
}
