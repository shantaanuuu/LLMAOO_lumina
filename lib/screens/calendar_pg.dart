// ============================================================
// calendar_pg.dart
// Monthly calendar view that maps timetable data onto calendar
// dates, overlays stress-heatmap colours from the Gmail/
// Calendar analysis, and shows per-day event lists.
// ============================================================

import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';

class CalendarPage extends StatefulWidget {
  const CalendarPage({
    super.key,
    this.timetable = const <String, dynamic>{},
    this.stressData,
  });

  /// Timetable map from timetable_pg — weekday → list of slot maps.
  final Map<String, dynamic> timetable;

  /// Stress heatmap from the backend /analyze-stress endpoint.
  final Map<String, dynamic>? stressData;

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  late Map<DateTime, List<String>> _events;
  late DateTime _focusedDay;
  late DateTime _selectedDay;
  Map<String, dynamic> heatmap = <String, dynamic>{};

  // ── Lifecycle ───────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _focusedDay = DateTime.now();
    _selectedDay = _normalizeDate(DateTime.now());

    if (widget.stressData != null) {
      heatmap =
          (widget.stressData!['heatmap'] as Map?)?.cast<String, dynamic>() ??
          <String, dynamic>{};
    }

    _events = mapTimetableToCalendarEvents(
      widget.timetable,
      monthAnchor: _focusedDay,
    );

