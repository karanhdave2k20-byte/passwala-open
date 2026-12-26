import 'package:passwala/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../widgets/pass_toon.dart';
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/feature_flags.dart';
import '../constants/app_colors.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Passwala – Screen 114: Live Support Assistant Chat
///
/// Customer support chat interface prepared for future AI and human agent integration.
///
/// STRICT RESTRICTIONS:
/// - Explicitly marked as "Not Connected".
/// - Messages typed here are local previews only and are NOT transmitted to servers.
/// - Does not fabricate artificial agent replies, typing bubbles, or fake online statuses.
/// - Suggested help topics display verified static assistance guidance.
class LiveSupportChatScreen extends StatefulWidget {
  const LiveSupportChatScreen({super.key});

  @override
  State<LiveSupportChatScreen> createState() => _LiveSupportChatScreenState();
}

class _ChatMessagePreview {
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final bool isInformationalGuidance;

  _ChatMessagePreview({
    required this.text,
    required this.isUser,
    required this.timestamp,
    this.isInformationalGuidance = false,
  });
}

class _LiveSupportChatScreenState extends State<LiveSupportChatScreen> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<_ChatMessagePreview> _messages = [];

  final Map<String, String> _topicGuidance = {
    'Order Help':
        'Informational Guide: To track active shop orders, navigate to Bookings > Near Shops > Track Order. Orders can be modified before merchant acceptance.',
    'Payment Help':
        'Informational Guide: Payments can be verified in Wallet > Recent Transactions. UPI, Card, and Cash on Delivery methods are supported locally.',
    if (FeatureFlags.showRides)
      'Ride Help':
          'Informational Guide: For active ride status, check Ride > Ride Status. In any immediate distress, exit safely and dial 112 directly.',
    'Service Help':
        'Informational Guide: Professional home service appointments can be reviewed under Bookings > Services. Provider visits are scheduled directly with local partners.',
    'Account Help':
        'Informational Guide: Update profile details, change passwords, and manage security settings under Profile > Security & Privacy.',
  };

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendMessage() {
    final text = _textController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _messages.add(
        _ChatMessagePreview(
          text: text,
          isUser: true,
          timestamp: DateTime.now(),
        ),
      );
      _textController.clear();
    });

    _scrollToBottom();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Live support is not connected yet. Messages entered here are local previews and are not sent to Passwala support.',
          style: GoogleFonts.poppins(fontSize: 12),
        ),
        backgroundColor: AppColors.action,
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _selectTopic(String topic) {
    final guidance = _topicGuidance[topic];
    if (guidance == null) return;

    setState(() {
      _messages.add(
        _ChatMessagePreview(
          text: guidance,
          isUser: false,
          timestamp: DateTime.now(),
          isInformationalGuidance: true,
        ),
      );
    });

    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _clearChat() {
    setState(() {
      _messages.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 600;

    final content = Scaffold(
      bottomNavigationBar: const AppBottomNav(current: AppTab.profile),
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: Colors.transparent,
        elevation: 0,

        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Support Assistant',
                  style: GoogleFonts.poppins(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const PassColor(0xFFFDEAEA, 0xFF391B1B),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: const PassColor(0xFFF2C4C6, 0xFF573234)),
                  ),
                  child: Text(
                    'Not Connected',
                    style: GoogleFonts.poppins(
                      fontSize: 9.5,
                      fontWeight: FontWeight.bold,
                      color: const PassColor(0xFFC2343C, 0xFFDF868B),
                    ),
                  ),
                ),
              ],
            ),
            Text(
              'Help & Inquiry Preview',
              style: GoogleFonts.poppins(
                color: AppColors.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          if (_messages.isNotEmpty)
            IconButton(
              icon: const Icon(
                LucideIcons.trash2,
                color: AppColors.textSecondary,
                size: 20,
              ),
              tooltip: tr('Clear Preview'),
              onPressed: _clearChat,
            ),
        ],
      ),
      body: Column(
        children: [
          // Mandatory Status Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            color: const PassColor(0xFFFDEAEA, 0xFF391B1B),
            child: Row(
              children: [
                const Icon(
                  LucideIcons.cloudOff,
                  size: 16,
                  color: PassColor(0xFFC2343C, 0xFFDF868B),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Live support is not connected yet. Messages entered here are local previews and are not sent to Passwala support.',
                    style: GoogleFonts.poppins(
                      fontSize: 10.5,
                      color: const PassColor(0xFFC2343C, 0xFFDF868B),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Chat Messages or Empty State
          Expanded(
            child: _messages.isEmpty
                ? _buildEmptyState()
                : _buildMessagesList(),
          ),

          // Suggested Help Topics Carousel
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
            color: AppColors.surface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 6),
                  child: Text(
                    'Suggested Help Guidance (Informational):',
                    style: GoogleFonts.poppins(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _topicGuidance.keys.map((topic) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ActionChip(
                          label: Text(topic),
                          onPressed: () => _selectTopic(topic),
                          backgroundColor: AppColors.lightBg,
                          labelStyle: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),

          // Input Bar
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            color: AppColors.surface,
            child: SafeArea(
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.attach_file_rounded,
                      color: AppColors.textMuted,
                    ),
                    tooltip: tr('Attachments (Disabled in Preview)'),
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'File attachments will be available upon live support server deployment.',
                            style: GoogleFonts.poppins(fontSize: 12),
                          ),
                          backgroundColor: AppColors.action,
                        ),
                      );
                    },
                  ),
                  Expanded(
                    child: TextField(
                      controller: _textController,
                      onSubmitted: (_) => _sendMessage(),
                      decoration: InputDecoration(
                        hintText: 'Type your question (local preview)...',
                        hintStyle: GoogleFonts.poppins(
                          fontSize: 12.5,
                          color: AppColors.textMuted,
                        ),
                        filled: true,
                        fillColor: AppColors.lightBg,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(20),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    decoration: const BoxDecoration(
                      color: AppColors.glow,
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      icon: const Icon(
                        LucideIcons.send,
                        color: AppColors.onPrimary,
                        size: 18,
                      ),
                      tooltip: tr('Send Preview'),
                      onPressed: _sendMessage,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    if (isDesktop) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: Container(
            width: 410,
            height: 870,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(38),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: content,
          ),
        ),
      );
    }

    return content;
  }

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const PassToon(Toon.vaatu, size: 124),
            const SizedBox(height: 18),
            Text(
              'How can we help you?',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Choose a topic or enter your question to preview how Passwala support will work.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    LucideIcons.lock,
                    size: 14,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Preview Session • Non-Transmitted Data',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessagesList() {
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(16),
      itemCount: _messages.length,
      itemBuilder: (context, index) {
        final msg = _messages[index];

        if (msg.isInformationalGuidance) {
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.lightOrange,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const PassColor(0xFFCDEBEC, 0xFF385152)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline,
                  size: 16,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    msg.text,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: AppColors.primary,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        return Align(
          alignment: Alignment.centerRight,
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.75,
            ),
            decoration: BoxDecoration(
              color: AppColors.glow,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  msg.text,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: AppColors.onPrimary,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${msg.timestamp.hour.toString().padLeft(2, '0')}:${msg.timestamp.minute.toString().padLeft(2, '0')} (Preview)',
                  style: GoogleFonts.poppins(
                    fontSize: 9.5,
                    color: AppColors.onPrimary.withValues(alpha: 0.75),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
