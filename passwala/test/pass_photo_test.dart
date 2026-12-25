import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:passwala/utils/pass_photo.dart';

final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late Directory temp;
  late HttpServer server;
  var asked = 0;
  var status = 200;

  setUp(() async {
    HttpOverrides.global = null; // the real network code, against a local server
    asked = 0;
    status = 200;
    temp = await Directory.systemTemp.createTemp('pass_photo');
    PhotoStore.reset();
    binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'), (_) async => temp.path);
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((r) {
      asked++;
      r.response.statusCode = status;
      if (status == 200) r.response.add(_png);
      r.response.close();
    });
  });
  tearDown(() async {
    await server.close(force: true);
    binding.imageCache.clear();
    await temp.delete(recursive: true);
  });

  Future<bool> show(String url) async {
    binding.imageCache.clear(); // like a fresh start of the app
    binding.imageCache.clearLiveImages();
    final stream = PassPhoto(url).resolve(ImageConfiguration.empty);
    bool? good;
    stream.addListener(ImageStreamListener((_, _) => good = true, onError: (_, _) => good = false));
    for (var i = 0; i < 200 && good == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    await Future<void>.delayed(const Duration(milliseconds: 150)); // the file is saved
    return good!;
  }

  test('a photo is downloaded once and then opens from the phone', () async {
    final url = 'http://127.0.0.1:${server.port}/a.png';
    expect(await show(url), isTrue);
    expect(await show(url), isTrue);
    expect(asked, 1);
    expect(await show('$url?w=480'), isTrue);
    expect(asked, 2, reason: 'another size is another photo');
  });

  test('a failed photo is tried again, a damaged file is replaced', () async {
    final url = 'http://127.0.0.1:${server.port}/b.png';
    status = 500;
    expect(await show(url), isFalse);
    status = 200;
    expect(await show(url), isTrue);
    expect(asked, 2);
    await (await PhotoStore.fileFor(url))!.writeAsString('damaged');
    expect(await show(url), isTrue);
    expect(asked, 3);
  });

  test('only our own photos get a size', () {
    const own = 'https://x.onrender.com/api/app/media/11111111-1111-4111-8111-111111111111';
    expect(PassPhoto.sized(own, 240), '$own?w=480');
    expect(PassPhoto.sized(own, 1080), '$own?w=1080');
    expect(PassPhoto.sized('https://a.b/c.jpg?x=1', 240), 'https://a.b/c.jpg?x=1');
  });
}
