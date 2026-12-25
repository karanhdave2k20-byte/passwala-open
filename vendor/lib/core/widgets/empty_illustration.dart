import 'pass_anim.dart';
import 'package:flutter/material.dart';

import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'pass_toon.dart';

/// Icon illustration for empty screens: a soft orange blob with a big
/// gradient icon in the middle and small icons floating around it.
class EmptyIllustration extends StatelessWidget {
  final IconData icon;
  final List<IconData> accents;
  final double size;

  const EmptyIllustration({
    super.key,
    required this.icon,
    this.accents = const [],
    this.size = 150,
  });

  /// The cartoon friend that fits [icon].
  Toon get _toon {
    if (icon == LucideIcons.wallet || icon == LucideIcons.tag || icon == LucideIcons.receipt) return Toon.rupi;
    if (icon == LucideIcons.partyPopper || icon == LucideIcons.ticket || icon == LucideIcons.users) return Toon.tiko;
    if (icon == LucideIcons.messageSquareText) return Toon.dil;
    if (icon == LucideIcons.pencilRuler || icon == LucideIcons.wrench) return Toon.pano;
    if (icon == LucideIcons.shoppingBasket || icon == LucideIcons.store || icon == LucideIcons.shoppingBag) return Toon.thelo;
    if (icon == LucideIcons.package) return Toon.dabbo;
    if (icon == LucideIcons.searchX || icon == LucideIcons.search) return Toon.shodhu;
    if (icon == LucideIcons.messageCircle || icon == LucideIcons.messagesSquare || icon == LucideIcons.inbox) return Toon.vaatu;
    if (icon == LucideIcons.calendarDays || icon == LucideIcons.calendarX || icon == LucideIcons.calendar || icon == LucideIcons.calendarCheck) return Toon.taru;
    if (icon == LucideIcons.warehouse) return Toon.dabbo;
    if (icon == LucideIcons.tent) return Toon.tiko;
    if (icon == Icons.mark_chat_unread_outlined) return Toon.vaatu;
    if (icon == Icons.star_border_rounded) return Toon.dil;
    if ([
      LucideIcons.chartNoAxesCombined,
      LucideIcons.trendingUp,
      Icons.show_chart_rounded,
      Icons.ssid_chart_rounded,
      Icons.timeline_rounded,
    ].contains(icon)) {
      return Toon.rupi;
    }
    return Toon.chai;
  }

  /// A Passwala cartoon stands in the empty state (the accents are kept as a
  /// parameter so every existing screen keeps working).
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: PassAnim(
        'empty_state',
        width: size,
        height: size,
        fallback: PassToon(_toon, size: size),
      ),
    );
  }
}
