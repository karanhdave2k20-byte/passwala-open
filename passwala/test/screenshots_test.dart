// Renders key customer screens to PNG files so the design can be reviewed:
//   flutter test test/screenshots_test.dart --dart-define=SHOTS_DIR=<folder>
// Without SHOTS_DIR it only checks that every screen builds without errors.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:passwala/models/event_model.dart';
import 'package:passwala/screens/event_booking_screen.dart';
import 'package:passwala/screens/event_details_screen.dart';
import 'package:passwala/screens/events_home_screen.dart';
import 'package:passwala/services/api_service.dart';
import 'package:passwala/screens/explore_screen.dart';
import 'package:passwala/screens/help_support_screen.dart';
import 'package:passwala/screens/home_screen.dart';
import 'package:passwala/screens/nearby_shops_screen.dart';
import 'package:passwala/screens/services_screen.dart';
import 'package:passwala/screens/splash_screen.dart';
import 'package:passwala/theme/app_theme.dart';
import 'package:passwala/theme/pass_theme.dart';

const _dir = String.fromEnvironment('SHOTS_DIR');

/// --dart-define=FESTIVAL=christmas and DARK=true: the pages in those colours.
const _festival = String.fromEnvironment('FESTIVAL');
const _darkShots = bool.fromEnvironment('DARK');

Future<void> _font(String family, File file) async {
  if (!file.existsSync()) return;
  await (FontLoader(family)
        ..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync()))))
      .load();
}

Future<void> _loadFonts() async {
  const weights = {
    'Regular': 400, 'Medium': 500, 'SemiBold': 600, 'Bold': 700,
    'ExtraBold': 800, 'Black': 900, 'Light': 300,
  };
  for (final e in weights.entries) {
    final f = File('assets/fonts/Poppins-${e.key}.ttf');
    for (final family in [
      if (const String.fromEnvironment('TEST_LANG').isEmpty) 'Poppins',
      'Poppins_${e.value}', 'Poppins_regular',
    ]) {
      await _font(family, f);
    }
  }
  final root = Platform.environment['FLUTTER_ROOT'] ?? '';
  await _font('Roboto', File('$root/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf'));
  await _font('MaterialIcons', File('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'));
  // Lucide icons, from the pub cache.
  final cache = Platform.environment['PUB_CACHE'] ??
      '${Platform.environment['LOCALAPPDATA'] ?? ''}/Pub/Cache';
  final hosted = Directory('$cache/hosted/pub.dev');
  if (hosted.existsSync()) {
    for (final d in hosted.listSync().whereType<Directory>()) {
      if (d.path.contains('lucide_icons_flutter-')) {
        await _font('packages/lucide_icons_flutter/Lucide', File('${d.path}/assets/lucide.ttf'));
      }
    }
  }
}

Map<String, dynamic> _event(String id, String title, String type, int days, {String cat = 'Music', int price = 299}) {
  final start = DateTime.now().add(Duration(days: days, hours: 3));
  return {
    'id': id, 'title': title, 'event_type': type,
    'description': 'An evening of live music, food stalls and dance under the lights. Gates open an hour early.',
    'venue': 'Sabarmati Riverfront', 'city': 'Ahmedabad', 'address': 'Event Ground, Riverfront West, Ahmedabad',
    'starts_at': start.toUtc().toIso8601String(),
    'ends_at': start.add(const Duration(hours: 4)).toUtc().toIso8601String(),
    'price': price, 'available_seats': 120, 'total_seats': 300,
    'created_at': DateTime.now().toUtc().toIso8601String(),
    'organizer_name': 'Rangtaali Events', 'category': {'name': cat},
  };
}

final _events = [
  _event('00000000-0000-0000-0000-000000000001', 'Rangtaali Garba Night', 'single', 2),
  _event('00000000-0000-0000-0000-000000000002', 'Kite Festival Weekend', 'multi_day', 6, cat: 'Festival', price: 199),
  _event('00000000-0000-0000-0000-000000000003', 'Saputara Monsoon Trip', 'tour', 10, cat: 'Travel', price: 2499),
  _event('00000000-0000-0000-0000-000000000004', 'Indie Live: Open Air', 'single', 4, price: 499),
];

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;
  setUpAll(_loadFonts);
  late HttpServer server;
  final cache = Directory.systemTemp.createTempSync('passwala_shots');
  setUpAll(() async {
    HttpOverrides.global = null;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      req.response.headers.contentType = ContentType.json;
      final path = req.uri.path;
      Object body = {'success': true};
      if (path == '/api/app/events' || path == '/api/app/events/trending') {
        body = {'success': true, 'events': req.uri.queryParameters['when'] == 'past' ? [] : _events};
      } else if (path.startsWith('/api/app/events/')) {
        final e = _events.firstWhere((x) => x['id'] == path.split('/').last, orElse: () => _events.first);
        body = {'success': true, 'event': {...e, 'tickets': [
          {'id': 't1', 'name': 'Early bird', 'price': 299, 'available': 40},
          {'id': 't2', 'name': 'VIP', 'price': 999, 'available': 12},
        ], 'dates': [], 'all_dates': []}};
      }
      req.response.write(jsonEncode(body));
      await req.response.close();
    });
    ApiService().setBaseUrl('http://127.0.0.1:${server.port}');
  });
  tearDownAll(() => server.close(force: true));
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'hasSeenOnboarding': true,
      'selectedLocation': jsonEncode({
        'label': 'Navrangpura, Ahmedabad', 'city': 'Ahmedabad', 'latitude': 23.0365, 'longitude': 72.5611,
      }),
    });
    FlutterSecureStorage.setMockInitialValues({});
    // The map keeps its tiles in the phone's cache folder.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'), (_) async => cache.path);
  });

  final screens = <String, Widget Function()>{
    '01_splash': () => const SplashScreen(autoNavigate: false),
    '09_help': () => const HelpSupportScreen(),
    '10_help_topic': () => HelpTopicScreen(helpTopics[3]),
    '02_home': () => const HomeScreen(),
    '03_events': () => const EventsHomeScreen(),
    '04_explore': () => const ExploreScreen(),
    '07_near_shops': () => const NearbyShopsScreen(),
    '08_services': () => const ServicesScreen(),
    '06_event_booking': () => EventBookingScreen(
          event: EventModel.fromServer({..._events.first, 'tickets': [
            {'id': '11111111-1111-1111-1111-111111111111', 'name': 'Early bird', 'price': 299, 'available_seats': 40},
            {'id': '22222222-2222-2222-2222-222222222222', 'name': 'VIP lounge', 'price': 999, 'available_seats': 12},
          ]}),
          location: 'Ahmedabad',
        ),
    '05_event_details': () => EventDetailsScreen(
          event: EventModel.fromServer(_events.first),
          location: 'Ahmedabad',
        ),
  };

  for (final entry in screens.entries) {
    testWidgets(entry.key, (tester) async {
      PassTheme.dark = _darkShots;
      if (_festival.isNotEmpty) {
        PassTheme.instance.setFestival({'art': _festival, 'theme': _festival});
      }
      addTearDown(() => PassTheme.dark = false);
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            home: entry.value(),
          ),
        ),
      );
      for (var i = 0; i < 8; i++) {
        await tester.runAsync(() => Future.delayed(const Duration(milliseconds: 60)));
        await tester.pump(const Duration(milliseconds: 150));
      }
      await tester.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull);

      if (_dir.isNotEmpty) {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 1);
          final png = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$_dir/${entry.key}.png')
            ..createSync(recursive: true)
            ..writeAsBytesSync(png!.buffer.asUint8List());
        });
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 75));
    });
  }
}
