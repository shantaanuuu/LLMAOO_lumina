// ============================================================
// parser.dart  (Lumina v3 – complete rewrite)
//
// Handles ALL real-world college timetable OCR formats:
//   Format A – Row-per-day:  "Monday  9:00-10:00  Physics  10:00-11:00  Maths..."
//   Format B – Column grid:  header row of times, subsequent rows = day + subjects
//   Format C – Block list:   "Monday\n9:00-10:00\nPhysics\n10:00-11:00\nMaths"
//   Format D – Subject list: no explicit times, just a list of subjects per day
//
// Design goals:
//   - Never return an empty map for parseable text
//   - Never silently merge two different subjects
//   - Preserve real subject names (don't strip code suffixes)
//   - Handle mixed case day names (MONDAY, mon, Mon.)
//   - Detect column-grid format and transpose correctly
// ============================================================

// ── Public constants ──────────────────────────────────────────

const List<String> _dayNames = <String>[
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday',
];

// OCR variants: full, 3-letter, 2-letter, all-caps
final List<RegExp> _dayPatterns = _dayNames.map((d) {
  final abbr3 = d.substring(0, 3);
  return RegExp(
    r'^(' + RegExp.escape(d) + r'|' + RegExp.escape(abbr3) + r')\b[.:]?\s*',
    caseSensitive: false,
  );
}).toList();

const List<String> _noiseWords = <String>[
  'academic', 'institute', 'department', 'mumbai', 'semester', 'term',
  'university', 'college', 'classroom', 'faculty', 'school', 'bharatiya',
  'phone', 'tel.', 'fax', 'w.e.f', 'all students', 'student activity',
  'spjimr', 'hod', 'principal', 'vision', 'mission', 'accredited', 'naac',
  'nba', 'batch', 'teacher', 'in charge', 'professor', 'room no', 'building',
  'floor', 'monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday',
  'sunday', 'time', 'day', 'signature', 'date', 'roll no',
];

// ── Public API ────────────────────────────────────────────────

/// Cleans raw OCR noise without destroying subject names.
String cleanOcrText(String text) {
  return text
      .replaceAll('\r\n', '\n')
      .replaceAll('\r', '\n')
      // normalise unicode dashes
      .replaceAll('\u2013', '-')
      .replaceAll('\u2014', '-')
      // normalise pipe/underscores that OCR inserts for table borders
      .replaceAll(RegExp(r'\|'), ' ')
      .replaceAll(RegExp(r'_{3,}'), ' ')
      // collapse multiple blank lines
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}

/// Master entry point: tries all strategies and returns the best result.
Map<String, List<Map<String, String>>> parseTimetable(String rawText) {
  final String text = cleanOcrText(rawText);
  final List<String> lines = _splitLines(text);

  // Strategy 1: column-grid (most common printed timetable format)
  final Map<String, List<Map<String, String>>> grid = _parseGridFormat(lines);
  if (_quality(grid) >= 3) return grid;

  // Strategy 2: row-per-day (day name followed by subjects on same line)
  final Map<String, List<Map<String, String>>> row = _parseRowFormat(lines);
  if (_quality(row) >= 3) return row;

  // Strategy 3: block list (day header then subjects on following lines)
  final Map<String, List<Map<String, String>>> block = _parseBlockFormat(lines);
  if (_quality(block) >= 2) return block;

  // Return the best we have, even if quality is low
  final best = [grid, row, block].reduce(
      (a, b) => _quality(a) >= _quality(b) ? a : b);

  if (best.isEmpty) {
    return {
      'Error': [
        {'time': '', 'subject': 'Could not detect timetable structure'}
      ]
    };
  }
  return best;
}

// ── Strategy 1: Column-Grid ───────────────────────────────────
//
// Looks for a row that has ≥3 time slots.  Subsequent rows start with
// a day name and contain one subject per time slot.  Handles cells
// that are blank (free period) or span multiple lines.
//
// Example OCR output:
//   "9:00-10:00  10:00-11:00  11:00-12:00  LUNCH  1:00-2:00"
//   "Monday      Physics      Maths             Lunch  Chemistry"
//   "Tuesday     OS           DBMS              Lunch  Networks"

