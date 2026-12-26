import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../constants/app_colors.dart';
import '../i18n/app_i18n.dart';
import '../services/api_service.dart';
import '../theme/pass_fonts.dart';
import '../utils/format.dart';
import '../widgets/app_bottom_nav.dart';
import '../widgets/support_email_card.dart';
import 'contact_support_screen.dart';
import 'support_tickets_screen.dart';

/// One subject of the Help page, with its questions and answers.
class HelpTopic {
  const HelpTopic(this.title, this.icon, this.contact, this.faqs);

  final String title;
  final IconData icon;

  /// The category chosen on the contact page.
  final String contact;
  final List<(String, String)> faqs;
}

const helpTopics = [
  HelpTopic('Orders from shops', LucideIcons.shoppingBag, 'Orders', [
    (
      'How do I place an order from local stores?',
      'Open Near Shops, choose a shop, add items to the cart and place the order. Pay on delivery, or at once by Paytm / UPI.',
    ),
    (
      'How will order tracking work?',
      'Open My Bookings to see if the shop accepted, started or finished your order. You also get a notification at each step.',
    ),
  ]),
  HelpTopic('Event tickets', LucideIcons.ticket, 'Events', [
    (
      'How do I book tickets for events?',
      'Open Events, choose an event, a date and a ticket, and pay with Paytm or any UPI app. Your ticket with its QR code is in My Tickets as soon as the payment is confirmed.',
    ),
    (
      'When can I enter with my ticket?',
      'From 1 hour before the event. Show the QR code of your ticket at the entry. It works once.',
    ),
    (
      'Are event ticket quantities limited?',
      'Yes. The organiser sets the seats, and the event page shows how many are left. You can book up to 5 tickets at a time.',
    ),
  ]),
  HelpTopic('Home services', LucideIcons.hammer, 'Services', [
    (
      'How do I request a local home service?',
      'Select your required trade (e.g. Electrician, Plumbing, AC Repair), choose a verified provider profile, pick a preferred date and time slot, and submit the booking request for provider confirmation.',
    ),
    (
      'Can I reschedule or cancel a service appointment?',
      'You can cancel in My Bookings until the appointment time. To change the time, call the provider; they can move it and you get a notification.',
    ),
  ]),
  HelpTopic('Payments & Refunds', LucideIcons.creditCard, 'Payments', [
    ('What is a UTR and where do I find it?', utrHelp),
    (
      'I paid, but my ticket or order is not there',
      'Open the payment page, enter the 12 digit UTR and tap "I have paid". If the page is closed, send us the UTR with Contact Support. Do not pay again.',
    ),
    (
      'Which payment methods will Passwala support?',
      'Shop orders: cash on delivery, or Paytm / UPI. Services: after the work, by Paytm / UPI or in cash. Event tickets: Paytm or any UPI app.',
    ),
    (
      'What is the refund turnaround time?',
      'Money you paid online goes back to your Passwala Pay balance as soon as the booking is cancelled.',
    ),
  ]),
  HelpTopic('Account & Login', LucideIcons.user, 'Account', [
    (
      'How do I create or update my Passwala account?',
      'Log in with your mobile number on WhatsApp or with Google. Change your name, email and photo any time in Profile.',
    ),
    (
      'What should I do if I forget my login credentials?',
      'Log in with your mobile number: a 6 digit code comes on WhatsApp, no password needed.',
    ),
  ]),
  HelpTopic('Safety & Privacy', LucideIcons.shield, 'Other', [
    (
      'How does Passwala safeguard personal data?',
      'Your number and address are shown only to the shop or provider you book with. We never ask for your OTP or UPI PIN.',
    ),
    (
      'What safety measures exist during trips and home visits?',
      'Check the name and booking ID before you let anyone in. In an emergency call 112.',
    ),
  ]),
];

/// Also shown on the payment page.
const utrHelp =
    'The UTR is the 12 digit number every UPI payment gets. It shows us which payment is yours.\n'
    'GPay: open the payment, see UPI transaction ID.\n'
    'Paytm: open the payment, see UPI Ref No.\n'
    'PhonePe: History, open the payment, see UTR.';

TextStyle _t(double size, FontWeight w, [Color c = AppColors.textPrimary]) =>
    GoogleFonts.poppins(fontSize: size, fontWeight: w, color: c);

/// Help: your last orders, the topics, and a way to write to us.
class HelpSupportScreen extends StatefulWidget {
  const HelpSupportScreen({super.key});

  @override
  State<HelpSupportScreen> createState() => _HelpSupportScreenState();
}

