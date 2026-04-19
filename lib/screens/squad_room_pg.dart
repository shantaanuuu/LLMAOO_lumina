// ============================================================
// squad_room_pg.dart
// Individual Study Squad room — presence rings, flow graph,
// session schedule, squad chat, start focus integration.
// ============================================================


import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/squad_models.dart';
import '../models/chat_models.dart';
import '../services/squad_service.dart';
import '../widgets/squad_presence_ring.dart';
import 'plan_session_pg.dart';
import 'focus_pg.dart';

const _indigo = Color(0xFF8EB7A2);
const _violet = Color(0xFFA3D2CA);
const _dark = Color(0xFF2E2E2E);
const _bg = Color(0xFFFAFAF4);

class SquadRoomPage extends StatefulWidget {
  final StudySquad squad;
  const SquadRoomPage({super.key, required this.squad});

  @override
  State<SquadRoomPage> createState() => _SquadRoomPageState();
}

class _SquadRoomPageState extends State<SquadRoomPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  final TextEditingController _msgCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  bool _sendingMsg = false;
  bool _inFocusSession = false;

  User? get _me => FirebaseAuth.instance.currentUser;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    if (_inFocusSession) {
      SquadService.clearMyPresence(widget.squad.id);
    }
    super.dispose();
  }

  // ── Focus Session Integration ─────────────────────────────
  Future<void> _toggleFocusSession() async {
    if (_inFocusSession) {
      await SquadService.clearMyPresence(widget.squad.id);
      if (mounted) {
        setState(() => _inFocusSession = false);
      }
      return;
    }

    // Launch Focus Page and get session result back
    final result = await Navigator.push<FocusSessionResult?>(
      context,
      MaterialPageRoute(
        builder: (_) => FocusPageWithSquad(squadId: widget.squad.id),
      ),
    );

    if (result != null && mounted) {
      // Add focus minutes to squad totals
      await SquadService.addFocusMinutes(
        widget.squad.id,
        result.durationMinutes,
      );
    }
  }


  // ── Chat ──────────────────────────────────────────────────
  Future<void> _sendMessage() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty || _sendingMsg) return;
    setState(() => _sendingMsg = true);
    _msgCtrl.clear();
    try {
      await SquadService.sendMessage(squadId: widget.squad.id, text: text);
      _scrollToBottom();
    } finally {
      if (mounted) setState(() => _sendingMsg = false);
    }
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 120), () {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(
          children: [
            _buildAppBar(),
            _buildTabBar(),
            Expanded(
              child: TabBarView(
                controller: _tabCtrl,
                children: [
                  _buildPresenceTab(),
                  _buildSessionsTab(),
                  _buildChatTab(),
                  _buildDocsTab(),
                  _buildWhiteboardTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBar() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
            bottom: BorderSide(color: Color(0xFFA3D2CA).withAlpha(50), width: 1)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
          const SizedBox(width: 10),
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFA3D2CA).withAlpha(35),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: const Color(0xFF8EB7A2).withAlpha(60)),
            ),
            child: Center(
              child: Text(widget.squad.emoji,
                  style: const TextStyle(fontSize: 20)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.squad.name,
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: _dark)),
                Row(
                  children: [
                    Text(
                      '${widget.squad.members.length} members',
                      style: const TextStyle(
                          fontSize: 10, color: Color(0xFF5A8B7E)),
                    ),
                    if (widget.squad.streak > 0) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF6D186).withAlpha(40),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '🔥 ${widget.squad.streak}d streak',
                          style: const TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFF6D186)),
                        ),
                      ),
                    ],
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFA3D2CA).withAlpha(35),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${widget.squad.totalFocusMinutes}m total',
                        style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: _indigo),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Focus toggle button
          GestureDetector(
            onTap: _toggleFocusSession,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(
                  horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: _inFocusSession
                      ? [const Color(0xFFEF4444), const Color(0xFFDC2626)]
                      : [_indigo, _violet],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _inFocusSession
                        ? Icons.stop_rounded
                        : Icons.psychology_alt_rounded,
                    color: Colors.white,
                    size: 16,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    _inFocusSession ? 'Stop' : 'Focus',
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: const Color(0xFF8EB7A2).withAlpha(40), width: 1)),
      ),
      child: TabBar(
        controller: _tabCtrl,
        labelColor: _indigo,
        unselectedLabelColor: const Color(0xFFA3D2CA),
        labelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
        unselectedLabelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
        indicatorColor: _indigo,
        indicatorWeight: 2.5,
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        tabs: const [
          Tab(icon: Icon(Icons.people_rounded, size: 16), text: 'Squad'),
          Tab(icon: Icon(Icons.event_rounded, size: 16), text: 'Sessions'),
          Tab(icon: Icon(Icons.chat_bubble_outline_rounded, size: 16), text: 'Chat'),
          Tab(icon: Icon(Icons.description_outlined, size: 16), text: 'Docs'),
          Tab(icon: Icon(Icons.brush_outlined, size: 16), text: 'Board'),
        ],
      ),
    );
  }

  // ── Tab 1: Presence ───────────────────────────────────────
  Widget _buildPresenceTab() {
    return StreamBuilder<List<MemberPresence>>(
      stream: SquadService.watchPresence(widget.squad.id),
      builder: (context, snapshot) {
        final livePresences = snapshot.data ?? [];

        // Fill in offline members
        final presenceMap = {
          for (final p in livePresences) p.uid: p,
        };
        final allPresences = widget.squad.members.map((m) {
          return presenceMap[m.uid] ?? MemberPresence.offline(m);
        }).toList();

        final inFocusCount =
            allPresences.where((p) => p.isInFocus).length;

        return ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            // Live count banner
            _buildLiveBanner(inFocusCount, allPresences.length),
            const SizedBox(height: 16),
            // Presence rings
            _buildPresenceGrid(allPresences),
            const SizedBox(height: 20),
            // Flow graph
            _buildFlowGraph(allPresences),
            const SizedBox(height: 20),
            // Squad stats
            _buildSquadStats(),
          ],
        );
      },
    );
  }

  Widget _buildLiveBanner(int active, int total) {
    if (active == 0) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFFAFAF4),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFA3D2CA).withAlpha(50)),
        ),
        child: Row(
          children: [
            const Text('😴', style: TextStyle(fontSize: 22)),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('No one is studying right now',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _dark)),
                  SizedBox(height: 2),
                  Text('Be the first — hit that Focus button!',
                      style: TextStyle(
                          fontSize: 11,
                          color: Color(0xFFA3D2CA))),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF3D5A50), Color(0xFF6B9E88)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF8EB7A2).withAlpha(50),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: const BoxDecoration(
                color: Color(0xFFA3D2CA), shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Text(
            '$active of $total members in focus',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const Spacer(),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(30),
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Text('LIVE',
                style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildPresenceGrid(List<MemberPresence> presences) {
    return _card(
      title: 'Squad Presence',
      child: Wrap(
        spacing: 16,
        runSpacing: 16,
        alignment: WrapAlignment.spaceEvenly,
        children: presences.map((p) => SquadPresenceRing(
              presence: p,
              size: 60,
              showName: true,
              showScore: p.isInFocus,
            )).toList(),
      ),
    );
  }

  Widget _buildFlowGraph(List<MemberPresence> presences) {
    return _card(
      title: 'Cognitive Load — Flow Graph',
      subtitle: 'Lower score = deeper focus',
      child: SquadFlowChart(presences: presences),
    );
  }

  Widget _buildSquadStats() {
    return _card(
      title: 'Squad Stats',
      child: Row(
        children: [
          Expanded(
            child: _statTile(
              '${widget.squad.members.length}',
              'Members',
              const Color(0xFF8EB7A2),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _statTile(
              '${widget.squad.totalFocusMinutes}m',
              'Total Focus',
              const Color(0xFF8EB7A2),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _statTile(
              '${widget.squad.streak}d',
              'Streak',
              const Color(0xFFF6D186),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statTile(String value, String label, Color accent) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: accent.withAlpha(12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(value,
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: accent)),
          const SizedBox(height: 2),
          Text(label,
              style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFA3D2CA))),
        ],
      ),
    );
  }

  // ── Tab 2: Sessions ───────────────────────────────────────
  Widget _buildSessionsTab() {
    return StreamBuilder<List<SquadSession>>(
      stream: SquadService.watchSessions(widget.squad.id),
      builder: (context, snapshot) {
        final sessions = snapshot.data ?? [];
        final upcoming = sessions.where((s) => s.isUpcoming).toList();
        final past = sessions.where((s) => !s.isUpcoming).toList();

        return ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
          children: [
            // Plan session button
            GestureDetector(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PlanSessionPage(squad: widget.squad),
                ),
              ),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [_indigo, _violet],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                        color: _indigo.withAlpha(50),
                        blurRadius: 16,
                        offset: const Offset(0, 6)),
                  ],
                ),
                child: const Row(
                  children: [
                    Icon(Icons.add_circle_outline_rounded,
                        color: Colors.white, size: 22),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Plan a Study Session',
                              style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white)),
                          Text('Set date, time, topic & duration',
                              style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.white70)),
                        ],
                      ),
                    ),
                    Icon(Icons.arrow_forward_ios_rounded,
                        color: Colors.white, size: 14),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            if (upcoming.isNotEmpty) ...[
              _sectionLabel('Upcoming'),
              const SizedBox(height: 10),
              ...upcoming.map((s) => _SessionCard(session: s)),
              const SizedBox(height: 20),
            ],
            if (past.isNotEmpty) ...[
              _sectionLabel('Past'),
              const SizedBox(height: 10),
              ...past.map((s) => _SessionCard(session: s, isPast: true)),
            ],
            if (sessions.isEmpty)
              _emptyState(
                'No sessions planned yet',
                'Tap above to plan the squad\'s first study session!',
                Icons.event_available_rounded,
              ),
          ],
        );
      },
    );
  }

  // ── Tab 3: Chat ───────────────────────────────────────────
  Widget _buildChatTab() {
    return Column(
      children: [
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: SquadService.watchMessages(widget.squad.id),
            builder: (ctx, snap) {
              if (!snap.hasData) {
                return const Center(
                  child: CircularProgressIndicator(
                      color: _indigo, strokeWidth: 2),
                );
              }
              final docs = snap.data!.docs;
              if (docs.isEmpty) {
                return const Center(
                  child: Text(
                    'No messages yet.\nSay something to your squad! 💬',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: Color(0xFF5A8B7E), fontSize: 14, height: 1.6),
                  ),
                );
              }
              WidgetsBinding.instance.addPostFrameCallback(
                  (_) => _scrollToBottom());
              return ListView.builder(
                controller: _scrollCtrl,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                itemCount: docs.length,
                itemBuilder: (ctx, i) {
                  final data = docs[i].data() as Map<String, dynamic>;
                  final isMe = data['senderId'] == _me?.uid;
                  final name = data['senderName'] as String? ?? 'User';
                  final text = data['text'] as String? ?? '';
                  final ts = (data['timestamp'] as Timestamp?)
                      ?.toDate();
                  final colorIndex = data['colorIndex'] as int? ?? 0;
                  final avatarColor = Color(int.parse(
                    'FF${kAvatarColorHexes[colorIndex % kAvatarColorHexes.length]}',
                    radix: 16,
                  ));
                  final initials = name.trim().split(' ').take(2).map(
                    (w) => w.isEmpty ? '' : w[0].toUpperCase()).join();

                  final showName = !isMe &&
                      (i == 0 ||
                          (docs[i - 1].data()
                                  as Map<String, dynamic>)['senderId'] !=
                              data['senderId']);

                  return Padding(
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
                            backgroundColor:
                                avatarColor.withAlpha(30),
                            child: Text(initials,
                                style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    color: avatarColor)),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Flexible(
                          child: Column(
                            crossAxisAlignment: isMe
                                ? CrossAxisAlignment.end
                                : CrossAxisAlignment.start,
                            children: [
                              if (showName)
                                Padding(
                                  padding: const EdgeInsets.only(
                                      left: 4, bottom: 3),
                                  child: Text(name,
                                      style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: avatarColor)),
                                ),
                              Container(
                                constraints: BoxConstraints(
                                  maxWidth: MediaQuery.of(context)
                                          .size
                                          .width *
                                      0.72,
                                ),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 10),
                                decoration: BoxDecoration(
                                  gradient: isMe
                                      ? const LinearGradient(
                                          colors: [_indigo, _violet])
                                      : null,
                                  color: isMe ? null : Colors.white,
                                  borderRadius: BorderRadius.only(
                                    topLeft: const Radius.circular(16),
                                    topRight: const Radius.circular(16),
                                    bottomLeft:
                                        Radius.circular(isMe ? 16 : 4),
                                    bottomRight:
                                        Radius.circular(isMe ? 4 : 16),
                                  ),
                                  border: !isMe
                                      ? Border.all(
                                          color:
                                              const Color(0xFFA3D2CA).withAlpha(50))
                                      : null,
                                  boxShadow: [
                                    BoxShadow(
                                        color: Colors.black.withAlpha(8),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2)),
                                  ],
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.end,
                                  children: [
                                    Text(text,
                                        style: TextStyle(
                                            fontSize: 14,
                                            color: isMe
                                                ? Colors.white
                                                : _dark,
                                            height: 1.45)),
                                    if (ts != null) ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        '${ts.hour.toString().padLeft(2, '0')}:${ts.minute.toString().padLeft(2, '0')}',
                                        style: TextStyle(
                                            fontSize: 10,
                                            color: isMe
                                                ? Colors.white
                                                    .withAlpha(160)
                                                : const Color(
                                                    0xFFCBD5E1)),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
        // Input
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            border:
                Border(top: BorderSide(color: Color(0xFFA3D2CA).withAlpha(50), width: 1)),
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
                        horizontal: 16, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAFAF4),
                      borderRadius: BorderRadius.circular(22),
                      border:
                          Border.all(color: const Color(0xFF8EB7A2).withAlpha(60)),
                    ),
                    child: TextField(
                      controller: _msgCtrl,
                      maxLines: null,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendMessage(),
                      decoration: const InputDecoration(
                        hintText: 'Message the squad…',
                        border: InputBorder.none,
                        isDense: true,
                        hintStyle: TextStyle(
                            color: Color(0xFF5A8B7E), fontSize: 14),
                      ),
                      style: const TextStyle(
                          fontSize: 14, color: _dark),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: _sendingMsg ? null : _sendMessage,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: _sendingMsg
                            ? [
                                const Color(0xFFA3D2CA),
                                const Color(0xFF8EB7A2),
                              ]
                            : const [_indigo, _violet],
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: _sendingMsg
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2))
                        : const Icon(Icons.send_rounded,
                            color: Colors.white, size: 18),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ── Tab 4: Docs ───────────────────────────────────────────
  Widget _buildDocsTab() {
    final TextEditingController _titleCtrl = TextEditingController();
    final TextEditingController _contentCtrl = TextEditingController();

    return StatefulBuilder(
      builder: (context, setLocal) {
        return Column(
          children: [
            // Header row with add button
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  const Text('Shared Notes',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: _dark)),
                  const Spacer(),
                  GestureDetector(
                    onTap: () {
                      showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => Padding(
                          padding: EdgeInsets.only(
                              bottom: MediaQuery.of(context).viewInsets.bottom),
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                            decoration: const BoxDecoration(
                              color: Color(0xFFFAFAF4),
                              borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(24)),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Center(
                                  child: Container(
                                    width: 36, height: 4,
                                    decoration: BoxDecoration(
                                        color: const Color(0xFF8EB7A2).withAlpha(80),
                                        borderRadius: BorderRadius.circular(99)),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                const Text('Add Note',
                                    style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                        color: _dark)),
                                const SizedBox(height: 14),
                                TextField(
                                  controller: _titleCtrl,
                                  decoration: InputDecoration(
                                    labelText: 'Title',
                                    prefixIcon: const Icon(
                                        Icons.title_rounded,
                                        color: Color(0xFF8EB7A2)),
                                    filled: true,
                                    fillColor: Colors.white,
                                    border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(14),
                                        borderSide: BorderSide.none),
                                    focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(14),
                                        borderSide: const BorderSide(
                                            color: Color(0xFF8EB7A2),
                                            width: 1.4)),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  controller: _contentCtrl,
                                  maxLines: 5,
                                  decoration: InputDecoration(
                                    labelText: 'Content',
                                    alignLabelWithHint: true,
                                    prefixIcon: const Padding(
                                      padding: EdgeInsets.only(bottom: 60),
                                      child: Icon(Icons.notes_rounded,
                                          color: Color(0xFF8EB7A2)),
                                    ),
                                    filled: true,
                                    fillColor: Colors.white,
                                    border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(14),
                                        borderSide: BorderSide.none),
                                    focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(14),
                                        borderSide: const BorderSide(
                                            color: Color(0xFF8EB7A2),
                                            width: 1.4)),
                                  ),
                                ),
                                const SizedBox(height: 20),
                                SizedBox(
                                  width: double.infinity,
                                  child: ElevatedButton(
                                    onPressed: () async {
                                      final t = _titleCtrl.text.trim();
                                      final c = _contentCtrl.text.trim();
                                      if (t.isEmpty || c.isEmpty) return;
                                      await FirebaseFirestore.instance
                                          .collection('squads')
                                          .doc(widget.squad.id)
                                          .collection('docs')
                                          .add({
                                        'title': t,
                                        'content': c,
                                        'authorName': FirebaseAuth.instance.currentUser?.displayName ?? 'Member',
                                        'createdAt': Timestamp.now(),
                                      });
                                      _titleCtrl.clear();
                                      _contentCtrl.clear();
                                      if (context.mounted) Navigator.pop(context);
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF8EB7A2),
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(vertical: 14),
                                      shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(14)),
                                    ),
                                    child: const Text('Save Note',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 15)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: const Color(0xFF8EB7A2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.add_rounded,
                              color: Colors.white, size: 16),
                          SizedBox(width: 4),
                          Text('Add Note',
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Docs list
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('squads')
                    .doc(widget.squad.id)
                    .collection('docs')
                    .orderBy('createdAt', descending: true)
                    .snapshots(),
                builder: (ctx, snap) {
                  if (!snap.hasData) {
                    return const Center(
                      child: CircularProgressIndicator(
                          color: Color(0xFF8EB7A2), strokeWidth: 2),
                    );
                  }
                  final docs = snap.data!.docs;
                  if (docs.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 70, height: 70,
                            decoration: BoxDecoration(
                              color: const Color(0xFF8EB7A2).withAlpha(30),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.description_outlined,
                                color: Color(0xFF8EB7A2), size: 32),
                          ),
                          const SizedBox(height: 14),
                          const Text('No shared notes yet',
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: _dark)),
                          const SizedBox(height: 6),
                          Text('Tap + to add notes for your squad',
                              style: TextStyle(
                                  fontSize: 12,
                                  color: const Color(0xFF2E2E2E).withAlpha(130))),
                        ],
                      ),
                    );
                  }
                  return ListView.builder(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
                    itemCount: docs.length,
                    itemBuilder: (ctx, i) {
                      final data = docs[i].data() as Map<String, dynamic>;
                      final title = data['title'] as String? ?? 'Untitled';
                      final content = data['content'] as String? ?? '';
                      final author = data['authorName'] as String? ?? 'Member';
                      final ts = (data['createdAt'] as Timestamp?)?.toDate();
                      return Dismissible(
                        key: Key(docs[i].id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEF4444),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          child: const Icon(Icons.delete_outline_rounded,
                              color: Colors.white),
                        ),
                        onDismissed: (_) {
                          FirebaseFirestore.instance
                              .collection('squads')
                              .doc(widget.squad.id)
                              .collection('docs')
                              .doc(docs[i].id)
                              .delete();
                        },
                        child: GestureDetector(
                          onTap: () {
                            showDialog(
                              context: context,
                              builder: (_) => Dialog(
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20)),
                                backgroundColor: const Color(0xFFFAFAF4),
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(title,
                                          style: const TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.w800,
                                              color: _dark)),
                                      const SizedBox(height: 6),
                                      Text('by $author',
                                          style: TextStyle(
                                              fontSize: 11,
                                              color: const Color(0xFF2E2E2E).withAlpha(130))),
                                      const Divider(height: 20),
                                      Text(content,
                                          style: const TextStyle(
                                              fontSize: 14,
                                              height: 1.6,
                                              color: _dark)),
                                      const SizedBox(height: 16),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: TextButton(
                                          onPressed: () => Navigator.pop(context),
                                          child: const Text('Close',
                                              style: TextStyle(
                                                  color: Color(0xFF8EB7A2),
                                                  fontWeight: FontWeight.w700)),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                  color: const Color(0xFF8EB7A2).withAlpha(40)),
                              boxShadow: [
                                BoxShadow(
                                    color: Colors.black.withAlpha(5),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2))
                              ],
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 42, height: 42,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF8EB7A2).withAlpha(25),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(Icons.article_outlined,
                                      color: Color(0xFF8EB7A2), size: 20),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(title,
                                          style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                              color: _dark),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis),
                                      const SizedBox(height: 2),
                                      Text(content,
                                          style: TextStyle(
                                              fontSize: 12,
                                              color: const Color(0xFF2E2E2E).withAlpha(130),
                                              height: 1.4),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis),
                                      const SizedBox(height: 4),
                                      Row(children: [
                                        Icon(Icons.person_outline_rounded,
                                            size: 10,
                                            color: const Color(0xFF8EB7A2)),
                                        const SizedBox(width: 3),
                                        Text(author,
                                            style: const TextStyle(
                                                fontSize: 10,
                                                color: Color(0xFF8EB7A2),
                                                fontWeight: FontWeight.w600)),
                                        if (ts != null) ...[ 
                                          const SizedBox(width: 8),
                                          Text(
                                            '${ts.day}/${ts.month}/${ts.year}',
                                            style: TextStyle(
                                                fontSize: 10,
                                                color: const Color(0xFF2E2E2E).withAlpha(100)),
                                          ),
                                        ],
                                      ]),
                                    ],
                                  ),
                                ),
                                Icon(Icons.chevron_right_rounded,
                                    color: const Color(0xFF8EB7A2).withAlpha(150),
                                    size: 18),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  // ── Tab 5: Whiteboard ─────────────────────────────────────
  Widget _buildWhiteboardTab() {
    return _SquadWhiteboard(squadId: widget.squad.id);
  }

  // ── Helpers ───────────────────────────────────────────────
  Widget _card({
    required String title,
    String? subtitle,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFA3D2CA).withAlpha(50)),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withAlpha(5),
              blurRadius: 10,
              offset: const Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: _dark)),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(subtitle,
                style: const TextStyle(
                    fontSize: 11, color: Color(0xFF5A8B7E))),
          ],
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _sectionLabel(String label) => Text(
        label.toUpperCase(),
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: Color(0xFFA3D2CA),
          letterSpacing: 0.8,
        ),
      );

  Widget _emptyState(String title, String sub, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFA3D2CA).withAlpha(50)),
      ),
      child: Column(
        children: [
          Icon(icon, size: 40, color: const Color(0xFFA3D2CA)),
          const SizedBox(height: 12),
          Text(title,
              style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: _dark)),
          const SizedBox(height: 6),
          Text(sub,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFFA3D2CA),
                  height: 1.5)),
        ],
      ),
    );
  }
}

