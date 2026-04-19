// ============================================================
// group_chat_pg.dart
// Main Group Chat Screen: General Communication & Custom Groups
// Theme: white · light-blue · indigo/violet · minimal
// ============================================================

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/chat_models.dart';
import '../services/group_ai_service.dart';
import 'create_group_pg.dart';
import 'custom_group_room_pg.dart';
import 'group_leaderboard_pg.dart';

const _indigo = Color(0xFF8EB7A2);
const _violet = Color(0xFFA3D2CA);
const _dark = Color(0xFF2E2E2E);
const _bg = Color(0xFFFAFAF4);
const _white = Colors.white;

class GroupChatPage extends StatefulWidget {
  const GroupChatPage({super.key});

  @override
  State<GroupChatPage> createState() => _GroupChatPageState();
}

class _GroupChatPageState extends State<GroupChatPage> {
  bool _isGeneralExpanded = false;
  User? get _me => FirebaseAuth.instance.currentUser;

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
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSectionLabel('Channels'),
                    const SizedBox(height: 10),
                    _buildGeneralSection(),
                    const SizedBox(height: 24),
                    _buildSectionLabel('Leaderboard'),
                    const SizedBox(height: 10),
                    _buildLeaderboardBanner(),
                    const SizedBox(height: 24),
                    _buildSectionLabel('My Groups'),
                    const SizedBox(height: 10),
                    _buildCustomGroupsList(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const CreateGroupPage()),
        ),
        backgroundColor: _indigo,
        icon: const Icon(Icons.add_rounded, color: _white),
        label: const Text(
          'New Group',
          style: TextStyle(
            color: _white,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }

  Widget _buildSectionLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: Color(0xFFA3D2CA),
        letterSpacing: 0.8,
      ),
    );
  }

  Widget _buildLeaderboardBanner() {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const GroupLeaderboardPage()),
      ),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF3D5A50), Color(0xFF8EB7A2), Color(0xFFA3D2CA)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF8EB7A2).withAlpha(60),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(30),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Center(
                child: Text('🏆', style: TextStyle(fontSize: 26)),
              ),
            ),
            const SizedBox(width: 16),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Group Leaderboard',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: -0.3,
                    ),
                  ),
                  SizedBox(height: 3),
                  Text(
                    'Who completed the most tasks? Find out!',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.white70,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Colors.white70, size: 22),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBar() {
    return Container(
      decoration: BoxDecoration(
        color: _white,
        border: Border(
          bottom: BorderSide(
            color: const Color(0xFFA3D2CA).withAlpha(50),
            width: 1,
          ),
        ),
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
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                color: Color(0xFF2E2E2E),
                size: 20,
              ),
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
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.groups_rounded, color: _white, size: 20),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Group Chats',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _dark,
                  ),
                ),
                Text(
                  'Collaborate & discuss',
                  style: TextStyle(
                    fontSize: 11,
                    color: Color(0xFFA3D2CA),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGeneralSection() {
    return Container(
      decoration: BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFA3D2CA).withAlpha(50),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(5),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () =>
                setState(() => _isGeneralExpanded = !_isGeneralExpanded),
            borderRadius: BorderRadius.circular(18),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: const Color(0xFFA3D2CA).withAlpha(35),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.campaign_rounded,
                      color: _indigo,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'General Communication',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: _dark,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Class-wide channels',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFFA3D2CA),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAFAF4),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      _isGeneralExpanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      color: const Color(0xFFA3D2CA),
                      size: 18,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_isGeneralExpanded) ...[
            Divider(
              height: 1,
              color: Colors.grey.shade100,
              indent: 16,
              endIndent: 16,
            ),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: kDefaultChatRooms.length,
              itemBuilder: (context, i) =>
                  _ChannelTile(room: kDefaultChatRooms[i]),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  Widget _buildCustomGroupsList() {
    if (_me == null) {
      return _emptyState(
        'Sign in to see your groups',
        Icons.person_outline_rounded,
      );
    }
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('custom_groups')
          .where('memberUids', arrayContains: _me!.uid)
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: CircularProgressIndicator(color: _indigo, strokeWidth: 2),
            ),
          );
        }
        if (snapshot.hasError) {
          return _emptyState('Could not load groups', Icons.cloud_off_rounded);
        }

        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return _emptyState(
            'No groups yet\nCreate one to get started!',
            Icons.group_add_outlined,
          );
        }

        return ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: docs.length,
          separatorBuilder: (_, i) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final group = CustomGroup.fromDoc(docs[i]);
            return _CustomGroupCard(group: group);
          },
        );
      },
    );
  }

  Widget _emptyState(String message, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      decoration: BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFA3D2CA).withAlpha(50)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 40, color: const Color(0xFFA3D2CA)),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFFA3D2CA),
              height: 1.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Channel Tile ────────────────────────────────────────────
