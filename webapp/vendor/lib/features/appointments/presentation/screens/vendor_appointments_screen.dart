import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/i18n/app_i18n.dart';
import '../../../../core/state/vendor_sync.dart';
import '../../../../core/theme/pass_fonts.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../dashboard/presentation/widgets/vendor_tab_router.dart';
import '../../../vendor_registration/data/models/vendor_registration_draft.dart';
import '../../data/models/vendor_appointment_draft.dart';
import '../../data/vendor_appointment_store.dart';
import '../widgets/appointment_empty_state.dart';
import '../widgets/vendor_appointment_card.dart';
import 'vendor_appointment_details_screen.dart';
import 'package:passwala_vendor/core/widgets/web_frame.dart';

/// The groups a vendor looks for, in the order they are shown.
enum _Group {
  fresh('New requests', 'New', [AppointmentStatus.pending]),
  upcoming('Upcoming', 'Upcoming', [
    AppointmentStatus.inProgress,
    AppointmentStatus.confirmed,
  ]),
  done('Completed', 'Completed', [AppointmentStatus.completed]),
  cancelled('Cancelled', 'Cancelled', [
    AppointmentStatus.cancelled,
    AppointmentStatus.rejected,
  ]);

  const _Group(this.title, this.chip, this.statuses);

  final String title;
  final String chip;
  final List<AppointmentStatus> statuses;
}

/// All service bookings of the vendor. New requests come first and are
/// accepted or rejected right on their card.
class VendorAppointmentsScreen extends StatefulWidget {
  final VendorRegistrationDraft? draft;

  const VendorAppointmentsScreen({super.key, this.draft});

  @override
  State<VendorAppointmentsScreen> createState() =>
      _VendorAppointmentsScreenState();
}

class _VendorAppointmentsScreenState extends State<VendorAppointmentsScreen> {
  final _search = TextEditingController();
  _Group? _only;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<VendorAppointmentDraft> _of(_Group g) {
    final q = _search.text.trim().toLowerCase();
    // The slot is text like "09:30 AM".
    DateTime when(VendorAppointmentDraft a) {
      final m = RegExp(r'(\d+):(\d+)\s*([AP])').firstMatch(a.timeSlot);
      if (m == null) return a.appointmentDate;
      final hour = int.parse(m[1]!) % 12 + (m[3] == 'P' ? 12 : 0);
      return a.appointmentDate.add(
        Duration(hours: hour, minutes: int.parse(m[2]!)),
      );
    }

    final list = VendorAppointmentStore.instance.appointments
        .where(
          (a) =>
              g.statuses.contains(a.status) &&
              (q.isEmpty ||
                  '${a.appointmentReference} ${a.serviceDetails.serviceTitle} '
                          '${a.customerDetails.customerName}'
                      .toLowerCase()
                      .contains(q)),
        )
        .toList();
    // The next visit first; for finished ones, the latest first.
    final coming = g == _Group.fresh || g == _Group.upcoming;
    list.sort(
      (a, b) => coming ? when(a).compareTo(when(b)) : when(b).compareTo(when(a)),
    );
    return list;
  }

  void _open(VendorAppointmentDraft a) => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) =>
          VendorAppointmentDetailsScreen(appointmentId: a.id, draft: widget.draft),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    // New bookings and answers show without leaving the page.
    listenable: VendorSync.instance,
    builder: (context, _) {
      final all = VendorAppointmentStore.instance.appointments;
      final groups = [
        for (final g in _Group.values)
          if (_only == null || _only == g) (g, _of(g)),
      ].where((x) => x.$2.isNotEmpty).toList();
      return Scaffold(
        bottomNavigationBar: const VendorNav(3),
        appBar: AppBar(
          title: Text(
            'Appointments',
            style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: isSite(context) ? double.infinity : 540,
            ),
            child: RefreshIndicator(
              onRefresh: VendorSync.instance.loadAll,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                children: [
                  if (all.isNotEmpty) _filters(all),
                  // Worth its space only once there is a list to look through.
                  if (all.length > 4) ...[
                    const SizedBox(height: 12),
                    _searchField(),
                  ],
                  if (groups.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: AppointmentEmptyState(
                        title: all.isEmpty
                            ? 'No bookings yet'
                            : 'Nothing here',
                        message: all.isEmpty
                            ? 'New bookings from customers show here.'
                            : 'No bookings match. Pick another list or search again.',
                      ),
                    ),
                  for (final (g, list) in groups) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(2, 20, 2, 10),
                      child: Text(
                        g.title,
                        style: GoogleFonts.poppins(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: VendorColors.primaryText,
                        ),
                      ),
                    ),
                    for (final a in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: VendorAppointmentCard(
                          key: ValueKey(a.id),
                          appointment: a,
                          onTap: () => _open(a),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    },
  );

  Widget _filters(List<VendorAppointmentDraft> all) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    clipBehavior: Clip.none,
    child: Row(
      children: [
        _chip('All', all.length, null),
        for (final g in _Group.values)
          _chip(
            g.chip,
            all.where((a) => g.statuses.contains(a.status)).length,
            g,
          ),
      ],
    ),
  );

  Widget _chip(String label, int count, _Group? group) {
    final on = _only == group;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        key: Key('filter-${group?.name ?? 'all'}'),
        label: Text('${tr(label)} $count'),
        selected: on,
        showCheckmark: false,
        selectedColor: VendorColors.glow,
        backgroundColor: VendorColors.cardBg,
        shape: const StadiumBorder(),
        side: BorderSide(color: on ? VendorColors.glow : VendorColors.border),
        labelStyle: GoogleFonts.poppins(
          fontSize: 13.5,
          fontWeight: on ? FontWeight.w700 : FontWeight.w500,
          color: on ? VendorColors.onPrimary : VendorColors.secondaryText,
        ),
        onSelected: (_) => setState(() => _only = group),
      ),
    );
  }

  Widget _searchField() => TextField(
    controller: _search,
    onChanged: (_) => setState(() {}),
    style: GoogleFonts.poppins(fontSize: 14, color: VendorColors.primaryText),
    decoration: InputDecoration(
      hintText: tr('Search customer or service'),
      prefixIcon: const Icon(LucideIcons.search, size: 20),
      suffixIcon: _search.text.isEmpty
          ? null
          : IconButton(
              tooltip: tr('Clear'),
              icon: const Icon(LucideIcons.x, size: 18),
              onPressed: () => setState(_search.clear),
            ),
      filled: true,
      fillColor: VendorColors.cardBg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: const BorderSide(color: VendorColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(24),
        borderSide: const BorderSide(color: VendorColors.border),
      ),
    ),
  );
}
