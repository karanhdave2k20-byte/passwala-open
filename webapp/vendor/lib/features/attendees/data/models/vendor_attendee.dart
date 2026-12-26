import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:passwala_vendor/core/theme/vendor_colors.dart';
import 'package:flutter/material.dart';

enum AttendeeCheckInStatus { notCheckedIn, checkedIn, cancelled }

extension AttendeeCheckInStatusExtension on AttendeeCheckInStatus {
  String get label {
    switch (this) {
      case AttendeeCheckInStatus.notCheckedIn:
        return 'Not Checked In';
      case AttendeeCheckInStatus.checkedIn:
        return 'Checked In';
      case AttendeeCheckInStatus.cancelled:
        return 'Cancelled / Inactive';
    }
  }

  Color get color {
    switch (this) {
      case AttendeeCheckInStatus.notCheckedIn:
        return const PassColor(0xFF9A5E00, 0xFFECBF79); // Amber
      case AttendeeCheckInStatus.checkedIn:
        return const PassColor(0xFF0B7F56, 0xFF79ECC3); // Emerald
      case AttendeeCheckInStatus.cancelled:
        return VendorColors.secondaryText; // Gray
    }
  }

  IconData get icon {
    switch (this) {
      case AttendeeCheckInStatus.notCheckedIn:
        return Icons.radio_button_unchecked_rounded;
      case AttendeeCheckInStatus.checkedIn:
        return Icons.check_circle_rounded;
      case AttendeeCheckInStatus.cancelled:
        return Icons.block_rounded;
    }
  }
}

class VendorAttendee {
  final String id;
  final String attendeeName;
  final String? attendeePhone;
  final String? attendeeEmail;
  final String orderId;
  final String orderReference;
  final String eventId;
  final String eventTitle;
  final String ticketCategoryId;
  final String ticketCategoryName;
  final String passNumber;
  final AttendeeCheckInStatus checkInStatus;
  final DateTime? checkInTimestamp;

  /// When the event (or the booked date of it) starts.
  final DateTime? eventStartsAt;
  final String? gateOrEntryName;
  final String? internalNotes;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const VendorAttendee({
    required this.id,
    required this.attendeeName,
    this.attendeePhone,
    this.attendeeEmail,
    required this.orderId,
    required this.orderReference,
    required this.eventId,
    required this.eventTitle,
    required this.ticketCategoryId,
    required this.ticketCategoryName,
    required this.passNumber,
    this.checkInStatus = AttendeeCheckInStatus.notCheckedIn,
    this.checkInTimestamp,
    this.eventStartsAt,
    this.gateOrEntryName,
    this.internalNotes,
    required this.createdAt,
    this.updatedAt,
  });

  VendorAttendee copyWith({
    String? id,
    String? attendeeName,
    String? attendeePhone,
    String? attendeeEmail,
    String? orderId,
    String? orderReference,
    String? eventId,
    String? eventTitle,
    String? ticketCategoryId,
    String? ticketCategoryName,
    String? passNumber,
    AttendeeCheckInStatus? checkInStatus,
    DateTime? checkInTimestamp,
    String? gateOrEntryName,
    String? internalNotes,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return VendorAttendee(
      id: id ?? this.id,
      attendeeName: attendeeName ?? this.attendeeName,
      attendeePhone: attendeePhone ?? this.attendeePhone,
      attendeeEmail: attendeeEmail ?? this.attendeeEmail,
      orderId: orderId ?? this.orderId,
      orderReference: orderReference ?? this.orderReference,
      eventId: eventId ?? this.eventId,
      eventTitle: eventTitle ?? this.eventTitle,
      ticketCategoryId: ticketCategoryId ?? this.ticketCategoryId,
      ticketCategoryName: ticketCategoryName ?? this.ticketCategoryName,
      passNumber: passNumber ?? this.passNumber,
      checkInStatus: checkInStatus ?? this.checkInStatus,
      checkInTimestamp: checkInTimestamp ?? this.checkInTimestamp,
      eventStartsAt: eventStartsAt,
      gateOrEntryName: gateOrEntryName ?? this.gateOrEntryName,
      internalNotes: internalNotes ?? this.internalNotes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