class _ChannelTile extends StatelessWidget {
  final ChatRoom room;
  const _ChannelTile({required this.room});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => _OldChatRoomPage(room: room)),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: const Color(0xFFFAFAF4),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFA3D2CA).withAlpha(60)),
        ),
        child: Center(
          child: Text(room.emoji, style: const TextStyle(fontSize: 18)),
        ),
      ),
      title: Text(
        room.name,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: _dark,
        ),
      ),
      subtitle: Text(
        room.description,
        style: const TextStyle(fontSize: 11, color: Color(0xFF5A8B7E)),
      ),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        size: 18,
        color: Color(0xFFA3D2CA),
      ),
    );
  }
}

// ── Custom Group Card ────────────────────────────────────────
class _CustomGroupCard extends StatelessWidget {
  final CustomGroup group;
  const _CustomGroupCard({required this.group});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => CustomGroupRoomPage(group: group)),
      ),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: const Color(0xFFA3D2CA).withAlpha(50),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(5),
              blurRadius: 12,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFFA3D2CA).withAlpha(35),
                    const Color(0xFFA3D2CA).withAlpha(35),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Center(
                child: Text(group.emoji, style: const TextStyle(fontSize: 24)),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    group.name,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: _dark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.people_outline_rounded,
                        size: 12,
                        color: Color(0xFFA3D2CA),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${group.members.length} members',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFFA3D2CA),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: const Color(0xFFA3D2CA).withAlpha(35),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.chevron_right_rounded,
                color: _indigo,
                size: 16,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Old General Room Page — Redesigned ──────────────────────
class _OldChatRoomPage extends StatefulWidget {
  final ChatRoom room;
  const _OldChatRoomPage({required this.room});

  @override
  State<_OldChatRoomPage> createState() => _OldChatRoomPageState();
}

class _OldChatRoomPageState extends State<_OldChatRoomPage> {
  final TextEditingController _msgCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  bool _isSending = false;
  ChatMessage? _replyTo;          // the message being replied to
  User? get _me => FirebaseAuth.instance.currentUser;

  CollectionReference get _messagesRef => FirebaseFirestore.instance
      .collection('group_chats')
      .doc(widget.room.id)
      .collection('messages');

  Future<void> _sendMessage() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty || _isSending || _me == null) return;
    setState(() => _isSending = true);
    _msgCtrl.clear();
    final reply = _replyTo;
    _clearReply();
    final name = _me!.displayName ?? _me!.email?.split('@').first ?? 'User';
    final ci = colorIndexFromUid(_me!.uid);
    try {
      await _messagesRef.add(
        ChatMessage(
          id: '',
          senderId: _me!.uid,
          senderName: name,
          senderInitials: '',
          text: text,
          timestamp: DateTime.now(),
          avatarColorIndex: ci,
          replyToId: reply?.id,
          replyToSenderName: reply?.senderName,
          replyToText: reply?.text,
        ).toMap(_me!.uid, name, ci),
      );
      Future.delayed(const Duration(milliseconds: 100), () {
        if (_scrollCtrl.hasClients) {
          _scrollCtrl.animateTo(
            _scrollCtrl.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      });

      if (text.toLowerCase().contains('@luminai')) {
        final prompt = text
            .replaceAll(RegExp(r'@luminai', caseSensitive: false), '')
            .trim();
        _handleAiMention(prompt);
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  void _setReply(ChatMessage msg) {
    setState(() => _replyTo = msg);
    _msgCtrl.selection = TextSelection.fromPosition(
        TextPosition(offset: _msgCtrl.text.length));
  }

  void _clearReply() => setState(() => _replyTo = null);

  Future<void> _handleAiMention(String prompt) async {
    try {
      final answer = await GroupAiService.answerPrompt(prompt);
      await _messagesRef.add(
        ChatMessage(
          id: '',
          senderId: 'ai_bot',
          senderName: 'Lumina AI',
          senderInitials: 'AI',
          text: answer,
          timestamp: DateTime.now(),
          avatarColorIndex: 2,
        ).toMap('ai_bot', 'Lumina AI', 2),
      );
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    } catch (e) {
      debugPrint('AI mention failed: $e');
    }
  }

  Future<void> _summarizeChat() async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFFFAFAF4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: const Row(
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Color(0xFF8EB7A2),
              ),
            ),
            SizedBox(width: 16),
            Text(
              'Summarizing…',
              style: TextStyle(fontSize: 14, color: Color(0xFF2E2E2E)),
            ),
          ],
        ),
      ),
    );
    final snap = await _messagesRef
        .orderBy('timestamp', descending: true)
        .limit(50)
        .get();
    final msgs = snap.docs
        .map((d) => ChatMessage.fromDoc(d))
        .toList()
        .reversed
        .toList();
    final summary = await GroupAiService.summarizeChat(msgs);

    if (mounted) {
      Navigator.pop(context);
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) => Container(
          height: MediaQuery.of(context).size.height * 0.65,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          decoration: const BoxDecoration(
            color: Color(0xFFFAFAF4),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Row(
                children: [
                  Icon(Icons.auto_awesome_rounded, color: Color(0xFFF6D186)),
                  SizedBox(width: 8),
                  Text(
                    'Chat Summary',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF2E2E2E),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                child: SingleChildScrollView(
                  child: Text(
                    summary,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: Color(0xFF2E2E2E),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(
          children: [
            // App Bar
            Container(
              decoration: BoxDecoration(
                color: _white,
                border: Border(
                  bottom: BorderSide(
                    color: const Color(0xFFA3D2CA).withAlpha(50),
                    width: 1,
                  ),
                ),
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
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.arrow_back_rounded,
                        color: Color(0xFF2E2E2E),
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFFA3D2CA).withAlpha(35),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFFA3D2CA).withAlpha(50),
                      ),
                    ),
                    child: Center(
                      child: Text(
                        widget.room.emoji,
                        style: const TextStyle(fontSize: 20),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.room.name,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: _dark,
                          ),
                        ),
                        Text(
                          widget.room.description,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Color(0xFFA3D2CA),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (val) {
                      if (val == 'summarize') _summarizeChat();
                    },
                    icon: const Icon(Icons.more_vert_rounded, color: _dark),
                    color: _white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    itemBuilder: (ctx) => [
                      const PopupMenuItem(
                        value: 'summarize',
                        child: Row(
                          children: [
                            Icon(
                              Icons.auto_awesome_rounded,
                              color: Color(0xFFF6D186),
                              size: 18,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'AI Summarize',
                              style: TextStyle(fontSize: 13, color: _dark),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // Messages
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: _messagesRef.orderBy('timestamp').snapshots(),
                builder: (ctx, snap) {
                  if (!snap.hasData) {
                    return const Center(
                      child: CircularProgressIndicator(
                        color: _indigo,
                        strokeWidth: 2,
                      ),
                    );
                  }
                  final docs = snap.data!.docs;
                  if (docs.isEmpty) {
                    return const Center(
                      child: Text(
                        'No messages yet.\nSay hello! 👋',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFF5A8B7E),
                          fontSize: 14,
                          height: 1.6,
                        ),
                      ),
                    );
                  }
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (_scrollCtrl.hasClients) {
                      _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
                    }
                  });
                  return ListView.builder(
                    controller: _scrollCtrl,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    itemCount: docs.length,
                    itemBuilder: (ctx, i) {
                      final msg = ChatMessage.fromDoc(docs[i]);
                      final isMe = msg.senderId == _me?.uid;
                      final showName =
                          !isMe &&
                          (i == 0 ||
                              ChatMessage.fromDoc(docs[i - 1]).senderId !=
                                  msg.senderId);

                      final avatarColor = Color(
                        int.parse(
                          'FF${kAvatarColorHexes[msg.avatarColorIndex % kAvatarColorHexes.length]}',
                          radix: 16,
                        ),
                      );

                      return SwipeToReplyWrapper(
                        key: ValueKey(msg.id),
                        onReply: () => _setReply(msg),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            mainAxisAlignment: isMe
                                ? MainAxisAlignment.end
                                : MainAxisAlignment.start,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              if (!isMe) ...[
                                CircleAvatar(
                                  radius: 14,
                                  backgroundColor: avatarColor.withAlpha(40),
                                  child: Text(
                                    msg.senderInitials,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: avatarColor,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              Flexible(
                                child: Column(
                                  crossAxisAlignment: isMe
                                      ? CrossAxisAlignment.end
                                      : CrossAxisAlignment.start,
                                  children: [
                                    if (showName && !isMe)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          left: 4,
                                          bottom: 3,
                                        ),
                                        child: Text(
                                          msg.senderName,
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: avatarColor,
                                          ),
                                        ),
                                      ),
                                    Container(
                                      constraints: BoxConstraints(
                                        maxWidth:
                                            MediaQuery.of(context).size.width *
                                            0.72,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        gradient: isMe
                                            ? const LinearGradient(
                                                colors: [_indigo, _violet],
                                              )
                                            : null,
                                        color: isMe ? null : _white,
                                        borderRadius: BorderRadius.only(
                                          topLeft: const Radius.circular(16),
                                          topRight: const Radius.circular(16),
                                          bottomLeft: Radius.circular(
                                            isMe ? 16 : 4,
                                          ),
                                          bottomRight: Radius.circular(
                                            isMe ? 4 : 16,
                                          ),
                                        ),
                                        border: !isMe
                                            ? Border.all(
                                                color: const Color(
                                                  0xFFA3D2CA,
                                                ).withAlpha(50),
                                              )
                                            : null,
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withAlpha(8),
                                            blurRadius: 8,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.end,
                                        children: [
                                          if (msg.isReply)
                                            ReplyBubble(
                                              senderName: msg.replyToSenderName ?? '',
                                              text: msg.replyToText ?? '',
                                              isMe: isMe,
                                            ),
                                          Text(
                                            msg.text,
                                            style: TextStyle(
                                              fontSize: 14,
                                              color: isMe ? _white : _dark,
                                              height: 1.45,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${msg.timestamp.hour.toString().padLeft(2, '0')}:${msg.timestamp.minute.toString().padLeft(2, '0')}',
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: isMe
                                                  ? _white.withAlpha(160)
                                                  : const Color(0xFFA3D2CA),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            // Reply preview bar (shows above input when replying)
            if (_replyTo != null)
              ReplyPreviewBar(
                replyTo: _replyTo!,
                onCancel: _clearReply,
              ),
            // Input bar
            Container(
              decoration: BoxDecoration(
                color: _white,
                border: Border(
                  top: BorderSide(
                    color: const Color(0xFFA3D2CA).withAlpha(50),
                    width: 1,
                  ),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: SafeArea(
                top: false,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 44),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFAFAF4),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: const Color(0xFFA3D2CA).withAlpha(60),
                          ),
                        ),
                        child: TextField(
                          controller: _msgCtrl,
                          maxLines: null,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _sendMessage(),
                          decoration: const InputDecoration(
                            hintText: 'Message...',
                            border: InputBorder.none,
                            isDense: true,
                            hintStyle: TextStyle(
                              color: Color(0xFF5A8B7E),
                              fontSize: 14,
                            ),
                          ),
                          style: const TextStyle(fontSize: 14, color: _dark),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: _isSending ? null : _sendMessage,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: _isSending
                                ? [
                                    const Color(0xFFA3D2CA),
                                    const Color(0xFFA3D2CA).withAlpha(60),
                                  ]
                                : const [_indigo, _violet],
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: _isSending
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    _white,
                                  ),
                                ),
                              )
                            : const Icon(
                                Icons.send_rounded,
                                color: _white,
                                size: 18,
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Swipe-to-reply wrapper (right drag to trigger reply)
// ─────────────────────────────────────────────────────────────
class SwipeToReplyWrapper extends StatefulWidget {
  const SwipeToReplyWrapper({
    super.key,
    required this.child,
    required this.onReply,
  });
  final Widget child;
  final VoidCallback onReply;

  @override
  State<SwipeToReplyWrapper> createState() => _SwipeToReplyWrapperState();
}

class _SwipeToReplyWrapperState extends State<SwipeToReplyWrapper> {
  double _dragX = 0;
  bool _triggered = false;
  static const _threshold = 60.0;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onHorizontalDragUpdate: (details) {
        if (details.delta.dx > 0) {
          setState(() {
            _dragX = (_dragX + details.delta.dx).clamp(0.0, _threshold + 10);
          });
          if (!_triggered && _dragX >= _threshold) {
            _triggered = true;
            HapticFeedback.mediumImpact();
          }
        }
      },
      onHorizontalDragEnd: (_) {
        if (_triggered) widget.onReply();
        setState(() {
          _dragX = 0;
          _triggered = false;
        });
      },
      child: Stack(
        children: [
          // Reply icon revealed on drag
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 100),
              opacity: (_dragX / _threshold).clamp(0.0, 1.0),
              child: Container(
                width: 36,
                height: 36,
                margin: const EdgeInsets.only(left: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF8EB7A2).withAlpha(20),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.reply_rounded,
                    color: Color(0xFF8EB7A2), size: 18),
              ),
            ),
          ),
          // Message slides right during drag
          AnimatedContainer(
            duration: const Duration(milliseconds: 50),
            transform: Matrix4.translationValues(_dragX, 0, 0),
            child: widget.child,
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Reply preview bar shown above the text input
// ─────────────────────────────────────────────────────────────
class ReplyPreviewBar extends StatelessWidget {
  const ReplyPreviewBar({super.key, required this.replyTo, required this.onCancel});
  final ChatMessage replyTo;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      decoration: BoxDecoration(
        color: const Color(0xFF8EB7A2).withAlpha(15),
        border: Border(
          top: BorderSide(
            color: const Color(0xFF8EB7A2).withAlpha(60),
          ),
          left: const BorderSide(
            color: Color(0xFF8EB7A2),
            width: 3,
          ),
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.reply_rounded, color: Color(0xFF8EB7A2), size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  replyTo.senderName,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF8EB7A2),
                  ),
                ),
                Text(
                  replyTo.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: const Color(0xFF2E2E2E).withAlpha(160),
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded,
                size: 18, color: Color(0xFF2E2E2E)),
            onPressed: onCancel,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Reply bubble shown inside a message that is a reply
// ─────────────────────────────────────────────────────────────
class ReplyBubble extends StatelessWidget {
  const ReplyBubble({
    super.key,
    required this.senderName,
    required this.text,
    required this.isMe,
  });
  final String senderName;
  final String text;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
      decoration: BoxDecoration(
        color: isMe
            ? Colors.white.withAlpha(30)
            : const Color(0xFF8EB7A2).withAlpha(20),
        borderRadius: BorderRadius.circular(10),
        border: Border(
          left: BorderSide(
            color: isMe ? Colors.white.withAlpha(160) : const Color(0xFF8EB7A2),
            width: 2.5,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            senderName,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color:
                  isMe ? Colors.white.withAlpha(200) : const Color(0xFF8EB7A2),
            ),
          ),
          const SizedBox(height: 1),
          Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: isMe
                  ? Colors.white.withAlpha(180)
                  : const Color(0xFF2E2E2E).withAlpha(160),
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}
