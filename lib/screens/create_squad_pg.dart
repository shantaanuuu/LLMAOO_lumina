// ============================================================
// create_squad_pg.dart
// Create a new Study Squad — clean, minimal, fully functional.
// BUG FIX: Selection tracked by uid (String), not SquadMember
//          objects (which lack == / hashCode, so Set.contains
//          always returned false on rebuilt stream items).
// ============================================================

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/squad_models.dart';
import '../services/squad_service.dart';
import '../services/user_service.dart';

const _indigo = Color(0xFF6366F1);
const _dark = Color(0xFF1E293B);
const _sub = Color(0xFF94A3B8);
const _border = Color(0xFFE8ECF4);
const _cardBg = Color(0xFFF8FAFC);

const _kEmojis = [
  '🎯', '🔥', '⚡', '🧠', '📚', '💡', '🚀', '🌟',
  '🏆', '💎', '🌙', '🎓', '🧩', '🔬', '🎸', '☕',
];

const _kHexColors = [
  '4F8EF7', '9B59B6', '1ABC9C', 'F7824F', 'E74C3C', 'F1C40F',
];

class CreateSquadPage extends StatefulWidget {
  const CreateSquadPage({super.key});

  @override
  State<CreateSquadPage> createState() => _CreateSquadPageState();
}

class _CreateSquadPageState extends State<CreateSquadPage> {
  final _nameCtrl = TextEditingController();
  String _selectedEmoji = '🎯';

  // ── FIX: track selected members by uid string, not SquadMember
  // objects. SquadMember is rebuilt by the stream on every snapshot,
  // so Set<SquadMember>.contains() fails without == / hashCode.
  final Set<String> _selectedUids = {};

  // Cache of all available members from the stream
  final Map<String, SquadMember> _memberCache = {};