Map<String, List<Map<String, String>>> _parseGridFormat(List<String> lines) {
  // Find the best header row
  int headerIdx = -1;
  List<String> timeSlots = [];

  for (int i = 0; i < lines.length; i++) {
    final slots = _extractTimesFromLine(lines[i]);
    if (slots.length >= 3) {
      if (slots.length > timeSlots.length) {
        timeSlots = slots;
        headerIdx = i;
      }
    }
  }

  // No clear time-header row found
  if (headerIdx < 0 || timeSlots.isEmpty) return {};

  final Map<String, List<Map<String, String>>> result = {};

  // Check rows after the header for day-rows
  for (int i = headerIdx + 1; i < lines.length; i++) {
    final String line = lines[i].trim();
    if (line.isEmpty) continue;

    final _DayMatch? dm = _matchDay(line);
    if (dm == null) continue;

    // The rest of the line after the day name is subjects separated by
    // 2+ spaces (or tabs).
    final String remainder = dm.remainder.trim();
    if (remainder.isEmpty) {
      // subjects may start on the next line – collect until next day
      final List<String> subjects = [];
      for (int j = i + 1;
          j < lines.length && _matchDay(lines[j]) == null;
          j++) {
        final String s = lines[j].trim();
        if (s.isNotEmpty) subjects.add(s);
      }
      _mapSlotsToDay(result, dm.day, timeSlots, subjects);
    } else {
      // Split remainder on 2+ spaces or tabs
      final List<String> subjects = remainder
          .split(RegExp(r'\s{2,}|\t'))
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      _mapSlotsToDay(result, dm.day, timeSlots, subjects);
    }
  }

  return result;
}

void _mapSlotsToDay(
  Map<String, List<Map<String, String>>> out,
  String day,
  List<String> timeSlots,
  List<String> subjects,
) {
  final List<Map<String, String>> entries = [];
  final int count = subjects.isEmpty ? timeSlots.length : subjects.length;

  for (int i = 0; i < count; i++) {
    final String time = i < timeSlots.length ? timeSlots[i] : 'TBD';
    final String subject =
        i < subjects.length ? _cleanSubject(subjects[i]) : '';

    if (subject.isEmpty || subject.toLowerCase() == 'not detected') continue;
    entries.add({'time': time, 'subject': subject});
  }

  if (entries.isNotEmpty) out[day] = entries;
}

// ── Strategy 2: Row-per-day ───────────────────────────────────
//
// Each line contains a day name + interleaved times and subjects.
// Example: "Monday  9:00-10:00  Physics  10:00-11:00  Maths"

Map<String, List<Map<String, String>>> _parseRowFormat(List<String> lines) {
  final Map<String, List<Map<String, String>>> result = {};

  for (final String line in lines) {
    final _DayMatch? dm = _matchDay(line);
    if (dm == null) continue;

    final List<Map<String, String>> entries =
        _extractInterleavedSlots(dm.remainder);
    if (entries.isNotEmpty) result[dm.day] = entries;
  }

  return result;
}

List<Map<String, String>> _extractInterleavedSlots(String text) {
  // Split into tokens around time-range patterns
  final RegExp timeRx =
      RegExp(r'\b\d{1,2}:\d{2}\s*[-–]\s*\d{1,2}:\d{2}\b');

  final List<Map<String, String>> entries = [];
  final Iterable<RegExpMatch> matches = timeRx.allMatches(text);

  String? pendingTime;

  for (final RegExpMatch m in matches) {
    if (pendingTime != null) {
      // subject is text between previous match end and this match start
      final String subjectText =
          text.substring(text.indexOf(pendingTime) + pendingTime.length, m.start)
              .trim();
      final String subject = _cleanSubject(subjectText);
      if (subject.isNotEmpty) {
        entries.add({'time': _normalizeTime(pendingTime), 'subject': subject});
      }
    }
    pendingTime = m.group(0)!;
  }

  // Last pending time → subject is everything after it
  if (pendingTime != null) {
    final int lastIdx = text.lastIndexOf(pendingTime);
    if (lastIdx >= 0) {
      final String subjectText =
          text.substring(lastIdx + pendingTime.length).trim();
      final String subject = _cleanSubject(subjectText);
      if (subject.isNotEmpty) {
        entries.add({'time': _normalizeTime(pendingTime), 'subject': subject});
      }
    }
  }

  return entries;
}

