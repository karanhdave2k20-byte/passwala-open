import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import '../../../../core/api/vendor_api.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../../core/widgets/app_background.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../../events/data/vendor_event_store.dart';
import '../../data/models/vendor_attendee.dart';
import '../../data/vendor_attendee_store.dart';
import '../widgets/attendee_status_badge.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../dashboard/presentation/widgets/vendor_tab_router.dart';
import '../../../ticket_orders/presentation/screens/vendor_ticket_scan_screen.dart';

/// SCREEN 66 – ATTENDEE CHECK-IN PREVIEW
/// At the gate: scan a ticket, or find the guest by name or pass number. The
/// server decides if the ticket may enter now.
class VendorAttendeeCheckinScreen extends StatefulWidget {
  final String? initialEventId;
  final String? preselectedAttendeeId;

  const VendorAttendeeCheckinScreen({
    super.key,
    this.initialEventId,
    this.preselectedAttendeeId,
  });

  @override
  State<VendorAttendeeCheckinScreen> createState() =>
      _VendorAttendeeCheckinScreenState();
}

class _VendorAttendeeCheckinScreenState
    extends State<VendorAttendeeCheckinScreen> {
  final TextEditingController _searchController = TextEditingController();

  String? _selectedEventId;
  VendorAttendee? _selectedAttendee;

  @override
  void initState() {
    super.initState();
    _selectedEventId = widget.initialEventId;
    if (widget.preselectedAttendeeId != null) {
      _selectedAttendee = VendorAttendeeStore.instance.findAttendeeById(
        widget.preselectedAttendeeId!,
      );
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showConfirmCheckinModal(VendorAttendee attendee) {
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: VendorColors.success,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Confirm Gate Admission?',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: VendorColors.primaryText,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            'Admit "${attendee.attendeeName}" (${attendee.passNumber}) to the event? The ticket is marked as used and cannot be used again.',
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              color: VendorColors.secondaryText,
              height: 1.4,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                'Cancel',
                style: GoogleFonts.poppins(color: VendorColors.secondaryText),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                _applyCheckin(attendee);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: VendorColors.success,
                foregroundColor: VendorColors.onAction,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('Admit Attendee'),
            ),
          ],
        );
      },
    );
  }

  /// Marks the ticket as used on the server (same as a QR scan at the gate),
  /// so a second phone or a later scan sees it as already used.
  Future<void> _applyCheckin(VendorAttendee attendee) async {
    final messenger = ScaffoldMessenger.of(context);
    void say(String text, {bool ok = false}) => messenger.showSnackBar(
      SnackBar(
        content: Text(
          text,
          style: GoogleFonts.poppins(color: VendorColors.onAction),
        ),
        backgroundColor: ok ? VendorColors.success : const Color(0xFFC94F55),
      ),
    );
    try {
      await VendorApi.instance.checkInTicket(attendee.passNumber);
      final updated = attendee.copyWith(
        checkInStatus: AttendeeCheckInStatus.checkedIn,
        checkInTimestamp: DateTime.now(),
      );
      VendorAttendeeStore.instance.upsert(updated);
      if (!mounted) return;
      setState(() => _selectedAttendee = updated);
      say('${attendee.attendeeName} checked in.', ok: true);
    } on VendorApiException catch (e) {
      say(e.message);
    }
  }

  static String _when(DateTime t) {
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '${t.day}/${t.month}/${t.year}, $h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';
  }

  List<VendorAttendee> get _matchingAttendees {
    final store = VendorAttendeeStore.instance;
    final query = _searchController.text.trim().toLowerCase();

    return store.attendees.where((a) {
      if (_selectedEventId != null && a.eventId != _selectedEventId) {
        return false;
      }
      if (query.isNotEmpty) {
        final matchesName = a.attendeeName.toLowerCase().contains(query);
        final matchesPass = a.passNumber.toLowerCase().contains(query);
        final matchesOrder = a.orderReference.toLowerCase().contains(query);
        if (!matchesName && !matchesPass && !matchesOrder) return false;
      }
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final events = VendorEventStore.instance.events;
    final matches = _matchingAttendees;

    return Scaffold(
      bottomNavigationBar: const VendorNav(3),
      appBar: AppBar(
        title: Text(
          'Gate Check-in',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700),
        ),
      ),
      body: AppBackground(
        showAmbientGlow: false,
        child: ResponsiveLayout(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    key: const Key('checkin-scan'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const VendorTicketScanScreen(),
                      ),
                    ),
                    icon: const Icon(LucideIcons.scanLine, size: 19),
                    label: Text(
                      'Scan ticket QR',
                      style: GoogleFonts.poppins(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: VendorColors.action,
                      foregroundColor: VendorColors.onAction,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Tickets work from 1 hour before the event. No QR? Search the guest below.',
                  style: GoogleFonts.poppins(
                    fontSize: 11.5,
                    color: VendorColors.secondaryText,
                  ),
                ),

                const SizedBox(height: 16),

                // Event Selector Dropdown
                if (events.isNotEmpty) ...[
                  Text(
                    'Filter by Event',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: VendorColors.secondaryText,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: VendorColors.cardBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: VendorColors.border),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String?>(
                        value: events.any((e) => e.id == _selectedEventId)
                            ? _selectedEventId
                            : null,
                        isExpanded: true,
                        hint: Text(
                          'All Events (${events.length})',
                          style: GoogleFonts.poppins(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        items: [
                          DropdownMenuItem<String?>(
                            value: null,
                            child: Text(
                              'All Events',
                              style: GoogleFonts.poppins(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          ...events.map((e) {
                            return DropdownMenuItem<String?>(
                              value: e.id,
                              child: Text(
                                e.title,
                                style: GoogleFonts.poppins(fontSize: 12.5),
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          }),
                        ],
                        onChanged: (val) {
                          setState(() {
                            _selectedEventId = val;
                            _selectedAttendee = null;
                          });
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                // Search Pass Number or Attendee Name
                Text(
                  'Search Passholder *',
                  style: GoogleFonts.poppins(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: VendorColors.primaryText,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Name or pass number',
                    prefixIcon: const Icon(LucideIcons.search, size: 20),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(LucideIcons.x, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: VendorColors.cardBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: VendorColors.border),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                  ),
                  style: GoogleFonts.poppins(fontSize: 13),
                ),

                // Search Result Dropdown / Chips
                if (_searchController.text.isNotEmpty &&
                    matches.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    constraints: const BoxConstraints(maxHeight: 180),
                    decoration: BoxDecoration(
                      color: VendorColors.cardBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: VendorColors.border),
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: matches.length,
                      separatorBuilder: (context, index) => const Divider(
                        height: 1,
                        color: VendorColors.borderSubtle,
                      ),
                      itemBuilder: (context, index) {
                        final a = matches[index];
                        return ListTile(
                          dense: true,
                          title: Text(
                            a.attendeeName,
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          subtitle: Text(
                            '${a.passNumber} • ${a.ticketCategoryName}',
                            style: GoogleFonts.poppins(
                              fontSize: 11.5,
                              color: VendorColors.secondaryText,
                            ),
                          ),
                          trailing: AttendeeStatusBadge(
                            status: a.checkInStatus,
                          ),
                          onTap: () {
                            setState(() {
                              _selectedAttendee = a;
                              _searchController.clear();
                            });
                          },
                        );
                      },
                    ),
                  ),
                ],

                if (_searchController.text.trim().isNotEmpty &&
                    matches.isEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'No guest found. Scan the ticket QR instead.',
                    key: const Key('checkin-none'),
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      color: VendorColors.secondaryText,
                    ),
                  ),
                ],

                const SizedBox(height: 18),

                // Selected Passholder Card
                if (_selectedAttendee != null) ...[
                  Text(
                    'Selected Pass Details',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: VendorColors.primaryText,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: VendorColors.cardBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: VendorColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _selectedAttendee!.passNumber,
                                  style: GoogleFonts.poppins(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: VendorColors.primaryText,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _selectedAttendee!.attendeeName,
                                  style: GoogleFonts.poppins(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: VendorColors.secondaryText,
                                  ),
                                ),
                              ],
                            )),
                            AttendeeStatusBadge(
                              status: _selectedAttendee!.checkInStatus,
                            ),
                          ],
                        ),
                        const Divider(
                          height: 20,
                          color: VendorColors.borderSubtle,
                        ),
                        Row(
                          children: [
                            const Icon(
                              LucideIcons.layers,
                              size: 14,
                              color: VendorColors.secondaryText,
                            ),
                            const SizedBox(width: 6),
                            Expanded(child: Text(
                              '${_selectedAttendee!.ticketCategoryName} · ${_selectedAttendee!.eventTitle}',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                color: VendorColors.primaryText,
                              ),
                            )),
                          ],
                        ),
                        if (_selectedAttendee!.eventStartsAt != null) ...[
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(
                                LucideIcons.calendar,
                                size: 14,
                                color: VendorColors.secondaryText,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _when(_selectedAttendee!.eventStartsAt!),
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  color: VendorColors.primaryText,
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (_selectedAttendee!.checkInTimestamp != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: VendorColors.success.withValues(
                                alpha: 0.1,
                              ),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.check_circle_rounded,
                                  size: 16,
                                  color: VendorColors.success,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Checked in: ${_when(_selectedAttendee!.checkInTimestamp!)}',
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: VendorColors.success,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Admission Button
                  if (_selectedAttendee!.checkInStatus ==
                      AttendeeCheckInStatus.notCheckedIn) ...[
                    PrimaryButton(
                      text: 'Confirm Gate Admission',
                      onPressed: () =>
                          _showConfirmCheckinModal(_selectedAttendee!),
                      icon: Icons.check_circle_outline_rounded,
                    ),
                  ] else ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: VendorColors.surfaceSubtle,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: VendorColors.border),
                      ),
                      child: Center(
                        child: Text(
                          _selectedAttendee!.checkInStatus ==
                                  AttendeeCheckInStatus.checkedIn
                              ? 'Pass Already Admitted'
                              : 'Pass is Cancelled / Invalid',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: VendorColors.secondaryText,
                          ),
                        ),
                      ),
                    ),
                  ],
                ] else ...[
                  // Prompt to search or select
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: VendorColors.cardBg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: VendorColors.border),
                    ),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.touch_app_outlined,
                          size: 36,
                          color: VendorColors.secondaryText,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Select an Attendee',
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: VendorColors.primaryText,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Search by pass number or customer name above to load attendee verification details.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: VendorColors.secondaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 28),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
