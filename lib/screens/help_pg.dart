import 'package:flutter/material.dart';

class HelpSupportPage extends StatelessWidget {
  const HelpSupportPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAF4),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Color(0xFF2E2E2E)),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Help & Support',
          style: TextStyle(color: Color(0xFF2E2E2E), fontWeight: FontWeight.w800, fontSize: 20, letterSpacing: -0.5),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        physics: const BouncingScrollPhysics(),
        children: [
          _buildFaqItem('How do I scan my timetable?', 'Go to the Timetable tab and tap the glowing + button. Aim your camera at a clear, physical timetable. Lumina will read it and convert it to your daily schedule.'),
          const SizedBox(height: 16),
          _buildFaqItem('How is Cognitive Debt Score calculated?', 'It uses background usage stats on Android. If you switch between apps frequently or spend too much time on apps tagged as distractions during a Focus Session, your debt score increases.'),
          const SizedBox(height: 16),
          _buildFaqItem('How do Study Squads work?', 'Study Squads let you create custom group chats with your friends. Inside, you can collectively generate actionable tasks, mark them complete, and compete on the cross-group leaderboard!'),
          const SizedBox(height: 32),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF8EB7A2),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                const Icon(Icons.support_agent_rounded, color: Colors.white, size: 40),
                const SizedBox(height: 12),
                const Text(
                  'Need more help?',
                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Reach out to our 24/7 technical team at support@lumina.dev for instant troubleshooting.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.5, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFaqItem(String question, String answer) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withAlpha(10), blurRadius: 16, offset: const Offset(0, 4)),
        ],
      ),
      child: ExpansionTile(
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        iconColor: const Color(0xFF8EB7A2),
        childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        title: Text(
          question,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF2E2E2E)),
        ),
        children: [
          Text(
            answer,
            style: const TextStyle(fontSize: 14, color: Color(0xFF2E2E2E), height: 1.5, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}
