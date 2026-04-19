// ============================================================
// shared_whiteboard_pg.dart
// Real-time collaborative graphical whiteboard using CustomPaint.
// ============================================================

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/chat_models.dart';

class Stroke {
  final Color color;
  final double width;
  final List<Offset> points;

  Stroke({required this.color, required this.width, required this.points});

  Map<String, dynamic> toMap() => {
    'color': color.toARGB32().toRadixString(16),
    'width': width,
    'points': points.map((p) => {'x': p.dx, 'y': p.dy}).toList(),
  };

  factory Stroke.fromMap(Map<String, dynamic> map) {
    return Stroke(
      color: Color(int.parse(map['color'] ?? 'FF000000', radix: 16)),
      width: (map['width'] ?? 3.0).toDouble(),
      points: (map['points'] as List)
          .map(
            (p) =>
                Offset((p['x'] as num).toDouble(), (p['y'] as num).toDouble()),
          )
          .toList(),
    );
  }
}

class SharedWhiteboardPage extends StatefulWidget {
  final CustomGroup group;
  const SharedWhiteboardPage({super.key, required this.group});

  @override
  State<SharedWhiteboardPage> createState() => _SharedWhiteboardPageState();
}

class _SharedWhiteboardPageState extends State<SharedWhiteboardPage> {
  final List<Stroke> _localStrokes = [];
  Stroke? _currentStroke;

  Color _selectedColor = Colors.black;
  double _strokeWidth = 4.0;

  bool get _isLeader =>
      FirebaseAuth.instance.currentUser?.uid == widget.group.leaderId;

  DocumentReference get _docRef => FirebaseFirestore.instance
      .collection('custom_groups')
      .doc(widget.group.id)
      .collection('whiteboard')
      .doc('board');

  @override
  void initState() {
    super.initState();
    _initBoard();
  }

  Future<void> _initBoard() async {
    final snap = await _docRef.get();
    if (!snap.exists) {
      await _docRef.set({'strokes': []});
    }
  }

  void _onPanStart(DragStartDetails details) {
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null) return;
    final localPosition = renderBox.globalToLocal(details.globalPosition);

    setState(() {
      _currentStroke = Stroke(
        color: _selectedColor,
        width: _strokeWidth,
        points: [localPosition],
      );
    });
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_currentStroke == null) return;
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null) return;
    final localPosition = renderBox.globalToLocal(details.globalPosition);

    setState(() {
      _currentStroke!.points.add(localPosition);
    });
  }

  void _onPanEnd(DragEndDetails details) {
    if (_currentStroke == null) return;
    final finalizedStroke = _currentStroke!;

    setState(() {
      _localStrokes.add(finalizedStroke);
      _currentStroke = null;
    });

    _docRef.update({
      'strokes': FieldValue.arrayUnion([finalizedStroke.toMap()]),
    });
  }

  void _clearBoard() async {
    setState(() {
      _localStrokes.clear();
      _currentStroke = null;
    });
    await _docRef.set({'strokes': []});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          'Shared Whiteboard',
          style: TextStyle(color: Colors.black),
        ),
        backgroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.black),
        elevation: 1,
        actions: [
          if (_isLeader)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              tooltip: 'Clear Board',
              onPressed: _clearBoard,
            ),
        ],
      ),
      body: Column(
        children: [
          _buildToolbar(),
          Expanded(
            child: StreamBuilder<DocumentSnapshot>(
              stream: _docRef.snapshots(),
              builder: (context, snapshot) {
                List<Stroke> serverStrokes = [];
                if (snapshot.hasData && snapshot.data!.exists) {
                  final data = snapshot.data!.data() as Map<String, dynamic>?;
                  if (data != null && data['strokes'] != null) {
                    serverStrokes = (data['strokes'] as List)
                        .map((s) => Stroke.fromMap(s))
                        .toList();
                  }
                }

                // Merge server strokes with local strokes (to hide latency of arrayUnion)
                // In a perfect world, we'd deduplicate, but for a simple whiteboard, we just draw server strokes.
                // But during drawing, we show _currentStroke.

                return GestureDetector(
                  onPanStart: _onPanStart,
                  onPanUpdate: _onPanUpdate,
                  onPanEnd: _onPanEnd,
                  child: Container(
                    width: double.infinity,
                    height: double.infinity,
                    color: Colors.transparent, // Required to catch gestures
                    child: CustomPaint(
                      painter: _WhiteboardPainter(
                        strokes:
                            serverStrokes, // always use synced server state
                        currentStroke: _currentStroke,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildToolbar() {
    final colors = [
      Colors.black,
      Colors.red,
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.purple,
    ];

    return Container(
      color: const Color(0xFFF4F6FB),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          // Colors
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: colors
                    .map(
                      (c) => GestureDetector(
                        onTap: () => setState(() => _selectedColor = c),
                        child: Container(
                          margin: const EdgeInsets.only(right: 12),
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: c,
                            shape: BoxShape.circle,
                            border: _selectedColor == c
                                ? Border.all(color: Colors.white, width: 3)
                                : null,
                            boxShadow: _selectedColor == c
                                ? [
                                    const BoxShadow(
                                      color: Colors.black26,
                                      blurRadius: 4,
                                    ),
                                  ]
                                : [],
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
          // Stroke width
          const Icon(Icons.line_weight, color: Colors.grey, size: 20),
          Slider(
            value: _strokeWidth,
            min: 2.0,
            max: 20.0,
            onChanged: (val) => setState(() => _strokeWidth = val),
            activeColor: _selectedColor,
          ),
        ],
      ),
    );
  }
}

class _WhiteboardPainter extends CustomPainter {
  final List<Stroke> strokes;
  final Stroke? currentStroke;

  _WhiteboardPainter({required this.strokes, this.currentStroke});

  @override
  void paint(Canvas canvas, Size size) {
    for (final stroke in strokes) {
      _drawStroke(canvas, stroke);
    }
    if (currentStroke != null) {
      _drawStroke(canvas, currentStroke!);
    }
  }

  void _drawStroke(Canvas canvas, Stroke stroke) {
    if (stroke.points.isEmpty) return;
    final paint = Paint()
      ..color = stroke.color
      ..strokeWidth = stroke.width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final path = Path();
    path.moveTo(stroke.points.first.dx, stroke.points.first.dy);
    for (int i = 1; i < stroke.points.length; i++) {
      path.lineTo(stroke.points[i].dx, stroke.points[i].dy);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _WhiteboardPainter oldDelegate) => true;
}
