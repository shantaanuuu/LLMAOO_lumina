import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// 🎨 SAME COLORS AS HOME PAGE
const _cream = Color(0xFFFAFAF4);
const _sage = Color(0xFF8EB7A2);
const _mint = Color(0xFFA3D2CA);
const _charcoal = Color(0xFF2E2E2E);
const _sun = Color(0xFFF6D186);
const _white = Colors.white;

class AlertsPage extends StatelessWidget {
  const AlertsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,

      // ── Top Bar ─────────────────────────────
      appBar: AppBar(
        backgroundColor: _cream,
        elevation: 0,
        title: const Text(
          "Alerts 🔔",
          style: TextStyle(
            color: _charcoal,
            fontWeight: FontWeight.w800,
          ),
        ),
        iconTheme: const IconThemeData(color: _charcoal),
      ),

      // ── Body ───────────────────────────────
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('alerts')
            .orderBy('timestamp', descending: true)
            .snapshots(),
        builder: (context, snapshot) {

          // ⏳ Loading
          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: _sage),
            );
          }

          final docs = snapshot.data!.docs;

          // 📭 Empty State
          if (docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 90,
                    height: 90,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [_mint, _sage],
                      ),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.notifications_none_rounded,
                      size: 40,
                      color: _white,
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    "No alerts yet",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: _charcoal,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "Your attendance alerts will appear here",
                    style: TextStyle(
                      fontSize: 13,
                      color: _charcoal.withAlpha(140),
                    ),
                  ),
                ],
              ),
            );
          }

          // 📋 Alerts List
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final data = docs[index];

              final message = data['message'] ?? '';
              final percent = data['percent'] ?? 0;

              // 🎨 Color logic
              Color bg;
              IconData icon;

              if (percent <= 75) {
                bg = Colors.red.withAlpha(30);
                icon = Icons.warning_rounded;
              } else if (percent <= 80) {
                bg = _sun.withAlpha(80);
                icon = Icons.warning_amber_rounded;
              } else {
                bg = _mint.withAlpha(60);
                icon = Icons.check_circle_rounded;
              }

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _white,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: _charcoal.withAlpha(10),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),

                child: Row(
                  children: [
                    // Icon box
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(icon, color: _charcoal, size: 22),
                    ),

                    const SizedBox(width: 14),

                    // Text
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Attendance Alert",
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: _charcoal,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            message,
                            style: TextStyle(
                              fontSize: 12,
                              color: _charcoal.withAlpha(160),
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Chevron
                    Icon(Icons.chevron_right_rounded,
                        color: _charcoal.withAlpha(120)),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}