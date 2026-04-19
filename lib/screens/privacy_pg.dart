import 'package:flutter/material.dart';

class PrivacySecurityPage extends StatelessWidget {
  const PrivacySecurityPage({super.key});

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
          'Privacy & Security',
          style: TextStyle(color: Color(0xFF2E2E2E), fontWeight: FontWeight.w800, fontSize: 20, letterSpacing: -0.5),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        physics: const BouncingScrollPhysics(),
        children: [
          _buildCard(
            'Data Encryption',
            'Your data is secured with industry-standard encryption. We use TLS for transit and AES-256 for at-rest data. Lumina guarantees your study habits and timetable are safe.',
            Icons.lock_rounded,
          ),
          const SizedBox(height: 16),
          _buildCard(
            'Local First',
            'Many features like OCR and local timetable analysis happen right on your device. We never upload your raw calendar images without your explicit consent.',
            Icons.smartphone_rounded,
          ),
          const SizedBox(height: 16),
          _buildCard(
            'Usage Tracking',
            'Usage stats requested by Lumina (like Android App Usage) are used strictly locally to calculate your Cognitive Debt Score. Lumina does not sell or share this data.',
            Icons.shield_rounded,
          ),
          const SizedBox(height: 16),
          _buildCard(
            'AI Interactions',
            'Group AI summaries and tasks generated via prompts use secure API connections. No personal conversations are permanently stored for AI training.',
            Icons.smart_toy_rounded,
          ),
        ],
      ),
    );
  }

  Widget _buildCard(String title, String desc, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(10),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF8EB7A2).withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: const Color(0xFF8EB7A2), size: 24),
              ),
              const SizedBox(width: 12),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF2E2E2E),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            desc,
            style: const TextStyle(
              fontSize: 14,
              color: Color(0xFF2E2E2E),
              height: 1.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
