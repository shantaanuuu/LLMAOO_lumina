// ============================================================
// shared_workspace_pg.dart
// Real-time collaborative text editor (Shared Notes).
// ============================================================

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/chat_models.dart';

const _primary = Color(0xFF4F8EF7);
const _bg = Color(0xFFF4F6FB);
const _dark = Color(0xFF1A1A2E);
const _white = Colors.white;

class SharedWorkspacePage extends StatefulWidget {
  final CustomGroup group;
  const SharedWorkspacePage({super.key, required this.group});

  @override
  State<SharedWorkspacePage> createState() => _SharedWorkspacePageState();
}

class _SharedWorkspacePageState extends State<SharedWorkspacePage> {
  final _textCtrl = TextEditingController();
  StreamSubscription? _sub;
  bool _isTyping = false;
  Timer? _debounce;

  DocumentReference get _docRef => FirebaseFirestore.instance
      .collection('custom_groups')
      .doc(widget.group.id)
      .collection('workspace')
      .doc('notes');

  @override
  void initState() {
    super.initState();
    _initDoc();
  }

  void _initDoc() async {
    final snap = await _docRef.get();
    if (!snap.exists) {
      await _docRef.set({
        'text': '',
        'lastUpdated': FieldValue.serverTimestamp(),
      });
    }

    _sub = _docRef.snapshots().listen((doc) {
      if (!_isTyping && doc.exists) {
        final data = doc.data() as Map<String, dynamic>?;
        if (data != null) {
          final serverText = data['text'] as String? ?? '';
          if (_textCtrl.text != serverText) {
            final sel = _textCtrl.selection;
            _textCtrl.text = serverText;
            // Restore cursor position if valid
            if (sel.baseOffset <= serverText.length &&
                sel.extentOffset <= serverText.length) {
              _textCtrl.selection = sel;
            }
          }
        }
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _debounce?.cancel();
    _textCtrl.dispose();
    super.dispose();
  }

  void _onTextChanged(String value) {
    _isTyping = true;
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      _docRef.update({
        'text': value,
        'lastUpdated': FieldValue.serverTimestamp(),
      });
      _isTyping = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _white,
        elevation: 0,
        iconTheme: const IconThemeData(color: _dark),
        title: Row(
          children: [
            const Icon(Icons.edit_document, color: _primary),
            const SizedBox(width: 8),
            const Text(
              'Shared Workspace',
              style: TextStyle(
                color: _dark,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Container(
          decoration: BoxDecoration(
            color: _white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(10),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: TextField(
            controller: _textCtrl,
            onChanged: _onTextChanged,
            maxLines: null,
            expands: true,
            style: const TextStyle(fontSize: 16, height: 1.5, color: _dark),
            decoration: const InputDecoration(
              hintText:
                  'Start typing here... Everyone in the group will see this.',
              border: InputBorder.none,
              contentPadding: EdgeInsets.all(20),
            ),
          ),
        ),
      ),
    );
  }
}
