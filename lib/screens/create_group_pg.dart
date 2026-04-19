// ============================================================
// create_group_pg.dart
// Create a custom group – pick name, emoji, and members.
// Creator automatically becomes the leader.
// ============================================================

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/chat_models.dart';

const _primary = Color(0xFF4F8EF7);
const _secondary = Color(0xFF9B59B6);
const _bg = Color(0xFFF4F6FB);
const _dark = Color(0xFF1A1A2E);
const _white = Colors.white;

const List<Color> _avatarColors = [
  Color(0xFF4F8EF7),
  Color(0xFF9B59B6),
  Color(0xFF1ABC9C),
  Color(0xFFF7824F),
  Color(0xFFE74C3C),
  Color(0xFFF1C40F),
];

const List<String> _emojiOptions = [
  '🚀',
  '🎯',
  '💡',
  '🔥',
  '⚡',
  '🌟',
  '🧠',
  '🎓',
  '💻',
  '🏆',
  '📌',
  '🛠️',
  '🎨',
  '🤝',
  '💬',
];

class CreateGroupPage extends StatefulWidget {
  const CreateGroupPage({super.key});

  @override
  State<CreateGroupPage> createState() => _CreateGroupPageState();
}

class _CreateGroupPageState extends State<CreateGroupPage> {
  final _nameCtrl = TextEditingController();
  String _selectedEmoji = '🚀';
  final Set<String> _selectedUids = {};
  final Map<String, Map<String, dynamic>> _userCache = {};
  bool _isCreating = false;

