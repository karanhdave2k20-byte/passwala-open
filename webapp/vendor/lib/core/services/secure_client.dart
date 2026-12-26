import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

import 'pinned_roots.dart';

/// The network client for the Passwala server. A release app trusts only the
/// certificate authorities in [pinnedRootPems], not the phone's whole list, so
/// a certificate added to the phone (a "man in the middle" proxy) is refused.
/// Debug builds and tests use the normal client.
http.Client createApiClient() {
  if (!kReleaseMode || kIsWeb) return http.Client();
  final context = SecurityContext(withTrustedRoots: false);
  for (final pem in pinnedRootPems) {
    context.setTrustedCertificatesBytes(utf8.encode(pem));
  }
  final inner = HttpClient(context: context)
    ..badCertificateCallback = (cert, host, port) => false;
  return IOClient(inner);
}
