// ============================================================
// timetable_pg.dart  (Lumina – v2 with Firestore persistence)
// Full OCR timetable studio:
//  - Loads saved timetable from Firestore on open
//  - Saves to Firestore after every successful scan / edit
//  - ML Kit image OCR + PDF pipeline
//  - Backend AI parser with robust local fallback
//  - Personalized / OCR-extract dual view
//  - Edit sheet (add / update / delete blocks)
//  - Google Calendar event creation via backend
//  - Opens CalendarPage with timetable + stress heatmap
// ============================================================

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../services/auth_session.dart';
import '../services/image_picker_service.dart';
import '../services/ocr_service.dart';
import '../services/api_service.dart';
import '../services/timetable_service.dart';
import '../screens/calendar_pg.dart';
import '../utils/app_routes.dart';
import '../utils/parser.dart';
import '../widgets/app_bottom_nav.dart';

class TimetablePage extends StatefulWidget {
  const TimetablePage({super.key});

  @override
  State<TimetablePage> createState() => _TimetablePageState();
}

class _TimetablePageState extends State<TimetablePage> {
  final OcrService _ocrService = OcrService();
  final ImagePickerService _imagePicker = ImagePickerService();
  final ApiService _apiService = ApiService();

  final List<String> _days = const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  final List<String> _fullDays = const [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
  ];

  int _navIndex = 1;
  int _selectedDay = _safeWeekdayIndex(DateTime.now().weekday - 1);
  bool _isScanning = false;
  bool _isLoading = true; // ← true while loading Firestore
  bool _showPersonalizedView = true;

  Map<String, List<Map<String, String>>> _scannedTimetable = {};
  Map<int, List<_TimetableEntry>> _personalizedSchedule = {};
  String _scannedRawText = '';

  static const List<Color> _accentColors = <Color>[
    Color(0xFF8EB7A2), // Sage Green
    Color(0xFFA3D2CA), // Mint Mist
    Color(0xFFF6D186), // Muted Sunlight
    Color(0xFF8EB7A2),
    Color(0xFFA3D2CA),
    Color(0xFFF6D186),
  ];

  static const List<Color> _heroGradient = <Color>[
    Color(0xFF2E2E2E), // Charcoal Gray
    Color(0xFF3D5A50), // Charcoal-Sage blend
    Color(0xFF8EB7A2), // Sage Green
  ];

