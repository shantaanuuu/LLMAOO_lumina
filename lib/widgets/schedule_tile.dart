// ============================================================
// schedule_tile.dart
// Reusable tile for displaying a single schedule/class entry.
// ============================================================

import 'package:flutter/material.dart';
import '../models/dashboard_models.dart';

class ScheduleTile extends StatelessWidget {
  final ScheduleItem item;

  const ScheduleTile({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: item.isOngoing
            ? const Color(0xFF4F8EF7).withAlpha((0.07 * 255).round())
            : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: item.isOngoing
              ? const Color(0xFF4F8EF7).withAlpha((0.4 * 255).round())
              : const Color(0xFFEEEEF5),
          width: 1.2,
        ),
        boxShadow: [
          if (!item.isOngoing)
            BoxShadow(
              color: Colors.black.withAlpha((0.04 * 255).round()),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 72,
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
            decoration: BoxDecoration(
              color: item.isOngoing
                  ? const Color(0xFF4F8EF7)
                  : const Color(0xFFF5F5FA),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                bottomLeft: Radius.circular(16),
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  item.startTime,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: item.isOngoing ? Colors.white : const Color(0xFF4F8EF7),
                  ),
                ),
                const SizedBox(height: 2),
                Container(
                  height: 1,
                  width: 20,
                  color: item.isOngoing ? Colors.white54 : Colors.grey.shade300,
                ),
                const SizedBox(height: 2),
                Text(
                  item.endTime,
                  style: TextStyle(
                    fontSize: 11,
                    color: item.isOngoing ? Colors.white70 : Colors.grey.shade500,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.subject,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1A1A2E),
                          ),
                        ),
                      ),
                      if (item.isOngoing)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFF4F8EF7),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'LIVE',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Icon(Icons.person_outline_rounded, size: 12, color: Colors.grey.shade500),
                      const SizedBox(width: 4),
                      Text(item.teacher, style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
                      const SizedBox(width: 12),
                      Icon(Icons.room_outlined, size: 12, color: Colors.grey.shade500),
                      const SizedBox(width: 4),
                      Text(item.room, style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}