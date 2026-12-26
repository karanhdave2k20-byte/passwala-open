import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../../../../core/i18n/app_i18n.dart';
import 'package:passwala_vendor/core/theme/pass_fonts.dart';
import '../../../../core/theme/vendor_colors.dart';
import '../../../../core/widgets/app_background.dart';
import '../../../../core/widgets/primary_button.dart';
import '../../../../core/widgets/responsive_layout.dart';
import '../../data/models/vendor_appointment_draft.dart';
import '../../data/vendor_appointment_store.dart';
import '../../../../core/api/vendor_api.dart';
import '../../../../core/state/vendor_sync.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../dashboard/presentation/widgets/vendor_tab_router.dart';

/// SCREEN 54 – RESCHEDULE REQUEST
/// Workflow preview for proposing an alternative visit date and time slot.
class VendorAppointmentRescheduleScreen extends StatefulWidget {
  final String appointmentId;

  const VendorAppointmentRescheduleScreen({
    super.key,
    required this.appointmentId,
  });

  @override
  State<VendorAppointmentRescheduleScreen> createState() =>
      _VendorAppointmentRescheduleScreenState();
}

class _VendorAppointmentRescheduleScreenState
    extends State<VendorAppointmentRescheduleScreen> {
  DateTime? _proposedDate;
  String? _proposedTimeSlot;
  final TextEditingController _reasonController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  static const List<String> _availableSlots = [
    '09:00 AM - 11:00 AM',
    '11:00 AM - 01:00 PM',
    '02:00 PM - 04:00 PM',
    '04:00 PM - 06:00 PM',
    '06:00 PM - 08:00 PM',
  ];

  @override
  void initState() {
    super.initState();
    final apt = VendorAppointmentStore.instance.findAppointmentById(
      widget.appointmentId,
    );
    if (apt != null) {
      // Default proposed date to tomorrow
      _proposedDate = DateTime.now().add(const Duration(days: 1));
      _proposedTimeSlot = apt.timeSlot;
    }
  }

  @override
  void dispose() {
    _reasonController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _proposedDate ?? now.add(const Duration(days: 1)),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 60)),
      builder: (context, child) {
        return Theme(
          data: ThemeData.light().copyWith(
            colorScheme: const ColorScheme.light(
              primary: VendorColors.primaryOrange,
              onPrimary: VendorColors.onAction,
              onSurface: VendorColors.primaryText,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() => _proposedDate = picked);
    }
  }

  void _showConfirmModal(VendorAppointmentDraft apt) {
    if (_proposedDate == null || _proposedTimeSlot == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Please choose a valid proposed date and time slot.',
            style: GoogleFonts.poppins(color: VendorColors.onAction),
          ),
          backgroundColor: const Color(0xFFC94F55),
        ),
      );
      return;
    }

    // Check if proposed is identical to current
    final isSameDate =
        _proposedDate!.year == apt.appointmentDate.year &&
        _proposedDate!.month == apt.appointmentDate.month &&
        _proposedDate!.day == apt.appointmentDate.day;
    final isSameTime = _proposedTimeSlot == apt.timeSlot;

    if (isSameDate && isSameTime) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Proposed schedule is identical to the current schedule. Select a new date or slot.',
            style: GoogleFonts.poppins(color: VendorColors.onAction),
          ),
          backgroundColor: const Color(0xFFC94F55),
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) {
        final d = _proposedDate!;
        final newDateStr =
            '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Text(
            'Confirm Reschedule?',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: VendorColors.primaryText,
            ),
          ),
          content: Text(
            'Move this booking to $newDateStr at ${_proposedTimeSlot!.split(' - ').first}? The customer will be notified and can cancel if the new time does not suit them.',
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
                _applyReschedule();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: VendorColors.action,
                foregroundColor: VendorColors.onAction,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text('Confirm Reschedule'),
            ),
          ],
        );
      },
    );
  }

  /// Start of a slot: "09:00 AM - 11:00 AM" or "06:30 PM" → on [day].
  static DateTime? _slotStart(DateTime day, String slot) {
    final m = RegExp(r'(\d{1,2}):(\d{2})\s*([AaPp][Mm])').firstMatch(slot);
    if (m == null) return null;
    var hour = int.parse(m.group(1)!);
    final minute = int.parse(m.group(2)!);
    final pm = m.group(3)!.toUpperCase() == 'PM';
    if (pm && hour < 12) hour += 12;
    if (!pm && hour == 12) hour = 0;
    return DateTime(day.year, day.month, day.day, hour, minute);
  }

  bool _saving = false;

  Future<void> _applyReschedule() async {
    final when = _slotStart(_proposedDate!, _proposedTimeSlot!);
    if (when == null || _saving) return;
    final reason = _reasonController.text.trim();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _saving = true);
    try {
      // Saved on the server; the customer gets a notification.
      await VendorSync.instance.rescheduleAppointment(
        widget.appointmentId,
        when,
        reason: reason.isEmpty ? null : reason,
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Booking moved. The customer has been notified.',
            style: GoogleFonts.poppins(color: VendorColors.onAction),
          ),
          backgroundColor: VendorColors.success,
        ),
      );
      navigator.pop();
    } on VendorApiException catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            e.message,
            style: GoogleFonts.poppins(color: VendorColors.onAction),
          ),
          backgroundColor: const Color(0xFFC94F55),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final apt = VendorAppointmentStore.instance.findAppointmentById(
      widget.appointmentId,
    );

    if (apt == null) {
      return Scaffold(
        bottomNavigationBar: const VendorNav(3, form: true),
        appBar: AppBar(title: const Text('Reschedule Appointment')),
        body: const Center(child: Text('Appointment Unavailable')),
      );
    }

    final curD = apt.appointmentDate;
    final curDateStr =
        '${curD.day.toString().padLeft(2, '0')}/${curD.month.toString().padLeft(2, '0')}/${curD.year}';
    final propDateStr = _proposedDate != null
        ? '${_proposedDate!.day.toString().padLeft(2, '0')}/${_proposedDate!.month.toString().padLeft(2, '0')}/${_proposedDate!.year}'
        : 'Choose Date';

    return Scaffold(
      bottomNavigationBar: const VendorNav(3, form: true),
      appBar: AppBar(
        title: Text(
          'Reschedule Appointment',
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
                // Schedule Comparison Card (Before vs After)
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
                      Text(
                        'Schedule Comparison',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: VendorColors.primaryText,
                        ),
                      ),
                      const Divider(
                        height: 18,
                        color: VendorColors.borderSubtle,
                      ),

                      // Current Schedule
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: const Color(
                                0xFFC94F55,
                              ).withValues(alpha: 0.1),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              LucideIcons.history,
                              size: 14,
                              color: PassColor(0xFFC2343C, 0xFFDF868B),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Current Schedule',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: VendorColors.secondaryText,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '$curDateStr • ${apt.timeSlot}',
                                  style: GoogleFonts.poppins(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: VendorColors.primaryText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 14),

                      // Proposed Schedule
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: VendorColors.success.withValues(
                                alpha: 0.1,
                              ),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              LucideIcons.arrowRight,
                              size: 14,
                              color: VendorColors.success,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Proposed Schedule',
                                  style: GoogleFonts.poppins(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: VendorColors.success,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '$propDateStr • ${_proposedTimeSlot ?? "Select Slot"}',
                                  style: GoogleFonts.poppins(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: VendorColors.primaryText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // Select Proposed Date
                Text(
                  'Select Proposed Date',
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: VendorColors.primaryText,
                  ),
                ),
                const SizedBox(height: 6),
                InkWell(
                  onTap: _pickDate,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: VendorColors.cardBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: VendorColors.border),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              LucideIcons.calendarDays,
                              size: 18,
                              color: VendorColors.primaryOrange,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              propDateStr,
                              style: GoogleFonts.poppins(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: VendorColors.primaryText,
                              ),
                            ),
                          ],
                        ),
                        const Icon(
                          Icons.edit_calendar_rounded,
                          size: 18,
                          color: VendorColors.secondaryText,
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 18),

                // Select Proposed Time Slot
                Text(
                  'Select Proposed Time Slot',
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: VendorColors.primaryText,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: VendorColors.cardBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: VendorColors.border),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _availableSlots.contains(_proposedTimeSlot)
                          ? _proposedTimeSlot
                          : _availableSlots.first,
                      isExpanded: true,
                      items: _availableSlots.map((slot) {
                        return DropdownMenuItem(
                          value: slot,
                          child: Text(
                            slot,
                            style: GoogleFonts.poppins(fontSize: 13),
                          ),
                        );
                      }).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _proposedTimeSlot = val);
                        }
                      },
                    ),
                  ),
                ),

                const SizedBox(height: 18),

                // Reason for Rescheduling
                Text(
                  'Reason for Rescheduling',
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: VendorColors.primaryText,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _reasonController,
                  decoration: InputDecoration(
                    hintText:
                        'e.g. Technician delayed on previous job, weather delay...',
                    filled: true,
                    fillColor: VendorColors.cardBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: VendorColors.border),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                  style: GoogleFonts.poppins(fontSize: 13),
                ),

                const SizedBox(height: 18),

                // Vendor Internal Notes
                Text(
                  'Vendor Internal Notes (Optional)',
                  style: GoogleFonts.poppins(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: VendorColors.primaryText,
                  ),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _notesController,
                  maxLines: 2,
                  decoration: InputDecoration(
                    hintText: 'Add internal remarks for your service team...',
                    filled: true,
                    fillColor: VendorColors.cardBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: VendorColors.border),
                    ),
                    contentPadding: const EdgeInsets.all(12),
                  ),
                  style: GoogleFonts.poppins(fontSize: 13),
                ),

                const SizedBox(height: 24),

                // Reschedule Button
                PrimaryButton(
                  text: 'Submit Reschedule',
                  onPressed: () => _showConfirmModal(apt),
                  icon: Icons.check_circle_outline_rounded,
                ),

                const SizedBox(height: 28),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
