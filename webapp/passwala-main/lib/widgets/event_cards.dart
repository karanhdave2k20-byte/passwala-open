import 'dart:ui' show ImageFilter;

import 'package:passwala/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:passwala/theme/pass_fonts.dart';

import '../constants/app_colors.dart';
import '../i18n/app_i18n.dart';
import '../models/event_model.dart';
import '../utils/format.dart';
import 'motion.dart';
import 'scene_art.dart';
import 'web_frame.dart';

/// Shared event visuals for the Events hub and the Home screen.
/// Everything shown comes from the event's real data; missing values are
/// left out, never filled with made-up text.

const _months = [
  'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN',
  'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC',
];

/// Wraps a poster in a [Hero] so it flies into the event page; no tag = plain.
Widget heroPoster(String? tag, Widget poster) => tag == null
    ? poster
    : Hero(tag: tag, transitionOnUserGestures: true, child: poster);

/// Poster image, or a drawing when there is none.
class EventPoster extends StatelessWidget {
  final EventModel event;
  final double? height;
  final int cacheWidth;
  final bool dim;
  final bool whole;

  const EventPoster({
    super.key,
    required this.event,
    this.height,
    this.cacheWidth = 720,
    this.dim = false,
  }) : whole = false;

  /// Shows the complete poster, never cropped; a soft blur of the same poster
  /// fills the space beside it.
  const EventPoster.whole({super.key, required this.event})
    : height = null,
      cacheWidth = 1080,
      dim = false,
      whole = true;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      height: height,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.violetSoft, AppColors.violetDeep, AppColors.violetDeep],
        ),
      ),
      // No photo: a drawing of a garba night, or of the road for a tour.
      child: SceneArt(event.eventType == EventType.tour ? Scene.rides : Scene.events),
    );
    final url = event.coverImageUrl;
    if (whole && url != null && url.isNotEmpty) {
      return Stack(
        fit: StackFit.expand,
        children: [
          ClipRect(
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(
                sigmaX: 18,
                sigmaY: 18,
                tileMode: TileMode.clamp,
              ),
              child: PassNetImage(
                url,
                fit: BoxFit.cover,
                cacheWidth: 120,
                errorBuilder: (_, _, _) => fallback,
              ),
            ),
          ),
          const ColoredBox(color: Color(0x33000000)),
          PassNetImage(
            url,
            fit: BoxFit.contain,
            cacheWidth: cacheWidth,
            errorBuilder: (_, _, _) => fallback,
          ),
        ],
      );
    }
    Widget img = url == null || url.isEmpty
        ? fallback
        : PassNetImage(
            url,
            fit: BoxFit.cover,
            height: height,
            width: double.infinity,
            cacheWidth: cacheWidth,
            errorBuilder: (_, _, _) => fallback,
          );
    if (dim) {
      img = ColorFiltered(
        colorFilter: const ColorFilter.matrix([
          0.33, 0.33, 0.33, 0, 0, //
          0.33, 0.33, 0.33, 0, 0, //
          0.33, 0.33, 0.33, 0, 0, //
          0, 0, 0, 1, 0,
        ]),
        child: img,
      );
    }
    return img;
  }
}

/// "12 / DEC" calendar badge.
class EventDateBadge extends StatelessWidget {
  final DateTime? date;
  final bool compact;

