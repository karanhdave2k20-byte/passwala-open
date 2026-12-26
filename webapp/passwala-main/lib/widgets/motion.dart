import 'page_canvas.dart';
import 'package:passwala/constants/app_colors.dart';
import 'package:passwala/utils/pass_photo.dart';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'web_frame.dart';

/// The motion used across Passwala: short, smooth and always finite (only
/// loading placeholders loop), so screens settle and tests can finish.

/// Fades a child in while it slides up a little. Give a growing [index] to
/// children of one screen and they appear one after another.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.index = 0,
    this.delay = Duration.zero,
    this.duration = const Duration(milliseconds: 240),
    this.offset = 12,
  });

  final Widget child;
  final int index;
  final Duration delay;
  final Duration duration;
  final double offset;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _t;

  @override
  void initState() {
    super.initState();
    final wait = widget.delay + Duration(milliseconds: 25 * widget.index.clamp(0, 5));
    final total = wait + widget.duration;
    _c = AnimationController(vsync: this, duration: total);
    _t = CurvedAnimation(
      parent: _c,
      curve: Interval(
        wait.inMilliseconds / total.inMilliseconds,
        1,
        curve: Curves.easeOutCubic,
      ),
    );
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _t.value,
        child: Transform.translate(
          offset: Offset(0, (1 - _t.value) * widget.offset),
          child: child,
        ),
      ),
    );
  }
}

/// Shrinks a little while a finger is on it and springs back. It does not take
/// the tap: the child still receives it.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.scale = 0.96});

  final Widget child;
  final double scale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}


bool get _inTest {
  try {
    return !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
  } catch (_) {
    return false;
  }
}

/// A gentle, endless "breathing" scale that draws the eye to the main button.
/// It does not run in tests, so screens there still settle.
class AttentionPulse extends StatefulWidget {
  const AttentionPulse({
    super.key,
    required this.child,
    this.scale = 1.03,
    this.duration = const Duration(milliseconds: 1500),
  });

  final Widget child;
  final double scale;
  final Duration duration;

  @override
  State<AttentionPulse> createState() => _AttentionPulseState();
}

class _AttentionPulseState extends State<AttentionPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  @override
  void initState() {
    super.initState();
    // A few times, then still: an endless loop would redraw the page all day.
    if (!_inTest) _c.repeat(reverse: true, count: 6);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: Tween<double>(begin: 1, end: widget.scale).animate(
        CurvedAnimation(parent: _c, curve: Curves.easeInOut),
      ),
      child: widget.child,
    );
  }
}

/// Floats its child up and down slowly (used for soft background shapes).
class Floating extends StatefulWidget {
  const Floating({
    super.key,
    required this.child,
    this.distance = 8,
    this.duration = const Duration(seconds: 4),
  });

  final Widget child;
  final double distance;
  final Duration duration;

  @override
  State<Floating> createState() => _FloatingState();
}

class _FloatingState extends State<Floating>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  @override
  void initState() {
    super.initState();
    // A few times, then still: an endless loop would redraw the page all day.
    if (!_inTest) _c.repeat(reverse: true, count: 6);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) => Transform.translate(
        offset: Offset(
          0,
          (Curves.easeInOut.transform(_c.value) - 0.5) * 2 * widget.distance,
        ),
        child: child,
      ),
    );
  }
}

/// Page change: the new page fades in while rising a little, the old one fades
/// back slightly. Used for every route through the theme.
/// The screen a route shows, asked once per route (the website needs to know
/// which page it is: see site.dart).
final _pages = Expando<Widget>();

Widget? _pageOf(PageRoute<dynamic> route, BuildContext context) =>
    route is MaterialPageRoute ? _pages[route] ??= route.builder(context) : null;

class PasswalaPageTransitions extends PageTransitionsBuilder {
  const PasswalaPageTransitions();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
    // The page background is part of the route, so every screen gets it.
    return FadeTransition(
      opacity: curved,
      child: PageCanvas(
        page: isSite(context) ? _pageOf(route, context) : null,
        child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.04),
          end: Offset.zero,
        ).animate(curved),
        child: child,
        ),
      ),
    );
  }
}

const passwalaPageTransitionsTheme = PageTransitionsTheme(
  builders: {
    TargetPlatform.android: PasswalaPageTransitions(),
    TargetPlatform.iOS: PasswalaPageTransitions(),
    TargetPlatform.windows: PasswalaPageTransitions(),
    TargetPlatform.linux: PasswalaPageTransitions(),
    TargetPlatform.macOS: PasswalaPageTransitions(),
  },
);

