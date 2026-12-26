import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:flutter/services.dart';

import '../i18n/app_i18n.dart';
import '../models/event_model.dart';
import '../screens/event_details_screen.dart';
import 'api_service.dart';
import '../widgets/site.dart';

/// Shared links → the right page in the app.
///
/// Event links: `https://passwala-app-api.onrender.com/e/<id>` (App Link) and
/// `passwala://event/<id>` (share page button). The link that opened the app
/// waits until Home is showing ([openPending], called by Home); links that
/// arrive while the app is open are opened straight away.
class DeepLinks {
  DeepLinks._();

  static const _channel = MethodChannel('passwala/links');

  /// The app's navigator (set on MaterialApp.navigatorKey).
  static final navigatorKey = GlobalKey<NavigatorState>();

  static String? _pendingEventId;
  static String? _pendingPage;
  static bool _homeReady = false;

  /// The event id in a shared link, or null.
  static String? eventIdOf(String link) {
    final uri = Uri.tryParse(link.trim());
    if (uri == null) return null;
    String? id;
    if (uri.scheme == 'passwala' && uri.host == 'event') {
      id = uri.pathSegments.isNotEmpty ? uri.pathSegments.first : null;
    } else if ((uri.scheme == 'https' || uri.scheme == 'http') &&
        uri.pathSegments.length >= 2 &&
        uri.pathSegments.first == 'e') {
      id = uri.pathSegments[1];
    }
    return id != null && RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(id) ? id : null;
  }

  /// The link people share for an event.
  static String eventLink(String eventId) =>
      '${ApiService.siteBaseUrl}/e/$eventId';

  /// Starts listening. Call once from main().
  static Future<void> init() async {
    if (kIsWeb) {
      // The share page (/e/<id>) opens the web app with ?event=<id>.
      // After a refresh the page in the address opens again (#/events).
      _pendingPage = Uri.base.fragment;
      final id = Uri.base.queryParameters['event'];
      if (id != null) _handle('passwala://event/$id');
      return;
    }
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onLink' && call.arguments is String) {
        _handle(call.arguments as String);
      }
    });
    try {
      final first = await _channel.invokeMethod<String>('getInitialLink');
      if (first != null) _handle(first);
    } on MissingPluginException {
      // Tests / platforms without the Android side.
    } on PlatformException {
      // Ignore: the app simply opens normally.
    }
  }

  static void _handle(String link) {
    final id = eventIdOf(link);
    if (id == null) return;
    if (_homeReady) {
      _openEvent(id);
    } else {
      _pendingEventId = id;
    }
  }

  /// Called by Home once it is on screen: opens a link that started the app.
  static void openPending() {
    _homeReady = true;
    final id = _pendingEventId;
    _pendingEventId = null;
    final page = _pendingPage;
    _pendingPage = null;
    for (final link in SiteLink.values.skip(1)) {
      if (link.path == page) navigatorKey.currentState?.push(link.route());
    }
    if (id != null) _openEvent(id);
  }

  static Future<void> _openEvent(String id) async {
    final nav = navigatorKey.currentState;
    if (nav == null) return;
    final r = await ApiService().getEvent(id);
    final ctx = navigatorKey.currentContext;
    if (ctx == null || !ctx.mounted) return;
    if (!r.ok || r.data['event'] is! Map) {
      ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(
        const SnackBar(content: Text('This event is no longer available.')),
      );
      return;
    }
    final event = EventModel.fromServer(
      Map<String, dynamic>.from(r.data['event'] as Map),
    );
    unawaited(
      nav.push(
        MaterialPageRoute(
          builder: (_) => EventDetailsScreen(
            event: event,
            location: event.city ?? '',
          ),
        ),
      ),
    );
  }
}
