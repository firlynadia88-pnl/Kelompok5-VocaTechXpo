import 'package:flutter/material.dart';

class OrganizerCalendar extends StatefulWidget {
  const OrganizerCalendar({
    super.key,
    required this.events,
    this.initialDate,
    this.onDateSelected,
  });

  final Map<DateTime, List<String>> events;
  final DateTime? initialDate;
  final ValueChanged<DateTime>? onDateSelected;

  @override
  State<OrganizerCalendar> createState() => _OrganizerCalendarState();
}

class _OrganizerCalendarState extends State<OrganizerCalendar> {
  static const Color _purple = Color(0xFF5B21B6);
  static const Color _blue = Color(0xFF4776D9);
  late DateTime _focusedMonth;
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialDate ?? DateTime.now();
    _focusedMonth = DateTime(initial.year, initial.month);
    _selectedDate = DateTime(initial.year, initial.month, initial.day);
  }

  DateTime _dayKey(DateTime date) => DateTime(date.year, date.month, date.day);

  List<String> _eventsFor(DateTime date) {
    final key = _dayKey(date);
    for (final entry in widget.events.entries) {
      if (_dayKey(entry.key) == key) return entry.value;
    }
    return const [];
  }

  String _monthName(int month) {
    const names = [
      'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
    ];
    return names[month - 1];
  }

  void _changeMonth(int amount) {
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + amount);
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? const Color(0xFFEAE7F2) : const Color(0xFF211638);
    final muted = isDark ? const Color(0xFFB8AEC9) : const Color(0xFF817895);
    final surface = isDark ? const Color(0xFF1C2638) : Colors.white;
    final firstDay = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final daysInMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    final leading = (firstDay.weekday - DateTime.monday) % 7;
    final cellCount = ((leading + daysInMonth + 6) ~/ 7) * 7;
    final selectedEvents = _eventsFor(_selectedDate);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surface.withValues(alpha: .92),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? Colors.white12 : const Color(0xFFE8E1F5),
        ),
        boxShadow: [
          BoxShadow(
            color: _purple.withValues(alpha: isDark ? .08 : .045),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => _changeMonth(-1),
                icon: const Icon(Icons.chevron_left_rounded),
                color: _purple,
                tooltip: 'Bulan sebelumnya',
              ),
              Expanded(
                child: Text(
                  '${_monthName(_focusedMonth.month)} ${_focusedMonth.year}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => _changeMonth(1),
                icon: const Icon(Icons.chevron_right_rounded),
                color: _purple,
                tooltip: 'Bulan berikutnya',
              ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            children: const ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min']
                .map((day) => Expanded(
                      child: Center(
                        child: Text(
                          day,
                          style: TextStyle(
                            color: Color(0xFF817895),
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ))
                .toList(),
          ),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: cellCount,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 5,
              crossAxisSpacing: 3,
              childAspectRatio: 1.05,
            ),
            itemBuilder: (context, index) {
              final dayNumber = index - leading + 1;
              if (dayNumber < 1 || dayNumber > daysInMonth) {
                return const SizedBox.shrink();
              }
              final date = DateTime(
                _focusedMonth.year,
                _focusedMonth.month,
                dayNumber,
              );
              final isSelected = _dayKey(date) == _dayKey(_selectedDate);
              final isToday = _dayKey(date) == _dayKey(DateTime.now());
              final hasEvents = _eventsFor(date).isNotEmpty;
              return InkWell(
                borderRadius: BorderRadius.circular(11),
                onTap: () {
                  setState(() => _selectedDate = date);
                  widget.onDateSelected?.call(date);
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: isSelected
                        ? _purple
                        : isToday
                            ? _blue.withValues(alpha: .10)
                            : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                    border: isToday && !isSelected
                        ? Border.all(color: _blue.withValues(alpha: .45))
                        : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$dayNumber',
                        style: TextStyle(
                          color: isSelected ? Colors.white : textColor,
                          fontSize: 11,
                          fontWeight: isSelected || isToday
                              ? FontWeight.w900
                              : FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: hasEvents
                              ? (isSelected ? Colors.white : _blue)
                              : Colors.transparent,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 13),
          Divider(color: muted.withValues(alpha: .20), height: 1),
          const SizedBox(height: 10),
          Text(
            'Aktivitas ${_selectedDate.day} ${_monthName(_selectedDate.month)} ${_selectedDate.year}',
            style: TextStyle(
              color: textColor,
              fontSize: 11,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 7),
          if (selectedEvents.isEmpty)
            Text(
              'Tidak ada aktivitas pemesanan pada tanggal ini.',
              style: TextStyle(color: muted, fontSize: 10),
            )
          else
            ...selectedEvents.map(
              (event) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.event_note_rounded, color: _blue, size: 15),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        event,
                        style: TextStyle(color: textColor, fontSize: 10),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
