// ============================================================
// dashboard_card.dart
// Reusable summary stat card used in the Dashboard.
// ============================================================

import 'package:flutter/material.dart';
import '../models/dashboard_models.dart';
import '../utils/color_utils.dart';

class DashboardCard extends StatelessWidget {
  final SummaryCardModel data;

  const DashboardCard({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final cardColor = hexToColor(data.colorHex);
    final iconData = _resolveIcon(data.iconAsset);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: cardColor.withAlpha((0.15 * 255).round()),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
        border: Border.all(color: cardColor.withAlpha((0.12 * 255).round()), width: 1.2),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: cardColor.withAlpha((0.12 * 255).round()),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(iconData, color: cardColor, size: 22),
          ),
          const SizedBox(height: 12),
          Text(
            data.value,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: cardColor,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            data.title,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1A1A2E),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            data.subtitle,
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey.shade500,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  IconData _resolveIcon(String name) {
    const map = {
      'calendar_today': Icons.calendar_today_rounded,
      'assignment': Icons.assignment_rounded,
      'notifications': Icons.notifications_rounded,
      'school': Icons.school_rounded,
    };
    return map[name] ?? Icons.circle;
  }
}