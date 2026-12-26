import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart'
    show GestureBinding, PointerDeviceKind, PointerScrollEvent;
import 'package:flutter/material.dart';

import '../theme/pass_theme.dart';

/// Decides how the app is shown in the browser:
///
/// * phone width: exactly the phone app;
/// * small tablet: the phone app as one column in the middle;
/// * [siteFrom] and wider: a website (see site.dart): menu, wide pages, grids.
class WebFrame extends StatelessWidget {
  const WebFrame({super.key, required this.child});

  static const double siteFrom = 760;
  static const double phoneWidth = 460;
  static const double _columnFrom = 600;

  // The app keeps its state when the window is made smaller or larger.
  static final _appKey = GlobalKey();

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final width = media.size.width;
    final site = kIsWeb && width >= siteFrom;
    Widget body = KeyedSubtree(key: _appKey, child: child);
    if (kIsWeb && !site && width >= _columnFrom) {
      body = ColoredBox(
        color: PassTheme.dark ? const Color(0xFF0C1414) : const Color(0xFFE4ECEA),
        child: Center(
          child: Container(
            width: phoneWidth,
            clipBehavior: Clip.hardEdge,
            decoration: const BoxDecoration(
              boxShadow: [BoxShadow(color: Color(0x26000000), blurRadius: 30)],
            ),
            child: MediaQuery(
              data: media.copyWith(size: Size(phoneWidth, media.size.height)),
              child: body,
            ),
          ),
        ),
      );
    }
    return _SiteScope(on: site, child: body);
  }
}

class _SiteScope extends InheritedWidget {
  const _SiteScope({required this.on, required super.child});

  final bool on;

  @override
  bool updateShouldNotify(_SiteScope old) => old.on != on;
}

/// True when the app is shown as a website (computer, large tablet).
bool isSite(BuildContext context) =>
    context.dependOnInheritedWidgetOfExactType<_SiteScope>()?.on ?? false;

/// Lists can be pulled with the mouse too, like with a finger.
class WebScroll extends MaterialScrollBehavior {
  const WebScroll();

  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) =>
      // A website page has one bar, at the edge of the window (SiteScroll).
      context.findAncestorWidgetOfExactType<SiteScroll>() != null
      ? child
      : super.buildScrollbar(context, child, details);
}

/// A page in the middle of the window, at most [width] wide. The mouse wheel
/// works beside the page too, and the scroll bar is at the window's edge.
class SiteScroll extends StatefulWidget {
  const SiteScroll({super.key, required this.width, required this.child});

  final double width;
  final Widget child;

  @override
  State<SiteScroll> createState() => _SiteScrollState();
}

class _SiteScrollState extends State<SiteScroll> {
  /// The page's main list: the tallest one that moves up and down.
  ScrollableState? _main;
  final _tick = ValueNotifier(0);

  @override
  void dispose() {
    _tick.dispose();
    super.dispose();
  }

  ScrollPosition? get _position {
    final m = _main;
    if (m == null || !m.mounted || !m.position.hasContentDimensions) return null;
    return m.position;
  }

