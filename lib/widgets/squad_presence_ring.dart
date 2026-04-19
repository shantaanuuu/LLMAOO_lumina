// ============================================================
// squad_presence_ring.dart
// Animated focus presence ring for squad members.
// ============================================================

import 'package:flutter/material.dart';
import '../models/squad_models.dart';

class SquadPresenceRing extends StatefulWidget {
  final MemberPresence presence;
  final double size;
  final bool showName;
  final bool showScore;

  const SquadPresenceRing({
    super.key,
    required this.presence,
    this.size = 64,
    this.showName = true,
    this.showScore = false,
  });

  @override
  State<SquadPresenceRing> createState() => _SquadPresenceRingState();
}

class _SquadPresenceRingState extends State<SquadPresenceRing>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseCtrl;
  late Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _pulseAnim = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
    );
    if (widget.presence.isInFocus) {
      _pulseCtrl.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(SquadPresenceRing old) {
    super.didUpdateWidget(old);
    if (widget.presence.isInFocus && !_pulseCtrl.isAnimating) {
      _pulseCtrl.repeat(reverse: true);
    } else if (!widget.presence.isInFocus && _pulseCtrl.isAnimating) {
      _pulseCtrl.stop();
      _pulseCtrl.value = 0.85;
    }
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  Color get _ringColor {
    switch (widget.presence.status) {
      case PresenceStatus.deepFocus:
        return const Color(0xFF22C55E);
      case PresenceStatus.distracted:
        return const Color(0xFFF59E0B);
      case PresenceStatus.highSwitching:
        return const Color(0xFFEF4444);
      case PresenceStatus.offline:
        return const Color(0xFFCBD5E1);
    }
  }

  Color get _avatarColor {
    final hex = widget.presence.hexColor;
    return Color(int.parse('FF$hex', radix: 16));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _pulseAnim,
          builder: (context, child) {
            return Stack(
              alignment: Alignment.center,
              children: [
                // Outer pulse glow
                if (widget.presence.isInFocus)
                  Container(
                    width: widget.size * _pulseAnim.value * 1.28,
                    height: widget.size * _pulseAnim.value * 1.28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _ringColor.withAlpha(
                        (0.2 * (1 - (_pulseAnim.value - 0.85) / 0.15) * 255)
                            .round(),
                      ),
                    ),
                  ),
                // Ring
                Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _ringColor,
                      width: widget.presence.isInFocus ? 3 : 2,
                    ),
                  ),
                ),
                // Avatar
                Container(
                  width: widget.size - 8,
                  height: widget.size - 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _avatarColor.withAlpha(28),
                  ),
                  child: Center(
                    child: Text(
                      widget.presence.initials,
                      style: TextStyle(
                        fontSize: widget.size * 0.28,
                        fontWeight: FontWeight.w800,
                        color: _avatarColor,
                      ),
                    ),
                  ),
                ),
                // Status dot
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: widget.size * 0.24,
                    height: widget.size * 0.24,
                    decoration: BoxDecoration(
                      color: _ringColor,
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: Colors.white, width: 2),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
        if (widget.showName) ...[
          const SizedBox(height: 6),
          SizedBox(
            width: widget.size + 8,
            child: Text(
              widget.presence.name.split(' ').first,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFF475569),
              ),
            ),
          ),
          if (widget.presence.isInFocus)
            Text(
              _formatDuration(widget.presence.focusDuration),
              style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w600,
                color: Color(0xFF22C55E),
              ),
            ),
        ],
        if (widget.showScore && widget.presence.isInFocus)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: _ringColor.withAlpha(20),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                widget.presence.cognitiveDebtScore.round().toString(),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: _ringColor,
                ),
              ),
            ),
          ),
      ],
    );
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    if (m > 0) return '${m}m ${s}s';
    return '${s}s';
  }
}

// ── Compact mini ring for list tiles ────────────────────────
class MiniPresenceIndicator extends StatelessWidget {
  final PresenceStatus status;
  const MiniPresenceIndicator({super.key, required this.status});

  Color get _color {
    switch (status) {
      case PresenceStatus.deepFocus:
        return const Color(0xFF22C55E);
      case PresenceStatus.distracted:
        return const Color(0xFFF59E0B);
      case PresenceStatus.highSwitching:
        return const Color(0xFFEF4444);
      case PresenceStatus.offline:
        return const Color(0xFFCBD5E1);
    }
  }

  String get _label {
    switch (status) {
      case PresenceStatus.deepFocus:
        return 'Deep Focus';
      case PresenceStatus.distracted:
        return 'Distracted';
      case PresenceStatus.highSwitching:
        return 'Switching';
      case PresenceStatus.offline:
        return 'Offline';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: _color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          _label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: _color,
          ),
        ),
      ],
    );
  }
}

// ── Squad Flow Chart (mini bar chart of debt scores) ─────────
class SquadFlowChart extends StatelessWidget {
  final List<MemberPresence> presences;

  const SquadFlowChart({super.key, required this.presences});

  @override
  Widget build(BuildContext context) {
    final active = presences.where((p) => p.isInFocus).toList()
      ..sort((a, b) =>
          a.cognitiveDebtScore.compareTo(b.cognitiveDebtScore));

    if (active.isEmpty) {
      return const Center(
        child: Text(
          'No one is in focus right now.',
          style: TextStyle(
            fontSize: 13,
            color: Color(0xFF94A3B8),
            fontWeight: FontWeight.w500,
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: active.map((p) {
        final score = p.cognitiveDebtScore.clamp(0, 100);
        final color = score < 35
            ? const Color(0xFF22C55E)
            : score < 65
                ? const Color(0xFFF59E0B)
                : const Color(0xFFEF4444);
        final avatarColor = Color(
            int.parse('FF${p.hexColor}', radix: 16));

        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              CircleAvatar(
                radius: 13,
                backgroundColor: avatarColor.withAlpha(28),
                child: Text(
                  p.initials,
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: avatarColor,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          p.name.split(' ').first,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        Text(
                          score.round().toString(),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: color,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: TweenAnimationBuilder<double>(
                        duration: const Duration(milliseconds: 600),
                        tween:
                            Tween<double>(begin: 0, end: score / 100),
                        builder: (ctx, val, _) => LinearProgressIndicator(
                          value: val,
                          minHeight: 6,
                          backgroundColor: const Color(0xFFF1F5F9),
                          valueColor:
                              AlwaysStoppedAnimation<Color>(color),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