  User? get _me => FirebaseAuth.instance.currentUser;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _createGroup() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      _snack('Please enter a group name');
      return;
    }
    if (_selectedUids.isEmpty) {
      _snack('Select at least one member');
      return;
    }

    final user = _me;
    if (user == null) return;

    setState(() => _isCreating = true);

    try {
      final leaderName =
          user.displayName ?? user.email?.split('@').first ?? 'Leader';
      final leaderColorIndex = colorIndexFromUid(user.uid);

      // Build members list (leader included)
      final List<Map<String, dynamic>> memberMaps = [
        GroupMember(
          uid: user.uid,
          name: leaderName,
          initials: leaderName
              .split(' ')
              .take(2)
              .map((w) => w.isEmpty ? '' : w[0].toUpperCase())
              .join(),
          colorIndex: leaderColorIndex,
        ).toMap(),
      ];

      final List<String> memberUids = [user.uid];

      for (final uid in _selectedUids) {
        final data = _userCache[uid];
        if (data == null) continue;
        final memberName = data['name'] as String? ?? 'User';
        final initials = memberName
            .split(' ')
            .take(2)
            .map((w) => w.isEmpty ? '' : w[0].toUpperCase())
            .join();
        memberMaps.add(
          GroupMember(
            uid: uid,
            name: memberName,
            initials: initials,
            colorIndex: data['colorIndex'] as int? ?? 0,
          ).toMap(),
        );
        memberUids.add(uid);
      }

      await FirebaseFirestore.instance.collection('custom_groups').add({
        'name': name,
        'emoji': _selectedEmoji,
        'leaderId': user.uid,
        'leaderName': leaderName,
        'members': memberMaps,
        'memberUids': memberUids,
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      _snack('Failed to create group: $e');
    } finally {
      if (mounted) setState(() => _isCreating = false);
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontWeight: FontWeight.w600)),
        backgroundColor: _dark,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(
          children: [
            _buildAppBar(),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildNameField(),
                    const SizedBox(height: 24),
                    _buildEmojiPicker(),
                    const SizedBox(height: 28),
                    _buildMemberPicker(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: _buildCreateButton(),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }

  Widget _buildAppBar() {
    return Container(
      color: _white,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _bg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                color: _dark,
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [_primary, _secondary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(13),
              boxShadow: [
                BoxShadow(
                  color: _primary.withAlpha((0.3 * 255).round()),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(Icons.group_add_rounded, color: _white, size: 22),
          ),
          const SizedBox(width: 12),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Create Group',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _dark,
                ),
              ),
              Text(
                'You\'ll be the group leader',
                style: TextStyle(
                  fontSize: 11,
                  color: Color(0xFF1ABC9C),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNameField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Group Name',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: _dark,
          ),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: _white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha((0.04 * 255).round()),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: TextField(
            controller: _nameCtrl,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: _dark,
            ),
            decoration: InputDecoration(
              hintText: 'e.g. Project Alpha Team',
              hintStyle: TextStyle(
                color: Colors.grey.shade400,
                fontWeight: FontWeight.w400,
              ),
              prefixIcon: const Icon(
                Icons.groups_rounded,
                color: _primary,
                size: 20,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: _primary, width: 1.5),
              ),
              filled: true,
              fillColor: _white,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmojiPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Group Icon',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: _dark,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: _emojiOptions.map((emoji) {
            final selected = emoji == _selectedEmoji;
            return GestureDetector(
              onTap: () => setState(() => _selectedEmoji = emoji),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: selected
                      ? _primary.withAlpha((0.12 * 255).round())
                      : _white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: selected ? _primary : const Color(0xFFEEEEF5),
                    width: selected ? 2 : 1.5,
                  ),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: _primary.withAlpha((0.18 * 255).round()),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ]
                      : [],
                ),
                child: Center(
                  child: Text(emoji, style: const TextStyle(fontSize: 24)),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildMemberPicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'Add Members',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: _dark,
              ),
            ),
            const Spacer(),
            if (_selectedUids.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _primary.withAlpha((0.12 * 255).round()),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${_selectedUids.length} selected',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _primary,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('users')
              .orderBy('name')
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(color: _primary),
                ),
              );
            }

            final docs = snapshot.data?.docs ?? [];
            final myUid = _me?.uid ?? '';
            final others = docs.where((d) => d.id != myUid).toList();

            if (others.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: _white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Center(
                  child: Text(
                    'No other users registered yet.\nShare the app with classmates!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade400,
                      height: 1.6,
                    ),
                  ),
                ),
              );
            }

            return Container(
              decoration: BoxDecoration(
                color: _white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha((0.04 * 255).round()),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: others.asMap().entries.map((entry) {
                  final index = entry.key;
                  final doc = entry.value;
                  final data = doc.data() as Map<String, dynamic>;
                  final uid = doc.id;
                  final uname = data['name'] as String? ?? 'User';
                  final colorIndex = data['colorIndex'] as int? ?? 0;
                  final avatarColor =
                      _avatarColors[colorIndex % _avatarColors.length];
                  final initials = uname
                      .split(' ')
                      .take(2)
                      .map((w) => w.isEmpty ? '' : w[0].toUpperCase())
                      .join();
                  final isSelected = _selectedUids.contains(uid);

                  // Cache user data for group creation
                  _userCache[uid] = data;

                  return Column(
                    children: [
                      if (index > 0)
                        Divider(
                          height: 1,
                          color: Colors.grey.shade100,
                          indent: 70,
                        ),
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        leading: CircleAvatar(
                          radius: 22,
                          backgroundColor: avatarColor.withAlpha(
                            (0.15 * 255).round(),
                          ),
                          child: Text(
                            initials,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: avatarColor,
                            ),
                          ),
                        ),
                        title: Text(
                          uname,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: _dark,
                          ),
                        ),
                        subtitle: Text(
                          data['email'] as String? ?? '',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade400,
                          ),
                        ),
                        trailing: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isSelected ? _primary : Colors.transparent,
                            border: Border.all(
                              color: isSelected
                                  ? _primary
                                  : Colors.grey.shade300,
                              width: 2,
                            ),
                          ),
                          child: isSelected
                              ? const Icon(
                                  Icons.check_rounded,
                                  color: _white,
                                  size: 16,
                                )
                              : null,
                        ),
                        onTap: () => setState(() {
                          if (isSelected) {
                            _selectedUids.remove(uid);
                          } else {
                            _selectedUids.add(uid);
                          }
                        }),
                      ),
                    ],
                  );
                }).toList(),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildCreateButton() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: GestureDetector(
        onTap: _isCreating ? null : _createGroup,
        child: Container(
          width: double.infinity,
          height: 56,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [_primary, _secondary],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: _primary.withAlpha((0.35 * 255).round()),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Center(
            child: _isCreating
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      color: _white,
                      strokeWidth: 2.5,
                    ),
                  )
                : const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.group_add_rounded, color: _white, size: 20),
                      SizedBox(width: 10),
                      Text(
                        'Create Group',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: _white,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