  bool _seen(ScrollMetrics metrics, BuildContext? at) {
    if (metrics.axis != Axis.vertical || at == null || !at.mounted) return false;
    final found = Scrollable.maybeOf(at, axis: Axis.vertical);
    if (found == null) return false;
    final now = _position;
    if (now == null ||
        now.maxScrollExtent <= 0 ||
        metrics.viewportDimension > now.viewportDimension) {
      _main = found;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _tick.value++;
    });
    WidgetsBinding.instance.scheduleFrame();
    return false;
  }

  void _wheel(PointerScrollEvent e) {
    final p = _position;
    if (p == null || e.scrollDelta.dy == 0) return;
    // Lists under the mouse answer first; this one only when none did.
    GestureBinding.instance.pointerSignalResolver.register(
      e,
      (_) => p.pointerScroll(e.scrollDelta.dy),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final width = math.min(widget.width, box.maxWidth);
      return Listener(
        behavior: HitTestBehavior.translucent,
        onPointerSignal: (e) {
          if (e is PointerScrollEvent) _wheel(e);
        },
        child: NotificationListener<ScrollMetricsNotification>(
          onNotification: (n) => _seen(n.metrics, n.context),
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) => _seen(n.metrics, n.context),
            child: Stack(
              children: [
                Center(
                  child: SizedBox(
                    width: width,
                    height: box.maxHeight,
                    child: MediaQuery(
                      data: MediaQuery.of(context).copyWith(
                        size: Size(width, box.maxHeight),
                        padding: EdgeInsets.zero,
                      ),
                      child: widget.child,
                    ),
                  ),
                ),
                Positioned(
                  top: 0,
                  bottom: 0,
                  right: 0,
                  width: 12,
                  child: ValueListenableBuilder(
                    valueListenable: _tick,
                    builder: (_, _, _) => _bar(box.maxHeight),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _bar(double height) {
    final p = _position;
    if (p == null || p.maxScrollExtent <= 0) return const SizedBox.shrink();
    final all = p.maxScrollExtent + p.viewportDimension;
    final thumb = math.max(44.0, height * p.viewportDimension / all);
    final room = height - thumb;
    final at = (p.pixels / p.maxScrollExtent).clamp(0.0, 1.0) * room;
    void move(double dy) => p.jumpTo(
      (p.pixels + dy * p.maxScrollExtent / math.max(1, room)).clamp(
        0.0,
        p.maxScrollExtent,
      ),
    );
    return Stack(
      children: [
        Positioned(
          top: at,
          left: 2,
          right: 2,
          height: thumb,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragUpdate: (d) => move(d.delta.dy),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: PassTheme.dark
                    ? const Color(0x55FFFFFF)
                    : const Color(0x40000000),
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// How many cards of at least [min] fit beside each other in [width].
int siteColumns(double width, double min, [double gap = 16]) =>
    math.max(1, ((width + gap) / (min + gap)).floor());

/// A list of cards. On a phone one below the other, on the website as many
/// beside each other as fit. Used like a ListView.
class SiteList extends StatelessWidget {
  const SiteList({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.gap = 12,
    this.min = 340,
    this.padding,
    this.physics,
    this.shrinkWrap = false,
    this.controller,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  /// Space between the cards. 0 when the cards bring their own.
  final double gap;

  /// The smallest width of a card on the website.
  final double min;
  final EdgeInsetsGeometry? padding;
  final ScrollPhysics? physics;
  final bool shrinkWrap;
  final ScrollController? controller;

  Widget _list(int columns) {
    final rows = (itemCount / columns).ceil();
    return ListView.builder(
      controller: controller,
      padding: padding,
      physics: physics,
      shrinkWrap: shrinkWrap,
      itemCount: rows,
      itemBuilder: (context, row) {
        final last = row == rows - 1;
        final Widget line = columns == 1
            ? itemBuilder(context, row)
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var c = 0; c < columns; c++) ...[
                    if (c > 0) const SizedBox(width: 16),
                    Expanded(
                      child: row * columns + c < itemCount
                          ? itemBuilder(context, row * columns + c)
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              );
        return Padding(
          padding: EdgeInsets.only(bottom: last ? 0 : gap),
          child: line,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!isSite(context)) return _list(1);
    final side = padding?.resolve(Directionality.of(context)).horizontal ?? 0;
    return LayoutBuilder(
      builder: (_, box) => _list(siteColumns(box.maxWidth - side, min)),
    );
  }
}

/// The same for a few cards inside a page that already scrolls.
class SiteGrid extends StatelessWidget {
  const SiteGrid({
    super.key,
    required this.children,
    this.min = 340,
    this.gap = 0,
  });

  final List<Widget> children;
  final double min;
  final double gap;

  @override
  Widget build(BuildContext context) => SiteList(
    itemCount: children.length,
    itemBuilder: (_, i) => children[i],
    min: min,
    gap: gap,
    padding: EdgeInsets.zero,
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
  );
}

/// One row of equal cards over the whole width: as many as fit.
class SiteRow extends StatelessWidget {
  const SiteRow({
    super.key,
    required this.count,
    required this.builder,
    this.min = 210,
    this.height,
    this.fill = false,
  });

  final int count;
  final Widget Function(BuildContext context, int index, double width) builder;
  final double min;
  final double? height;

  /// Few cards grow over the whole width instead of leaving a gap.
  final bool fill;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final fit = siteColumns(box.maxWidth, min);
      final n = fill ? math.min(fit, count) : fit;
      final width = (box.maxWidth - 16 * (n - 1)) / n;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < math.min(n, count); i++) ...[
            if (i > 0) const SizedBox(width: 16),
            SizedBox(
              width: width,
              height: height,
              child: builder(context, i, width),
            ),
          ],
        ],
      );
    },
  );
}

/// Details of one thing: what it is on the left, prices and the button in a
/// box on the right that stays in view.
class SiteDetails extends StatelessWidget {
  const SiteDetails({super.key, required this.left, required this.right});

  final List<Widget> left;
  final List<Widget> right;

  @override
  Widget build(BuildContext context) {
    Widget column(List<Widget> children) => SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(width: 16),
        Expanded(child: column(left)),
        const SizedBox(width: 20),
        SizedBox(
          width: MediaQuery.sizeOf(context).width > 1000 ? 390 : 320,
          child: column(right),
        ),
        const SizedBox(width: 16),
      ],
    );
  }
}
