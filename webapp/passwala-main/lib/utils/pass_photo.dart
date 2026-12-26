import 'dart:async';
import 'dart:io' hide BytesBuilder;
import 'dart:typed_data' show BytesBuilder;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:path_provider/path_provider.dart';

import '../services/api_service.dart';

/// A picture from the internet that is kept on the phone: it is downloaded once
/// and then opens at once, also after the app was closed.
@immutable
class PassPhoto extends ImageProvider<PassPhoto> {
  const PassPhoto(this.url);

  final String url;

  /// The address for a picture shown [width] pixels wide. Our own server sends
  /// a small copy (480 or 1080 wide); other addresses stay as they are.
  static String sized(String url, int width) {
    final uri = Uri.tryParse(kIsWeb ? own(url) : url);
    if (uri == null || !uri.path.startsWith('/api/app/media/')) return url;
    return uri.replace(queryParameters: {'w': isSmall(width) ? '480' : '1080'}).toString();
  }

  /// In a browser our photos must come from the site's own address: another
  /// address is refused by the browser.
  static String own(String url) {
    final m = _ownPhoto.firstMatch(url);
    return m == null ? url : '${ApiService.siteBaseUrl}/api/app/media/${m[1]}';
  }

  static final _ownPhoto = RegExp(r'^https?://[^/]+/api/(?:app|vendor)/media/([0-9a-fA-F-]{36})');

  static bool isSmall(int width) => width <= 480;

  @override
  Future<PassPhoto> obtainKey(ImageConfiguration configuration) => SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(PassPhoto key, ImageDecoderCallback decode) =>
      MultiFrameImageStreamCompleter(codec: _load(key, decode), scale: 1, debugLabel: key.url);

  Future<ui.Codec> _load(PassPhoto key, ImageDecoderCallback decode) async {
    try {
      final file = await PhotoStore.fileFor(key.url);
      final saved = await PhotoStore.read(file);
      if (saved != null) {
        try {
          return await decode(await ui.ImmutableBuffer.fromUint8List(saved));
        } catch (_) {
          await PhotoStore.forget(file); // a damaged file: download it again
        }
      }
      final bytes = await PhotoStore.download(key.url);
      final codec = await decode(await ui.ImmutableBuffer.fromUint8List(bytes));
      unawaited(PhotoStore.save(file, bytes));
      return codec;
    } catch (_) {
      // So that the next try downloads again instead of showing the old error.
      scheduleMicrotask(() => PaintingBinding.instance.imageCache.evict(key));
      rethrow;
    }
  }

  @override
  bool operator ==(Object other) => other is PassPhoto && other.url == url;

  @override
  int get hashCode => url.hashCode;
}

/// The folder with downloaded pictures. It is in the phone's cache folder, so
/// the phone may empty it at any time.
class PhotoStore {
  static const int maxFiles = 300;
  static const int maxBytes = 15 * 1024 * 1024;

  static Future<Directory?>? _folder;
  static HttpClient? _client;

  @visibleForTesting
  static void reset() {
    _folder = null;
    _client = null;
  }

  static Future<Directory?> _open() async {
    try {
      final dir = Directory('${(await getTemporaryDirectory()).path}/photos');
      await dir.create(recursive: true);
      unawaited(_tidy(dir));
      return dir;
    } catch (_) {
      return null; // no storage: pictures still load from the internet
    }
  }

  /// Keeps the newest [maxFiles] pictures.
  static Future<void> _tidy(Directory dir) async {
    try {
      final files = <(File, DateTime)>[];
      await for (final f in dir.list()) {
        if (f is File) files.add((f, (await f.stat()).modified));
      }
      if (files.length <= maxFiles) return;
      files.sort((a, b) => b.$2.compareTo(a.$2));
      for (final (f, _) in files.skip(maxFiles)) {
        await forget(f);
      }
    } catch (_) {}
  }

  static Future<File?> fileFor(String url) async {
    final dir = await (_folder ??= _open());
    if (dir == null) return null;
    final clean = url.replaceAll(RegExp('[^A-Za-z0-9]+'), '_');
    final end = clean.length > 90 ? clean.substring(clean.length - 90) : clean;
    // Two sums, so that long addresses with the same ending stay apart.
    var a = 17, b = 7;
    for (final c in url.codeUnits) {
      a = (a * 31 + c) & 0x3fffffff;
      b = (b * 131 + c) & 0x3fffffff;
    }
    return File('${dir.path}/${end}_${a.toRadixString(36)}${b.toRadixString(36)}');
  }

  static Future<Uint8List?> read(File? file) async {
    try {
      if (file == null || !await file.exists()) return null;
      final bytes = await file.readAsBytes();
      return bytes.isEmpty ? null : bytes;
    } catch (_) {
      return null;
    }
  }

  static Future<void> save(File? file, Uint8List bytes) async {
    if (file == null) return;
    try {
      // Written under another name first: a half written picture is never read.
      final part = File('${file.path}.${DateTime.now().microsecondsSinceEpoch}.part');
      await part.writeAsBytes(bytes, flush: true);
      await part.rename(file.path);
    } catch (_) {}
  }

  static Future<void> forget(File? file) async {
    try {
      await file?.delete();
    } catch (_) {}
  }

  static Future<Uint8List> download(String url) async {
    final client = _client ??= HttpClient()
      ..connectionTimeout = const Duration(seconds: 20)
      ..maxConnectionsPerHost = 6;
    final request = await client.getUrl(Uri.parse(url));
    final response = await request.close().timeout(const Duration(seconds: 45));
    if (response.statusCode != 200) {
      await response.drain<void>().catchError((_) {});
      throw HttpException('Picture answered ${response.statusCode}', uri: Uri.parse(url));
    }
    final out = BytesBuilder(copy: false);
    await for (final part in response.timeout(const Duration(seconds: 30))) {
      out.add(part);
      if (out.length > maxBytes) throw HttpException('Picture is too large', uri: Uri.parse(url));
    }
    final bytes = out.takeBytes();
    if (bytes.isEmpty) throw HttpException('Picture is empty', uri: Uri.parse(url));
    return bytes;
  }
}