// ── Strategy 3: Block-list ────────────────────────────────────
//
// Day name on its own line, then alternating time / subject lines.
// Also handles lists where just subjects appear (no times).
//
// Example:
//   Monday
//   9:00-10:00
//   Physics
//   10:00-11:00
//   Maths

Map<String, List<Map<String, String>>> _parseBlockFormat(List<String> lines) {
  final Map<String, List<Map<String, String>>> result = {};

  String? currentDay;
  final List<String> dayLines = [];

  void flush() {
    if (currentDay == null || dayLines.isEmpty) return;
    final entries = _parseBlockLines(dayLines);
    if (entries.isNotEmpty) result[currentDay!] = entries;
    dayLines.clear();
  }

  for (final String line in lines) {
    final String trimmed = line.trim();
    if (trimmed.isEmpty) continue;

    final _DayMatch? dm = _matchDay(trimmed);
    if (dm != null) {
      flush();
      currentDay = dm.day;
      if (dm.remainder.trim().isNotEmpty) {
        dayLines.add(dm.remainder.trim());
      }
    } else if (currentDay != null) {
      dayLines.add(trimmed);
    }
  }
  flush();

  return result;
}

List<Map<String, String>> _parseBlockLines(List<String> lines) {
  final List<Map<String, String>> entries = [];
  String? pendingTime;

  // Try to pair times with the following subject line
  for (final String line in lines) {
    final List<String> times = _extractTimesFromLine(line);
    if (times.isNotEmpty) {
      // This line is mostly/entirely times
      for (final t in times) {
        pendingTime = t;
      }
      continue;
    }

    // Not a time line → treat as subject
    final String subject = _cleanSubject(line);
    if (subject.isEmpty) continue;

    entries.add({
      'time': pendingTime ?? 'TBD',
      'subject': subject,
    });
    pendingTime = null;
  }

  // If no entries yet, try treating every non-empty line as a subject
  if (entries.isEmpty) {
    for (final String line in lines) {
      final String subject = _cleanSubject(line);
      if (subject.isNotEmpty) {
        entries.add({'time': 'TBD', 'subject': subject});
      }
    }
  }

  return entries;
}

// ── Helpers ───────────────────────────────────────────────────

List<String> _splitLines(String text) {
  return text
      .split('\n')
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();
}

// Match a day name at the start of a line (case-insensitive, abbrev ok).
_DayMatch? _matchDay(String line) {
  for (int i = 0; i < _dayNames.length; i++) {
    final m = _dayPatterns[i].firstMatch(line);
    if (m != null) {
      return _DayMatch(
        _dayNames[i],
        line.substring(m.end).trim(),
      );
    }
  }
  return null;
}

// Extract all HH:MM-HH:MM patterns from a line.
List<String> _extractTimesFromLine(String line) {
  final RegExp rx =
      RegExp(r'\b(\d{1,2}:\d{2})\s*[-–]\s*(\d{1,2}:\d{2})\b');
  return rx.allMatches(line).map((m) {
    return '${m.group(1)!}-${m.group(2)!}';
  }).where(_isValidTime).toList();
}

bool _isValidTime(String slot) {
  final parts = slot.split('-');
  if (parts.length != 2) return false;
  final start = _parseTime(parts[0]);
  final end = _parseTime(parts[1]);
  if (start == null || end == null) return false;
  // end must be after start (handle AM/PM wrap)
  int s = start, e = end;
  if (e <= s) e += 12 * 60;
  return e > s && e - s <= 6 * 60; // max 6 hours per slot sanity check
}