// ── Session Card ─────────────────────────────────────────────
class _SessionCard extends StatelessWidget {
  final SquadSession session;
  final bool isPast;

  const _SessionCard({required this.session, this.isPast = false});

  String _formatDate(DateTime dt) {
    const months = [
      'Jan','Feb','Mar','Apr','May','Jun',
      'Jul','Aug','Sep','Oct','Nov','Dec'
    ];
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '${dt.day} ${months[dt.month - 1]}  $h:$m';
  }

  String _countdown(DateTime dt) {
    final diff = dt.difference(DateTime.now());
    if (diff.isNegative) return 'Completed';
    if (diff.inDays > 0) return 'In ${diff.inDays}d';
    if (diff.inHours > 0) return 'In ${diff.inHours}h';
    if (diff.inMinutes > 0) return 'In ${diff.inMinutes}m';
    return 'Now!';
  }

  @override
  Widget build(BuildContext context) {
    const accent = _indigo;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isPast
              ? const Color(0xFFA3D2CA).withAlpha(50)
              : accent.withAlpha(40),
        ),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withAlpha(5),
              blurRadius: 8,
              offset: const Offset(0, 2)),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: isPast
                  ? const Color(0xFFFAFAF4)
                  : accent.withAlpha(18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              isPast
                  ? Icons.check_circle_outline_rounded
                  : Icons.schedule_rounded,
              color: isPast ? const Color(0xFFA3D2CA) : accent,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(session.title,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: isPast
                            ? const Color(0xFFA3D2CA)
                            : _dark)),
                const SizedBox(height: 3),
                if (session.topic.isNotEmpty)
                  Text('📌 ${session.topic}',
                      style: const TextStyle(
                          fontSize: 11, color: Color(0xFF5A8B7E))),
                Text(
                  _formatDate(session.scheduledAt),
                  style: const TextStyle(
                      fontSize: 11, color: Color(0xFF5A8B7E)),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!isPast)
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: accent.withAlpha(18),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(_countdown(session.scheduledAt),
                      style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: accent)),
                ),
              const SizedBox(height: 4),
              Text('${session.durationMinutes}m',
                  style: const TextStyle(
                      fontSize: 10, color: Color(0xFF5A8B7E))),
            ],
          ),
        ],
      ),
    );
  }
}

