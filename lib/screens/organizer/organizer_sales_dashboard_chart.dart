import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart' as pdf;
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../services/booking_service.dart';
import '../../widgets/organizer_calendar.dart';

class OrganizerSalesDashboardChart extends StatefulWidget {
  const OrganizerSalesDashboardChart({
    super.key,
    required this.isDarkMode,
    required this.onViewDetails,
  });

  final bool isDarkMode;
  final VoidCallback onViewDetails;

  @override
  State<OrganizerSalesDashboardChart> createState() =>
      _OrganizerSalesDashboardChartState();
}

class _OrganizerSalesDashboardChartState
    extends State<OrganizerSalesDashboardChart> {
  static const Color _purple = Color(0xFF5B21B6);
  static const Color _violet = Color(0xFF8B5CF6);
  static const Color _blue = Color(0xFF4F7DF3);

  final BookingService _bookingService = BookingService();
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _bookings = [];

  bool get _isDark => widget.isDarkMode;

  Color get _textColor =>
      _isDark ? const Color(0xFFF1ECFF) : const Color(0xFF211638);

  Color get _mutedColor =>
      _isDark ? const Color(0xFFBDB2D2) : const Color(0xFF796F91);

  Color get _gridColor =>
      _isDark ? const Color(0xFF514765) : const Color(0xFFDCD8EA);

  List<Color> get _surfaceGradient => _isDark
      ? const [Color(0xD9231A3A), Color(0xC91B2943)]
      : [
          Colors.white.withValues(alpha: .78),
          const Color(0xFFEFF3FF).withValues(alpha: .65),
        ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final rows = await _bookingService.fetchOrganizerBookings(status: 'all');
      if (!mounted) return;
      setState(() {
        _bookings = rows;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  int _amount(Map<String, dynamic> row) {
    final value = row['amount'];
    if (value is num) return value.round();
    return int.tryParse((value ?? '0').toString()) ?? 0;
  }

  DateTime? _date(Map<String, dynamic> row) {
    final raw = row['approved_at'] ?? row['created_at'];
    if (raw == null) return null;
    return DateTime.tryParse(raw.toString())?.toLocal();
  }

  List<Map<String, dynamic>> get _paidBookings => _bookings.where((row) {
        return row['booking_status'] == 'approved' &&
            row['payment_status'] == 'approved';
      }).toList();

  List<_DashboardSalesDay> get _days {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    return List.generate(7, (index) {
      final day = today.subtract(Duration(days: 6 - index));
      final total = _paidBookings.where((row) {
        final date = _date(row);
        return date != null &&
            date.year == day.year &&
            date.month == day.month &&
            date.day == day.day;
      }).fold<int>(0, (sum, row) => sum + _amount(row));

      return _DashboardSalesDay(day, total);
    });
  }


  Map<DateTime, List<String>> get _calendarEvents {
    final result = <DateTime, List<String>>{};
    for (final booking in _bookings) {
      final date = _date(booking);
      if (date == null) continue;
      final day = DateTime(date.year, date.month, date.day);
      final rawName = booking['event_name'] ??
          booking['event_title'] ??
          booking['eventName'] ??
          booking['event'] ??
          'Pemesanan event';
      final eventName = rawName is Map
          ? (rawName['name'] ?? rawName['title'] ?? 'Pemesanan event').toString()
          : rawName.toString();
      final status = (booking['booking_status'] ?? 'unknown').toString();
      result.putIfAbsent(day, () => <String>[]).add('$eventName • $status');
    }
    return result;
  }

  Widget _calendarAndPdfSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        Text(
          'Kalender Aktivitas',
          style: TextStyle(
            color: _textColor,
            fontSize: 14,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Lihat tanggal aktivitas pemesanan organizer.',
          style: TextStyle(color: _mutedColor, fontSize: 10),
        ),
        const SizedBox(height: 10),
        OrganizerCalendar(
          events: _calendarEvents,
          initialDate: DateTime.now(),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerRight,
          child: OutlinedButton.icon(
            onPressed: _loading || _error != null ? null : _exportDashboardPdf,
            icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
            label: const Text('Unduh laporan PDF'),
            style: OutlinedButton.styleFrom(
              foregroundColor: _isDark ? const Color(0xFFD7C9FF) : _purple,
              side: BorderSide(
                color: _violet.withValues(alpha: .35),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _exportDashboardPdf() async {
    if (_loading || _error != null) return;
    final now = DateTime.now();
    final rows = _bookings.map((booking) {
      final date = _date(booking);
      final dateText = date == null
          ? '-'
          : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
      final rawName = booking['event_name'] ??
          booking['event_title'] ??
          booking['eventName'] ??
          booking['event'] ??
          'Pemesanan';
      final name = rawName is Map
          ? (rawName['name'] ?? rawName['title'] ?? 'Pemesanan').toString()
          : rawName.toString();
      return [
        dateText,
        name,
        (booking['booking_status'] ?? '-').toString(),
        (booking['payment_status'] ?? '-').toString(),
        _rupiah(_amount(booking)),
      ];
    }).toList();

    await Printing.layoutPdf(
      name: 'voca_techxpo_ringkasan_penjualan.pdf',
      format: pdf.PdfPageFormat.a4,
      onLayout: (format) async {
        final document = pw.Document();
        document.addPage(
          pw.MultiPage(
            pageFormat: format,
            margin: const pw.EdgeInsets.all(30),
            build: (_) => [
              pw.Text(
                'VOCA-TECHXPO',
                style: pw.TextStyle(
                  fontSize: 20,
                  fontWeight: pw.FontWeight.bold,
                  color: pdf.PdfColor.fromHex('#5B21B6'),
                ),
              ),
              pw.SizedBox(height: 5),
              pw.Text(
                'Ringkasan Penjualan Organizer',
                style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold),
              ),
              pw.Text('Dibuat: ${now.day}/${now.month}/${now.year}'),
              pw.SizedBox(height: 14),
              pw.TableHelper.fromTextArray(
                headers: ['Indikator', 'Nilai'],
                data: [
                  ['Pendapatan 7 hari', _rupiah(_days.fold<int>(0, (sum, day) => sum + day.amount))],
                  ['Transaksi terverifikasi', '${_paidBookings.length}'],
                  ['Total pemesanan', '${_bookings.length}'],
                ],
                headerStyle: pw.TextStyle(
                  color: pdf.PdfColors.white,
                  fontWeight: pw.FontWeight.bold,
                ),
                headerDecoration: pw.BoxDecoration(
                  color: pdf.PdfColor.fromHex('#5B21B6'),
                ),
                cellStyle: const pw.TextStyle(fontSize: 9),
              ),
              pw.SizedBox(height: 18),
              pw.Text(
                'Daftar Pemesanan',
                style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 7),
              if (rows.isEmpty)
                pw.Text('Belum ada data pemesanan.')
              else
                pw.TableHelper.fromTextArray(
                  headers: ['Tanggal', 'Event', 'Booking', 'Pembayaran', 'Nominal'],
                  data: rows,
                  headerStyle: pw.TextStyle(
                    color: pdf.PdfColors.white,
                    fontWeight: pw.FontWeight.bold,
                  ),
                  headerDecoration: pw.BoxDecoration(
                    color: pdf.PdfColor.fromHex('#4776D9'),
                  ),
                  cellStyle: const pw.TextStyle(fontSize: 8),
                  cellPadding: const pw.EdgeInsets.all(5),
                ),
            ],
          ),
        );
        return document.save();
      },
    );
  }

  String _rupiah(int value) {
    final digits = value.toString();
    final out = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write('.');
      out.write(digits[i]);
    }
    return 'Rp${out.toString()}';
  }

  Widget _buildError() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          Icon(Icons.cloud_off_rounded, color: _mutedColor, size: 27),
          const SizedBox(height: 8),
          Text(
            'Grafik belum dapat dimuat.',
            style: TextStyle(
              color: _mutedColor,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          TextButton.icon(
            onPressed: _load,
            style: TextButton.styleFrom(foregroundColor: _violet),
            icon: const Icon(Icons.refresh_rounded, size: 15),
            label: const Text(
              'Coba lagi',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final days = _days;
    final total = days.fold<int>(0, (sum, day) => sum + day.amount);
    final maxValue = days.fold<int>(
      0,
      (max, day) => day.amount > max ? day.amount : max,
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(25),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: _surfaceGradient,
            ),
            borderRadius: BorderRadius.circular(25),
            border: Border.all(
              color: _isDark
                  ? Colors.white.withValues(alpha: .12)
                  : Colors.white.withValues(alpha: .92),
              width: 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: _purple.withValues(alpha: _isDark ? .20 : .075),
                blurRadius: 28,
                offset: const Offset(0, 11),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                right: -35,
                top: -50,
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _violet.withValues(alpha: _isDark ? .09 : .07),
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 37,
                        height: 37,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [_violet, _blue],
                          ),
                          borderRadius: BorderRadius.circular(13),
                          boxShadow: [
                            BoxShadow(
                              color: _violet.withValues(alpha: .24),
                              blurRadius: 12,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.query_stats_rounded,
                          color: Colors.white,
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Grafik Penjualan',
                              style: TextStyle(
                                color: _textColor,
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Tren pendapatan 7 hari terakhir',
                              style: TextStyle(
                                color: _mutedColor,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _violet.withValues(alpha: _isDark ? .22 : .12),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: _violet.withValues(alpha: .15),
                          ),
                        ),
                        child: Text(
                          '7 HARI',
                          style: TextStyle(
                            color: _isDark
                                ? const Color(0xFFD7C9FF)
                                : _purple,
                            fontSize: 8,
                            fontWeight: FontWeight.w900,
                            letterSpacing: .6,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  if (_loading)
                    const SizedBox(
                      height: 174,
                      child: Center(
                        child: CircularProgressIndicator(
                          strokeWidth: 2.7,
                          color: _violet,
                        ),
                      ),
                    )
                  else if (_error != null)
                    _buildError()
                  else ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Text(
                            _rupiah(total),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: _textColor,
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -.6,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            '${_paidBookings.length} transaksi terverifikasi',
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              color: _mutedColor,
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 11),
                    Container(
                      padding: const EdgeInsets.fromLTRB(8, 7, 8, 2),
                      decoration: BoxDecoration(
                        color: _isDark
                            ? Colors.white.withValues(alpha: .035)
                            : Colors.white.withValues(alpha: .42),
                        borderRadius: BorderRadius.circular(17),
                        border: Border.all(
                          color: _isDark
                              ? Colors.white.withValues(alpha: .07)
                              : Colors.white.withValues(alpha: .75),
                        ),
                      ),
                      child: SizedBox(
                        height: 157,
                        width: double.infinity,
                        child: CustomPaint(
                          painter: _DashboardLinePainter(
                            days: days,
                            maxValue: maxValue,
                            gridColor: _gridColor,
                            labelColor: _mutedColor,
                            isDarkMode: _isDark,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Container(
                          width: 9,
                          height: 9,
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: [_violet, _blue],
                            ),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Text(
                          'Pendapatan harian',
                          style: TextStyle(
                            color: _mutedColor,
                            fontSize: 9,
                          ),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: widget.onViewDetails,
                          style: TextButton.styleFrom(
                            foregroundColor: _isDark
                                ? const Color(0xFFD2C2FF)
                                : _purple,
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            visualDensity: VisualDensity.compact,
                          ),
                          child: const Text(
                            'Lihat insight lengkap  →',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    _calendarAndPdfSection(),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardSalesDay {
  const _DashboardSalesDay(this.date, this.amount);

  final DateTime date;
  final int amount;
}

class _DashboardLinePainter extends CustomPainter {
  static const Color _violet = Color(0xFF8B5CF6);
  static const Color _blue = Color(0xFF4F7DF3);

  const _DashboardLinePainter({
    required this.days,
    required this.maxValue,
    required this.gridColor,
    required this.labelColor,
    required this.isDarkMode,
  });

  final List<_DashboardSalesDay> days;
  final int maxValue;
  final Color gridColor;
  final Color labelColor;
  final bool isDarkMode;

  @override
  void paint(Canvas canvas, Size size) {
    if (days.isEmpty || size.width <= 0 || size.height <= 0) return;

    const left = 8.0;
    const right = 8.0;
    const top = 13.0;
    const bottom = 27.0;
    final chartWidth = size.width - left - right;
    final chartHeight = size.height - top - bottom;
    if (chartWidth <= 0 || chartHeight <= 0) return;

    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: isDarkMode ? .55 : .72)
      ..strokeWidth = 1;

    for (var i = 0; i < 4; i++) {
      final y = top + chartHeight * i / 3;
      canvas.drawLine(
        Offset(left, y),
        Offset(left + chartWidth, y),
        gridPaint,
      );
    }

    final effectiveMax = maxValue <= 0 ? 1 : maxValue;
    final points = <Offset>[];
    final step = days.length == 1 ? 0.0 : chartWidth / (days.length - 1);

    for (var i = 0; i < days.length; i++) {
      final x = left + step * i;
      final normalized = days[i].amount / effectiveMax;
      final y = top + chartHeight - normalized * (chartHeight - 12);
      points.add(Offset(x, y));
    }

    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final previous = points[i - 1];
      final current = points[i];
      final middleX = (previous.dx + current.dx) / 2;
      linePath.cubicTo(
        middleX,
        previous.dy,
        middleX,
        current.dy,
        current.dx,
        current.dy,
      );
    }

    final areaPath = Path.from(linePath)
      ..lineTo(points.last.dx, top + chartHeight)
      ..lineTo(points.first.dx, top + chartHeight)
      ..close();

    final areaPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          _violet.withValues(alpha: isDarkMode ? .34 : .30),
          _blue.withValues(alpha: .015),
        ],
      ).createShader(Rect.fromLTWH(left, top, chartWidth, chartHeight));
    canvas.drawPath(areaPath, areaPaint);

    final glowPaint = Paint()
      ..shader = const LinearGradient(
        colors: [_violet, _blue],
      ).createShader(Rect.fromLTWH(left, top, chartWidth, chartHeight))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawPath(linePath, glowPaint);

    final linePaint = Paint()
      ..shader = const LinearGradient(
        colors: [_violet, _blue],
      ).createShader(Rect.fromLTWH(left, top, chartWidth, chartHeight))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(linePath, linePaint);

    final haloPaint = Paint()
      ..color = isDarkMode ? const Color(0xFF29223F) : Colors.white;
    final dotPaint = Paint()..color = const Color(0xFF8B5CF6);

    for (var i = 0; i < points.length; i++) {
      canvas.drawCircle(points[i], 5, haloPaint);
      canvas.drawCircle(points[i], 3.1, dotPaint);

      final date = days[i].date;
      final textPainter = TextPainter(
        text: TextSpan(
          text: '${date.day}/${date.month}',
          style: TextStyle(
            color: labelColor,
            fontSize: 8,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final x = (points[i].dx - textPainter.width / 2)
          .clamp(0.0, size.width - textPainter.width)
          .toDouble();
      textPainter.paint(canvas, Offset(x, size.height - 16));
    }
  }

  @override
  bool shouldRepaint(covariant _DashboardLinePainter oldDelegate) {
    if (oldDelegate.maxValue != maxValue ||
        oldDelegate.gridColor != gridColor ||
        oldDelegate.labelColor != labelColor ||
        oldDelegate.isDarkMode != isDarkMode ||
        oldDelegate.days.length != days.length) {
      return true;
    }

    for (var i = 0; i < days.length; i++) {
      if (oldDelegate.days[i].amount != days[i].amount ||
          oldDelegate.days[i].date != days[i].date) {
        return true;
      }
    }
    return false;
  }
}
