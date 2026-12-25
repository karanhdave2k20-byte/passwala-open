import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lottie/lottie.dart';

/// Plays a Lottie animation (a .json, or a .lottie, from LottieFiles, Lordicon,
/// Storyset, Icons8 ...) when its file is in `assets/anim/`, and shows the
/// [fallback] (the animation made in code) when it is not.
///
/// So a screen is ready for an animation before the file exists: drop
/// `assets/anim/<name>.json` into the folder and it is used, with no code change.
/// See `assets/anim/README.txt` for every name the app looks for.
class PassAnim extends StatelessWidget {
  const PassAnim(
    this.name, {
    super.key,
    this.fallback,
    this.width,
    this.height,
    this.repeat = true,
    this.animate = true,
    this.fit = BoxFit.contain,
  });

  /// File name without the extension, e.g. `splash` for `assets/anim/splash.json`.
  final String name;

  /// Shown while looking, and when there is no such file. Nothing when null.
  final Widget? fallback;
  final double? width;
  final double? height;
  final bool repeat;

  /// false shows the first frame only (a still icon until it is selected).
  final bool animate;
  final BoxFit fit;

  static Future<Set<String>>? _assets;

  static Future<Set<String>> _list() => _assets ??= AssetManifest.loadFromAssetBundle(
    rootBundle,
  ).then((m) => m.listAssets().where((a) => a.startsWith('assets/anim/')).toSet());

  /// The asset path for [name], or null when the file is not in the app.
  static Future<String?> find(String name) async {
    try {
      final all = await _list();
      for (final ext in const ['json', 'lottie']) {
        final p = 'assets/anim/$name.$ext';
        if (all.contains(p)) return p;
      }
    } catch (_) {}
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final fb = fallback ?? const SizedBox.shrink();
    return FutureBuilder<String?>(
      future: find(name),
      builder: (context, snap) {
        final path = snap.data;
        if (path == null) {
          if (fallback == null) return const SizedBox.shrink();
          return fb;
        }
        return Lottie.asset(
          path,
          width: width,
          height: height,
          fit: fit,
          repeat: repeat,
          animate: animate,
          errorBuilder: (_, _, _) => fb,
        );
      },
    );
  }
}

/// Plays [name] once over the screen (for example the add-to-cart animation).
/// When the file is not in the app, runs [orElse] instead.
Future<void> playPassAnimOverlay(
  BuildContext context,
  String name, {
  VoidCallback? orElse,
  double size = 200,
  Duration max = const Duration(seconds: 3),
}) async {
  final path = await PassAnim.find(name);
  if (!context.mounted) return;
  final overlay = Overlay.maybeOf(context);
  if (path == null || overlay == null) {
    orElse?.call();
    return;
  }
  late OverlayEntry entry;
  var removed = false;
  void remove() {
    if (removed) return;
    removed = true;
    entry.remove();
  }

  entry = OverlayEntry(
    builder: (_) => IgnorePointer(
      child: Center(
        child: Lottie.asset(
          path,
          width: size,
          height: size,
          repeat: false,
          onLoaded: (c) => Future<void>.delayed(
            c.duration > max ? max : c.duration,
            remove,
          ),
          errorBuilder: (_, _, _) {
            Future<void>.microtask(remove);
            return const SizedBox.shrink();
          },
        ),
      ),
    ),
  );
  overlay.insert(entry);
}