int? _parseTime(String t) {
  final parts = t.trim().split(':');
  if (parts.length != 2) return null;
  final h = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  if (h == null || m == null) return null;
  if (h < 0 || h > 23 || m < 0 || m > 59) return null;
  return h * 60 + m;
}

String _normalizeTime(String t) {
  return t.trim().replaceAll(RegExp(r'\s*[-–]\s*'), '-');
}

/// Quality = total number of non-trivial entries across all days.
int _quality(Map<String, List<Map<String, String>>> m) {
  int count = 0;
  for (final entries in m.values) {
    for (final e in entries) {
      final s = (e['subject'] ?? '').trim();
      if (s.isNotEmpty &&
          s != 'Not detected' &&
          s.toLowerCase() != 'error') {
        count++;
      }
    }
  }
  return count;
}

String _cleanSubject(String raw) {
  String s = raw
      .trim()
      .replaceAll(RegExp(r'^\s*[-–:,;.]+\s*'), '') // leading punct
      .replaceAll(RegExp(r'\s*[-–:,;.]+\s*$'), '') // trailing punct
      .replaceAll(RegExp(r'[\r\n]+'), ' ')
      .replaceAll(RegExp(r'\s{2,}'), ' ')
      .trim();

  // Drop lines that are purely numbers or non-alphabetic symbols
  if (RegExp(r'^[\d\W]+$').hasMatch(s)) return '';

  // Drop obvious noise
  final lower = s.toLowerCase();
  if (_noiseWords.any((w) => lower.contains(w))) return '';

  // Drop date patterns
  if (RegExp(r'^\d{1,2}[/.-]\d{1,2}[/.-]\d{2,4}$').hasMatch(s)) return '';

  // Normalise well-known breaks
  final upper = s.toUpperCase();
  if (upper.contains('LUNCH')) return 'Lunch Break';
  if (upper.contains('SHORT BREAK') || upper.contains('TEA BREAK')) {
    return 'Short Break';
  }
  if (upper == 'BREAK') return 'Break';
  if (upper == 'FREE' || upper == 'FREE PERIOD') return 'Free Period';
  if (upper == 'LIBRARY') return 'Library';
  if (upper == 'SPORTS' || upper == 'PT' || upper == 'GAMES') {
    return 'Sports';
  }

  // Drop very short tokens that are likely OCR artifacts (<3 alphanumeric chars)
  if (s.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').length < 3) return '';

  return s;
}

// ── Data classes ──────────────────────────────────────────────

class _DayMatch {
  final String day;
  final String remainder;
  const _DayMatch(this.day, this.remainder);
}

// ── Attendance OCR Parser ─────────────────────────────────────

/// Parses attendance text and extracts Total and Attended lectures per subject.
/// Returns a map: { "subjectName": {"total": 30, "attended": 24} }
Map<String, Map<String, int>> parseAttendance(String rawText) {
  final Map<String, Map<String, int>> result = {};
  final text = cleanOcrText(rawText);
  final lines = _splitLines(text);

  final RegExp numRx = RegExp(r'\b(\d{1,3})\b');

  for (final line in lines) {
    // Strip trailing percentages nicely
    final cleanLine = line.replaceAll(RegExp(r'\b\d{1,3}%\s*|\b\d{1,3}\.\d{1,2}%\s*'), ' ');
    final matches = numRx.allMatches(cleanLine).map((m) => int.parse(m.group(1)!)).toList();
    
    if (matches.length >= 2) {
      final alphaText = cleanLine.replaceAll(RegExp(r'\b\d+\b'), '').trim();
      final subject = _cleanSubject(alphaText);
      if (subject.isNotEmpty) {
        int a = matches[0];
        int b = matches[1];
        // Usually it's either (Total, Attended) or (Attended, Total). The larger is usually total.
        int total = a > b ? a : b;
        int attended = a <= b ? a : b;
        
        result[subject] = {'total': total, 'attended': attended};
      }
    }
  }

  return result;
}
