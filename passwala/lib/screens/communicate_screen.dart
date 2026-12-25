import 'package:passwala/theme/pass_theme.dart';
import 'package:flutter/material.dart'
    hide InputDecoration, RichText, Text, Tooltip;
import '../i18n/app_i18n.dart';
import 'package:passwala/theme/pass_fonts.dart';
import '../constants/app_colors.dart';
import '../widgets/app_bottom_nav.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

class CommunicateScreen extends StatefulWidget {
  const CommunicateScreen({super.key});

  @override
  State<CommunicateScreen> createState() => _CommunicateScreenState();
}

class _CommunicateScreenState extends State<CommunicateScreen> {
  int _selectedTabIndex = 0;
  final List<String> _tabs = ['Chat', 'Calls', 'Contacts'];

  final List<Map<String, dynamic>> _chats = const [
    {
      'name': 'Amit Shah',
      'message': 'Hey! Are you coming?',
      'time': '10:24 AM',
      'unread': 2,
      'avatarColor': AppColors.primary,
      'initials': 'AS',
      'isGroup': false,
    },
    {
      'name': 'Family Group',
      'message': 'Mom: Dinner ready hai',
      'time': 'Yesterday',
      'unread': 1,
      'avatarColor': PassColor(0xFF9A5E00, 0xFFECBF79),
      'initials': 'FG',
      'isGroup': true,
    },
    {
      'name': 'Riya Patel',
      'message': 'Voice message',
      'isVoice': true,
      'time': 'Yesterday',
      'unread': 0,
      'avatarColor': AppColors.primary,
      'initials': 'RP',
      'isGroup': false,
    },
    {
      'name': 'Office Team',
      'message': 'Meeting at 4 PM',
      'time': 'Yesterday',
      'unread': 0,
      'avatarColor': AppColors.primary,
      'initials': 'OT',
      'isGroup': true,
    },
    {
      'name': 'Hardik',
      'message': 'Ok bro 👍',
      'time': 'Monday',
      'unread': 0,
      'avatarColor': PassColor(0xFFC2343C, 0xFFDF868B),
      'initials': 'H',
      'isGroup': false,
    },
    {
      'name': 'Priya',
      'message': 'See you soon! 😊',
      'time': 'Monday',
      'unread': 0,
      'avatarColor': AppColors.primary,
      'initials': 'P',
      'isGroup': false,
    },
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const AppBottomNav(current: AppTab.explore, followOrigin: true),
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        automaticallyImplyLeading: true,
        backgroundColor: Colors.transparent,
        elevation: 0,

        title: Text(
          'Communicate',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Starting new conversation...'),
              backgroundColor: AppColors.action,
            ),
          );
        },
        backgroundColor: AppColors.action,
        elevation: 4,
        child: const Icon(LucideIcons.plus, color: AppColors.onAction, size: 28),
      ),
      body: Column(
        children: [
          // Tabs: Chat, Calls, Contacts
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: List.generate(_tabs.length, (index) {
                final isSelected = _selectedTabIndex == index;
                return GestureDetector(
                  onTap: () => setState(() => _selectedTabIndex = index),
                  child: Container(
                    margin: const EdgeInsets.only(right: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.glow
                          : AppColors.lightBg,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _tabs[index],
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: isSelected
                            ? AppColors.onPrimary
                            : AppColors.textSecondary,
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 6),

          // Chat List
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              itemCount: _chats.length,
              separatorBuilder: (context, idx) => const Divider(
                height: 1,
                indent: 64,
                color: AppColors.border,
              ),
              itemBuilder: (context, index) {
                final chat = _chats[index];
                final unread = (chat['unread'] as int?) ?? 0;
                final isVoice = (chat['isVoice'] as bool?) ?? false;

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      // Avatar
                      Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: (chat['avatarColor'] as Color).withValues(
                            alpha: 0.15,
                          ),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: (chat['avatarColor'] as Color).withValues(
                              alpha: 0.3,
                            ),
                            width: 1.5,
                          ),
                        ),
                        child: Center(
                          child: Icon(
                            chat['isGroup'] == true
                                ? LucideIcons.users
                                : LucideIcons.user,
                            size: 26,
                            color: chat['avatarColor'] as Color,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),

                      // Message Body
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              chat['name'] as String,
                              style: GoogleFonts.poppins(
                                fontSize: 14.5,
                                fontWeight: unread > 0
                                    ? FontWeight.w700
                                    : FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                if (isVoice) ...[
                                  const Icon(
                                    Icons.mic_rounded,
                                    size: 15,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                Expanded(
                                  child: Text(
                                    chat['message'] as String,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.poppins(
                                      fontSize: 12.5,
                                      color: unread > 0
                                          ? AppColors.textPrimary
                                          : AppColors.textSecondary,
                                      fontWeight: unread > 0
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Time & Unread Badge
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            chat['time'] as String,
                            style: GoogleFonts.poppins(
                              fontSize: 11,
                              color: unread > 0
                                  ? AppColors.primary
                                  : AppColors.textMuted,
                              fontWeight: unread > 0
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                            ),
                          ),
                          const SizedBox(height: 4),
                          if (unread > 0)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: const BoxDecoration(
                                color: AppColors.glow,
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                '$unread',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.onPrimary,
                                ),
                              ),
                            )
                          else
                            const SizedBox(height: 18),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
