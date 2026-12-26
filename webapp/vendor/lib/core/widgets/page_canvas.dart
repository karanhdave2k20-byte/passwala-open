import 'package:flutter/material.dart';

import '../theme/vendor_colors.dart';
import 'site.dart';
import 'web_frame.dart';

/// The page background of the whole app: a soft gradient (cream to mint, or
/// warm black to deep teal in dark mode).
///
/// Every route is painted on it by the page transition (see motion.dart), and
/// the screens' own Scaffolds are transparent. Routes that build their own
/// transition must wrap their page in this widget themselves.
///
/// On a computer it also puts the website menu beside the page (site.dart).
class PageCanvas extends StatefulWidget {
  const PageCanvas({super.key, required this.child, this.page});

  final Widget child;

  /// The screen inside [child], when [child] is wrapped in a transition.
  final Widget? page;

  @override
  State<PageCanvas> createState() => _PageCanvasState();
}

class _PageCanvasState extends State<PageCanvas> {
  // The page keeps its state when the window changes size.
  final _key = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final body = KeyedSubtree(key: _key, child: widget.child);
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: VendorColors.pageGradient),
      child: isSite(context)
          ? SiteShell(page: widget.page ?? widget.child, child: body)
          : body,
    );
  }
}
