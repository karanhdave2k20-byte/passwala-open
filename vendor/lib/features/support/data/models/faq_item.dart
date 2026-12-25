enum FaqCategory {
  accountVerification,
  productsInventory,
  orders,
  servicesAppointments,
  eventsTickets,
  earningsPayouts,
  securityPrivacy,
}

extension FaqCategoryExtension on FaqCategory {
  String get label {
    switch (this) {
      case FaqCategory.accountVerification:
        return 'Account & Verification';
      case FaqCategory.productsInventory:
        return 'Products & Inventory';
      case FaqCategory.orders:
        return 'Orders & Fulfillment';
      case FaqCategory.servicesAppointments:
        return 'Services & Appointments';
      case FaqCategory.eventsTickets:
        return 'Events & Tickets';
      case FaqCategory.earningsPayouts:
        return 'Passwala Pay';
      case FaqCategory.securityPrivacy:
        return 'Security & Privacy';
    }
  }
}

class FaqItem {
  final String id;
  final FaqCategory category;
  final String question;
  final String answer;

  const FaqItem({
    required this.id,
    required this.category,
    required this.question,
    required this.answer,
  });

  static List<FaqItem> getDefaultFaqs() {
    return const [
      FaqItem(
        id: 'FAQ-01',
        category: FaqCategory.accountVerification,
        question: 'When does my Home open?',
        answer:
            'Finish 100% of your profile and send it. Home opens as soon as Passwala approves your business.',
      ),
      FaqItem(
        id: 'FAQ-02',
        category: FaqCategory.accountVerification,
        question: 'Can I run a shop and events with one number?',
        answer:
            'Yes. On Home, swipe My businesses and tap Add another business. Your address is filled in for you.',
      ),
      FaqItem(
        id: 'FAQ-03',
        category: FaqCategory.productsInventory,
        question: 'How do low stock alerts work?',
        answer:
            'When the stock of a product gets low, it is marked Low Stock and listed in Stock alerts.',
      ),
      FaqItem(
        id: 'FAQ-04',
        category: FaqCategory.orders,
        question: 'What do I do with a new order?',
        answer:
            'Open Activity, tap the order and accept it. Then mark it ready and completed.',
      ),
      FaqItem(
        id: 'FAQ-05',
        category: FaqCategory.servicesAppointments,
        question: 'How do I change the time of a booking?',
        answer:
            'Open the booking, tap Reschedule Appointment and pick a new date and time.',
      ),
      FaqItem(
        id: 'FAQ-06',
        category: FaqCategory.eventsTickets,
        question: 'How do I check tickets at the gate?',
        answer:
            'Open Scan tickets and point the camera at the QR on the ticket. You can also type the booking ID. Each ticket works once, from 1 hour before the event.',
      ),
      FaqItem(
        id: 'FAQ-07',
        category: FaqCategory.earningsPayouts,
        question: 'When does money come to Passwala Pay?',
        answer:
            'When a customer paid online by Paytm / UPI and the order, booking or ticket is completed.',
      ),
      FaqItem(
        id: 'FAQ-08',
        category: FaqCategory.earningsPayouts,
        question: 'How do I get the money in my bank?',
        answer:
            'Open Pay, tap Withdraw to UPI and enter your UPI ID. Passwala sends it and marks it paid.',
      ),
      FaqItem(
        id: 'FAQ-09',
        category: FaqCategory.securityPrivacy,
        question: 'How do I lock the app?',
        answer:
            'Open Profile, then Security & Privacy Settings, and turn on Biometric Login.',
      ),
    ];
  }
}
