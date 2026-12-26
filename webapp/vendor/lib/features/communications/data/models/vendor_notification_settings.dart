/// Notification channels and category delivery preferences.
class VendorNotificationSettings {
  final bool inAppAlerts;
  final bool emailAlerts;
  final bool pushAlerts;
  final bool orderUpdates;
  final bool appointmentReminders;
  final bool ticketSales;
  final bool paymentSettlements;
  final bool customerInquiries;
  final bool reviewAlerts;
  final bool marketingTips;

  const VendorNotificationSettings({
    this.inAppAlerts = true,
    this.emailAlerts = true,
    this.pushAlerts = true,
    this.orderUpdates = true,
    this.appointmentReminders = true,
    this.ticketSales = true,
    this.paymentSettlements = true,
    this.customerInquiries = true,
    this.reviewAlerts = true,
    this.marketingTips = false,
  });

  Map<String, bool> toJson() => {
    'inAppAlerts': inAppAlerts,
    'emailAlerts': emailAlerts,
    'pushAlerts': pushAlerts,
    'orderUpdates': orderUpdates,
    'appointmentReminders': appointmentReminders,
    'ticketSales': ticketSales,
    'paymentSettlements': paymentSettlements,
    'customerInquiries': customerInquiries,
    'reviewAlerts': reviewAlerts,
    'marketingTips': marketingTips,
  };

  factory VendorNotificationSettings.fromJson(Map<String, dynamic> m) =>
      VendorNotificationSettings(
        inAppAlerts: m['inAppAlerts'] != false,
        emailAlerts: m['emailAlerts'] != false,
        pushAlerts: m['pushAlerts'] != false,
        orderUpdates: m['orderUpdates'] != false,
        appointmentReminders: m['appointmentReminders'] != false,
        ticketSales: m['ticketSales'] != false,
        paymentSettlements: m['paymentSettlements'] != false,
        customerInquiries: m['customerInquiries'] != false,
        reviewAlerts: m['reviewAlerts'] != false,
        marketingTips: m['marketingTips'] == true,
      );

  VendorNotificationSettings copyWith({
    bool? inAppAlerts,
    bool? emailAlerts,
    bool? pushAlerts,
    bool? orderUpdates,
    bool? appointmentReminders,
    bool? ticketSales,
    bool? paymentSettlements,
    bool? customerInquiries,
    bool? reviewAlerts,
    bool? marketingTips,
  }) {
    return VendorNotificationSettings(
      inAppAlerts: inAppAlerts ?? this.inAppAlerts,
      emailAlerts: emailAlerts ?? this.emailAlerts,
      pushAlerts: pushAlerts ?? this.pushAlerts,
      orderUpdates: orderUpdates ?? this.orderUpdates,
      appointmentReminders: appointmentReminders ?? this.appointmentReminders,
      ticketSales: ticketSales ?? this.ticketSales,
      paymentSettlements: paymentSettlements ?? this.paymentSettlements,
      customerInquiries: customerInquiries ?? this.customerInquiries,
      reviewAlerts: reviewAlerts ?? this.reviewAlerts,
      marketingTips: marketingTips ?? this.marketingTips,
    );
  }
}
