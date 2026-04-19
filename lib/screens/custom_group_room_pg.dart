// ============================================================
// custom_group_room_pg.dart
// Custom Group chat room — chat + Kanban task board
// Theme: white · indigo · violet · minimal
// Bug fixes: task message sending, DropdownButtonFormField initialValue
// ============================================================

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/chat_models.dart';
import '../services/group_ai_service.dart';
import 'shared_workspace_pg.dart';
import 'shared_whiteboard_pg.dart';
import 'group_chat_pg.dart';
import 'group_tasks_pg.dart';

const _indigo = Color(0xFF8EB7A2);
const _violet = Color(0xFFA3D2CA);
const _dark = Color(0xFF2E2E2E);
const _bg = Color(0xFFFAFAF4);
const _white = Colors.white;

// ─── Kanban column colors ────────────────────────────────────
const _todoColor = Color(0xFF8EB7A2);
const _doingColor = Color(0xFFF6D186);
const _doneColor = Color(0xFF8EB7A2);

class CustomGroupRoomPage extends StatefulWidget {
  final CustomGroup group;
  const CustomGroupRoomPage({super.key, required this.group});

  @override
  State<CustomGroupRoomPage> createState() => _CustomGroupRoomPageState();
}

class _CustomGroupRoomPageState extends State<CustomGroupRoomPage> {
  final TextEditingController _msgCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  bool _isSending = false;
  ChatMessage? _replyTo;          // message being replied to

  String _mood = 'Neutral';
  List<String> _smartReplies = [];

  User? get _me => FirebaseAuth.instance.currentUser;
  bool get _isLeader => _me?.uid == widget.group.leaderId;

  CollectionReference get _messagesRef =>
      FirebaseFirestore.instance
          .collection('custom_groups')
          .doc(widget.group.id)
          .collection('messages');

  @override
  void initState() {
    super.initState();
    _fetchMoodAndReplies();
  }

  Future<void> _fetchMoodAndReplies() async {
    final snap = await _messagesRef
        .orderBy('timestamp', descending: true)
        .limit(20)
        .get();
    final msgs = snap.docs
        .map((d) => ChatMessage.fromDoc(d))
        .toList()
        .reversed
        .toList();
    if (msgs.isEmpty) return;

    final mood = await GroupAiService.detectMood(msgs);
    final replies = await GroupAiService.suggestReplies(msgs);
    if (mounted) {
      setState(() {
        _mood = mood;
        _smartReplies = replies;
      });
    }
  }

