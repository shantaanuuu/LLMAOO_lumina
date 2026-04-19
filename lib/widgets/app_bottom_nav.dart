// ============================================================
// app_bottom_nav.dart
// Palette: Soft Cream · Sage Green · Mint Mist · Charcoal · Sunlight
// ============================================================

import 'package:flutter/material.dart';

// ── Palette ───────────────────────────────────────────────────
const _navCream    = Color(0xFFFAFAF4);
const _navSage     = Color(0xFF8EB7A2);
const _navCharcoal = Color(0xFF2E2E2E);

class AppBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _navCream,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        boxShadow: [
          BoxShadow(
            color: _navCharcoal.withAlpha(14),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _NavItem(icon: Icons.home_outlined,    activeIcon: Icons.home_rounded,    label: 'Home',       index: 0, current: currentIndex, onTap: onTap),
              _NavItem(icon: Icons.calendar_today_outlined, activeIcon: Icons.calendar_today_rounded, label: 'Timetable', index: 1, current: currentIndex, onTap: onTap),
              _NavItem(icon: Icons.check_circle_outline_rounded, activeIcon: Icons.check_circle_rounded, label: 'Attendance', index: 2, current: currentIndex, onTap: onTap),
              _NavItem(icon: Icons.view_kanban_outlined, activeIcon: Icons.view_kanban_rounded, label: 'Tasks',      index: 3, current: currentIndex, onTap: onTap),
              _NavItem(icon: Icons.account_balance_wallet_outlined, activeIcon: Icons.account_balance_wallet_rounded, label: 'Expenses',   index: 4, current: currentIndex, onTap: onTap),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int index;
  final int current;
  final ValueChanged<int> onTap;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.index,
    required this.current,
    required this.onTap,
  });

  bool get _active => index == current;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onTap(index),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeInOut,
        padding: EdgeInsets.symmetric(
          horizontal: _active ? 14 : 10,
          vertical: 7,
        ),
        decoration: BoxDecoration(
          color: _active ? _navSage.withAlpha(35) : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: Icon(
                _active ? activeIcon : icon,
                key: ValueKey(_active),
                color: _active ? _navSage : _navCharcoal.withAlpha(100),
                size: 22,
              ),
            ),
            const SizedBox(height: 3),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 180),
              style: TextStyle(
                fontSize: 10,
                fontWeight: _active ? FontWeight.w700 : FontWeight.w500,
                color: _active ? _navSage : _navCharcoal.withAlpha(100),
                letterSpacing: 0.1,
              ),
              child: Text(label),
            ),
          ],
        ),
      ),
    );
  }
}