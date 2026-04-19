// ============================================================
// study_squads_pg.dart  
// Study Squads list page — shows all squads with live status.
// ============================================================

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/squad_models.dart';
import '../services/squad_service.dart';
import 'create_squad_pg.dart';
import 'squad_room_pg.dart';

const _indigo = Color(0xFF8EB7A2);
const _violet = Color(0xFFA3D2CA);
const _dark = Color(0xFF2E2E2E);
const _bg = Color(0xFFFAFAF4);

class StudySquadsPage extends StatelessWidget {
  const StudySquadsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(
          children: [
            _buildAppBar(context),
            Expanded(child: _buildBody(context)),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const CreateSquadPage()),
        ),
        backgroundColor: _indigo,
        foregroundColor: Colors.white,
        elevation: 3,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        icon: const Icon(Icons.group_add_rounded),
        label: const Text('New Squad',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border:
            Border(bottom: BorderSide(color: Color(0xFFA3D2CA).withAlpha(50), width: 1)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                  color: const Color(0xFFFAFAF4),
                  borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.arrow_back_rounded,
                  color: Color(0xFF2E2E2E), size: 20),
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [_indigo, _violet],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.groups_3_rounded,
                color: Colors.white, size: 20),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Study Squads',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: _dark)),
                Text('Focus together, grow together',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFFA3D2CA))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    final me = FirebaseAuth.instance.currentUser;
    if (me == null) {
      return const Center(
        child: Text('Sign in to join squads',
            style: TextStyle(color: Color(0xFF5A8B7E))),
      );
    }

    return StreamBuilder<List<StudySquad>>(
      stream: SquadService.watchMySquads(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: _indigo, strokeWidth: 2),
          );
        }

        final squads = snapshot.data ?? [];

        if (squads.isEmpty) {
          return _buildEmptyState(context);
        }

        return ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
          children: [
            _buildHeroCard(squads),
            const SizedBox(height: 20),
            _buildSectionLabel('YOUR SQUADS'),
            const SizedBox(height: 10),
            ...squads.map((s) => _SquadCard(squad: s)),
          ],
        );
      },
    );
  }

  Widget _buildHeroCard(List<StudySquad> squads) {
    final total = squads.length;
    final totalMinutes =
        squads.fold<int>(0, (sum, s) => sum + s.totalFocusMinutes);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF3D5A50), _indigo, _violet],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
              color: _indigo.withAlpha(60),
              blurRadius: 20,
              offset: const Offset(0, 8)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('🎯', style: TextStyle(fontSize: 28)),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(30),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text('Study Squads',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Colors.white)),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Focus together.\nAchieve more.',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _heroStat('$total', 'Squads'),
              const SizedBox(width: 20),
              _heroStat('${totalMinutes}m', 'Focus Time'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _heroStat(String value, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value,
            style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: Colors.white)),
        Text(label,
            style: TextStyle(
                fontSize: 11,
                color: Colors.white.withAlpha(180),
                fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _buildSectionLabel(String label) => Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Color(0xFFA3D2CA),
          letterSpacing: 0.8,
        ),
      );

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: const Color(0xFFA3D2CA).withAlpha(35),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(Icons.group_add_rounded,
                  size: 36, color: _indigo),
            ),
            const SizedBox(height: 20),
            const Text('No squads yet',
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: _dark)),
            const SizedBox(height: 8),
            const Text(
              'Create a squad with your friends and start studying together. Live focus tracking + shared sessions!',
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 13,
                  color: Color(0xFFA3D2CA),
                  height: 1.6),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const CreateSquadPage()),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: _indigo,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                    horizontal: 24, vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Create Your First Squad',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Squad Card ────────────────────────────────────────────────
class _SquadCard extends StatelessWidget {
  final StudySquad squad;
  const _SquadCard({required this.squad});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => SquadRoomPage(squad: squad)),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFA3D2CA).withAlpha(50)),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withAlpha(5),
                blurRadius: 12,
                offset: const Offset(0, 3)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xFFA3D2CA).withAlpha(35),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Center(
                    child: Text(squad.emoji,
                        style: const TextStyle(fontSize: 24)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(squad.name,
                          style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: _dark)),
                      Row(
                        children: [
                          const Icon(Icons.people_outline_rounded,
                              size: 12, color: Color(0xFFA3D2CA)),
                          const SizedBox(width: 4),
                          Text('${squad.members.length} members',
                              style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFFA3D2CA))),
                          if (squad.streak > 0) ...[
                            const SizedBox(width: 8),
                            Text('🔥 ${squad.streak}d',
                                style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFFF6D186))),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                // Live presence indicator from stream
                _LivePresenceIndicator(squadId: squad.id),
                const SizedBox(width: 6),
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: _indigo.withAlpha(18),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.chevron_right_rounded,
                      color: _indigo, size: 16),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Member avatar strip
            Row(
              children: [
                ...squad.members.take(5).map((m) {
                  final hex = [
                    '4F8EF7','9B59B6','1ABC9C','F7824F','E74C3C','F1C40F'
                  ][m.colorIndex % 6];
                  final color =
                      Color(int.parse('FF$hex', radix: 16));
                  return Container(
                    width: 28,
                    height: 28,
                    margin:
                        const EdgeInsets.only(right: 4),
                    decoration: BoxDecoration(
                      color: color.withAlpha(28),
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: Colors.white, width: 2),
                    ),
                    child: Center(
                      child: Text(m.initials,
                          style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              color: color)),
                    ),
                  );
                }),
                if (squad.members.length > 5)
                  Container(
                    width: 28,
                    height: 28,
                    decoration: const BoxDecoration(
                      color: Color(0xFFFAFAF4),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        '+${squad.members.length - 5}',
                        style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF2E2E2E).withAlpha(130)),
                      ),
                    ),
                  ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: _indigo.withAlpha(12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${squad.totalFocusMinutes}m focus',
                    style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: _indigo),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── Live presence count badge ─────────────────────────────────
class _LivePresenceIndicator extends StatelessWidget {
  final String squadId;
  const _LivePresenceIndicator({required this.squadId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<MemberPresence>>(
      stream: SquadService.watchPresence(squadId),
      builder: (context, snap) {
        final presences = snap.data ?? [];
        final liveCount = presences.where((p) => p.isInFocus).length;

        if (liveCount == 0) return const SizedBox.shrink();

        return Container(
          padding:
              const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF16A34A), Color(0xFF6B9E88)],
            ),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 5,
                height: 5,
                decoration: const BoxDecoration(
                    color: Color(0xFFA3D2CA),
                    shape: BoxShape.circle),
              ),
              const SizedBox(width: 4),
              Text(
                '$liveCount',
                style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: Colors.white),
              ),
            ],
          ),
        );
      },
    );
  }
}