    if (_events.isNotEmpty && !_events.containsKey(_selectedDay)) {
      _selectedDay = _events.keys.first;
      _focusedDay = _selectedDay;
    }
  }

  // ── Helpers ─────────────────────────────────────────────────

  DateTime _normalizeDate(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  List<String> _getEventsForDay(DateTime day) {
    final DateTime normalized = _normalizeDate(day);
    List<String> events =
        List<String>.from(_events[normalized] ?? <String>[]);

    final String weekday = getWeekday(day);

    if (heatmap.containsKey(weekday)) {
      final dynamic dayData = heatmap[weekday];
      if (dayData is Map) {
        final dynamic extra = dayData['events'] ?? <dynamic>[];
        events = <String>[...events, ...List<String>.from(extra)];
      }
    }

    return events;
  }

  String getWeekday(DateTime date) {
    const List<String> days = <String>[
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    return days[date.weekday - 1];
  }

  Color _stressColorForDay(String weekday) {
    final dynamic dayData = heatmap[weekday];
    String? color;

    if (dayData is Map) {
      color = dayData['color']?.toString();
    } else if (dayData is String) {
      color = dayData;
    }

    if (color == 'red') return Colors.red;
    if (color == 'yellow') return Colors.orange;
    return Colors.green;
  }

  String _stressLabelForDay(DateTime day) {
    final dynamic dayData = heatmap[getWeekday(day)];
    if (dayData is Map) {
      final String? color = dayData['color']?.toString();
      if (color != null && color.isNotEmpty) {
        return '${color[0].toUpperCase()}${color.substring(1)} load';
      }
    } else if (dayData is String && dayData.isNotEmpty) {
      return '${dayData[0].toUpperCase()}${dayData.substring(1)} load';
    }
    return 'Balanced day';
  }

  _CalendarEventData _parseEvent(String event) {
    final List<String> parts = event.split(' -> ');
    final String rawLeading =
        parts.isNotEmpty ? parts.first.trim() : event.trim();
    final String rawTrailing = parts.length > 1
        ? parts.sublist(1).join(' -> ').trim()
        : event.trim();

    final bool hasTimeRange =
        rawLeading.contains('-') && RegExp(r'\d').hasMatch(rawLeading);
    final String time = hasTimeRange ? rawLeading : 'All Day';
    final String title = hasTimeRange ? rawTrailing : rawLeading;

    String detail = hasTimeRange
        ? 'Scheduled from OCR and synced insights'
        : 'Imported stress or calendar insight';

    if (title.toLowerCase().contains('lab')) {
      detail = 'Bring your materials and arrive a few minutes early.';
    } else if (title.toLowerCase().contains('meeting') ||
        title.toLowerCase().contains('discussion')) {
      detail = 'Collaboration block with likely context switching.';
    } else if (title.toLowerCase().contains('stress')) {
      detail = 'Generated from your stress analysis summary.';
    }

    return _CalendarEventData(time: time, title: title, detail: detail);
  }

  String _formattedMonthYear(DateTime date) {
    const List<String> months = <String>[
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December',
    ];
    return '${months[date.month - 1]} ${date.year}';
  }

  String _formattedDate(DateTime date) {
    const List<String> months = <String>[
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    const List<String> weekdays = <String>[
      'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun',
    ];
    return '${weekdays[date.weekday - 1]}, ${date.day} ${months[date.month - 1]} ${date.year}';
  }

  // ── Build ────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final List<String> selectedEvents = _getEventsForDay(_selectedDay);

    return Scaffold(
      backgroundColor: const Color(0xFFFAFAF4),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _buildAppBar(),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _buildHeroCard(),
                    const SizedBox(height: 18),
                    _buildCalendarCard(),
                    const SizedBox(height: 18),
                    _buildEventSection(selectedEvents),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── App-bar ──────────────────────────────────────────────────

  Widget _buildAppBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Row(
        children: <Widget>[
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withAlpha((0.04 * 255).round()),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                color: Color(0xFF2E2E2E),
              ),
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Calendar',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF2E2E2E),
                  ),
                ),
                Text(
                  'Visualize your timetable by date',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF6B7280),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Hero card ────────────────────────────────────────────────

  Widget _buildHeroCard() {
    final int totalEvents = _events.values.fold<int>(
      0,
      (int sum, List<String> items) => sum + items.length,
    );
    final List<String> selectedEvents = _getEventsForDay(_selectedDay);
    final Color stressColor = _stressColorForDay(getWeekday(_selectedDay));

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF2E2E2E),
        borderRadius: BorderRadius.circular(28),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: const Color(0xFF2E2E2E).withAlpha(50),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha((0.18 * 255).round()),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(
                  Icons.calendar_month_rounded,
                  color: Colors.white,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withAlpha((0.16 * 255).round()),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$totalEvents events',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Text(
            _formattedMonthYear(_focusedDay),
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Tap any date to inspect your schedule in a cleaner day-by-day format.',
            style: TextStyle(
              fontSize: 14,
              height: 1.5,
              color: Colors.white.withAlpha((0.88 * 255).round()),
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withAlpha((0.12 * 255).round()),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: Colors.white.withAlpha((0.16 * 255).round()),
              ),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Center(
                    child: Text(
                      '${_selectedDay.day}',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF2E2E2E),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        _formattedDate(_selectedDay),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        selectedEvents.isEmpty
                            ? 'No scheduled items for this date yet.'
                            : '${selectedEvents.length} items lined up for this day.',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color: Colors.white
                              .withAlpha((0.82 * 255).round()),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: stressColor.withAlpha((0.24 * 255).round()),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    _stressLabelForDay(_selectedDay),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Table Calendar ───────────────────────────────────────────

  Widget _buildCalendarCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withAlpha((0.04 * 255).round()),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: TableCalendar<String>(
        firstDay: DateTime.utc(2024, 1, 1),
        lastDay: DateTime.utc(2032, 12, 31),
        focusedDay: _focusedDay,
        selectedDayPredicate: (DateTime day) => isSameDay(_selectedDay, day),
        eventLoader: _getEventsForDay,
        headerStyle: const HeaderStyle(
          titleCentered: true,
          formatButtonVisible: false,
          titleTextStyle: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: Color(0xFF2E2E2E),
          ),
          leftChevronIcon: Icon(
            Icons.chevron_left_rounded,
            color: Color(0xFF8EB7A2),
          ),
          rightChevronIcon: Icon(
            Icons.chevron_right_rounded,
            color: Color(0xFF8EB7A2),
          ),
        ),
        calendarStyle: CalendarStyle(
          outsideDaysVisible: false,
          cellMargin: const EdgeInsets.all(6),
          cellPadding: EdgeInsets.zero,
          todayDecoration: BoxDecoration(
            color: const Color(0xFFF6D186).withAlpha(60),
            shape: BoxShape.circle,
          ),
          selectedDecoration: const BoxDecoration(
            color: Color(0xFF2E2E2E),
            shape: BoxShape.circle,
          ),
          markerDecoration: const BoxDecoration(
            color: Color(0xFF8EB7A2),
            shape: BoxShape.circle,
          ),
          weekendTextStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            color: Color(0xFF2E2E2E),
          ),
          defaultTextStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            color: Color(0xFF2E2E2E),
          ),
        ),
        daysOfWeekStyle: const DaysOfWeekStyle(
          weekdayStyle: TextStyle(
            fontWeight: FontWeight.w700,
            color: Color(0xFF6B7280),
          ),
          weekendStyle: TextStyle(
            fontWeight: FontWeight.w700,
            color: Color(0xFF6B7280),
          ),
        ),
        calendarBuilders: CalendarBuilders<String>(
          todayBuilder: (BuildContext context, DateTime day,
              DateTime focusedDay) {
            return _buildCalendarCell(
              day: day,
              background: const Color(0xFFF6D186).withAlpha(70),
              textColor: const Color(0xFF2E2E2E),
              isSelected: isSameDay(_selectedDay, day),
            );
          },
          selectedBuilder: (BuildContext context, DateTime day,
              DateTime focusedDay) {
            return _buildCalendarCell(
              day: day,
              background: const Color(0xFF2E2E2E),
              textColor: Colors.white,
              isSelected: true,
            );
          },
          defaultBuilder: (BuildContext context, DateTime day,
              DateTime focusedDay) {
            final String weekday = getWeekday(day);

            if (heatmap.containsKey(weekday)) {
              final Color bg = _stressColorForDay(weekday);
              return _buildCalendarCell(
                day: day,
                background: bg.withAlpha((0.20 * 255).round()),
                textColor: const Color(0xFF2E2E2E),
                indicator: bg,
                isSelected: false,
              );
            }

            return null;
          },
        ),
        onDaySelected: (DateTime selectedDay, DateTime focusedDay) {
          setState(() {
            _selectedDay = _normalizeDate(selectedDay);
            _focusedDay = focusedDay;
          });
        },
        onPageChanged: (DateTime focusedDay) {
          setState(() {
            _focusedDay = focusedDay;
            _events = mapTimetableToCalendarEvents(
              widget.timetable,
              monthAnchor: focusedDay,
            );
          });
        },
      ),
    );
  }

  // ── Event section ────────────────────────────────────────────

  Widget _buildEventSection(List<String> selectedEvents) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withAlpha((0.04 * 255).round()),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'Day Schedule',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF2E2E2E),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _formattedDate(_selectedDay),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF6B7280),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  '${selectedEvents.length} items',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: selectedEvents.isEmpty
                        ? const Color(0xFF6B7280)
                        : const Color(0xFF111827),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (selectedEvents.isEmpty)
            _buildEmptyEvents()
          else
            ListView.separated(
              itemCount: selectedEvents.length,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              separatorBuilder: (BuildContext context, int index) =>
                  const SizedBox(height: 12),
              itemBuilder: (BuildContext context, int index) {
                return _buildEventTile(selectedEvents[index], index);
              },
            ),
        ],
      ),
    );
  }

  Widget _buildEventTile(String event, int index) {
    final _CalendarEventData item = _parseEvent(event);
    final List<List<Color>> gradients = <List<Color>>[
      <Color>[const Color(0xFF8EB7A2), const Color(0xFFA3D2CA)],
      <Color>[const Color(0xFF2E2E2E), const Color(0xFF4A4A5A)],
      <Color>[const Color(0xFFF6D186), const Color(0xFFE8C06A)],
    ];
    final List<Color> colors = gradients[index % gradients.length];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFAFAF4),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFF2E2E2E).withAlpha(15)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 88,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: colors,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              item.time,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                height: 1.35,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  item.title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF2E2E2E),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  item.detail,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: Color(0xFF6B7280),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    _buildEventMetaChip(
                      icon: Icons.schedule_rounded,
                      label: item.time,
                    ),
                    _buildEventMetaChip(
                      icon: Icons.event_note_rounded,
                      label:
                          item.time == 'All Day' ? 'Insight' : 'Planned',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEventMetaChip({
    required IconData icon,
    required String label,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFA3D2CA).withAlpha(40),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: const Color(0xFF4B5563)),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Color(0xFF374151),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyEvents() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        children: <Widget>[
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: const Color(0xFF4F8EF7)
                  .withAlpha((0.10 * 255).round()),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.event_busy_rounded,
              color: Color(0xFF8EB7A2),
              size: 30,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'No events planned for this date',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Color(0xFF111827),
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Select another day to view classes, calendar items, and stress insights in a cleaner schedule format.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: Color(0xFF6B7280),
            ),
          ),
        ],
      ),
    );
  }

  // ── Calendar cell builder ────────────────────────────────────

  Widget _buildCalendarCell({
    required DateTime day,
    required Color background,
    required Color textColor,
    required bool isSelected,
    Color? indicator,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      margin: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isSelected
              ? Colors.transparent
              : const Color(0xFFE5E7EB)
                  .withAlpha((0.70 * 255).round()),
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          if (indicator != null)
            Positioned(
              top: 8,
              right: 8,
              child: Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: indicator,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          Center(
            child: Text(
              '${day.day}',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: textColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Private data class ────────────────────────────────────────

class _CalendarEventData {
  const _CalendarEventData({
    required this.time,
    required this.title,
    required this.detail,
  });

  final String time;
  final String title;
  final String detail;
}

// ── Timetable → Calendar mapper ───────────────────────────────

/// Maps a timetable (weekday → slot list) to a DateTime → events
/// map for [TableCalendar], expanding each weekday entry across
/// every matching date in the given month.
Map<DateTime, List<String>> mapTimetableToCalendarEvents(
  Map<String, dynamic> timetableData, {
  DateTime? monthAnchor,
}) {
  final DateTime baseDate = monthAnchor ?? DateTime.now();
  final DateTime monthStart = DateTime(baseDate.year, baseDate.month, 1);

  const Map<String, int> weekdayNumbers = <String, int>{
    'monday': DateTime.monday,
    'tuesday': DateTime.tuesday,
    'wednesday': DateTime.wednesday,
    'thursday': DateTime.thursday,
    'friday': DateTime.friday,
    'saturday': DateTime.saturday,
    'sunday': DateTime.sunday,
    'mon': DateTime.monday,
    'tue': DateTime.tuesday,
    'wed': DateTime.wednesday,
    'thu': DateTime.thursday,
    'fri': DateTime.friday,
    'sat': DateTime.saturday,
    'sun': DateTime.sunday,
  };

  final Map<DateTime, List<String>> events = <DateTime, List<String>>{};

  timetableData.forEach((String day, dynamic rawEntries) {
    final int? weekday = weekdayNumbers[day.toLowerCase()];
    if (weekday == null || rawEntries is! List<dynamic>) return;

    final List<Map<String, String>> entries = rawEntries
        .map(
          (dynamic item) => Map<String, String>.from(
            (item as Map<dynamic, dynamic>).map(
              (dynamic key, dynamic value) =>
                  MapEntry(key.toString(), value?.toString() ?? ''),
            ),
          ),
        )
        .toList();

    for (
      DateTime date = monthStart;
      date.month == monthStart.month;
      date = date.add(const Duration(days: 1))
    ) {
      if (date.weekday != weekday) continue;

      final DateTime normalized =
          DateTime(date.year, date.month, date.day);
      final List<String> mappedEntries = entries
          .where((Map<String, String> item) {
            final String time = (item['time'] ?? '').trim();
            final String subject = (item['subject'] ?? '').trim();
            return time.isNotEmpty &&
                subject.isNotEmpty &&
                subject != 'Not detected';
          })
          .map(
            (Map<String, String> item) =>
                '${item['time']!.trim()} -> ${item['subject']!.trim()}',
          )
          .toList();

      if (mappedEntries.isNotEmpty) {
        events[normalized] = mappedEntries;
      }
    }
  });

  return events;
}