  bool _isCreating = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      _snack('Give your squad a name!');
      return;
    }
    if (_selectedUids.isEmpty) {
      _snack('Add at least one teammate!');
      return;
    }
    setState(() => _isCreating = true);
    try {
      final members = _selectedUids
          .where(_memberCache.containsKey)
          .map((uid) => _memberCache[uid]!)
          .toList();

      await SquadService.createSquad(
        name: name,
        emoji: _selectedEmoji,
        members: members,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      _snack('Failed to create squad: $e');
    } finally {
      if (mounted) setState(() => _isCreating = false);
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  void _toggle(String uid) {
    setState(() {
      if (_selectedUids.contains(uid)) {
        _selectedUids.remove(uid);
      } else {
        _selectedUids.add(uid);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      body: SafeArea(
        child: Column(
          children: [
            _buildAppBar(),
            Expanded(
              child: ListView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 120),
                children: [
                  _buildNameRow(),
                  const SizedBox(height: 20),
                  _buildEmojiPicker(),
                  const SizedBox(height: 20),
                  _buildMemberList(),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomBar(),
    );
  }

  // ── App Bar ───────────────────────────────────────────────
  Widget _buildAppBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          _iconBtn(Icons.close_rounded, () => Navigator.pop(context)),
          const SizedBox(width: 14),
          const Expanded(
            child: Text(
              'New Study Squad',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: _dark,
              ),
            ),
          ),
          if (_selectedUids.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: _indigo.withAlpha(15),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '${_selectedUids.length} member${_selectedUids.length > 1 ? 's' : ''} selected',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: _indigo,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ── Name + Emoji inline row ───────────────────────────────
  Widget _buildNameRow() {
    return _card(
      label: 'SQUAD NAME',
      child: Row(
        children: [
          // Emoji trigger
          GestureDetector(
            onTap: () => _showEmojiSheet(),
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: _indigo.withAlpha(12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _indigo.withAlpha(40)),
              ),
              child: Center(
                child: Text(_selectedEmoji,
                    style: const TextStyle(fontSize: 22)),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: _nameCtrl,
              style: const TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w600, color: _dark),
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                hintText: 'e.g. DSA Grinders…',
                hintStyle:
                    const TextStyle(color: Color(0xFFCBD5E1), fontSize: 14),
                filled: true,
                fillColor: _cardBg,
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 13),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: _border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: _border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide:
                      const BorderSide(color: _indigo, width: 1.5),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Emoji picker (inline grid) ────────────────────────────
  Widget _buildEmojiPicker() {
    return _card(
      label: 'EMOJI',
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: _kEmojis.map((e) {
          final sel = e == _selectedEmoji;
          return GestureDetector(
            onTap: () => setState(() => _selectedEmoji = e),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: sel ? _indigo.withAlpha(15) : _cardBg,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: sel ? _indigo : _border,
                  width: sel ? 2 : 1,
                ),
              ),
              child:
                  Center(child: Text(e, style: const TextStyle(fontSize: 20))),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ── Emoji bottom sheet ────────────────────────────────────
  void _showEmojiSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36, height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFE2E8F0),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Pick an emoji',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _dark)),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _kEmojis.map((e) {
                return GestureDetector(
                  onTap: () {
                    setState(() => _selectedEmoji = e);
                    Navigator.pop(context);
                  },
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: _cardBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: _border),
                    ),
                    child: Center(
                        child:
                            Text(e, style: const TextStyle(fontSize: 22))),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  // ── Member list ───────────────────────────────────────────
  Widget _buildMemberList() {
    final me = FirebaseAuth.instance.currentUser;
    return _card(
      label: 'TEAMMATES',
      child: StreamBuilder<QuerySnapshot>(
        stream: UserService.otherUsersStream(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: _indigo),
              ),
            );
          }

          final docs =
              (snap.data?.docs ?? []).where((d) => d.id != me?.uid).toList();

          if (docs.isEmpty) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  'No other users yet.\nInvite friends to Lumina!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 13, color: _sub, height: 1.6),
                ),
              ),
            );
          }

          // Rebuild cache from latest stream data
          for (final doc in docs) {
            final data = doc.data() as Map<String, dynamic>;
            _memberCache[doc.id] = SquadMember(
              uid: doc.id,
              name: data['name'] as String? ?? 'User',
              colorIndex: data['colorIndex'] as int? ?? 0,
            );
          }

          return Column(
            children: docs.asMap().entries.map((entry) {
              final i = entry.key;
              final doc = entry.value;
              final data = doc.data() as Map<String, dynamic>;
              final uid = doc.id;
              final name = data['name'] as String? ?? 'User';
              final email = data['email'] as String? ?? '';
              final colorIndex = data['colorIndex'] as int? ?? 0;
              final hex = _kHexColors[colorIndex % _kHexColors.length];
              final avatarCol = Color(int.parse('FF$hex', radix: 16));

              // FIX: use uid string for selection check
              final isSelected = _selectedUids.contains(uid);

              final initials = name.trim().split(' ').take(2)
                  .map((w) => w.isEmpty ? '' : w[0].toUpperCase())
                  .join();

              return GestureDetector(
                onTap: () => _toggle(uid),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  margin: EdgeInsets.only(bottom: i < docs.length - 1 ? 8 : 0),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? _indigo.withAlpha(10)
                        : _cardBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isSelected ? _indigo : _border,
                      width: isSelected ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      // Avatar
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: avatarCol.withAlpha(25),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            initials,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: avatarCol,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Name + email
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(name,
                                style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: _dark)),
                            if (email.isNotEmpty)
                              Text(email,
                                  style: const TextStyle(
                                      fontSize: 11, color: _sub)),
                          ],
                        ),
                      ),
                      // Selection indicator
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: isSelected ? _indigo : Colors.transparent,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSelected ? _indigo : _border,
                            width: 2,
                          ),
                        ),
                        child: isSelected
                            ? const Icon(Icons.check_rounded,
                                color: Colors.white, size: 13)
                            : null,
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }

  // ── Bottom bar with Create button ─────────────────────────
  Widget _buildBottomBar() {
    return Container(
      color: Colors.white,
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 12,
        bottom: MediaQuery.of(context).padding.bottom + 12,
      ),
      child: SizedBox(
        width: double.infinity,
        height: 52,
        child: FilledButton(
          onPressed: _isCreating ? null : _create,
          style: FilledButton.styleFrom(
            backgroundColor: _selectedUids.isNotEmpty ? _indigo : const Color(0xFFE2E8F0),
            foregroundColor: _selectedUids.isNotEmpty ? Colors.white : _sub,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)),
            disabledBackgroundColor: const Color(0xFFE2E8F0),
          ),
          child: _isCreating
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white),
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.groups_rounded, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      _selectedUids.isEmpty
                          ? 'Select teammates first'
                          : 'Create Squad  (${_selectedUids.length + 1} members)',
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  // ── Helpers ───────────────────────────────────────────────
  Widget _card({required String label, required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _border),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withAlpha(4),
              blurRadius: 8,
              offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: _sub,
                  letterSpacing: 0.8)),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _iconBtn(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _border),
        ),
        child: Icon(icon, size: 18, color: const Color(0xFF64748B)),
      ),
    );
  }
}