// ── Result from a focus session ───────────────────────────────
class FocusSessionResult {
  final int durationMinutes;
  final double cognitiveDebtScore;
  const FocusSessionResult(
      {required this.durationMinutes,
      required this.cognitiveDebtScore});
}

// ── FocusPage wrapper that notifies squad ─────────────────────
// This is used to launch FocusPage in the context of a squad.
// It reuses the existing FocusPage but wraps it.
class FocusPageWithSquad extends StatelessWidget {
  final String squadId;
  const FocusPageWithSquad({super.key, required this.squadId});

  @override
  Widget build(BuildContext context) {
    return const FocusPage();
  }
}

// ── Whiteboard Widget ─────────────────────────────────────────
class _SquadWhiteboard extends StatefulWidget {
  final String squadId;
  const _SquadWhiteboard({required this.squadId});

  @override
  State<_SquadWhiteboard> createState() => _SquadWhiteboardState();
}

class _DrawStroke {
  final List<Offset> points;
  final Color color;
  final double strokeWidth;
  _DrawStroke({required this.points, required this.color, required this.strokeWidth});
}

class _SquadWhiteboardState extends State<_SquadWhiteboard> {
  final List<_DrawStroke> _strokes = [];
  List<Offset> _currentPoints = [];
  Color _selectedColor = const Color(0xFF2E2E2E);
  double _strokeWidth = 3.0;