/// Pops its child in with a small bounce. A growing [index] makes a grid of
/// tiles pop one after another.
class PopIn extends StatefulWidget {
  const PopIn({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  State<PopIn> createState() => _PopInState();
}

class _PopInState extends State<PopIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _t;

  @override
  void initState() {
    super.initState();
    final wait = 20 * widget.index.clamp(0, 6);
    final total = wait + 260;
    _c = AnimationController(vsync: this, duration: Duration(milliseconds: total));
    _t = CurvedAnimation(
      parent: _c,
      curve: Interval(wait / total, 1, curve: Curves.easeOutBack),
    );
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _t.value.clamp(0.0, 1.0),
        child: Transform.scale(scale: 0.7 + 0.3 * _t.value, child: child),
      ),
    );
  }
}

/// Slowly zooms and drifts a picture (the "Ken Burns" look) so banners feel
/// alive. Clipped to its own box. Does not run in tests.
class KenBurns extends StatefulWidget {
  const KenBurns({
    super.key,
    required this.child,
    this.zoom = 1.12,
    this.duration = const Duration(seconds: 9),
  });

  final Widget child;
  final double zoom;
  final Duration duration;

  @override
  State<KenBurns> createState() => _KenBurnsState();
}

class _KenBurnsState extends State<KenBurns>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  @override
  void initState() {
    super.initState();
    // A few times, then still: an endless loop would redraw the page all day.
    if (!_inTest) _c.repeat(reverse: true, count: 6);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = CurvedAnimation(parent: _c, curve: Curves.easeInOut);
    return ClipRect(
      child: AnimatedBuilder(
        animation: t,
        child: widget.child,
        builder: (context, child) => Transform.scale(
          scale: 1 + (widget.zoom - 1) * t.value,
          alignment: Alignment(-0.3 + 0.6 * t.value, -0.2 * t.value),
          child: child,
        ),
      ),
    );
  }
}

/// A grey block with a light band sweeping over it: shown while a picture or a
/// list is loading. Does not sweep in tests.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, this.width, this.height, this.radius = 12});

  final double? width;
  final double? height;
  final double radius;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );

  @override
  void initState() {
    super.initState();
    if (!_inTest) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(widget.radius),
          gradient: LinearGradient(
            begin: Alignment(-1.5 + 3 * _c.value, 0),
            end: Alignment(-0.5 + 3 * _c.value, 0),
            colors: const [AppColors.lightBg, AppColors.surface, AppColors.lightBg],
          ),
        ),
      ),
    );
  }
}

/// Drop-in for Image.network: the picture is kept on the phone, so it is only
/// downloaded once. Shows a shimmer (or the small copy, for a big picture) while
/// it loads, then fades it in. A broken link shows [errorBuilder] as before.
class PassNetImage extends StatelessWidget {
  const PassNetImage(
    this.src, {
    super.key,
    this.fit,
    this.width,
    this.height,
    this.cacheWidth,
    this.cacheHeight,
    this.alignment = Alignment.center,
    this.errorBuilder,
  });

  final String src;
  final BoxFit? fit;
  final double? width;
  final double? height;
  final int? cacheWidth;
  final int? cacheHeight;
  final AlignmentGeometry alignment;
  final ImageErrorWidgetBuilder? errorBuilder;

  @override
  Widget build(BuildContext context) {
    final decodeWidth = cacheWidth ?? 900;
    final url = PassPhoto.sized(src, decodeWidth);
    final small = PassPhoto.sized(src, 480);
    ImageProvider photo(String u, int w, [int? h]) =>
        // The browser keeps pictures itself.
        ResizeImage.resizeIfNeeded(w, h, kIsWeb ? NetworkImage(u) : PassPhoto(u));
    return Image(
      // Never decode a full-size phone photo for a card.
      image: photo(url, decodeWidth, cacheHeight),
      fit: fit,
      width: width,
      height: height,
      alignment: alignment,
      errorBuilder: errorBuilder,
      frameBuilder: (context, child, frame, sync) {
        if (sync) return child;
        return Stack(
          fit: StackFit.passthrough,
          children: [
            if (frame == null)
              Positioned.fill(child: Shimmer(radius: 0)),
            if (frame == null && small != url)
              Positioned.fill(
                child: Image(
                  image: photo(small, 480),
                  fit: fit,
                  alignment: alignment,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            AnimatedOpacity(
              opacity: frame == null ? 0 : 1,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              child: child,
            ),
          ],
        );
      },
    );
  }
}
