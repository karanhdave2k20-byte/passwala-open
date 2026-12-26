import 'package:flutter/foundation.dart';

import '../api/vendor_api.dart';

/// In a browser our photos must come from the site's own address: another
/// address is refused by the browser. On a phone the link stays as it is.
String webPhotoUrl(String url) {
  if (!kIsWeb) return url;
  final m = RegExp(
    r'^https?://[^/]+/api/(?:app|vendor)/media/([0-9a-fA-F-]{36})',
  ).firstMatch(url);
  return m == null ? url : '${VendorApi.baseUrl}/media/${m[1]}';
}