  Future<void> _sendMessage({
    String? attachmentUrl,
    String? attachmentType,
  }) async {
    final text = _msgCtrl.text.trim();
    if ((text.isEmpty && attachmentUrl == null) || _isSending) return;

    final user = _me;
    if (user == null) return;

    setState(() => _isSending = true);
    _msgCtrl.clear();
    final reply = _replyTo;
    _clearReply();

    final displayName =
        user.displayName ?? user.email?.split('@').first ?? 'User';
    final colorIndex = colorIndexFromUid(user.uid);

    try {
      final msgData = ChatMessage(
        id: '',
        senderId: user.uid,
        senderName: displayName,
        senderInitials: '',
        text: text,
        timestamp: DateTime.now(),
        avatarColorIndex: colorIndex,
        attachmentUrl: attachmentUrl,
        attachmentType: attachmentType,
        replyToId: reply?.id,
        replyToSenderName: reply?.senderName,
        replyToText: reply?.text,
      ).toMap(user.uid, displayName, colorIndex);

      await _messagesRef.add(msgData);
      _scrollToBottom();
      _fetchMoodAndReplies();

      if (text.toLowerCase().contains('@luminai')) {
        final prompt = text.replaceAll(RegExp(r'@luminai', caseSensitive: false), '').trim();
        _handleAiMention(prompt);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  void _setReply(ChatMessage msg) {
    setState(() => _replyTo = msg);
    _msgCtrl.selection =
        TextSelection.fromPosition(TextPosition(offset: _msgCtrl.text.length));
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
      _scrollToBottom();
    } catch (e) {
      debugPrint('AI mention failed: $e');
    }
  }

  Future<void> _pickAndUploadFile() async {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: _white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFFA3D2CA).withAlpha(60),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            ListTile(
              leading: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFFA3D2CA).withAlpha(35),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.image_rounded, color: _indigo, size: 20),
              ),
              title: const Text('Photo',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              onTap: () {
                Navigator.pop(ctx);
                _uploadImage();
              },
            ),
            ListTile(
              leading: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1F0),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.insert_drive_file_rounded,
                    color: Colors.red, size: 20),
              ),
              title: const Text('Document',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              onTap: () {
                Navigator.pop(ctx);
                _uploadDoc();
              },
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Future<void> _uploadImage() async {
    final picker = ImagePicker();
    final xfile = await picker.pickImage(source: ImageSource.gallery);
    if (xfile == null) return;
    await _performUpload(File(xfile.path), 'image');
  }

  Future<void> _uploadDoc() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'doc', 'docx', 'txt'],
    );
    if (result == null || result.files.single.path == null) return;
    await _performUpload(File(result.files.single.path!), 'pdf');
  }

  Future<void> _performUpload(File file, String type) async {
    setState(() => _isSending = true);
    try {
      final fileName = file.path.split(RegExp(r'[/\\]')).last;
      final ref = FirebaseStorage.instance
          .ref()
          .child('attachments')
          .child(widget.group.id)
          .child('${DateTime.now().millisecondsSinceEpoch}_$fileName');
      await ref.putFile(file);
      final url = await ref.getDownloadURL();
      await _sendMessage(attachmentUrl: url, attachmentType: type);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Upload failed: $e')));
      }
      setState(() => _isSending = false);
    }
  }

  Future<void> _summarizeChat() async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: const Row(
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: _indigo,
              ),
            ),
            SizedBox(width: 16),
            Text('Summarizing…',
                style: TextStyle(fontSize: 14, color: _dark)),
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
            color: _white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFA3D2CA).withAlpha(60),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Row(
                children: [
                  Icon(Icons.auto_awesome_rounded, color: _indigo, size: 20),
                  SizedBox(width: 8),
                  Text(
                    'AI Summary',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: _dark,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Divider(height: 1, color: Colors.grey.shade100),
              const SizedBox(height: 14),
              Expanded(
                child: SingleChildScrollView(
                  child: Text(
                    summary,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.6,
                      color: _dark,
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

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 120), () {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _deleteGroup() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete Group?',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        content: const Text(
          'This will remove the group for everyone.',
          style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete',
                style: TextStyle(color: Colors.red, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    await FirebaseFirestore.instance
        .collection('custom_groups')
        .doc(widget.group.id)
        .delete();
    if (mounted) {
      Navigator.popUntil(context, (route) => route.isFirst);
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const GroupChatPage()),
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
            _buildAppBar(),
            Expanded(child: _buildMessageList()),
            if (_smartReplies.isNotEmpty) _buildSmartReplies(),
            _buildInputBar(),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBar() {
    return Container(
      decoration: BoxDecoration(
        color: _white,
        border: Border(bottom: BorderSide(color: Color(0xFFA3D2CA).withAlpha(50), width: 1)),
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
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.arrow_back_rounded,
                  color: Color(0xFF2E2E2E), size: 20),
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [const Color(0xFFA3D2CA).withAlpha(35), const Color(0xFFA3D2CA).withAlpha(35)],
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFA3D2CA).withAlpha(50)),
            ),
            child: Center(
              child: Text(
                widget.group.emoji,
                style: const TextStyle(fontSize: 20),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.group.name,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: _dark,
                  ),
                ),
                Row(
                  children: [
                    const Icon(Icons.people_outline_rounded,
                        size: 11, color: Color(0xFFA3D2CA)),
                    const SizedBox(width: 3),
                    Text(
                      '${widget.group.members.length} members',
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFFA3D2CA),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 1,
                      height: 10,
                      color: const Color(0xFFA3D2CA).withAlpha(60),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Mood: $_mood',
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFFA3D2CA),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Action icons — only Tasks shown inline; rest in popup to avoid overflow
          _appBarIconBtn(
            icon: Icons.view_kanban_rounded,
            color: _indigo,
            tooltip: 'Tasks',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => GroupTasksPage(group: widget.group),
              ),
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert, color: Color(0xFFA3D2CA), size: 20),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            onSelected: (val) {
              if (val == 'summarize') _summarizeChat();
              if (val == 'workspace') {
                Navigator.push(context, MaterialPageRoute(
                  builder: (_) => SharedWorkspacePage(group: widget.group)));
              }
              if (val == 'whiteboard') {
                Navigator.push(context, MaterialPageRoute(
                  builder: (_) => SharedWhiteboardPage(group: widget.group)));
              }
              if (val == 'delete' && _isLeader) _deleteGroup();
            },
            itemBuilder: (ctx) => [
              const PopupMenuItem(
                value: 'summarize',
                child: Row(children: [
                  Icon(Icons.auto_awesome_rounded, color: _indigo, size: 18),
                  SizedBox(width: 8),
                  Text('AI Summarize', style: TextStyle(fontSize: 13)),
                ]),
              ),
              const PopupMenuItem(
                value: 'workspace',
                child: Row(children: [
                  Icon(Icons.edit_document, color: Color(0xFFA3D2CA), size: 18),
                  SizedBox(width: 8),
                  Text('Workspace', style: TextStyle(fontSize: 13)),
                ]),
              ),
              const PopupMenuItem(
                value: 'whiteboard',
                child: Row(children: [
                  Icon(Icons.palette_outlined, color: Colors.orange, size: 18),
                  SizedBox(width: 8),
                  Text('Whiteboard', style: TextStyle(fontSize: 13)),
                ]),
              ),
              if (_isLeader)
                const PopupMenuItem(
                  value: 'delete',
                  child: Row(children: [
                    Icon(Icons.delete_outline_rounded, color: Colors.red, size: 18),
                    SizedBox(width: 8),
                    Text('Delete Group',
                        style: TextStyle(color: Colors.red, fontSize: 13)),
                  ]),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _appBarIconBtn({
    required IconData icon,
    required Color color,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Tooltip(
        message: tooltip,
        child: Container(
          width: 34,
          height: 34,
          margin: const EdgeInsets.only(left: 4),
          decoration: BoxDecoration(
            color: color.withAlpha(18),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: color, size: 18),
        ),
      ),
    );
  }

  Widget _buildMessageList() {
    return StreamBuilder<QuerySnapshot>(
      stream: _messagesRef.orderBy('timestamp', descending: false).snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: _indigo, strokeWidth: 2),
          );
        }
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return const Center(
            child: Text(
              'No messages yet.\nStart the conversation!',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFF5A8B7E),
                fontSize: 14,
                height: 1.6,
              ),
            ),
          );
        }

        final messages = docs.map(ChatMessage.fromDoc).toList();
        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());

        return ListView.builder(
          controller: _scrollCtrl,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          itemCount: messages.length,
          itemBuilder: (context, index) {
            final msg = messages[index];
            final isMe = msg.senderId == _me?.uid;
            final showName = !isMe &&
                (index == 0 ||
                    messages[index - 1].senderId != msg.senderId);
            return SwipeToReplyWrapper(
              key: ValueKey(msg.id),
              onReply: () => _setReply(msg),
              child: _MessageBubble(
              message: msg,
              isMe: isMe,
                showSenderName: showName,
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSmartReplies() {
    return SizedBox(
      height: 44,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _smartReplies.length,
        itemBuilder: (ctx, i) {
          final reply = _smartReplies[i];
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () {
                _msgCtrl.text = reply;
                _sendMessage();
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                decoration: BoxDecoration(
                  color: _white,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0xFFA3D2CA).withAlpha(50)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(5),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  reply,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _indigo,
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildInputBar() {
    return Container(
      decoration: BoxDecoration(
        color: _white,
        border: Border(top: BorderSide(color: const Color(0xFFA3D2CA).withAlpha(50), width: 1)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            GestureDetector(
              onTap: _pickAndUploadFile,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFFAFAF4),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.attach_file_rounded,
                  color: Color(0xFF64748B),
                  size: 18,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFFAFAF4),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const Color(0xFFA3D2CA).withAlpha(60)),
                ),
                child: TextField(
                  controller: _msgCtrl,
                  maxLines: null,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _sendMessage(),
                  decoration: const InputDecoration(
                    hintText: 'Message…',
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
              onTap: _isSending ? null : () => _sendMessage(),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: _isSending
                        ? [const Color(0xFFA3D2CA), const Color(0xFFA3D2CA).withAlpha(60)]
                        : const [_indigo, _violet],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: _isSending
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(
                          color: _white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.send_rounded, color: _white, size: 18),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Message Bubble ──────────────────────────────────────────
class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isMe;
  final bool showSenderName;

  const _MessageBubble({
    required this.message,
    required this.isMe,
    required this.showSenderName,
  });

  @override
  Widget build(BuildContext context) {
    final avatarColor = Color(
      int.parse(
        'FF${kAvatarColorHexes[message.avatarColorIndex % kAvatarColorHexes.length]}',
        radix: 16,
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment:
            isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMe) ...[
            CircleAvatar(
              radius: 14,
              backgroundColor: avatarColor.withAlpha(40),
              child: Text(
                message.senderInitials,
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
              crossAxisAlignment:
                  isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                if (showSenderName && !isMe)
                  Padding(
                    padding: const EdgeInsets.only(left: 4, bottom: 3),
                    child: Text(
                      message.senderName,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: avatarColor,
                      ),
                    ),
                  ),
                Container(
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.72,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    gradient: isMe
                        ? const LinearGradient(colors: [_indigo, _violet])
                        : null,
                    color: isMe ? null : _white,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(16),
                      topRight: const Radius.circular(16),
                      bottomLeft: Radius.circular(isMe ? 16 : 4),
                      bottomRight: Radius.circular(isMe ? 4 : 16),
                    ),
                    border: !isMe
                        ? Border.all(color: const Color(0xFFA3D2CA).withAlpha(50))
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
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (message.isReply)
                        ReplyBubble(
                          senderName: message.replyToSenderName ?? '',
                          text: message.replyToText ?? '',
                          isMe: isMe,
                        ),
                      if (message.attachmentUrl != null)
                        _AttachmentWidget(
                          url: message.attachmentUrl!,
                          type: message.attachmentType,
                          isMe: isMe,
                        ),
                      if (message.text.isNotEmpty)
                        Padding(
                          padding: EdgeInsets.only(
                            top: message.attachmentUrl != null ? 8 : 0,
                          ),
                          child: Text(
                            message.text,
                            style: TextStyle(
                              fontSize: 14,
                              color: isMe ? _white : _dark,
                              height: 1.45,
                            ),
                          ),
                        ),
                      const SizedBox(height: 3),
                      Text(
                        '${message.timestamp.hour.toString().padLeft(2, '0')}:${message.timestamp.minute.toString().padLeft(2, '0')}',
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
    );
  }
}

// ─── Attachment Widget ───────────────────────────────────────
class _AttachmentWidget extends StatelessWidget {
  final String url;
  final String? type;
  final bool isMe;
  const _AttachmentWidget({required this.url, this.type, required this.isMe});

  @override
  Widget build(BuildContext context) {
    if (type == 'image') {
      return GestureDetector(
        onTap: () => launchUrl(Uri.parse(url)),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.network(
            url,
            height: 150,
            width: 200,
            fit: BoxFit.cover,
            loadingBuilder: (ctx, child, progress) => progress == null
                ? child
                : const SizedBox(
                    height: 150,
                    width: 200,
                    child: Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _indigo,
                      ),
                    ),
                  ),
            errorBuilder: (ctx, err, stack) => const SizedBox(
              height: 80,
              width: 150,
              child: Center(
                child: Icon(Icons.broken_image_rounded, color: Color(0xFFA3D2CA)),
              ),
            ),
          ),
        ),
      );
    }
    return GestureDetector(
      onTap: () => launchUrl(Uri.parse(url)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isMe ? Colors.white.withAlpha(30) : const Color(0xFFFAFAF4),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.picture_as_pdf_rounded,
                color: isMe ? _white : Colors.red, size: 18),
            const SizedBox(width: 8),
            Text(
              'Document / PDF',
              style: TextStyle(
                color: isMe ? _white : _dark,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════
// KANBAN BOTTOM SHEET
// ═══════════════════════════════════════════════════════════════

class _KanbanBottomSheet extends StatelessWidget {
  final CustomGroup group;
  final bool isLeader;
  const _KanbanBottomSheet({required this.group, required this.isLeader});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.88,
      decoration: const BoxDecoration(
        color: _bg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          // Header
          Container(
            decoration: BoxDecoration(
              color: _white,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border(
                  bottom: BorderSide(color: const Color(0xFFA3D2CA).withAlpha(50), width: 1)),
            ),
            padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFFA3D2CA).withAlpha(35),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.view_kanban_rounded,
                      color: _indigo, size: 20),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Task Board',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: _dark,
                        ),
                      ),
                      Text(
                        'To Do · Doing · Done',
                        style: TextStyle(
                          fontSize: 11,
                          color: Color(0xFFA3D2CA),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isLeader)
                  GestureDetector(
                    onTap: () {
                      Navigator.pop(context);
                      showDialog(
                        context: context,
                        builder: (ctx) => _AssignTaskDialog(group: group),
                      );
                    },
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: _indigo.withAlpha(18),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.add_rounded,
                          color: _indigo, size: 20),
                    ),
                  ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFAFAF4),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.close_rounded,
                        color: Color(0xFF64748B), size: 18),
                  ),
                ),
              ],
            ),
          ),
          // Kanban Board
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('custom_groups')
                  .doc(group.id)
                  .collection('tasks')
                  .orderBy('createdAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(
                        color: _indigo, strokeWidth: 2),
                  );
                }
                final docs = snapshot.data?.docs ?? [];
                final tasks = docs.map(GroupTask.fromDoc).toList();

                final todo =
                    tasks.where((t) => t.status == TaskStatus.pending).toList();
                final doing = tasks
                    .where((t) => t.status == TaskStatus.inProgress)
                    .toList();
                final done =
                    tasks.where((t) => t.status == TaskStatus.done).toList();

                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _KanbanColumn(
                        title: 'To Do',
                        icon: Icons.radio_button_unchecked_rounded,
                        color: _todoColor,
                        tasks: todo,
                        group: group,
                        isLeader: isLeader,
                        emptyLabel: 'No pending tasks',
                      ),
                      const SizedBox(width: 14),
                      _KanbanColumn(
                        title: 'Doing',
                        icon: Icons.pending_outlined,
                        color: _doingColor,
                        tasks: doing,
                        group: group,
                        isLeader: isLeader,
                        emptyLabel: 'Nothing in progress',
                      ),
                      const SizedBox(width: 14),
                      _KanbanColumn(
                        title: 'Done',
                        icon: Icons.check_circle_outline_rounded,
                        color: _doneColor,
                        tasks: done,
                        group: group,
                        isLeader: isLeader,
                        emptyLabel: 'No completed tasks',
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Kanban Column ────────────────────────────────────────────
class _KanbanColumn extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final List<GroupTask> tasks;
  final CustomGroup group;
  final bool isLeader;
  final String emptyLabel;

  const _KanbanColumn({
    required this.title,
    required this.icon,
    required this.color,
    required this.tasks,
    required this.group,
    required this.isLeader,
    required this.emptyLabel,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final columnWidth = (screenWidth - 32 - 28) / 3; // 3 columns

    return SizedBox(
      width: columnWidth.clamp(240.0, 300.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Column header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: color.withAlpha(14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: color.withAlpha(24),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${tasks.length}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          // Task cards
          if (tasks.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: _white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(5),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Icon(Icons.inbox_rounded, size: 28, color: color),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      emptyLabel,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: _dark,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          else
            ...tasks.map((task) => _KanbanTaskCard(
                  task: task,
                  group: group,
                  color: color,
                  isLeader: isLeader,
                )),
        ],
      ),
    );
  }
}

// ─── Kanban Task Card ─────────────────────────────────────────
class _KanbanTaskCard extends StatelessWidget {
  final GroupTask task;
  final CustomGroup group;
  final Color color;
  final bool isLeader;

  const _KanbanTaskCard({
    required this.task,
    required this.group,
    required this.color,
    required this.isLeader,
  });

  bool get _isMyTask =>
      FirebaseAuth.instance.currentUser?.uid == task.assignedToUid;

  Future<void> _updateStatus(TaskStatus status) async {
    await FirebaseFirestore.instance
        .collection('custom_groups')
        .doc(group.id)
        .collection('tasks')
        .doc(task.id)
        .update({'status': status.firestoreKey});
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: _white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: color.withAlpha(26), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(10),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  height: 4,
                  width: 32,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  task.title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: _dark,
                    letterSpacing: -0.2,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (task.description.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    task.description,
                    style: TextStyle(
                      fontSize: 12,
                      color: const Color(0xFF2E2E2E).withAlpha(130),
                      height: 1.4,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFAFAF4),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFA3D2CA).withAlpha(40)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.person_rounded, size: 14, color: color),
                      const SizedBox(width: 6),
                      Text(
                        task.assignedToName,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: _dark,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_isMyTask)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
              decoration: BoxDecoration(
                color: const Color(0xFFFAFAF4),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
                border: Border(top: BorderSide(color: color.withAlpha(20))),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _UpdateInput(group: group, task: task),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      if (task.status != TaskStatus.inProgress)
                        Expanded(
                          child: _ActionBtn(
                            label: 'Start Task',
                            icon: Icons.play_arrow_rounded,
                            color: const Color(0xFF8EB7A2),
                            onTap: () => _updateStatus(TaskStatus.inProgress),
                          ),
                        ),
                      if (task.status == TaskStatus.inProgress && task.status != TaskStatus.done) ...[
                        Expanded(
                          child: _ActionBtn(
                            label: 'Mark Done',
                            icon: Icons.check_circle_rounded,
                            color: const Color(0xFF8EB7A2),
                            onTap: () => _updateStatus(TaskStatus.done),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ─── Kanban Action Button ─────────────────────────────────────
class _ActionBtn extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ActionBtn({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withAlpha(18),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Task Update Input (bug-fixed) ───────────────────────────
class _UpdateInput extends StatefulWidget {
  final CustomGroup group;
  final GroupTask task;
  const _UpdateInput({required this.group, required this.task});
  @override
  State<_UpdateInput> createState() => _UpdateInputState();
}

class _UpdateInputState extends State<_UpdateInput> {
  final _ctrl = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final txt = _ctrl.text.trim();
    if (txt.isEmpty || _sending) return;
    setState(() => _sending = true);
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() => _sending = false);
      return;
    }
    try {
      await FirebaseFirestore.instance
          .collection('custom_groups')
          .doc(widget.group.id)
          .collection('tasks')
          .doc(widget.task.id)
          .collection('updates')
          .add({
            'uid': user.uid,
            'userName': user.displayName ?? 'User',
            'text': txt,
            'timestamp': FieldValue.serverTimestamp(),
          });
      _ctrl.clear();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to post update: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFAFAF4),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFA3D2CA).withAlpha(60)),
            ),
            child: TextField(
              controller: _ctrl,
              style: const TextStyle(fontSize: 11, color: _dark),
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              decoration: const InputDecoration(
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 8),
                hintText: 'Post an update…',
                hintStyle:
                    TextStyle(color: Color(0xFF5A8B7E), fontSize: 11),
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        GestureDetector(
          onTap: _sending ? null : _send,
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: _indigo.withAlpha(18),
              borderRadius: BorderRadius.circular(8),
            ),
            child: _sending
                ? const Padding(
                    padding: EdgeInsets.all(7),
                    child: CircularProgressIndicator(
                      strokeWidth: 1.5,
                      color: _indigo,
                    ),
                  )
                : const Icon(Icons.send_rounded, size: 14, color: _indigo),
          ),
        ),
      ],
    );
  }
}

// ─── Assign Task Dialog (Bug Fixed) ──────────────────────────
class _AssignTaskDialog extends StatefulWidget {
  final CustomGroup group;
  const _AssignTaskDialog({required this.group});
  @override
  State<_AssignTaskDialog> createState() => _AssignTaskDialogState();
}

class _AssignTaskDialogState extends State<_AssignTaskDialog> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  GroupMember? _selectedMember;
  bool _isLoading = false;

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: Row(
        children: const [
          Icon(Icons.assignment_add, color: _indigo, size: 20),
          SizedBox(width: 8),
          Text(
            'Assign Task',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: _dark,
            ),
          ),
        ],
      ),
      contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _dialogField('Task Title', _titleCtrl,
                hint: 'e.g. Review Chapter 5'),
            const SizedBox(height: 12),
            _dialogField('Description (optional)', _descCtrl,
                hint: 'Brief details about the task', maxLines: 2),
            const SizedBox(height: 12),
            DropdownButtonFormField<GroupMember>(
              initialValue: _selectedMember,
              hint: const Text('Assign to…',
                  style: TextStyle(fontSize: 13, color: Color(0xFF5A8B7E))),
              decoration: InputDecoration(
                filled: true,
                fillColor: const Color(0xFFFAFAF4),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: const Color(0xFFA3D2CA).withAlpha(60)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: const Color(0xFFA3D2CA).withAlpha(60)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _indigo, width: 1.5),
                ),
              ),
              items: widget.group.members
                  .map((m) => DropdownMenuItem(
                        value: m,
                        child: Text(m.name,
                            style: const TextStyle(
                                fontSize: 13, color: _dark)),
                      ))
                  .toList(),
              onChanged: (v) => setState(() => _selectedMember = v),
            ),
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.pop(context),
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: const Color(0xFF5A8B7E).withAlpha(60)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text('Cancel', style: TextStyle(fontSize: 13)),
        ),
        FilledButton(
          onPressed: (_isLoading || _selectedMember == null) ? null : _assign,
          style: FilledButton.styleFrom(
            backgroundColor: _indigo,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: _isLoading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _white,
                  ),
                )
              : const Text('Assign', style: TextStyle(fontSize: 13)),
        ),
      ],
    );
  }

  Widget _dialogField(
    String label,
    TextEditingController controller, {
    String hint = '',
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF64748B),
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          maxLines: maxLines,
          style: const TextStyle(fontSize: 13, color: _dark),
          decoration: InputDecoration(
            hintText: hint,
            filled: true,
            fillColor: const Color(0xFFFAFAF4),
            hintStyle:
                const TextStyle(color: Color(0xFF5A8B7E), fontSize: 13),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: const Color(0xFFA3D2CA).withAlpha(60)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: const Color(0xFFA3D2CA).withAlpha(60)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: _indigo, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _assign() async {
    if (_titleCtrl.text.trim().isEmpty || _selectedMember == null) return;
    setState(() => _isLoading = true);
    try {
      await FirebaseFirestore.instance
          .collection('custom_groups')
          .doc(widget.group.id)
          .collection('tasks')
          .add({
            'title': _titleCtrl.text.trim(),
            'description': _descCtrl.text.trim(),
            'assignedToUid': _selectedMember!.uid,
            'assignedToName': _selectedMember!.name,
            'status': TaskStatus.pending.firestoreKey,
            'createdByUid':
                FirebaseAuth.instance.currentUser?.uid ?? '',
            'createdAt': FieldValue.serverTimestamp(),
          });
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to assign task: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }
}


