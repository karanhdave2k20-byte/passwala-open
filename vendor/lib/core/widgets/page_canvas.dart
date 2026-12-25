import 'package:flutter/material.dart';

import '../theme/vendor_colors.dart';

/// The page background of the whole app: a soft gradient (cream to mint, or
/// warm black to deep teal in dark mode).
///
/// Every route is painted on it by the page transition (see motion.dart), and
/// the screens' own Scaffolds are transparent. Routes that build their own
/// transition must wrap their page in this widget themselves.
class PageCanvas extends StatelessWidget {
  const PageCanvas({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(gradient: VendorColors.pageGradient),
    child: child,
  );
}