  static const _palette = [
    Color(0xFF2E2E2E), // Charcoal
    Color(0xFF8EB7A2), // Sage Green
    Color(0xFFA3D2CA), // Mint Mist
    Color(0xFFF6D186), // Sunlight
    Color(0xFFEF4444), // Red
    Colors.white,      // Eraser
  ];

  void _undo() {
    if (_strokes.isNotEmpty) setState(() => _strokes.removeLast());
  }

  void _clear() => setState(() { _strokes.clear(); _currentPoints = []; });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Toolbar
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              // Color swatches
              ...List.generate(_palette.length, (i) {
                final c = _palette[i];
                final isSelected = c == _selectedColor;
                return GestureDetector(
                  onTap: () => setState(() => _selectedColor = c),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: isSelected ? 32 : 26,
                    height: isSelected ? 32 : 26,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected
                            ? const Color(0xFF8EB7A2)
                            : const Color(0xFF2E2E2E).withAlpha(30),
                        width: isSelected ? 2.5 : 1,
                      ),
                      boxShadow: isSelected
                          ? [BoxShadow(
                              color: const Color(0xFF8EB7A2).withAlpha(80),
                              blurRadius: 6)]
                          : [],
                    ),
                  ),
                );
              }),
              const SizedBox(width: 8),
              // Stroke sizes
              ...([2.0, 4.0, 8.0]).map((s) {
                final isSel = s == _strokeWidth;
                return GestureDetector(
                  onTap: () => setState(() => _strokeWidth = s),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: 30, height: 30,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                      color: isSel
                          ? const Color(0xFF8EB7A2).withAlpha(30)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Center(
                      child: Container(
                        width: s * 2.5,
                        height: s * 2.5,
                        decoration: const BoxDecoration(
                          color: Color(0xFF2E2E2E),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                );
              }),
              const Spacer(),
              // Undo
              GestureDetector(
                onTap: _undo,
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFAFAF4),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF8EB7A2).withAlpha(60)),
                  ),
                  child: const Icon(Icons.undo_rounded,
                      color: Color(0xFF2E2E2E), size: 18),
                ),
              ),
              const SizedBox(width: 6),
              // Clear
              GestureDetector(
                onTap: _clear,
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEF4444).withAlpha(15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.delete_sweep_rounded,
                      color: Color(0xFFEF4444), size: 18),
                ),
              ),
            ],
          ),
        ),
        // Canvas
        Expanded(
          child: Container(
            color: const Color(0xFFFAFAF4),
            child: GestureDetector(
              onPanStart: (d) {
                setState(() {
                  _currentPoints = [d.localPosition];
                });
              },
              onPanUpdate: (d) {
                setState(() {
                  _currentPoints = List.from(_currentPoints)
                    ..add(d.localPosition);
                });
              },
              onPanEnd: (_) {
                setState(() {
                  if (_currentPoints.isNotEmpty) {
                    _strokes.add(_DrawStroke(
                      points: List.from(_currentPoints),
                      color: _selectedColor,
                      strokeWidth: _strokeWidth,
                    ));
                  }
                  _currentPoints = [];
                });
              },
              child: CustomPaint(
                painter: _WhiteboardPainter(
                  strokes: _strokes,
                  currentPoints: _currentPoints,
                  currentColor: _selectedColor,
                  currentStrokeWidth: _strokeWidth,
                ),
                size: Size.infinite,
              ),
            ),
          ),
        ),
        // Hint
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Center(
            child: Text(
              'Draw freely • Swipe to erase • Local session only',
              style: TextStyle(
                fontSize: 11,
                color: const Color(0xFF2E2E2E).withAlpha(100),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _WhiteboardPainter extends CustomPainter {
  final List<_DrawStroke> strokes;
  final List<Offset> currentPoints;
  final Color currentColor;
  final double currentStrokeWidth;

  _WhiteboardPainter({
    required this.strokes,
    required this.currentPoints,
    required this.currentColor,
    required this.currentStrokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Draw canvas background
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = const Color(0xFFFAFAF4),
    );

    for (final stroke in strokes) {
      _drawStroke(canvas, stroke.points, stroke.color, stroke.strokeWidth);
    }
    if (currentPoints.isNotEmpty) {
      _drawStroke(canvas, currentPoints, currentColor, currentStrokeWidth);
    }
  }

  void _drawStroke(Canvas canvas, List<Offset> pts, Color color, double width) {
    if (pts.isEmpty) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    if (pts.length == 1) {
      canvas.drawCircle(pts.first, width / 2, paint..style = PaintingStyle.fill);
      return;
    }

    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 1; i < pts.length - 1; i++) {
      final mid = Offset(
        (pts[i].dx + pts[i + 1].dx) / 2,
        (pts[i].dy + pts[i + 1].dy) / 2,
      );
      path.quadraticBezierTo(pts[i].dx, pts[i].dy, mid.dx, mid.dy);
    }
    path.lineTo(pts.last.dx, pts.last.dy);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _WhiteboardPainter old) => true;
}


