import 'package:passwala_vendor/core/theme/pass_theme.dart';
import 'package:flutter/material.dart';
import '../../../../core/theme/vendor_colors.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum TeamRole { manager, cashier, operations, support, custom }

extension TeamRoleExtension on TeamRole {
  String get label {
    switch (this) {
      case TeamRole.manager:
        return 'Store Manager';
      case TeamRole.cashier:
        return 'Cashier / POS Staff';
      case TeamRole.operations:
        return 'Operations Associate';
      case TeamRole.support:
        return 'Customer Support Desk';
      case TeamRole.custom:
        return 'Custom Role';
    }
  }

  Color get color {
    switch (this) {
      case TeamRole.manager:
        return VendorColors.primaryOrange;
      case TeamRole.cashier:
        return const PassColor(0xFF0B7F56, 0xFF79ECC3);
      case TeamRole.operations:
        return VendorColors.primaryOrange;
      case TeamRole.support:
        return VendorColors.primaryOrange;
      case TeamRole.custom:
        return VendorColors.secondaryText;
    }
  }

  Color get backgroundColor {
    switch (this) {
      case TeamRole.manager:
        return VendorColors.lightOrange;
      case TeamRole.cashier:
        return const PassColor(0xFFE2F5EC, 0xFF21332B);
      case TeamRole.operations:
        return VendorColors.lightOrange;
      case TeamRole.support:
        return VendorColors.lightOrange;
      case TeamRole.custom:
        return VendorColors.surfaceSubtle;
    }
  }

  Set<TeamPermission> get defaultPermissions {
    switch (this) {
      case TeamRole.manager:
        return {
          TeamPermission.dashboard,
          TeamPermission.productsInventory,
          TeamPermission.ordersAppointments,
          TeamPermission.eventsTickets,
          TeamPermission.analytics,
          TeamPermission.communications,
        };
      case TeamRole.cashier:
        return {TeamPermission.dashboard, TeamPermission.ordersAppointments};
      case TeamRole.operations:
        return {
          TeamPermission.dashboard,
          TeamPermission.productsInventory,
          TeamPermission.ordersAppointments,
          TeamPermission.eventsTickets,
        };
      case TeamRole.support:
        return {TeamPermission.dashboard, TeamPermission.communications};
      case TeamRole.custom:
        return {TeamPermission.dashboard};
    }
  }
}

enum TeamPermission {
  dashboard,
  productsInventory,
  ordersAppointments,
  eventsTickets,
  finance,
  analytics,
  communications,
}

extension TeamPermissionExtension on TeamPermission {
  String get title {
    switch (this) {
      case TeamPermission.dashboard:
        return 'Dashboard Access';
      case TeamPermission.productsInventory:
        return 'Product & Inventory Access';
      case TeamPermission.ordersAppointments:
        return 'Orders & Appointments Access';
      case TeamPermission.eventsTickets:
        return 'Events & Tickets Access';
      case TeamPermission.finance:
        return 'Finance & Payout Access';
      case TeamPermission.analytics:
        return 'Analytics & Reports Access';
      case TeamPermission.communications:
        return 'Customer Communications';
    }
  }

  String get description {
    switch (this) {
      case TeamPermission.dashboard:
        return 'View partner overview and business summary metrics';
      case TeamPermission.productsInventory:
        return 'Create, edit and manage products, services and catalog stock';
      case TeamPermission.ordersAppointments:
        return 'Fulfill customer orders, schedule services and track bookings';
      case TeamPermission.eventsTickets:
        return 'Manage event listings, gate check-in and attendee lists';
      case TeamPermission.finance:
        return 'View bank accounts, settlement ledgers and payout requests (High Sensitivity)';
      case TeamPermission.analytics:
        return 'View sales trends, customer volume and performance charts';
      case TeamPermission.communications:
        return 'Reply to customer inquiries, review feedback and alerts';
    }
  }

  IconData get icon {
    switch (this) {
      case TeamPermission.dashboard:
        return Icons.dashboard_outlined;
      case TeamPermission.productsInventory:
        return LucideIcons.package;
      case TeamPermission.ordersAppointments:
        return LucideIcons.shoppingBag;
      case TeamPermission.eventsTickets:
        return LucideIcons.ticket;
      case TeamPermission.finance:
        return LucideIcons.banknote;
      case TeamPermission.analytics:
        return LucideIcons.chartColumn;
      case TeamPermission.communications:
        return LucideIcons.messageCircle;
    }
  }

  bool get isHighSensitivity => this == TeamPermission.finance;
}

enum MemberStatus { activePreview, invitePendingPreview }

extension MemberStatusExtension on MemberStatus {
  String get label {
    switch (this) {
      case MemberStatus.activePreview:
        return 'Active';
      case MemberStatus.invitePendingPreview:
        return 'Invite Pending';
    }
  }

  Color get color {
    switch (this) {
      case MemberStatus.activePreview:
        return VendorColors.success;
      case MemberStatus.invitePendingPreview:
        return const PassColor(0xFF9A5E00, 0xFFECBF79);
    }
  }

  Color get backgroundColor {
    switch (this) {
      case MemberStatus.activePreview:
        return VendorColors.successLight;
      case MemberStatus.invitePendingPreview:
        return VendorColors.lightOrange;
    }
  }
}

class VendorTeamMember {
  final String id;
  final String name;
  final String email;
  final String phone;
  final TeamRole role;
  final Set<TeamPermission> permissions;
  final String dateAdded;
  final MemberStatus status;

  const VendorTeamMember({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.role,
    required this.permissions,
    required this.dateAdded,
    this.status = MemberStatus.activePreview,
  });

  VendorTeamMember copyWith({
    String? id,
    String? name,
    String? email,
    String? phone,
    TeamRole? role,
    Set<TeamPermission>? permissions,
    String? dateAdded,
    MemberStatus? status,
  }) {
    return VendorTeamMember(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      permissions: permissions ?? this.permissions,
      dateAdded: dateAdded ?? this.dateAdded,
      status: status ?? this.status,
    );
  }
}