  // ── Lifecycle ───────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _personalizedSchedule = _emptySchedule();
    _loadSaved();
  }

  @override
  void dispose() {
    _ocrService.dispose();
    super.dispose();
  }

  // ── Load from Firestore ──────────────────────────────────────

  Future<void> _loadSaved() async {
    try {
      final snap = await TimetableService.loadTimetable();
      if (snap != null && snap.timetable.isNotEmpty && mounted) {
        final generated = _generatePersonalizedSchedule(snap.timetable);
        setState(() {
          _scannedTimetable = snap.timetable;
          _scannedRawText = snap.rawText;
          _personalizedSchedule = generated;
          _showPersonalizedView = true;
          _selectedDay = _findFirstAvailableDay(generated);
        });
      }
    } catch (_) {}
    if (mounted) setState(() => _isLoading = false);
  }

  // ── Save to Firestore ────────────────────────────────────────

  //   Future<void> _persistTimetable() async {
  //     if (_scannedTimetable.isEmpty) return;
  //     // await TimetableService.saveTimetable(
  //     //   timetable: _scannedTimetable,
  //     //   rawText: _scannedRawText,
  //     // );
  //     Future<void> _persistTimetable() async {
  //   if (_personalizedSchedule.isEmpty) return;

  //   final converted = _convertPersonalizedToFirestore();

  //   await TimetableService.saveTimetable(
  //     timetable: converted,
  //     rawText: _scannedRawText,
  //   );
  // }
  //   }
  Future<void> _persistTimetable() async {
    if (_personalizedSchedule.isEmpty) return;

    final converted = _convertPersonalizedToFirestore();

    await TimetableService.saveTimetable(
      timetable: converted,
      rawText: _scannedRawText,
    );
  }

  // ✅ ADD HERE (inside class, outside any function)
  Map<String, List<Map<String, String>>> _convertPersonalizedToFirestore() {
    final Map<String, List<Map<String, String>>> result = {};

    for (int i = 0; i < _fullDays.length; i++) {
      final entries = _personalizedSchedule[i] ?? [];

      if (entries.isEmpty) continue;

      final cleanedEntries = entries
          .map((e) {
            String subject = e.subject.trim();

            // ✅ REMOVE everything after "/"
            if (subject.contains('/')) {
              subject = subject.split('/')[0].trim();
            }

            // ❌ REMOVE teacher names
            if (subject.toLowerCase().contains('prof') ||
                subject.toLowerCase().contains('dr')) {
              return null;
            }

            return {'time': '${e.startTime}-${e.endTime}', 'subject': subject};
          })
          .whereType<Map<String, String>>()
          .toList();

      if (cleanedEntries.isEmpty) continue;

      result[_fullDays[i]] = cleanedEntries;
    }

    return result;
  }

  // ── Utilities ────────────────────────────────────────────────

  static int _safeWeekdayIndex(int value) {
    if (value < 0) return 0;
    if (value > 5) return 5;
    return value;
  }

  Map<int, List<_TimetableEntry>> _emptySchedule() {
    return Map<int, List<_TimetableEntry>>.fromEntries(
      List.generate(_days.length, (i) => MapEntry(i, <_TimetableEntry>[])),
    );
  }

  // ── Navigation ───────────────────────────────────────────────

  void _onNavTap(int index) {
    if (index == _navIndex) return;
    final routes = [
      AppRoutes.dashboard,
      AppRoutes.timetable,
      AppRoutes.attendance,
      AppRoutes.tasks,
      AppRoutes.expenses,
    ];
    Navigator.pushReplacementNamed(context, routes[index]);
  }

  // ── OCR & timetable scanning ─────────────────────────────────

  Future<void> _scanTimetable() async {
    final String? path = await _imagePicker.pickAnyFile();
    if (path == null) return;

    setState(() => _isScanning = true);

    try {
      // ── Step 1: OCR ────────────────────────────────────────
      final String extension = path.split('.').last.toLowerCase();
      String rawText = '';
      if (extension == 'pdf') {
        rawText = await _ocrService.extractTextFromPdf(path);
      } else {
        rawText = await _ocrService.extractTextFromImage(path);
      }

      if (rawText.trim().isEmpty) {
        _showError(
          'No text could be extracted. Try a clearer, higher-resolution image.',
        );
        return;
      }

      // ── Step 2: Parse (backend first, local multi-strategy fallback) ─
      // We send the RAW text – parseTimetable() cleans it internally.
      Map<String, List<Map<String, String>>> parsed;

      try {
        final apiResult = await _apiService
            .processTimetable(rawText, useAi: true)
            .timeout(const Duration(seconds: 10));

        if (apiResult['status'] == 'success') {
          final raw = apiResult['timetable'] as Map<String, dynamic>;
          parsed = _normalizeParsed(raw);
          // If backend result is thin, prefer our local parser
          if (_qualityScore(parsed) < 3) {
            final local = parseTimetable(rawText);
            if (_qualityScore(local) > _qualityScore(parsed)) {
              parsed = local;
            }
          }
        } else {
          parsed = parseTimetable(rawText);
        }
      } catch (_) {
        parsed = parseTimetable(rawText);
      }

      // ── Step 3: Validate ───────────────────────────────────
      if (parsed.isEmpty || parsed.containsKey('Error')) {
        setState(() {
          _scannedRawText = rawText;
          // Show raw OCR text in the Extract tab for the user to see
          final preview = rawText.length > 600
              ? rawText.substring(0, 600) + '\n…(truncated)'
              : rawText;
          _scannedTimetable = {
            'OCR Extract': [
              {'time': '', 'subject': preview},
            ],
          };
          _personalizedSchedule = _emptySchedule();
          _showPersonalizedView = false;
        });
        _showError(
          'Could not parse the timetable. Check the OCR Extract tab to see '
          'what was detected. Try a clearer or printed timetable.',
        );
        return;
      }

      // ── Step 4: Apply & save ───────────────────────────────
      final generated = _generatePersonalizedSchedule(parsed);

      setState(() {
        _scannedRawText = rawText;
        _scannedTimetable = parsed;
        _personalizedSchedule = generated;
        _showPersonalizedView = true;
        _selectedDay = _findFirstAvailableDay(generated);
      });

      _persistTimetable();
      _showSuccess('Timetable scanned and saved! ✅');
    } catch (e) {
      _showError('Scan failed: $e');
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  // ── Google Calendar sync ─────────────────────────────────────

  Future<void> _addToGoogleCalendar() async {
    if (_scannedTimetable.isEmpty) {
      _showError('No timetable to add');
      return;
    }

    String? rawToken = AuthSession.googleAccessToken;
    if (rawToken == null || rawToken.isEmpty) {
      rawToken = await _showAccessTokenDialog();
    }
    if (rawToken == null || rawToken.isEmpty) return;
    final String token = rawToken;

    setState(() => _isScanning = true);

    try {
      final result = await _apiService.createCalendarEvents(
        Map<String, dynamic>.from(_scannedTimetable),
        token,
      );

      if (result['status'] == 'success') {
        final int created = result['created'] as int? ?? 0;
        if (!mounted) return;
        _showSuccess('Created $created Google Calendar events! ✅');
      } else {
        _showError('Failed to create calendar events');
      }
    } catch (e) {
      _showError('Failed to add to calendar: $e');
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  Future<String?> _showAccessTokenDialog() async {
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.calendar_today_rounded, color: Color(0xFF4F8EF7)),
            SizedBox(width: 10),
            Text(
              'Google Calendar',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Paste your Google OAuth access token to sync events.',
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: ctrl,
              obscureText: true,
              decoration: InputDecoration(
                labelText: 'Access Token',
                hintText: 'ya29.a0...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                prefixIcon: const Icon(Icons.key_rounded),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4F8EF7),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Add Events',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  // ── Parser helpers ────────────────────────────────────────────

  /// Converts the backend `Map<String, dynamic>` into
  /// `Map<String, List<Map<String,String>>>` safely – no cast exceptions.
  Map<String, List<Map<String, String>>> _normalizeParsed(
    Map<String, dynamic> raw,
  ) {
    final result = <String, List<Map<String, String>>>{};
    for (final entry in raw.entries) {
      final dynamic v = entry.value;
      if (v is List) {
        final slots = v
            .whereType<Map>()
            .map(
              (item) => item.map<String, String>(
                (k, val) => MapEntry(k.toString(), val?.toString() ?? ''),
              ),
            )
            .toList();
        if (slots.isNotEmpty) result[entry.key] = slots;
      }
    }
    return result;
  }

  /// Counts real (non-empty, non-placeholder) entries across all days.
  int _qualityScore(Map<String, List<Map<String, String>>> m) {
    int count = 0;
    for (final entries in m.values) {
      for (final e in entries) {
        final s = (e['subject'] ?? '').trim();
        if (s.isNotEmpty &&
            s != 'Not detected' &&
            !s.toLowerCase().startsWith('error') &&
            !s.toLowerCase().startsWith('could not')) {
          count++;
        }
      }
    }
    return count;
  }

  // ── Personalized schedule generation ─────────────────────────

  Map<int, List<_TimetableEntry>> _generatePersonalizedSchedule(
    Map<String, List<Map<String, String>>> parsed,
  ) {
    final schedule = _emptySchedule();

    for (final entry in parsed.entries) {
      // Match full or 3-letter abbreviated day name, case-insensitive
      final dayIndex = _fullDays.indexWhere((d) {
        final key = entry.key.toLowerCase().trim();
        return key == d.toLowerCase() ||
            key.startsWith(d.toLowerCase()) ||
            key.startsWith(d.substring(0, 3).toLowerCase());
      });
      if (dayIndex == -1) continue;

      final List<_TimetableEntry> entries = [];

      for (int i = 0; i < entry.value.length; i++) {
        final item = entry.value[i];
        String subject = (item['subject'] ?? '').trim();

        // ✅ CLEAN subject
        if (subject.contains('/')) {
          subject = subject.split('/')[0].trim();
        }

        final lower = subject.toLowerCase();

        // ❌ STOP if garbage section starts
        if (lower.contains('faculty') ||
            lower.contains('note') ||
            lower.contains('instruction')) {
          break; // 🛑 STOP reading further
        }

        // ❌ REMOVE teacher names
        if (lower.contains('prof') ||
            lower.contains('dr') ||
            lower.contains('mr') ||
            lower.contains('ms')) {
          continue;
        }

        // ❌ REMOVE full names
        if (RegExp(r'^[A-Z][a-z]+\s+[A-Z][a-z]+').hasMatch(subject)) {
          continue;
        }

        // ❌ REMOVE garbage
        if (subject.length < 3 ||
            subject == 'Not detected' ||
            subject.contains('initial') == false && subject.length > 25) {
          continue;
        }

        final time = (item['time'] ?? '').trim();
        final parts = time.isNotEmpty ? time.split('-') : <String>[];
        final start = parts.isNotEmpty ? parts.first.trim() : 'TBD';
        final end = parts.length > 1 ? parts.last.trim() : 'TBD';

        entries.add(
          _TimetableEntry(
            startTime: start,
            endTime: end,
            subject: subject,
            note: _noteForSubject(subject),
            room: _roomForSubject(subject, i),
            tag: _tagForSubject(subject),
          ),
        );
        if (entries.length >= 6) break;
      }
      if (entries.isNotEmpty) schedule[dayIndex] = entries;
    }
    return schedule;
  }

  int _findFirstAvailableDay(Map<int, List<_TimetableEntry>> schedule) {
    for (int i = 0; i < _days.length; i++) {
      if ((schedule[i] ?? []).isNotEmpty) return i;
    }
    return _safeWeekdayIndex(DateTime.now().weekday - 1);
  }

  String _tagForSubject(String s) {
    final v = s.toLowerCase();
    if (v.contains('lab')) return 'Deep Work';
    if (v.contains('break')) return 'Recharge';
    if (v.contains('sport')) return 'Wellness';
    if (v.contains('project')) return 'Focus';
    return 'Class Block';
  }

  String _noteForSubject(String s) {
    final v = s.toLowerCase();
    if (v.contains('lab'))
      return 'Carry your practical record and be ready 10 min early.';
    if (v.contains('break')) return 'Use this block to recharge and reset.';
    if (v.contains('sport')) return 'Keep your kit packed the night before.';
    return 'Generated from OCR and organized into a cleaner daily flow.';
  }

  String _roomForSubject(String s, int index) {
    final v = s.toLowerCase();
    if (v.contains('lab')) return 'Innovation Lab';
    if (v.contains('break')) return 'Student Commons';
    if (v.contains('sport')) return 'Activity Zone';
    return 'Block ${String.fromCharCode(65 + (index % 4))}-${201 + index}';
  }

  // ── Stats & view helpers ─────────────────────────────────────

  int _classCountForSelectedDay() =>
      (_personalizedSchedule[_selectedDay] ?? []).length;

  int _weeklyClassCount() =>
      _personalizedSchedule.values.fold(0, (t, e) => t + e.length);

  String _heroSubtitle() {
    if (_isLoading) return 'Loading your saved timetable…';
    if (_scannedTimetable.isEmpty) {
      return 'Scan your timetable once and Lumina will turn it into an editable study flow.';
    }
    if (_showPersonalizedView) {
      return 'Your timetable has been organized into a usable daily plan.';
    }
    return 'Raw OCR extraction. Compare with your personalized view.';
  }

  void _toggleView(bool v) => setState(() => _showPersonalizedView = v);

  // ── Open calendar with stress data ───────────────────────────

  Future<void> _openCalendarView() async {
    if (_scannedTimetable.isEmpty) {
      _showError('Scan a timetable first');
      return;
    }

    Map<String, dynamic>? stressData;
    final token = AuthSession.googleAccessToken;
    if (token != null && token.isNotEmpty) {
      try {
        final res = await http
            .post(
              Uri.parse('http://10.10.120.181:5000/analyze-stress'),
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({'access_token': token}),
            )
            .timeout(const Duration(seconds: 8));
        if (res.statusCode == 200) {
          stressData = jsonDecode(res.body) as Map<String, dynamic>;
        }
      } catch (_) {}
    }

    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CalendarPage(
          timetable: Map<String, dynamic>.from(_scannedTimetable),
          stressData: stressData,
        ),
      ),
    );
  }

  // ── Snackbars ────────────────────────────────────────────────

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontWeight: FontWeight.w600)),
        backgroundColor: const Color(0xFFDC2626),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  void _showSuccess(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(fontWeight: FontWeight.w600)),
        backgroundColor: const Color(0xFF1ABC9C),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  // ── Edit / add block sheet ───────────────────────────────────

  Future<void> _openEditSheet({_TimetableEntry? entry, int? entryIndex}) async {
    final subjectCtrl = TextEditingController(text: entry?.subject ?? '');
    final startCtrl = TextEditingController(text: entry?.startTime ?? '');
    final endCtrl = TextEditingController(text: entry?.endTime ?? '');
    final roomCtrl = TextEditingController(text: entry?.room ?? '');
    final tagCtrl = TextEditingController(text: entry?.tag ?? '');
    final noteCtrl = TextEditingController(text: entry?.note ?? '');
    final formKey = GlobalKey<FormState>();

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD1D5DB),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    entry == null
                        ? 'Add schedule block'
                        : 'Edit schedule block',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF111827),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${_fullDays[_selectedDay]} schedule',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF6B7280),
                    ),
                  ),
                  const SizedBox(height: 20),
                  _sheetField(
                    subjectCtrl,
                    'Subject',
                    Icons.menu_book_rounded,
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Enter a subject'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _sheetField(
                          startCtrl,
                          'Start',
                          Icons.schedule_rounded,
                          hint: '9:00',
                          validator: (v) =>
                              v == null || v.trim().isEmpty ? 'Required' : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _sheetField(
                          endCtrl,
                          'End',
                          Icons.timelapse_rounded,
                          hint: '10:00',
                          validator: (v) =>
                              v == null || v.trim().isEmpty ? 'Required' : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _sheetField(roomCtrl, 'Location', Icons.location_on_outlined),
                  const SizedBox(height: 12),
                  _sheetField(
                    tagCtrl,
                    'Tag',
                    Icons.auto_awesome_rounded,
                    hint: 'Class Block',
                  ),
                  const SizedBox(height: 12),
                  _sheetField(
                    noteCtrl,
                    'Note',
                    Icons.notes_rounded,
                    maxLines: 3,
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      if (entry != null)
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(ctx, {
                              'action': 'delete',
                              'entryIndex': entryIndex,
                            }),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Color(0xFFFCA5A5)),
                              foregroundColor: const Color(0xFFDC2626),
                              minimumSize: const Size.fromHeight(54),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: const Text('Delete'),
                          ),
                        ),
                      if (entry != null) const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: () {
                            if (!formKey.currentState!.validate()) return;
                            final updated = _TimetableEntry(
                              startTime: startCtrl.text.trim(),
                              endTime: endCtrl.text.trim(),
                              subject: subjectCtrl.text.trim(),
                              room: roomCtrl.text.trim().isEmpty
                                  ? 'Location TBD'
                                  : roomCtrl.text.trim(),
                              tag: tagCtrl.text.trim().isEmpty
                                  ? 'Class Block'
                                  : tagCtrl.text.trim(),
                              note: noteCtrl.text.trim().isEmpty
                                  ? 'Edited manually.'
                                  : noteCtrl.text.trim(),
                            );
                            Navigator.pop(ctx, {
                              'action': 'save',
                              'entryIndex': entryIndex,
                              'entry': updated,
                            });
                          },
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size.fromHeight(54),
                            elevation: 0,
                            backgroundColor: const Color(0xFF312E81),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: Text(
                            entry == null ? 'Add block' : 'Save changes',
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (!mounted || result == null) return;

    final action = result['action'] as String?;
    final idx = result['entryIndex'] as int?;

    Future.delayed(const Duration(milliseconds: 50), () {
      if (!mounted) return;
      setState(() {
        final updated = List<_TimetableEntry>.from(
          _personalizedSchedule[_selectedDay] ?? [],
        );

        if (action == 'delete' &&
            idx != null &&
            idx >= 0 &&
            idx < updated.length) {
          updated.removeAt(idx);
        }

        if (action == 'save') {
          final entry = result['entry'] as _TimetableEntry;
          if (idx == null) {
            updated.add(entry);
          } else if (idx >= 0 && idx < updated.length) {
            updated[idx] = entry;
          } else {
            updated.add(entry);
          }
          updated.sort(
            (a, b) => _timeSortValue(
              a.startTime,
            ).compareTo(_timeSortValue(b.startTime)),
          );
        }

        _personalizedSchedule[_selectedDay] = updated;
      });

      // Sync edited personalized schedule back to Firestore
      _syncPersonalizedToFirestore();
      // ADD THIS INSIDE CLASS
    });
  }

  /// Converts _personalizedSchedule back into the raw map format and saves.
  Future<void> _syncPersonalizedToFirestore() async {
    final Map<String, List<Map<String, String>>> rebuilt = {};

    for (int i = 0; i < _fullDays.length; i++) {
      final entries = _personalizedSchedule[i] ?? [];

      if (entries.isEmpty) continue;

      final cleanedEntries = entries
          .map((e) {
            String subject = e.subject.trim();

            // ✅ REMOVE slash parts
            if (subject.contains('/')) {
              subject = subject.split('/')[0].trim();
            }

            // ❌ REMOVE teacher names
            if (subject.toLowerCase().contains('prof') ||
                subject.toLowerCase().contains('dr') ||
                subject.toLowerCase().contains('mr') ||
                subject.toLowerCase().contains('ms')) {
              return null;
            }

            // ❌ REMOVE names like "Kailas Devadkar"
            if (RegExp(r'^[A-Z][a-z]+\\s+[A-Z][a-z]+').hasMatch(subject)) {
              return null;
            }

            return {'time': '${e.startTime}-${e.endTime}', 'subject': subject};
          })
          .whereType<Map<String, String>>()
          .toList();

      if (cleanedEntries.isEmpty) continue;

      rebuilt[_fullDays[i]] = cleanedEntries;
    }

    if (rebuilt.isNotEmpty) {
      await TimetableService.saveTimetable(
        timetable: rebuilt,
        rawText: _scannedRawText,
      );
    }
  }

  int _timeSortValue(String time) {
    final m = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(time.trim());
    if (m == null) return 9999;
    return (int.tryParse(m.group(1)!) ?? 99) * 60 +
        (int.tryParse(m.group(2)!) ?? 99);
  }

  Widget _sheetField(
    TextEditingController ctrl,
    String label,
    IconData icon, {
    String? hint,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: ctrl,
      maxLines: maxLines,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, color: const Color(0xFF4F46E5)),
        filled: true,
        fillColor: const Color(0xFFF8FAFC),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFF4F46E5), width: 1.4),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  // ── Scan options sheet ────────────────────────────────────────

  void _showScanOptions() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(24),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            const SizedBox(height: 22),
            Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF312E81), Color(0xFF0F766E)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.document_scanner_rounded,
                color: Colors.white,
                size: 38,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Import Timetable',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Color(0xFF111827),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Upload an image or PDF. Lumina extracts your timetable and saves it — so it\'s ready every time you log in.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 1.5,
                color: Color(0xFF6B7280),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isScanning
                    ? null
                    : () {
                        Navigator.pop(ctx);
                        _scanTimetable();
                      },
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  backgroundColor: const Color(0xFF312E81),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                icon: const Icon(Icons.upload_file_rounded),
                label: Text(_isScanning ? 'Scanning…' : 'Choose image / PDF'),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _isScanning
                    ? null
                    : () {
                        Navigator.pop(ctx);
                        _addToGoogleCalendar();
                      },
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  side: const BorderSide(color: Color(0xFF4F8EF7)),
                  foregroundColor: const Color(0xFF4F8EF7),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                icon: const Icon(Icons.calendar_today_rounded),
                label: const Text('Sync to Google Calendar'),
              ),
            ),
            if (_scannedTimetable.isNotEmpty) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _confirmDelete();
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFDC2626),
                  ),
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Clear saved timetable'),
                ),
              ),
            ],
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                'Cancel',
                style: TextStyle(
                  color: Colors.grey.shade500,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Clear timetable?',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: const Text(
          'This will delete your saved timetable from Firestore. You can re-scan anytime.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await TimetableService.deleteTimetable();
    setState(() {
      _scannedTimetable = {};
      _scannedRawText = '';
      _personalizedSchedule = _emptySchedule();
    });
    _showSuccess('Timetable cleared.');
  }

  // ── Main build ───────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: const Color(0xFFF3F4F6),
        body: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Color(0xFF4F46E5)),
              SizedBox(height: 16),
              Text(
                'Loading your timetable…',
                style: TextStyle(
                  color: Color(0xFF6B7280),
                  fontWeight: FontWeight.w600,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF3F4F6),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _isScanning ? null : _showScanOptions,
        backgroundColor: const Color(0xFF111827),
        foregroundColor: Colors.white,
        icon: _isScanning
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : const Icon(Icons.auto_awesome_mosaic_rounded),
        label: Text(_isScanning ? 'Scanning…' : 'Scan timetable'),
      ),
      bottomNavigationBar: AppBottomNav(
        currentIndex: _navIndex,
        onTap: _onNavTap,
      ),
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Column(
                  children: [
                    _buildTopBar(),
                    const SizedBox(height: 16),
                    _buildHeroCard(),
                    const SizedBox(height: 16),
                    _buildModeSwitcher(),
                    const SizedBox(height: 16),
                    _buildDaySelector(),
                    const SizedBox(height: 18),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
              sliver: SliverToBoxAdapter(
                child: _showPersonalizedView
                    ? _buildPersonalizedBody()
                    : _buildScannedBody(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Top bar ──────────────────────────────────────────────────

  Widget _buildTopBar() {
    return Row(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => Navigator.pop(context),
          child: Ink(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.arrow_back_rounded,
              color: Color(0xFF111827),
            ),
          ),
        ),
        const SizedBox(width: 14),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Timetable Studio',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF111827),
                ),
              ),
              Text(
                'OCR → organized schedule  •  saved to cloud',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF6B7280),
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              const Icon(
                Icons.grid_view_rounded,
                size: 16,
                color: Color(0xFF4F46E5),
              ),
              const SizedBox(height: 2),
              Text(
                '${_weeklyClassCount()}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF111827),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── Hero card ────────────────────────────────────────────────

  Widget _buildHeroCard() {
    final hasSaved = _scannedTimetable.isNotEmpty;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: _heroGradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF111827).withAlpha(46),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(36),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(
                  Icons.auto_graph_rounded,
                  color: Colors.white,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha(36),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      hasSaved
                          ? Icons.cloud_done_rounded
                          : Icons.cloud_off_rounded,
                      size: 14,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _showPersonalizedView ? 'Personalized' : 'OCR View',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Text(
            'Make your class routine feel usable, not just scanned.',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              height: 1.15,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _heroSubtitle(),
            style: const TextStyle(
              fontSize: 14,
              height: 1.5,
              color: Color(0xFFD1FAE5),
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _pill(
                Icons.wb_sunny_outlined,
                '${_classCountForSelectedDay()} today',
              ),
              _pill(
                Icons.edit_calendar_rounded,
                '${_weeklyClassCount()} this week',
              ),
              _pill(
                Icons.text_snippet_outlined,
                _scannedRawText.isEmpty ? 'Awaiting OCR' : 'OCR ready',
              ),
              if (hasSaved) _calendarButton(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pill(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(30),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: Colors.white),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _calendarButton() {
    return GestureDetector(
      onTap: _isScanning ? null : _openCalendarView,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF4F8EF7), Color(0xFF9B59B6)],
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _isScanning
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : const Icon(
                    Icons.calendar_month_rounded,
                    size: 16,
                    color: Colors.white,
                  ),
            const SizedBox(width: 8),
            const Text(
              'Open Calendar',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Mode switcher ────────────────────────────────────────────

  Widget _buildModeSwitcher() {
    final hasData = _scannedTimetable.isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            child: _modeBtn(
              'Personalized',
              _showPersonalizedView,
              hasData,
              () => _toggleView(true),
            ),
          ),
          Expanded(
            child: _modeBtn(
              'OCR Extract',
              !_showPersonalizedView,
              hasData,
              () => _toggleView(false),
            ),
          ),
        ],
      ),
    );
  }

  Widget _modeBtn(
    String label,
    bool selected,
    bool enabled,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF111827) : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: enabled
                  ? (selected ? Colors.white : const Color(0xFF6B7280))
                  : const Color(0xFF9CA3AF),
            ),
          ),
        ),
      ),
    );
  }

  // ── Day selector ─────────────────────────────────────────────

  Widget _buildDaySelector() {
    return SizedBox(
      height: 86,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _days.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final sel = _selectedDay == index;
          final hasItems = (_personalizedSchedule[index] ?? []).isNotEmpty;
          final isToday =
              _safeWeekdayIndex(DateTime.now().weekday - 1) == index;

          return GestureDetector(
            onTap: () => setState(() => _selectedDay = index),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 88,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: sel
                    ? const LinearGradient(
                        colors: [Color(0xFF4F46E5), Color(0xFF0891B2)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : null,
                color: sel ? null : Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: sel ? Colors.transparent : const Color(0xFFE5E7EB),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _days[index],
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: sel ? Colors.white : const Color(0xFF111827),
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      if (isToday) ...[
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: sel ? Colors.white : const Color(0xFF4F46E5),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(
                          hasItems
                              ? '${(_personalizedSchedule[index] ?? []).length} blocks'
                              : 'Open',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: sel
                                ? Colors.white.withAlpha(217)
                                : const Color(0xFF6B7280),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ── Personalized body ────────────────────────────────────────

  Widget _buildPersonalizedBody() {
    final dayClasses = _personalizedSchedule[_selectedDay] ?? [];

    if (_scannedTimetable.isEmpty) {
      return _emptyState(
        title: 'No timetable yet',
        message:
            'Tap "Scan timetable" to import your schedule. It will be saved to the cloud so it\'s ready next time.',
        buttonLabel: 'Scan now',
        onTap: _showScanOptions,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionBanner(
          title: '${_fullDays[_selectedDay]} plan',
          subtitle: 'Editable version generated from your OCR result',
          actionLabel: 'Add block',
          onAction: _openEditSheet,
        ),
        const SizedBox(height: 16),
        if (dayClasses.isEmpty)
          _emptyState(
            title: 'Nothing planned for ${_fullDays[_selectedDay]}',
            message: 'Add a block manually or re-scan to update.',
            buttonLabel: 'Add a block',
            onTap: _openEditSheet,
          )
        else
          Column(
            children: dayClasses
                .asMap()
                .entries
                .map((e) => _personalizedCard(e.value, e.key))
                .toList(),
          ),
      ],
    );
  }

  // ── OCR Extract body ─────────────────────────────────────────

  Widget _buildScannedBody() {
    if (_scannedTimetable.isEmpty || _scannedTimetable.containsKey('Error')) {
      return _emptyState(
        title: 'OCR extract will appear here',
        message: 'Scan a timetable image or PDF to see the raw extracted rows.',
        buttonLabel: 'Scan timetable',
        onTap: _showScanOptions,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionBanner(
          title: 'OCR extraction',
          subtitle: 'Compare scanned text with your personalized schedule',
          actionLabel: 'View personalized',
          onAction: () => _toggleView(true),
        ),
        const SizedBox(height: 16),
        ..._scannedTimetable.entries.map((entry) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.key,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF111827),
                  ),
                ),
                const SizedBox(height: 10),
                ...entry.value
                    .where(
                      (item) =>
                          (item['time'] ?? '').isNotEmpty ||
                          (item['subject'] ?? '').isNotEmpty,
                    )
                    .map(_scannedCard),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _sectionBanner({
    required String title,
    required String subtitle,
    required String actionLabel,
    required VoidCallback onAction,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF111827),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: Color(0xFF6B7280),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          TextButton.icon(
            onPressed: onAction,
            icon: const Icon(Icons.edit_rounded, size: 18),
            label: Text(actionLabel),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF312E81),
              backgroundColor: const Color(0xFFEEF2FF),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Personalized slot card ───────────────────────────────────

  Widget _personalizedCard(_TimetableEntry slot, int index) {
    final color = _accentColors[index % _accentColors.length];
    final isNow = _isCurrentSlot(slot);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: color.withAlpha(26),
            blurRadius: 22,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 74,
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [color, color.withAlpha(179)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  children: [
                    Text(
                      slot.startTime,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      width: 24,
                      height: 1,
                      color: Colors.white.withAlpha(128),
                    ),
                    Text(
                      slot.endTime,
                      style: const TextStyle(
                        color: Color(0xFFE5E7EB),
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            slot.subject,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF111827),
                            ),
                          ),
                        ),
                        if (isNow)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFDCFCE7),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              'LIVE',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF166534),
                              ),
                            ),
                          ),
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: () =>
                              _openEditSheet(entry: slot, entryIndex: index),
                          borderRadius: BorderRadius.circular(14),
                          child: Ink(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF3F4F6),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.edit_outlined,
                              size: 18,
                              color: Color(0xFF111827),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _infoChip(Icons.auto_awesome_rounded, slot.tag, color),
                        _infoChip(Icons.location_on_outlined, slot.room, color),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(
              slot.note,
              style: const TextStyle(
                fontSize: 13,
                height: 1.5,
                color: Color(0xFF4B5563),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoChip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withAlpha(26),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  bool _isCurrentSlot(_TimetableEntry slot) {
    final now = DateTime.now();
    if (_safeWeekdayIndex(now.weekday - 1) != _selectedDay) return false;
    final cur = now.hour * 60 + now.minute;
    return _timeSortValue(slot.startTime) <= cur &&
        cur <= _timeSortValue(slot.endTime);
  }

  // ── OCR scanned card ─────────────────────────────────────────

  Widget _scannedCard(Map<String, String> item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Container(
            width: 82,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFEEF2FF),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              item['time'] ?? 'TBD',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Color(0xFF312E81),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              item['subject'] ?? '—',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Color(0xFF111827),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Empty state ──────────────────────────────────────────────

  Widget _emptyState({
    required String title,
    required String message,
    required String buttonLabel,
    required VoidCallback onTap,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFFDBEAFE), Color(0xFFEDE9FE)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.calendar_month_rounded,
              size: 40,
              color: Color(0xFF312E81),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Color(0xFF111827),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              height: 1.55,
              color: Color(0xFF6B7280),
            ),
          ),
          const SizedBox(height: 22),
          ElevatedButton.icon(
            onPressed: onTap,
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(180, 52),
              backgroundColor: const Color(0xFF111827),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            icon: const Icon(Icons.auto_fix_high_rounded),
            label: Text(buttonLabel),
          ),
        ],
      ),
    );
  }
}

// ── Data class ────────────────────────────────────────────────

class _TimetableEntry {
  const _TimetableEntry({
    required this.startTime,
    required this.endTime,
    required this.subject,
    required this.room,
    required this.tag,
    required this.note,
  });

  final String startTime;
  final String endTime;
  final String subject;
  final String room;
  final String tag;
  final String note;
}
