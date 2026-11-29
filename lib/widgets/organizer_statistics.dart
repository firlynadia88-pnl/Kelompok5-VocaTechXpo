
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart' as pdf;
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'organizer_calendar.dart';

class MonthlyEventData {
  final String month;
  final int totalEvents;

  const MonthlyEventData({
    required this.month,
    required this.totalEvents,
  });
}

class OrganizerStatistics extends StatefulWidget {
  final int totalActiveEvents;
  final int totalAvailableBooths;
  final int totalOccupiedBooths;
  final List<MonthlyEventData> monthlyEvents;
  final bool isLoading;

  final ValueChanged<int>? onPeriodChanged;
  final Map<DateTime, List<String>> calendarEvents;

  const OrganizerStatistics({
    super.key,
    this.totalActiveEvents = 0,
    this.totalAvailableBooths = 0,
    this.totalOccupiedBooths = 0,
    this.monthlyEvents = const [],
    this.isLoading = false,
    this.onPeriodChanged,
    this.calendarEvents = const {},
  });

  @override
  State<OrganizerStatistics> createState() =>
      _OrganizerStatisticsState();
}

class _OrganizerStatisticsState
    extends State<OrganizerStatistics> {
  static const Color primaryPurple = Color(0xFF581C87);
  static const Color darkPurple = Color(0xFF2E1065);

  static const List<Color> chartColors = [
    Color(0xFF9AF57C),
    Color(0xFFF3A8E3),
    Color(0xFF8DF500),
    Color(0xFF1683F8),
    Color(0xFFFFB900),
    Color(0xFF79B6F5),
    Color(0xFFB69AF5),
    Color(0xFFFF987C),
    Color(0xFF64D6D1),
    Color(0xFFFFD166),
    Color(0xFF8CB8FF),
    Color(0xFFE99AEF),
  ];

  int selectedPeriod = 6;

  double get occupancyPercentage {
    if (widget.totalAvailableBooths <= 0) {
      return 0;
    }

    return (widget.totalOccupiedBooths /
            widget.totalAvailableBooths *
            100)
        .clamp(0, 100)
        .toDouble();
  }

  List<MonthlyEventData> get displayedEvents {
    final events = widget.monthlyEvents;

    if (events.length <= selectedPeriod) {
      return events;
    }

    return events.sublist(events.length - selectedPeriod);
  }

  int get maximumEvents {
    if (displayedEvents.isEmpty) return 1;

    final maxValue = displayedEvents
        .map((event) => event.totalEvents)
        .reduce((a, b) => a > b ? a : b);

    return maxValue <= 0 ? 1 : maxValue;
  }


  Future<void> _exportStatisticsPdf() async {
    if (widget.isLoading) return;
    final now = DateTime.now();
    final eventRows = displayedEvents
        .map((event) => [event.month, event.totalEvents.toString()])
        .toList();

    await Printing.layoutPdf(
      name: 'voca_techxpo_statistik_dashboard.pdf',
      format: pdf.PdfPageFormat.a4,
      onLayout: (format) async {
        final doc = pw.Document();
        doc.addPage(
          pw.MultiPage(
            pageFormat: format,
            margin: const pw.EdgeInsets.all(32),
            build: (context) => [
              pw.Text(
                'VOCA-TECHXPO',
                style: pw.TextStyle(
                  fontSize: 20,
                  fontWeight: pw.FontWeight.bold,
                  color: pdf.PdfColor.fromHex('#581C87'),
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                'Laporan Statistik Dashboard Organizer',
                style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
              ),
              pw.Text(
                'Dibuat: ${now.day}/${now.month}/${now.year}',
                style: const pw.TextStyle(fontSize: 9, color: pdf.PdfColors.grey),
              ),
              pw.SizedBox(height: 18),
              pw.TableHelper.fromTextArray(
                headers: ['Indikator', 'Nilai'],
                data: [
                  ['Event aktif', widget.totalActiveEvents.toString()],
                  ['Total booth', widget.totalAvailableBooths.toString()],
                  ['Booth terisi', widget.totalOccupiedBooths.toString()],
                  [
                    'Booth kosong',
                    (widget.totalAvailableBooths - widget.totalOccupiedBooths)
                        .clamp(0, widget.totalAvailableBooths)
                        .toString(),
                  ],
                  ['Persentase okupansi', '${occupancyPercentage.toStringAsFixed(1)}%'],
                  ['Periode grafik', '$selectedPeriod bulan'],
                ],
                headerStyle: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  color: pdf.PdfColors.white,
                ),
                headerDecoration: pw.BoxDecoration(
                  color: pdf.PdfColor.fromInt(0xFF581C87),
                ),
                cellStyle: const pw.TextStyle(fontSize: 9),
                cellPadding: const pw.EdgeInsets.all(7),
                border: pw.TableBorder.all(
                  color: pdf.PdfColors.grey300,
                  width: .5,
                ),
              ),
              pw.SizedBox(height: 18),
              pw.Text(
                'Statistik Event per Bulan',
                style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 7),
              if (eventRows.isEmpty)
                pw.Text('Belum ada data statistik event.')
              else
                pw.TableHelper.fromTextArray(
                  headers: ['Bulan', 'Jumlah Event'],
                  data: eventRows,
                  headerStyle: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    color: pdf.PdfColors.white,
                  ),
                  headerDecoration: pw.BoxDecoration(
                    color: pdf.PdfColor.fromInt(0xFF4776D9),
                  ),
                  cellStyle: const pw.TextStyle(fontSize: 9),
                  cellPadding: const pw.EdgeInsets.all(7),
                  border: pw.TableBorder.all(
                    color: pdf.PdfColors.grey300,
                    width: .5,
                  ),
                ),
              pw.SizedBox(height: 16),
              pw.Text(
                'Laporan dibuat dari data statistik yang tersedia pada dashboard organizer.',
                style: const pw.TextStyle(fontSize: 8, color: pdf.PdfColors.grey),
              ),
            ],
          ),
        );
        return doc.save();
      },
    );
  }

  Widget _buildCalendarSection(bool isDark) {
    final textColor = isDark ? Colors.white : darkPurple;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Kalender Aktivitas Event',
          style: TextStyle(
            color: textColor,
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Pilih tanggal untuk melihat jadwal event organizer.',
          style: TextStyle(
            color: isDark ? Colors.white54 : Colors.grey.shade600,
            fontSize: 10,
          ),
        ),
        const SizedBox(height: 12),
        OrganizerCalendar(events: widget.calendarEvents),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark =
        Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // HEADER
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: primaryPurple.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.analytics_rounded,
                color: primaryPurple,
                size: 22,
              ),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Statistik Dashboard',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : darkPurple,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Ringkasan aktivitas event dan booth',
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark
                          ? Colors.white54
                          : Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Unduh laporan PDF',
              onPressed: widget.isLoading ? null : _exportStatisticsPdf,
              icon: const Icon(
                Icons.picture_as_pdf_rounded,
                color: Color(0xFFE05252),
              ),
            ),
          ],
        ),

        const SizedBox(height: 18),

        // STATISTIC CARDS
        LayoutBuilder(
          builder: (context, constraints) {
            final columns =
                constraints.maxWidth >= 650 ? 3 : 2;

            final cardWidth =
                (constraints.maxWidth - (12 * (columns - 1))) /
                    columns;

            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: cardWidth,
                  child: _buildStatisticCard(
                    title: 'Event Aktif',
                    value: widget.totalActiveEvents.toString(),
                    subtitle: 'Jumlah event berlangsung',
                    icon: Icons.event_available_rounded,
                    backgroundColor: const Color(0xFFE5FF19),
                    foregroundColor: const Color(0xFF292D00),
                  ),
                ),

                SizedBox(
                  width: cardWidth,
                  child: _buildStatisticCard(
                    title: 'Total Booth',
                    value: widget.totalAvailableBooths.toString(),
                    subtitle: 'Total booth tersedia',
                    icon: Icons.storefront_rounded,
                    backgroundColor: const Color(0xFF16B9F2),
                    foregroundColor: Colors.white,
                  ),
                ),

                SizedBox(
                  width: cardWidth,
                  child: _buildStatisticCard(
                    title: 'Okupansi Booth',
                    value:
                        '${occupancyPercentage.toStringAsFixed(0)}%',
                    subtitle:
                        '${widget.totalOccupiedBooths} booth terisi',
                    icon: Icons.donut_large_rounded,
                    backgroundColor: const Color(0xFFF477C9),
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            );
          },
        ),

        const SizedBox(height: 24),

        // CHART CONTAINER
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF1E293B)
                : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark
                  ? Colors.white12
                  : const Color(0xFFEDE7F6),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // CHART HEADER
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Statistik Jumlah Event Aktif',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color:
                            isDark ? Colors.white : darkPurple,
                      ),
                    ),
                  ),

                  DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      value: selectedPeriod,
                      dropdownColor: isDark
                          ? const Color(0xFF1E293B)
                          : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark
                            ? Colors.white
                            : darkPurple,
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 6,
                          child: Text('6 Bulan'),
                        ),
                        DropdownMenuItem(
                          value: 12,
                          child: Text('12 Bulan'),
                        ),
                      ],
                      onChanged: widget.isLoading
                          ? null
                          : (value) {
                              if (value == null) return;

                              setState(() {
                                selectedPeriod = value;
                              });

                              widget.onPeriodChanged?.call(value);
                            },
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 22),

              // BAR CHART
              if (widget.isLoading)
                const SizedBox(
                  height: 190,
                  child: Center(
                    child: CircularProgressIndicator(
                      color: primaryPurple,
                    ),
                  ),
                )
              else if (displayedEvents.isEmpty)
                _buildEmptyChart(isDark)
              else
                _buildBarChart(isDark),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // OCCUPANCY DETAIL
        _buildOccupancyDetail(isDark),
        const SizedBox(height: 22),
        _buildCalendarSection(isDark),
      ],
    );
  }

  Widget _buildStatisticCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color backgroundColor,
    required Color foregroundColor,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 125),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: foregroundColor.withValues(alpha: 0.85),
                  ),
                ),
              ),
              Icon(
                icon,
                color: foregroundColor,
                size: 20,
              ),
            ],
          ),

          const SizedBox(height: 12),

          Text(
            value,
            style: TextStyle(
              fontSize: 27,
              fontWeight: FontWeight.bold,
              color: foregroundColor,
            ),
          ),

          const SizedBox(height: 4),

          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 9,
              color: foregroundColor.withValues(alpha: 0.85),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBarChart(bool isDark) {
    final events = displayedEvents;

    return SizedBox(
      height: 205,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final chartHeight = constraints.maxHeight - 30;

          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(events.length, (index) {
              final event = events[index];

              final barHeight = event.totalEvents <= 0
                  ? 3.0
                  : (event.totalEvents / maximumEvents) *
                      (chartHeight - 25);

              final barColor =
                  chartColors[index % chartColors.length];

              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 3,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        event.totalEvents.toString(),
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? Colors.white70
                              : Colors.grey.shade700,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Container(
                        height: barHeight.clamp(
                          3.0,
                          chartHeight - 25,
                        ),
                        width: double.infinity,
                        constraints: const BoxConstraints(
                          maxWidth: 38,
                        ),
                        decoration: BoxDecoration(
                          color: barColor,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(5),
                          ),
                        ),
                      ),

                      const SizedBox(height: 9),

                      SizedBox(
                        height: 15,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            event.month,
                            style: TextStyle(
                              fontSize: 9,
                              color: isDark
                                  ? Colors.white60
                                  : Colors.grey.shade600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          );
        },
      ),
    );
  }

  Widget _buildEmptyChart(bool isDark) {
    return SizedBox(
      height: 190,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.bar_chart_rounded,
              size: 40,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 8),
            Text(
              'Belum ada data statistik event',
              style: TextStyle(
                fontSize: 12,
                color: isDark
                    ? Colors.white54
                    : Colors.grey.shade500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOccupancyDetail(bool isDark) {
    final textColor = isDark ? Colors.white : darkPurple;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF1E293B)
            : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? Colors.white12
              : const Color(0xFFEDE7F6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Detail Okupansi Booth',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),

          const SizedBox(height: 15),

          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: occupancyPercentage / 100,
              minHeight: 10,
              backgroundColor: isDark
                  ? Colors.white12
                  : const Color(0xFFEDE7F6),
              valueColor: const AlwaysStoppedAnimation<Color>(
                primaryPurple,
              ),
            ),
          ),

          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: _buildOccupancyLabel(
                  'Booth Terisi',
                  widget.totalOccupiedBooths,
                  const Color(0xFF581C87),
                  isDark,
                ),
              ),
              Expanded(
                child: _buildOccupancyLabel(
                  'Booth Kosong',
                  (widget.totalAvailableBooths -
                          widget.totalOccupiedBooths)
                      .clamp(0, widget.totalAvailableBooths),
                  const Color(0xFFB8A5CC),
                  isDark,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOccupancyLabel(
    String label,
    int value,
    Color color,
    bool isDark,
  ) {
    return Row(
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),

        const SizedBox(width: 7),

        Expanded(
          child: Text(
            '$label: $value',
            style: TextStyle(
              fontSize: 10,
              color: isDark
                  ? Colors.white70
                  : Colors.grey.shade700,
            ),
          ),
        ),
      ],
    );
  }
}
