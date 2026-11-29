import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart' as pdf;
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../services/booking_service.dart';
import '../../widgets/organizer_calendar.dart';

class OrganizerSalesInsightScreen extends StatefulWidget {
  const OrganizerSalesInsightScreen({super.key});

  @override
  State<OrganizerSalesInsightScreen> createState() =>
      _OrganizerSalesInsightScreenState();
}

class _OrganizerSalesInsightScreenState
    extends State<OrganizerSalesInsightScreen> {
  static const Color _purple = Color(0xFF5B21B6);
  static const Color _violet = Color(0xFF8B5CF6);
  static const Color _blue = Color(0xFF4F7DF3);
  bool get _dark => Theme.of(context).brightness == Brightness.dark;
  Color get _ink => _dark ? const Color(0xFFF1F5F9) : const Color(0xFF211638);
  Color get _muted => _dark ? const Color(0xFFB8C5D8) : const Color(0xFF796F91);

  final BookingService _bookingService = BookingService();
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _bookings = [];

  @override
  void initState() {
    super.initState();
    _loadSales();
  }

  Future<void> _loadSales() async {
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


  Map<DateTime, List<String>> get _salesCalendarEvents {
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
      final label = '$eventName • ${_bookingStatusLabel(status)}';
      result.putIfAbsent(day, () => <String>[]).add(label);
    }
    return result;
  }

  String _bookingStatusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
        return 'Disetujui';
      case 'pending':
        return 'Menunggu';
      case 'rejected':
        return 'Ditolak';
      case 'cancelled':
        return 'Dibatalkan';
      default:
        return status;
    }
  }

  Widget _calendarSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeading(
          'Kalender Aktivitas',
          'Pilih tanggal untuk melihat aktivitas pemesanan.',
          icon: Icons.calendar_month_rounded,
        ),
        OrganizerCalendar(
          events: _salesCalendarEvents,
          initialDate: DateTime.now(),
        ),
      ],
    );
  }

  Widget _exportPdfButton() {
    return Align(
      alignment: Alignment.centerRight,
      child: OutlinedButton.icon(
        onPressed: _loading || _error != null ? null : _exportSalesPdf,
        icon: const Icon(Icons.picture_as_pdf_rounded, size: 17),
        label: const Text(
          'Unduh PDF',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 11),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: _purple,
          side: BorderSide(color: _purple.withValues(alpha: .28)),
          backgroundColor: _dark ? const Color(0xFF202F48) : Colors.white.withValues(alpha: .78),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
        ),
      ),
    );
  }

  Future<void> _exportSalesPdf() async {
    if (_loading || _error != null) return;
    final now = DateTime.now();
    final reportDays = _lastSevenDays;

    final dailyRows = reportDays.reversed.map((day) {
      final date = '${day.date.day.toString().padLeft(2, '0')}/'
          '${day.date.month.toString().padLeft(2, '0')}/${day.date.year}';
      return [date, _rupiah(day.amount)];
    }).toList();

    final bookingRows = _bookings.map((booking) {
      final date = _date(booking);
      final dateText = date == null
          ? '-'
          : '${date.day.toString().padLeft(2, '0')}/'
              '${date.month.toString().padLeft(2, '0')}/${date.year}';
      final name = (booking['event_name'] ??
              booking['event_title'] ??
              booking['eventName'] ??
              booking['event'] ??
              'Pemesanan')
          .toString();
      return [
        dateText,
        name,
        _bookingStatusLabel((booking['booking_status'] ?? '-').toString()),
        _rupiah(_amount(booking)),
      ];
    }).toList();

    await Printing.layoutPdf(
      name: 'voca_techxpo_insight_penjualan.pdf',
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
                  color: pdf.PdfColor.fromHex('#5B21B6'),
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                'Laporan Insight Penjualan',
                style: pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text(
                'Dibuat: ${now.day}/${now.month}/${now.year}',
                style: const pw.TextStyle(fontSize: 9, color: pdf.PdfColors.grey),
              ),
              pw.SizedBox(height: 18),
              pw.TableHelper.fromTextArray(
                headers: ['Indikator', 'Nilai'],
                data: [
                  ['Total pendapatan disetujui', _rupiah(_totalRevenue)],
                  ['Transaksi berhasil', '${_paidBookings.length}'],
                  ['Pemesanan menunggu', '$_pendingCount'],
                  ['Total pemesanan', '${_bookings.length}'],
                  ['Pendapatan 7 hari terakhir', _rupiah(_weeklyRevenue)],
                  ['Rata-rata pendapatan harian', _rupiah(_averageDailyRevenue)],
                  [
                    'Rata-rata per transaksi',
                    _paidBookings.isEmpty
                        ? 'Rp0'
                        : _rupiah(_totalRevenue ~/ _paidBookings.length),
                  ],
                ],
                headerStyle: pw.TextStyle(
                  fontWeight: pw.FontWeight.bold,
                  color: pdf.PdfColors.white,
                ),
                headerDecoration: pw.BoxDecoration(
                  color: pdf.PdfColor.fromInt(0xFF5B21B6),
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
                'Rincian Pendapatan Harian (7 Hari)',
                style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 7),
              pw.TableHelper.fromTextArray(
                headers: ['Tanggal', 'Pendapatan'],
                data: dailyRows,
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
              if (bookingRows.isNotEmpty) ...[
                pw.SizedBox(height: 18),
                pw.Text(
                  'Daftar Pemesanan',
                  style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
                ),
                pw.SizedBox(height: 7),
                pw.TableHelper.fromTextArray(
                  headers: ['Tanggal', 'Event', 'Status', 'Nominal'],
                  data: bookingRows,
                  headerStyle: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    color: pdf.PdfColors.white,
                  ),
                  headerDecoration: pw.BoxDecoration(
                    color: pdf.PdfColor.fromInt(0xFF5B21B6),
                  ),
                  cellStyle: const pw.TextStyle(fontSize: 8),
                  cellPadding: const pw.EdgeInsets.all(5),
                  border: pw.TableBorder.all(
                    color: pdf.PdfColors.grey300,
                    width: .5,
                  ),
                ),
              ],
              pw.SizedBox(height: 16),
              pw.Text(
                'Catatan: pendapatan hanya menghitung pemesanan dengan status booking disetujui dan pembayaran terverifikasi.',
                style: const pw.TextStyle(fontSize: 8, color: pdf.PdfColors.grey),
              ),
            ],
          ),
        );
        return doc.save();
      },
    );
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

  int get _totalRevenue =>
      _paidBookings.fold<int>(0, (sum, row) => sum + _amount(row));

  int get _weeklyRevenue =>
      _lastSevenDays.fold<int>(0, (sum, day) => sum + day.amount);

  int get _averageDailyRevenue => _weeklyRevenue ~/ 7;

  _SalesDay? get _bestSalesDay {
    if (_lastSevenDays.isEmpty) return null;
    return _lastSevenDays.reduce(
      (a, b) => a.amount >= b.amount ? a : b,
    );
  }

  int get _pendingCount =>
      _bookings.where((row) => row['booking_status'] == 'pending').length;

  int get _approvedCount =>
      _bookings.where((row) => row['booking_status'] == 'approved').length;

  int get _rejectedCount =>
      _bookings.where((row) => row['booking_status'] == 'rejected').length;

  int get _cancelledCount =>
      _bookings.where((row) => row['booking_status'] == 'cancelled').length;

  List<_SalesDay> get _lastSevenDays {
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

      return _SalesDay(day, total);
    });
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

  String _dayLabel(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}';

  Widget _glassCard({
    required Widget child,
    EdgeInsets padding = const EdgeInsets.all(18),
    double radius = 24,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: _dark
                  ? [
                      const Color(0xFF26364F).withValues(alpha: .96),
                      const Color(0xFF1A263A).withValues(alpha: .94),
                    ]
                  : [
                      Colors.white.withValues(alpha: .88),
                      const Color(0xFFF7F5FF).withValues(alpha: .78),
                    ],
            ),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: _dark ? const Color(0xFF40516B) : Colors.white.withValues(alpha: .90),
              width: 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: _purple.withValues(alpha: .075),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
              BoxShadow(
                color: _dark ? Colors.black.withValues(alpha: .12) : Colors.white.withValues(alpha: .55),
                blurRadius: 8,
                offset: const Offset(-3, -3),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _backgroundGlow({required double size, required Color color}) {
    return ImageFiltered(
      imageFilter: ImageFilter.blur(sigmaX: 42, sigmaY: 42),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color.withValues(alpha: .22),
          shape: BoxShape.circle,
        ),
      ),
    );
  }

  Widget _heroHeader() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Stack(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(21, 22, 20, 21),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFF32145F),
                  Color(0xFF6336B5),
                  Color(0xFF4776D9),
                ],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .15),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: .24),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.auto_graph_rounded,
                            color: Colors.white,
                            size: 13,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'ORGANIZER ANALYTICS',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.1,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Icon(
                      Icons.insights_rounded,
                      color: Colors.white.withValues(alpha: .85),
                      size: 25,
                    ),
                  ],
                ),
                const SizedBox(height: 19),
                const Text(
                  'Insight Penjualan',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 27,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -.7,
                    height: 1.12,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Pantau performa booth dan pendapatan event dalam satu tampilan.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: .82),
                    fontSize: 11,
                    height: 1.55,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 17),
                Row(
                  children: [
                    Icon(
                      Icons.verified_rounded,
                      color: Colors.white.withValues(alpha: .92),
                      size: 14,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Data dari pemesanan dan pembayaran terverifikasi',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: .92),
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Positioned(
            right: -34,
            top: -52,
            child: Container(
              width: 155,
              height: 155,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: .10),
                  width: 24,
                ),
              ),
            ),
          ),
          Positioned(
            right: 75,
            bottom: -65,
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: .07),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeading(
    String title,
    String subtitle, {
    IconData icon = Icons.grid_view_rounded,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 2, 2, 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  _violet.withValues(alpha: .18),
                  _blue.withValues(alpha: .12),
                ],
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _dark ? const Color(0xFF43536C) : Colors.white.withValues(alpha: .9)),
            ),
            child: Icon(icon, color: _purple, size: 17),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: _ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: _muted,
                    fontSize: 9,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _metric({
    required String title,
    required String value,
    required IconData icon,
    required List<Color> colors,
    String? footnote,
  }) {
    return _glassCard(
      padding: const EdgeInsets.all(15),
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: colors,
                  ),
                  borderRadius: BorderRadius.circular(13),
                  boxShadow: [
                    BoxShadow(
                      color: colors.last.withValues(alpha: .23),
                      blurRadius: 12,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Icon(icon, color: Colors.white, size: 18),
              ),
              const Spacer(),
              Icon(
                Icons.north_east_rounded,
                color: _muted.withValues(alpha: .55),
                size: 14,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: _ink,
              fontSize: 18,
              fontWeight: FontWeight.w900,
              letterSpacing: -.4,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: _muted,
              fontSize: 9,
              height: 1.35,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (footnote != null) ...[
            const SizedBox(height: 7),
            Text(
              footnote,
              style: const TextStyle(
                color: _violet,
                fontSize: 8,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLoading() {
    return _glassCard(
      padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 18),
      child: Column(
        children: [
          const SizedBox(
            width: 30,
            height: 30,
            child: CircularProgressIndicator(
              strokeWidth: 3,
              color: _violet,
            ),
          ),
          SizedBox(height: 14),
          Text(
            'Menyiapkan insight penjualan...',
            style: TextStyle(
              color: _muted,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return _glassCard(
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFFFFE8ED).withValues(alpha: .8),
              borderRadius: BorderRadius.circular(17),
            ),
            child: const Icon(
              Icons.cloud_off_rounded,
              color: Color(0xFFE05270),
              size: 25,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Data penjualan belum dapat dimuat',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _ink,
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _error ?? 'Terjadi kesalahan saat mengambil data.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _muted,
              fontSize: 10,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _loadSales,
            style: FilledButton.styleFrom(
              backgroundColor: _purple,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
              ),
            ),
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text(
              'Coba lagi',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chartCard(List<_SalesDay> days, int maxValue) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: _dark
                  ? const [Color(0xFF1B2940), Color(0xFF202F48), Color(0xFF1A2B43)]
                  : [
                      Colors.white.withValues(alpha: .92),
                      const Color(0xFFF1F0FF).withValues(alpha: .84),
                      const Color(0xFFEAF2FF).withValues(alpha: .78),
                    ],
            ),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: _dark ? const Color(0xFF40516B) : Colors.white.withValues(alpha: .96),
              width: 1.25,
            ),
            boxShadow: [
              BoxShadow(
                color: _purple.withValues(alpha: .10),
                blurRadius: 30,
                offset: const Offset(0, 13),
              ),
              BoxShadow(
                color: _blue.withValues(alpha: .055),
                blurRadius: 18,
                offset: const Offset(-5, -4),
              ),
            ],
          ),
          child: Stack(
            children: [
              Positioned(
                right: -46,
                top: -58,
                child: _backgroundGlow(
                  size: 150,
                  color: const Color(0xFF9C7BFF),
                ),
              ),
              Positioned(
                left: -55,
                bottom: -78,
                child: _backgroundGlow(
                  size: 150,
                  color: const Color(0xFF78A9FF),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xFFAA8BFF),
                              Color(0xFF7048D5),
                              Color(0xFF4779DC),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(15),
                          boxShadow: [
                            BoxShadow(
                              color: _violet.withValues(alpha: .28),
                              blurRadius: 15,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.bar_chart_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Histogram Pendapatan',
                              style: TextStyle(
                                color: _ink,
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                letterSpacing: -.25,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Performa penjualan selama 7 hari terakhir',
                              style: TextStyle(
                                color: _muted.withValues(alpha: .92),
                                fontSize: 9,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              _violet.withValues(alpha: .17),
                              _blue.withValues(alpha: .13),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: .95),
                          ),
                        ),
                        child: const Text(
                          '7 HARI',
                          style: TextStyle(
                            color: _purple,
                            fontSize: 8,
                            fontWeight: FontWeight.w900,
                            letterSpacing: .8,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 17),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(21),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(8, 12, 8, 5),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: _dark
                              ? const [Color(0xFF263750), Color(0xFF1D2B42)]
                              : [
                                  Colors.white.withValues(alpha: .78),
                                  const Color(0xFFE9EDFF).withValues(alpha: .68),
                                ],
                          ),
                          borderRadius: BorderRadius.circular(21),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: .92),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: _purple.withValues(alpha: .045),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: SizedBox(
                          height: 218,
                          width: double.infinity,
                          child: CustomPaint(
                            painter: _SalesChartPainter(
                              days: days,
                              maxValue: maxValue,
                              dark: _dark,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Container(
                        width: 9,
                        height: 9,
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xFF9B7BFF), Color(0xFF4779DC)],
                          ),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        'Pendapatan harian',
                        style: TextStyle(
                          color: _muted,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        _rupiah(_weeklyRevenue),
                        style: const TextStyle(
                          color: _purple,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Pendapatan dihitung dari pesanan yang disetujui dan pembayarannya telah terverifikasi.',
                    style: TextStyle(
                      color: _muted.withValues(alpha: .88),
                      fontSize: 8,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dailyBreakdown(_SalesDay day) {
    final isBest = _bestSalesDay != null &&
        day.amount > 0 &&
        day.amount == _bestSalesDay!.amount;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  _violet.withValues(alpha: .17),
                  _blue.withValues(alpha: .10),
                ],
              ),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.calendar_month_rounded,
              color: _purple,
              size: 16,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _dayLabel(day.date),
                  style: TextStyle(
                    color: _ink,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (isBest) ...[
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      const Icon(
                        Icons.workspace_premium_rounded,
                        color: Color(0xFFE5A52B),
                        size: 11,
                      ),
                      const SizedBox(width: 4),
                      const Text(
                        'Pendapatan tertinggi',
                        style: TextStyle(
                          color: _purple,
                          fontSize: 8,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          Text(
            _rupiah(day.amount),
            style: TextStyle(
              color: _ink,
              fontSize: 10,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusSummary(String label, int value, Color color) {
    final total = _bookings.isEmpty ? 1 : _bookings.length;
    final ratio = (value / total).clamp(0.0, 1.0).toDouble();

    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: _muted,
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '$value',
                style: TextStyle(
                  color: color,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Container(
              height: 7,
              color: color.withValues(alpha: .10),
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: ratio,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        color.withValues(alpha: .72),
                        color,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _highlightLine(IconData icon, String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 31,
            height: 31,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  _violet.withValues(alpha: .17),
                  _blue.withValues(alpha: .10),
                ],
              ),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: _purple, size: 16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: _muted,
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: TextStyle(
                    color: _ink,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: _muted,
                fontSize: 9,
                height: 1.4,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: _ink,
                fontSize: 9,
                height: 1.4,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _softDivider() {
    return Divider(
      height: 1,
      thickness: 1,
      color: _purple.withValues(alpha: .075),
    );
  }

  @override
  Widget build(BuildContext context) {
    final days = _lastSevenDays;
    final maxValue = days.fold<int>(
      0,
      (max, day) => day.amount > max ? day.amount : max,
    );

    return RefreshIndicator(
      color: _purple,
      backgroundColor: _dark ? const Color(0xFF1B2940) : Colors.white,
      onRefresh: _loadSales,
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: _dark
                    ? const [Color(0xFF0B1423), Color(0xFF101C2D), Color(0xFF111B2B)]
                    : const [Color(0xFFF4F0FF), Color(0xFFEEF4FF), Color(0xFFF9F6FF)],
                ),
              ),
            ),
          ),
          Positioned(
            top: -70,
            right: -65,
            child: _backgroundGlow(
              size: 220,
              color: const Color(0xFF9C7BFF),
            ),
          ),
          Positioned(
            top: 420,
            left: -105,
            child: _backgroundGlow(
              size: 230,
              color: const Color(0xFF73A5FF),
            ),
          ),
          ListView(
            key: const ValueKey('organizer-sales-insight'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(18, 20, 18, 34),
            children: [
              _heroHeader(),
              const SizedBox(height: 10),
              _exportPdfButton(),
              const SizedBox(height: 16),
              if (_loading)
                _buildLoading()
              else if (_error != null)
                _buildError()
              else ...[
                _sectionHeading(
                  'Ringkasan Penjualan',
                  'Gambaran singkat aktivitas pemesanan dan pendapatan.',
                  icon: Icons.space_dashboard_rounded,
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _metric(
                        title: 'Pendapatan disetujui',
                        value: _rupiah(_totalRevenue),
                        icon: Icons.account_balance_wallet_rounded,
                        colors: const [_violet, _purple],
                        footnote: 'Akumulasi transaksi valid',
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: _metric(
                        title: 'Transaksi berhasil',
                        value: '${_paidBookings.length}',
                        icon: Icons.receipt_long_rounded,
                        colors: const [_blue, Color(0xFF4264C8)],
                        footnote: 'Pembayaran terverifikasi',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 11),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _metric(
                        title: 'Pemesanan menunggu',
                        value: '$_pendingCount',
                        icon: Icons.hourglass_top_rounded,
                        colors: const [Color(0xFFF2B84B), Color(0xFFE18B35)],
                        footnote: 'Perlu ditinjau',
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: _metric(
                        title: 'Total pemesanan',
                        value: '${_bookings.length}',
                        icon: Icons.shopping_bag_rounded,
                        colors: const [Color(0xFF3DBBA4), Color(0xFF27947F)],
                        footnote: 'Seluruh status',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                _sectionHeading(
                  'Tren Pendapatan',
                  'Pantau perubahan nilai penjualan dari hari ke hari.',
                  icon: Icons.show_chart_rounded,
                ),
                _chartCard(days, maxValue),
                const SizedBox(height: 22),
                _sectionHeading(
                  'Ringkasan Performa',
                  'Perhitungan utama dari transaksi yang sudah valid.',
                  icon: Icons.query_stats_rounded,
                ),
                _glassCard(
                  child: Column(
                    children: [
                      _summaryLine(
                        'Total pendapatan 7 hari',
                        _rupiah(_weeklyRevenue),
                      ),
                      _softDivider(),
                      _summaryLine(
                        'Rata-rata pendapatan per hari',
                        _rupiah(_averageDailyRevenue),
                      ),
                      _softDivider(),
                      _summaryLine(
                        'Rata-rata per transaksi',
                        _paidBookings.isEmpty
                            ? 'Rp0'
                            : _rupiah(_totalRevenue ~/ _paidBookings.length),
                      ),
                      _softDivider(),
                      _summaryLine(
                        'Status yang dihitung sebagai penjualan',
                        'Disetujui + Terverifikasi',
                      ),
                      _softDivider(),
                      _summaryLine('Periode grafik', '7 hari terakhir'),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                _sectionHeading(
                  'Rincian Pendapatan Harian',
                  'Rincian nilai pendapatan untuk setiap tanggal.',
                  icon: Icons.calendar_view_week_rounded,
                ),
                _glassCard(
                  child: Column(
                    children: [
                      for (var i = _lastSevenDays.length - 1; i >= 0; i--) ...[
                        _dailyBreakdown(_lastSevenDays[i]),
                        if (i > 0) _softDivider(),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                _calendarSection(),
                const SizedBox(height: 22),
                _sectionHeading(
                  'Status Pemesanan',
                  'Komposisi pemesanan berdasarkan status saat ini.',
                  icon: Icons.donut_small_rounded,
                ),
                _glassCard(
                  child: Column(
                    children: [
                      _statusSummary(
                        'Menunggu persetujuan',
                        _pendingCount,
                        const Color(0xFFE7A333),
                      ),
                      _statusSummary(
                        'Disetujui',
                        _approvedCount,
                        const Color(0xFF26A477),
                      ),
                      _statusSummary(
                        'Ditolak',
                        _rejectedCount,
                        const Color(0xFFE05A70),
                      ),
                      _statusSummary(
                        'Dibatalkan',
                        _cancelledCount,
                        const Color(0xFF8792A8),
                      ),
                      _statusSummary(
                        'Pembayaran terverifikasi',
                        _paidBookings.length,
                        _violet,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                _sectionHeading(
                  'Insight Performa',
                  'Sorotan penting dari aktivitas penjualan.',
                  icon: Icons.auto_awesome_rounded,
                ),
                _glassCard(
                  child: Column(
                    children: [
                      _highlightLine(
                        Icons.emoji_events_rounded,
                        'Hari dengan pendapatan tertinggi',
                        _bestSalesDay == null || _bestSalesDay!.amount == 0
                            ? 'Belum ada penjualan'
                            : '${_dayLabel(_bestSalesDay!.date)} • ${_rupiah(_bestSalesDay!.amount)}',
                      ),
                      _softDivider(),
                      _highlightLine(
                        Icons.receipt_long_rounded,
                        'Transaksi yang menghasilkan pendapatan',
                        '${_paidBookings.length} transaksi',
                      ),
                      _softDivider(),
                      _highlightLine(
                        Icons.account_balance_wallet_rounded,
                        'Rata-rata nilai transaksi',
                        _paidBookings.isEmpty
                            ? 'Rp0'
                            : _rupiah(_totalRevenue ~/ _paidBookings.length),
                      ),
                      _softDivider(),
                      _highlightLine(
                        Icons.info_outline_rounded,
                        'Catatan perhitungan',
                        'Pesanan menunggu, ditolak, atau belum terverifikasi tidak masuk total pendapatan.',
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Center(
                child: Text(
                  'VOCA-TECHXPO  •  ORGANIZER INSIGHT',
                  style: TextStyle(
                    color: _muted.withValues(alpha: .72),
                    fontSize: 8,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SalesDay {
  const _SalesDay(this.date, this.amount);

  final DateTime date;
  final int amount;
}

class _SalesChartPainter extends CustomPainter {
  const _SalesChartPainter({
    required this.days,
    required this.maxValue,
    required this.dark,
  });

  final List<_SalesDay> days;
  final int maxValue;
  final bool dark;

  String _compactValue(int value) {
    if (value >= 1000000000) {
      return '${(value / 1000000000).toStringAsFixed(1)}M';
    }
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}jt';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(value >= 100000 ? 0 : 1)}k';
    }
    return value.toString();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (days.isEmpty || size.width <= 0 || size.height <= 0) return;

    const left = 8.0;
    const right = 8.0;
    const top = 31.0;
    const bottom = 31.0;
    final chartWidth = math.max(0.0, size.width - left - right);
    final chartHeight = math.max(0.0, size.height - top - bottom);
    if (chartWidth <= 0 || chartHeight <= 0) return;

    final gridPaint = Paint()
      ..color = (dark ? const Color(0xFF71829B) : const Color(0xFFB8B0D2)).withValues(alpha: dark ? .38 : .30)
      ..strokeWidth = 1;

    for (var i = 0; i < 4; i++) {
      final y = top + chartHeight * i / 3;
      canvas.drawLine(
        Offset(left, y),
        Offset(left + chartWidth, y),
        gridPaint,
      );
    }

    final baselinePaint = Paint()
      ..color = (dark ? const Color(0xFF9AABC2) : const Color(0xFF8D83AB)).withValues(alpha: dark ? .48 : .30)
      ..strokeWidth = 1.2;
    canvas.drawLine(
      Offset(left, top + chartHeight),
      Offset(left + chartWidth, top + chartHeight),
      baselinePaint,
    );

    final slotWidth = chartWidth / days.length;
    final effectiveMax = maxValue <= 0 ? 1 : maxValue;
    final barGradient = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color(0xFFAD91FF),
        Color(0xFF865FEA),
        Color(0xFF5B45C5),
        Color(0xFF4779DC),
      ],
      stops: [0.0, 0.38, 0.72, 1.0],
    );

    for (var i = 0; i < days.length; i++) {
      final day = days[i];
      final barWidth = math.min(44.0, slotWidth * .48).toDouble();
      final rawHeight = day.amount <= 0
          ? 3.0
          : (day.amount / effectiveMax) * (chartHeight - 24);
      final barHeight = rawHeight.clamp(3.0, chartHeight - 4).toDouble();
      final x = left + slotWidth * i + (slotWidth - barWidth) / 2;
      final y = top + chartHeight - barHeight;
      final barRect = Rect.fromLTWH(x, y, barWidth, barHeight);
      final roundedBar = RRect.fromRectAndRadius(
        barRect,
        const Radius.circular(9),
      );

      if (day.amount > 0) {
        final shadowPaint = Paint()
          ..color = const Color(0xFF644BC0).withValues(alpha: .18)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            barRect.shift(const Offset(0, 4)),
            const Radius.circular(9),
          ),
          shadowPaint,
        );
      }

      final barPaint = Paint()
        ..shader = (day.amount > 0
                ? barGradient
                : const LinearGradient(
                    colors: [Color(0x338B73D8), Color(0x225B85D5)],
                  ))
            .createShader(barRect);
      canvas.drawRRect(roundedBar, barPaint);

      if (day.amount > 0) {
        final shinePaint = Paint()
          ..color = Colors.white.withValues(alpha: .30)
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
          Offset(x + 7, y + 5),
          Offset(x + barWidth - 7, y + 5),
          shinePaint,
        );

        final valuePainter = TextPainter(
          text: TextSpan(
            text: _compactValue(day.amount),
            style: TextStyle(
              color: dark ? const Color(0xFFE6DDFF) : const Color(0xFF58458C),
              fontSize: 8,
              fontWeight: FontWeight.w900,
              letterSpacing: -.1,
            ),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 1,
        )..layout(maxWidth: slotWidth - 2);
        final valueX = left + slotWidth * i + (slotWidth - valuePainter.width) / 2;
        final valueY = math.max(2.0, y - valuePainter.height - 6);
        valuePainter.paint(canvas, Offset(valueX, valueY));
      }

      final datePainter = TextPainter(
        text: TextSpan(
          text: '${day.date.day}/${day.date.month}',
          style: TextStyle(
            color: dark ? const Color(0xFFC1CCDD) : const Color(0xFF817895),
            fontSize: 8,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      final dateX = left + slotWidth * i + (slotWidth - datePainter.width) / 2;
      datePainter.paint(
        canvas,
        Offset(dateX, size.height - datePainter.height - 4),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SalesChartPainter oldDelegate) {
    if (oldDelegate.maxValue != maxValue ||
        oldDelegate.dark != dark ||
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