  const EventDateBadge({super.key, required this.date, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final d = date;
    if (d == null) return const SizedBox.shrink();
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 4 : 6,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${d.day}',
            style: GoogleFonts.poppins(
              fontSize: compact ? 15 : 19,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
              height: 1.05,
            ),
          ),
          Text(
            _months[d.month - 1],
            style: GoogleFonts.poppins(
              fontSize: compact ? 8.5 : 9.5,
              fontWeight: FontWeight.w800,
              color: AppColors.primary,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }
}

/// Small pill: event type or status.
class EventPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color color;
  final Color background;

  const EventPill({
    super.key,
    required this.label,
    this.icon,
    this.color = AppColors.textPrimary,
    this.background = const PassColor(0xE6FFFFFF, 0xE618242A),
  });

  factory EventPill.status(EventModel e) {
    final (fg, bg) = switch (e.phase) {
      _ when e.isCancelled => (const PassColor(0xFFC2343C, 0xFFDF868B), const PassColor(0xFFFDEAEA, 0xFF391B1B)),
      EventPhase.past => (AppColors.textSecondary, AppColors.lightBg),
      _ when e.soldOut => (const PassColor(0xFFC2343C, 0xFFDF868B), const PassColor(0xFFFDEAEA, 0xFF391B1B)),
      _ when e.bookingNotOpenYet || e.bookingDeadlinePassed => (
        const PassColor(0xFF9A5E00, 0xFFECBF79),
        const PassColor(0xFFFFF2DE, 0xFF3C2E18),
      ),
      EventPhase.ongoing => (const PassColor(0xFF9A5E00, 0xFFECBF79), const PassColor(0xFFFFF2DE, 0xFF3C2E18)),
      EventPhase.upcoming => (const PassColor(0xFF0B7F56, 0xFF79ECC3), const PassColor(0xFFE2F5EC, 0xFF21332B)),
    };
    return EventPill(label: e.statusLabel, color: fg, background: bg);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

String _whenWhere(EventModel e) => [
  if (e.startDateTime != null)
    e.eventType == EventType.single
        ? '${Fmt.date(e.startDateTime)}, ${Fmt.time(e.startDateTime)}'
        : e.endDateTime != null &&
              !DateUtils.isSameDay(e.startDateTime, e.endDateTime)
        ? '${Fmt.date(e.startDateTime)} – ${Fmt.date(e.endDateTime)}'
        : Fmt.date(e.startDateTime),
  if ((e.venue ?? '').trim().isNotEmpty) e.venue!.trim(),
].join(' • ');

/// Large event card: the whole poster on top with nothing written over it, and
/// the details on a plain panel below.
class EventHeroCard extends StatelessWidget {
  final EventModel event;
  final VoidCallback onTap;

  /// Hero tag: the poster flies into the details page (unique per card).
  final String? heroTag;
  final String? kicker;

  /// Height of the poster; null fills what the parent leaves.
  final double? posterHeight;

  const EventHeroCard({
    super.key,
    required this.event,
    required this.onTap,
    this.kicker,
    this.heroTag,
    this.posterHeight,
  });

  @override
  Widget build(BuildContext context) {
    final poster = heroPoster(heroTag, EventPoster.whole(event: event));
    if (isSite(context)) return _wide(poster);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.07),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: posterHeight == null ? MainAxisSize.max : MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (posterHeight == null)
              Expanded(child: poster)
            else
              SizedBox(height: posterHeight, child: poster),
            _details(),
          ],
        ),
      ),
    );
  }

  /// The website's card: the poster on the left, the details beside it.
  Widget _wide(Widget poster) => MouseRegion(
    cursor: SystemMouseCursors.click,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        height: 340,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 6, child: poster),
            Expanded(
              flex: 5,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (event.description.trim().isEmpty)
                      _details()
                    else
                      _details(
                        Text(
                          event.description.trim(),
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 13.5,
                            height: 1.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _details([Widget? about]) =>
    Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _DateBlock(date: event.startDateTime),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      [
                        if (kicker != null) tr(kicker!),
                        tr(event.category),
                        tr(event.eventType.label),
                      ].join('  •  '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      event.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      _whenWhere(event),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (about != null) ...[about, const SizedBox(height: 16)],
          Row(
            children: [
              Expanded(
                child: Text(
                  event.fromPriceDisplay,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: event.canBook
                      ? AppColors.action
                      : AppColors.lightBg,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Text(
                  event.bookingCta,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: event.canBook
                        ? AppColors.onAction
                        : AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
}

/// The day and month beside the title. Nothing without a date.
class _DateBlock extends StatelessWidget {
  const _DateBlock({required this.date});

  final DateTime? date;

  @override
  Widget build(BuildContext context) {
    final d = date;
    if (d == null) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(right: 12),
      constraints: const BoxConstraints(minWidth: 52),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.lightOrange,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            '${d.day}',
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
              height: 1.1,
            ),
          ),
          Text(
            _months[d.month - 1],
            style: GoogleFonts.poppins(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Portrait poster card for horizontal rails.
class EventPosterCard extends StatelessWidget {
  final EventModel event;
  final VoidCallback onTap;
  final String? heroTag;
  final double width;
  final String? badge;

  const EventPosterCard({
    super.key,
    required this.event,
    required this.onTap,
    this.width = 190,
    this.badge,
    this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    final past = event.isPast;
    return SizedBox(
      width: width,
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                height: width * 1.05,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    heroPoster(heroTag, EventPoster(event: event, cacheWidth: 480, dim: past)),
                    Positioned(
                      top: 10,
                      left: 10,
                      child: EventDateBadge(
                        date: event.startDateTime,
                        compact: true,
                      ),
                    ),
                    Positioned(
                      left: 8,
                      right: 8,
                      bottom: 8,
                      child: Wrap(
                        spacing: 5,
                        runSpacing: 5,
                        children: [
                          if (badge != null)
                            EventPill(
                              label: badge!,
                              background: AppColors.glow,
                            ),
                          if (event.eventType != EventType.single)
                            EventPill(
                              label: event.eventType.label,
                              icon: event.eventType.icon,
                            ),
                          if (past || event.soldOut)
                            EventPill.status(event),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              event.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              [
                if ((event.venue ?? '').isNotEmpty) event.venue!,
                if ((event.city ?? '').isNotEmpty) event.city!,
              ].join(', '),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
            if (!past) ...[
              const SizedBox(height: 3),
              Text(
                event.fromPriceDisplay,
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Compact list row (upcoming list, past list).
class EventRowCard extends StatelessWidget {
  final EventModel event;
  final VoidCallback onTap;
  final String? heroTag;

  const EventRowCard({
    super.key,
    required this.event,
    required this.onTap,
    this.heroTag,
  });

  @override
  Widget build(BuildContext context) {
    final past = event.isPast;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: 86,
                height: 86,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    heroPoster(heroTag, EventPoster(event: event, cacheWidth: 260, dim: past)),
                    Positioned(
                      top: 6,
                      left: 6,
                      child: EventDateBadge(
                        date: event.startDateTime,
                        compact: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 5,
                    runSpacing: 4,
                    children: [
                      EventPill(
                        label: event.eventType.label,
                        icon: event.eventType.icon,
                        color: AppColors.primaryDark,
                        background: AppColors.lightOrange,
                      ),
                      // List rows carry no ticket-type seats, so "Booking
                      // open" is only claimed on the details page.
                      if (event.phase != EventPhase.upcoming ||
                          event.soldOut ||
                          event.bookingNotOpenYet ||
                          event.bookingDeadlinePassed)
                        EventPill.status(event),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    event.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _whenWhere(event),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (!past) ...[
              const SizedBox(width: 6),
              Text(
                event.fromPriceDisplay,
                style: GoogleFonts.poppins(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