class _HelpSupportScreenState extends State<HelpSupportScreen> {
  List<Map<String, dynamic>> _recent = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final api = ApiService();
    if (!await api.hasServerSession()) return;
    final r = await api.getBookings();
    if (!mounted || !r.ok) return;
    setState(() {
      _recent = [
        for (final b in (r.data['bookings'] as List? ?? const []).take(3))
          if (b is Map) Map<String, dynamic>.from(b),
      ];
    });
  }

  void _open(Widget page) => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => page),
  );

  static (String, IconData, String) _of(Map<String, dynamic> b) {
    String? name(String key, String field) =>
        (b[key] as Map?)?[field]?.toString();
    return switch (b['kind']) {
      'event' => (name('event', 'title') ?? 'Event', LucideIcons.ticket, 'Events'),
      'service' => (
        name('service', 'name') ?? 'Service',
        LucideIcons.hammer,
        'Services',
      ),
      _ => (name('shop', 'name') ?? 'Order', LucideIcons.shoppingBag, 'Orders'),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 20,
        title: Text('Help', style: _t(20, FontWeight.w700)),
      ),
      bottomNavigationBar: const AppBottomNav(current: AppTab.profile),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
            children: [
              if (_recent.isNotEmpty) ...[
                _heading('Help with your last orders'),
                HelpCard(
                  children: [
                    for (final b in _recent)
                      () {
                        final (title, icon, contact) = _of(b);
                        final ref = b['reference']?.toString() ?? '';
                        return HelpRow(
                          key: Key('help-order-$ref'),
                          icon: icon,
                          title: title,
                          subtitle:
                              '$ref · ${Fmt.date(Fmt.parse(b['created_at']))} · ${Fmt.rupees(b['total'])}',
                          onTap: () => _open(
                            ContactSupportScreen(
                              initialCategory: contact,
                              initialSubject: '$ref: $title',
                            ),
                          ),
                        );
                      }(),
                  ],
                ),
                const SizedBox(height: 22),
              ],
              _heading('All topics'),
              HelpCard(
                children: [
                  for (final topic in helpTopics)
                    HelpRow(
                      key: Key('help-${topic.contact}'),
                      icon: topic.icon,
                      title: topic.title,
                      onTap: () => _open(HelpTopicScreen(topic)),
                    ),
                ],
              ),
              const SizedBox(height: 22),
              _heading('Need more help?'),
              HelpCard(
                children: [
                  HelpRow(
                    key: const Key('help-contact'),
                    icon: LucideIcons.messageCircle,
                    title: 'Contact Support',
                    subtitle: 'Write to us. We answer in the app.',
                    onTap: () => _open(const ContactSupportScreen()),
                  ),
                  HelpRow(
                    key: const Key('help-requests'),
                    icon: LucideIcons.clock,
                    title: 'My support requests',
                    onTap: () => _open(const SupportTicketsScreen()),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const SupportEmailCard(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(text, style: _t(15, FontWeight.w700)),
  );
}

/// The questions of one topic. The answer opens under the question.
class HelpTopicScreen extends StatelessWidget {
  const HelpTopicScreen(this.topic, {super.key});

  final HelpTopic topic;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleSpacing: 20,
        title: Text(topic.title, style: _t(20, FontWeight.w700)),
      ),
      bottomNavigationBar: const AppBottomNav(current: AppTab.profile),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
            children: [
              HelpCard(
                children: [
                  for (final (q, a) in topic.faqs)
                    Theme(
                      data: Theme.of(
                        context,
                      ).copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        tilePadding: const EdgeInsets.symmetric(horizontal: 16),
                        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        expandedCrossAxisAlignment: CrossAxisAlignment.start,
                        iconColor: AppColors.primary,
                        collapsedIconColor: AppColors.textSecondary,
                        title: Text(q, style: _t(14, FontWeight.w600)),
                        children: [
                          Text(
                            a,
                            style: _t(
                              13,
                              FontWeight.w400,
                              AppColors.textSecondary,
                            ).copyWith(height: 1.5),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 50,
                child: ElevatedButton.icon(
                  key: const Key('help-topic-contact'),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          ContactSupportScreen(initialCategory: topic.contact),
                    ),
                  ),
                  icon: const Icon(LucideIcons.messageCircle, size: 18),
                  label: Text(
                    'Contact Support',
                    style: _t(14, FontWeight.w700, AppColors.onAction),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.action,
                    foregroundColor: AppColors.onAction,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A white card with rows and thin lines between them.
class HelpCard extends StatelessWidget {
  const HelpCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: const BorderSide(color: AppColors.border),
    ),
    child: Column(
      children: [
        for (final (i, c) in children.indexed) ...[
          if (i > 0)
            const Divider(height: 1, indent: 16, endIndent: 16, color: AppColors.border),
          c,
        ],
      ],
    ),
  );
}

class HelpRow extends StatelessWidget {
  const HelpRow({
    super.key,
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.primary),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: _t(14, FontWeight.w600)),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    style: _t(12, FontWeight.w400, AppColors.textSecondary),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(
            LucideIcons.chevronRight,
            size: 18,
            color: AppColors.textMuted,
          ),
        ],
      ),
    ),
  );
}
