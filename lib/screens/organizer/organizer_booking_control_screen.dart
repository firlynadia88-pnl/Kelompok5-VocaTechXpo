import 'dart:ui';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart' as pdf;
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/booking_service.dart';
import '../../utils/pdf_download_stub.dart'
    if (dart.library.html) '../../utils/pdf_download_web.dart'
    as pdf_download;

class OrganizerBookingControlScreen extends StatefulWidget {
  const OrganizerBookingControlScreen({
    super.key,
    this.initialTab = 0,
    this.onBack,
  });

  /// 0 = Control Center, 1 = Pemesanan, 2 = Transaksi.
  final int initialTab;

  /// Callback untuk kembali ke dashboard organizer.
  final VoidCallback? onBack;

  @override
  State<OrganizerBookingControlScreen> createState() =>
      _OrganizerBookingControlScreenState();
}

class _OrganizerBookingControlScreenState
    extends State<OrganizerBookingControlScreen>
    with SingleTickerProviderStateMixin {
  static const Color _purple = Color(0xFF581C87);
  static const Color _violet = Color(0xFF7C3AED);
  static const Color _deepPurple = Color(0xFF35105F);
  static const int _adminFee = 2500;

  bool get _dark => Theme.of(context).brightness == Brightness.dark;
  Color get _pageColor =>
      _dark ? const Color(0xFF0B1220) : const Color(0xFFF4EEFC);
  Color get _cardColor =>
      _dark ? const Color(0xFF172235) : Colors.white.withValues(alpha: .72);
  Color get _textColor => _dark ? const Color(0xFFF1F5F9) : _deepPurple;
  Color get _mutedColor =>
      _dark ? const Color(0xFFB7C3D5) : const Color(0xFF514263);
  Color get _borderColor =>
      _dark ? const Color(0xFF34445A) : const Color(0xFFE5DDF2);

  final BookingService _service = BookingService();
  late final TabController _tabs;

  bool _loading = true;
  bool _busyAction = false;
  List<Map<String, dynamic>> _rows = [];
  List<Map<String, dynamic>> _eventMeta = [];
  String _filter = 'all';
  RealtimeChannel? _bookingChannel;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 2).toInt(),
    );
    _tabs.addListener(_handleTabChange);
    _load();
    _bookingChannel = Supabase.instance.client
        .channel('organizer-bookings-control-live')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'event_bookings',
          callback: (_) => _load(showLoader: false),
        )
        .subscribe();
  }

  void _handleTabChange() {
    if (!_tabs.indexIsChanging && mounted) {
      setState(() {});
      _load();
    }
  }

  @override
  void dispose() {
    _tabs.removeListener(_handleTabChange);
    _tabs.dispose();
    final channel = _bookingChannel;
    if (channel != null) {
      Supabase.instance.client.removeChannel(channel);
    }
    super.dispose();
  }

  Future<void> _load({bool showLoader = true}) async {
    if (!mounted) return;
    if (showLoader) setState(() => _loading = true);
    try {
      final user = Supabase.instance.client.auth.currentUser;
      final data = await _service.fetchOrganizerBookings(
        status: _tabs.index == 0 ? _filter : 'all',
      );

      List<Map<String, dynamic>> eventData = [];
      if (user != null) {
        try {
          final result = await Supabase.instance.client
              .from('booth_events')
              .select('*')
              .eq('owner_id', user.id)
              .order('created_at', ascending: false);
          eventData = (result as List)
              .map((item) => Map<String, dynamic>.from(item as Map))
              .toList();
        } catch (_) {
          // Laporan tetap dapat menampilkan data event yang ikut pada booking.
        }
      }

      if (mounted) {
        setState(() {
          _rows = data;
          _eventMeta = eventData;
        });
      }
    } catch (e) {
      if (mounted) _showMessage('Gagal memuat data: $e', error: true);
    } finally {
      if (mounted && showLoader) setState(() => _loading = false);
      if (mounted && !showLoader) setState(() {});
    }
  }

  void _showMessage(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? Colors.red.shade700 : _purple,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _approve(Map<String, dynamic> row) async {
    final code = (row['item_code'] ?? '-').toString();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => _GlassDialog(
        title: 'Setujui pemesanan?',
        message:
            'Pastikan pembayaran dan posisi $code sudah diperiksa. Setelah disetujui, posisi akan dikunci dan ditampilkan hitam pada denah client.',
        confirmText: 'Ya, setujui',
        confirmColor: const Color(0xFF16A34A),
        onCancel: () => Navigator.pop(dialogContext, false),
        onConfirm: () => Navigator.pop(dialogContext, true),
      ),
    );
    if (confirmed != true || _busyAction) return;

    setState(() => _busyAction = true);
    try {
      await _service.approveBooking(row['id'].toString());
      _showMessage('Pemesanan posisi $code berhasil disetujui.');
      await _load(showLoader: false);
    } catch (e) {
      _showMessage('Gagal menyetujui pemesanan: $e', error: true);
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  Future<void> _reject(Map<String, dynamic> row) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Tolak pemesanan',
          style: TextStyle(fontWeight: FontWeight.w900, color: _deepPurple),
        ),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: InputDecoration(
            hintText: 'Tuliskan alasan penolakan...',
            filled: true,
            fillColor: _dark ? const Color(0xFF26364D) : Colors.white,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Kembali'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Tolak pesanan'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (reason == null) return;
    if (reason.trim().isEmpty) {
      _showMessage('Alasan penolakan harus diisi.', error: true);
      return;
    }
    if (_busyAction) return;

    setState(() => _busyAction = true);
    try {
      await _service.rejectBooking(row['id'].toString(), reason: reason);
      _showMessage(
        'Pemesanan ditolak. Posisi dapat dipilih kembali oleh client.',
      );
      await _load(showLoader: false);
    } catch (e) {
      _showMessage('Gagal menolak pemesanan: $e', error: true);
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  int _toInt(dynamic value) {
    if (value is num) return value.round();
    return int.tryParse((value ?? '0').toString()) ?? 0;
  }

  String _money(dynamic value) {
    final digits = _toInt(value).toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('.');
      buffer.write(digits[i]);
    }
    return 'Rp${buffer.toString()}';
  }

  String _dateLabel(dynamic raw) {
    final parsed = DateTime.tryParse((raw ?? '').toString());
    if (parsed == null) return '-';
    final local = parsed.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year}  ${two(local.hour)}:${two(local.minute)}';
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'approved':
        return 'Disetujui';
      case 'rejected':
        return 'Ditolak';
      case 'cancelled':
        return 'Dibatalkan';
      default:
        return 'Menunggu';
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'approved':
        return const Color(0xFF16A34A);
      case 'rejected':
      case 'cancelled':
        return const Color(0xFFDC2626);
      default:
        return const Color(0xFFF59E0B);
    }
  }

  String _eventName(Map<String, dynamic> event) {
    return (event['event_name'] ?? event['name'] ?? 'Event tanpa nama')
        .toString();
  }

  String _eventLocation(Map<String, dynamic> event) {
    final value = (event['location'] ?? event['venue'] ?? '').toString().trim();
    return value.isEmpty ? 'Lokasi belum dicantumkan' : value;
  }

  int? _eventBoothCapacity(Map<String, dynamic> event) {
    const keys = [
      'total_booths',
      'booth_capacity',
      'tenant_capacity',
      'total_tenants',
      'jumlah_booth',
      'jumlah_tenant',
      'booth_count',
    ];
    for (final key in keys) {
      final value = event[key];
      if (value is num && value >= 0) return value.toInt();
      final parsed = int.tryParse((value ?? '').toString());
      if (parsed != null && parsed >= 0) return parsed;
    }
    return null;
  }

  List<Map<String, dynamic>> get _reportEvents {
    final byId = <String, Map<String, dynamic>>{};
    for (final event in _eventMeta) {
      final id = (event['id'] ?? '').toString();
      if (id.isNotEmpty) byId[id] = Map<String, dynamic>.from(event);
    }
    for (final row in _rows) {
      final id = (row['event_id'] ?? '').toString();
      if (id.isEmpty) continue;
      final nested = row['event'];
      if (!byId.containsKey(id) && nested is Map) {
        byId[id] = Map<String, dynamic>.from(nested);
        byId[id]!['id'] = id;
      }
    }
    return byId.values.toList()
      ..sort((a, b) => _eventName(a).compareTo(_eventName(b)));
  }

  List<Map<String, dynamic>> _bookingsForEvent(String eventId) {
    return _rows
        .where((row) => (row['event_id'] ?? '').toString() == eventId)
        .toList();
  }

  List<Map<String, dynamic>> _soldBoothsForEvent(String eventId) {
    final rows = _bookingsForEvent(eventId).where((row) {
      return row['item_type'] == 'booth' && row['booking_status'] == 'approved';
    }).toList();
    final unique = <String, Map<String, dynamic>>{};
    for (final row in rows) {
      unique[(row['item_code'] ?? '').toString()] = row;
    }
    return unique.values.toList();
  }

  int _pendingBoothsForEvent(String eventId) {
    final rows = _bookingsForEvent(eventId).where((row) {
      return row['item_type'] == 'booth' && row['booking_status'] == 'pending';
    });
    return rows
        .map((row) => (row['item_code'] ?? '').toString())
        .toSet()
        .length;
  }

  int get _totalSoldBooths => _reportEvents.fold<int>(
    0,
    (sum, event) =>
        sum + _soldBoothsForEvent((event['id'] ?? '').toString()).length,
  );

  Widget _reportOverview({required bool transaction}) {
    final events = _reportEvents;
    final sold = _totalSoldBooths;
    final pending = _rows
        .where(
          (row) =>
              row['item_type'] == 'booth' && row['booking_status'] == 'pending',
        )
        .length;

    return _glass(
      padding: const EdgeInsets.all(16),
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF7C3AED), Color(0xFF581C87)],
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.analytics_rounded, color: Colors.white),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Laporan Tenant per Event',
                      style: TextStyle(
                        color: _textColor,
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Rekap event, tenant terjual, posisi, dan kapasitas booth.',
                      style: TextStyle(
                        color: _deepPurple.withValues(alpha: .62),
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              if (transaction)
                FilledButton.icon(
                  onPressed: _loading || events.isEmpty
                      ? null
                      : _exportReportPdf,
                  style: FilledButton.styleFrom(
                    backgroundColor: _purple,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
                  label: const Text(
                    'PDF',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _reportMetric(
                'Event dibuat',
                events.length,
                Icons.event_available_rounded,
              ),
              const SizedBox(width: 8),
              _reportMetric('Tenant terjual', sold, Icons.storefront_rounded),
              const SizedBox(width: 8),
              _reportMetric('Menunggu', pending, Icons.hourglass_top_rounded),
            ],
          ),
          const SizedBox(height: 13),
          if (events.isEmpty)
            const Text(
              'Belum ada event yang dapat direkap.',
              style: TextStyle(color: Color(0xFF514263), fontSize: 11),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor: WidgetStateProperty.all(
                  _violet.withValues(alpha: .12),
                ),
                dataRowMinHeight: 54,
                dataRowMaxHeight: 76,
                columnSpacing: 18,
                horizontalMargin: 12,
                headingTextStyle: TextStyle(
                  color: _textColor,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                ),
                dataTextStyle: TextStyle(
                  color: _textColor,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
                columns: const [
                  DataColumn(label: Text('Event')),
                  DataColumn(label: Text('Kategori')),
                  DataColumn(label: Text('Tanggal')),
                  DataColumn(label: Text('Lokasi')),
                  DataColumn(label: Text('Terjual')),
                  DataColumn(label: Text('Menunggu')),
                  DataColumn(label: Text('Kapasitas')),
                  DataColumn(label: Text('Sisa')),
                  DataColumn(label: Text('Posisi terjual')),
                ],
                rows: events.map((event) {
                  final id = (event['id'] ?? '').toString();
                  final soldRows = _soldBoothsForEvent(id);
                  final pendingCount = _pendingBoothsForEvent(id);
                  final capacity = _eventBoothCapacity(event);
                  final remaining = capacity == null
                      ? '—'
                      : '${(capacity - soldRows.length - pendingCount).clamp(0, capacity)}';
                  final positions = soldRows
                      .map((row) => (row['item_code'] ?? '-').toString())
                      .join(', ');
                  return DataRow(
                    cells: [
                      DataCell(
                        SizedBox(
                          width: 145,
                          child: Text(
                            _eventName(event),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      DataCell(Text((event['category'] ?? 'Event').toString())),
                      DataCell(Text((event['event_date'] ?? '-').toString())),
                      DataCell(
                        SizedBox(
                          width: 210,
                          child: Text(
                            _eventLocation(event),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      DataCell(Text('${soldRows.length}')),
                      DataCell(Text('$pendingCount')),
                      DataCell(Text(capacity?.toString() ?? '—')),
                      DataCell(Text(remaining)),
                      DataCell(
                        SizedBox(
                          width: 120,
                          child: Text(
                            positions.isEmpty ? '—' : positions,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          if (!transaction) ...[
            const SizedBox(height: 9),
            Text(
              'Unduh laporan lengkap tersedia pada tab Transaksi.',
              style: TextStyle(
                color: _deepPurple.withValues(alpha: .62),
                fontSize: 10,
                fontStyle: FontStyle.italic,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _reportMetric(String label, int value, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              Colors.white.withValues(alpha: .66),
              const Color(0xFFEDE3FF).withValues(alpha: .42),
            ],
          ),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: Colors.white.withValues(alpha: .78)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: _violet, size: 16),
            const SizedBox(height: 5),
            Text(
              '$value',
              style: TextStyle(
                color: _textColor,
                fontSize: 18,
                fontWeight: FontWeight.w900,
              ),
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: _mutedColor, fontSize: 9),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportReportPdf() async {
    if (_reportEvents.isEmpty) {
      _showMessage(
        'Belum ada data event untuk dibuatkan laporan.',
        error: true,
      );
      return;
    }
    try {
      _showMessage('Menyiapkan laporan PDF...');
      final document = pw.Document();
      final generatedAt = DateTime.now();
      final reportEvents = _reportEvents;
      final tenantBookings = _rows.where((row) {
        return (row['item_type'] ?? 'booth').toString() == 'booth';
      }).toList();

      final approvedBookings = tenantBookings.where((row) {
        return row['booking_status'] == 'approved';
      }).toList();

      final summaryRows = reportEvents.map((event) {
        final id = (event['id'] ?? '').toString();
        final soldRows = _soldBoothsForEvent(id);
        final pendingCount = _pendingBoothsForEvent(id);
        final capacity = _eventBoothCapacity(event);
        final remaining = capacity == null
            ? 'Belum diatur'
            : '${(capacity - soldRows.length - pendingCount).clamp(0, capacity)}';
        final positions = soldRows
            .map((row) => (row['item_code'] ?? '-').toString())
            .join(', ');
        return [
          _eventName(event),
          '${event['category'] ?? 'Event'}\n${event['event_date'] ?? '-'}',
          _eventLocation(event),
          '${soldRows.length}',
          '$pendingCount',
          capacity?.toString() ?? 'Belum diatur',
          remaining,
          positions.isEmpty ? '-' : positions,
        ];
      }).toList();

      final detailRows = tenantBookings.map((row) {
        final event = _bookingEvent(row);
        final amount = _toInt(row['amount']);
        final buyer = _firstText(row, [
          'username',
          'client_name',
          'buyer_name',
          'full_name',
        ], fallback: 'Client');
        final buyerEmail = _firstText(row, [
          'email',
          'client_email',
          'buyer_email',
        ], fallback: '');
        final buyerPhone = _firstText(row, [
          'phone',
          'phone_number',
          'client_phone',
        ], fallback: '');
        final buyerLabel = [
          buyer,
          if (buyerEmail.isNotEmpty) buyerEmail,
          if (buyerPhone.isNotEmpty) buyerPhone,
        ].join('\n');
        final paymentReference = _firstText(row, [
          'payment_reference',
          'transaction_id',
          'reference_id',
        ], fallback: '');
        final paymentStatus = (row['payment_status'] ?? 'pending').toString();
        final paymentLabel = paymentStatus == 'approved'
            ? 'Terverifikasi'
            : paymentStatus == 'rejected'
            ? 'Ditolak'
            : 'Menunggu';
        return [
          _eventName(event),
          buyerLabel,
          (row['item_code'] ?? '-').toString(),
          _statusLabel((row['booking_status'] ?? 'pending').toString()),
          paymentLabel,
          _money(amount),
          _money(_adminFee),
          _money(amount + _adminFee),
          [
            _firstText(row, [
              'payment_method',
              'payment_channel',
              'payment_provider',
            ], fallback: 'DANA'),
            if (paymentReference.isNotEmpty) paymentReference,
          ].join('\n'),
          _dateLabel(row['approved_at'] ?? row['created_at']),
        ];
      }).toList();

      document.addPage(
        pw.MultiPage(
          pageFormat: pdf.PdfPageFormat.a4.landscape,
          margin: const pw.EdgeInsets.fromLTRB(28, 30, 28, 34),
          header: (context) => pw.Container(
            padding: const pw.EdgeInsets.only(bottom: 9),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(
                  color: pdf.PdfColors.deepPurple,
                  width: 1.2,
                ),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'VOCA-TECHXPO',
                  style: pw.TextStyle(
                    fontSize: 15,
                    fontWeight: pw.FontWeight.bold,
                    color: pdf.PdfColors.deepPurple,
                  ),
                ),
                pw.Text(
                  'LAPORAN TENANT & PEMESANAN',
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: pdf.PdfColors.grey,
                  ),
                ),
              ],
            ),
          ),
          footer: (context) => pw.Container(
            padding: const pw.EdgeInsets.only(top: 7),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                top: pw.BorderSide(color: pdf.PdfColors.grey300),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Dokumen rekapitulasi internal VOCA-TECHXPO',
                  style: const pw.TextStyle(
                    fontSize: 7,
                    color: pdf.PdfColors.grey,
                  ),
                ),
                pw.Text(
                  'Halaman ${context.pageNumber} dari ${context.pagesCount}',
                  style: const pw.TextStyle(
                    fontSize: 8,
                    color: pdf.PdfColors.grey,
                  ),
                ),
              ],
            ),
          ),
          build: (context) => [
            pw.SizedBox(height: 16),
            pw.Text(
              'Laporan Rekapitulasi Event dan Tenant',
              style: pw.TextStyle(fontSize: 19, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              'Dibuat: ${_dateLabel(generatedAt.toIso8601String())}',
              style: const pw.TextStyle(fontSize: 8, color: pdf.PdfColors.grey),
            ),
            pw.SizedBox(height: 13),
            pw.Row(
              children: [
                _pdfSummary('Jumlah event', '${reportEvents.length}'),
                _pdfSummary('Tenant disetujui', '${approvedBookings.length}'),
                _pdfSummary(
                  'Total pemesanan tenant',
                  '${tenantBookings.length}',
                ),
                _pdfSummary(
                  'Menunggu',
                  '${tenantBookings.where((row) => row['booking_status'] == 'pending').length}',
                ),
              ],
            ),
            pw.SizedBox(height: 17),
            pw.Text(
              'A. Ringkasan Event dan Ketersediaan Tenant',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 7),
            pw.TableHelper.fromTextArray(
              headers: [
                'Nama Event',
                'Kategori / Tanggal',
                'Lokasi Event',
                'Terjual',
                'Menunggu',
                'Kapasitas',
                'Sisa',
                'Posisi Terjual',
              ],
              data: summaryRows,
              headerStyle: pw.TextStyle(
                fontSize: 7,
                fontWeight: pw.FontWeight.bold,
                color: pdf.PdfColors.white,
              ),
              headerDecoration: const pw.BoxDecoration(
                color: pdf.PdfColors.deepPurple,
              ),
              cellStyle: const pw.TextStyle(fontSize: 6.5),
              cellAlignment: pw.Alignment.centerLeft,
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 5,
                vertical: 6,
              ),
              border: pw.TableBorder.all(
                color: pdf.PdfColors.grey300,
                width: .55,
              ),
              oddRowDecoration: const pw.BoxDecoration(
                color: pdf.PdfColors.grey100,
              ),
            ),
            pw.SizedBox(height: 16),
            pw.Text(
              'B. Detail Seluruh Pemesanan Tenant',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              'Daftar berikut mencakup status Menunggu, Disetujui, dan Ditolak. Tenant terjual hanya dihitung dari pesanan berstatus Disetujui.',
              style: const pw.TextStyle(
                fontSize: 7.5,
                color: pdf.PdfColors.grey,
              ),
            ),
            pw.SizedBox(height: 7),
            if (detailRows.isEmpty)
              pw.Text(
                'Belum ada pemesanan tenant.',
                style: const pw.TextStyle(fontSize: 9),
              )
            else
              pw.TableHelper.fromTextArray(
                headers: [
                  'Event',
                  'Username / Email Pembeli',
                  'Posisi',
                  'Status Pesanan',
                  'Status Pembayaran',
                  'Harga Posisi',
                  'Biaya Admin',
                  'Total',
                  'Metode',
                  'Tanggal',
                ],
                data: detailRows,
                headerStyle: pw.TextStyle(
                  fontSize: 6.5,
                  fontWeight: pw.FontWeight.bold,
                  color: pdf.PdfColors.white,
                ),
                headerDecoration: const pw.BoxDecoration(
                  color: pdf.PdfColors.deepPurple,
                ),
                cellStyle: const pw.TextStyle(fontSize: 6),
                cellAlignment: pw.Alignment.centerLeft,
                cellPadding: const pw.EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 5,
                ),
                border: pw.TableBorder.all(
                  color: pdf.PdfColors.grey300,
                  width: .5,
                ),
                oddRowDecoration: const pw.BoxDecoration(
                  color: pdf.PdfColors.grey100,
                ),
              ),
            pw.SizedBox(height: 12),
            pw.Container(
              padding: const pw.EdgeInsets.all(9),
              decoration: pw.BoxDecoration(
                color: pdf.PdfColors.grey100,
                border: pw.Border.all(color: pdf.PdfColors.grey300, width: .5),
                borderRadius: pw.BorderRadius.circular(5),
              ),
              child: pw.Text(
                'Catatan: Tenant terjual dihitung berdasarkan pemesanan booth berstatus Disetujui. Pemesanan Menunggu dan Ditolak tetap ditampilkan pada tabel detail, tetapi tidak dihitung sebagai tenant terjual. Sisa kapasitas dihitung dari kapasitas dikurangi tenant disetujui dan pemesanan yang masih menunggu.',
                style: const pw.TextStyle(
                  fontSize: 7.5,
                  color: pdf.PdfColors.grey,
                ),
              ),
            ),
          ],
        ),
      );

      final bytes = await document.save();
      final filename =
          'Laporan_Voca_TechXpo_${generatedAt.year}${generatedAt.month.toString().padLeft(2, '0')}${generatedAt.day.toString().padLeft(2, '0')}.pdf';

      if (kIsWeb) {
        await pdf_download.downloadPdfBytes(bytes, filename);
        if (mounted) {
          _showMessage(
            'Laporan PDF berhasil dibuat. Periksa folder Downloads.',
          );
        }
      } else {
        await Printing.sharePdf(bytes: bytes, filename: filename);
      }
    } catch (e) {
      _showMessage('Gagal membuat PDF: $e', error: true);
    }
  }

  pw.Widget _pdfSummary(String label, String value) {
    return pw.Expanded(
      child: pw.Container(
        margin: const pw.EdgeInsets.only(right: 7),
        padding: const pw.EdgeInsets.all(9),
        decoration: pw.BoxDecoration(
          color: pdf.PdfColors.deepPurple,
          borderRadius: pw.BorderRadius.circular(5),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              value,
              style: pw.TextStyle(
                color: pdf.PdfColors.white,
                fontSize: 15,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.Text(
              label,
              style: const pw.TextStyle(
                color: pdf.PdfColors.white,
                fontSize: 8,
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Map<String, dynamic>> get _visibleRows {
    if (_tabs.index == 2) {
      return _rows.where((row) => row['payment_status'] != null).toList();
    }
    return _rows;
  }

  Widget _glass({
    required Widget child,
    EdgeInsets padding = const EdgeInsets.all(16),
    double radius = 22,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: _dark
                  ? const [
                      Color(0xE61D2B40),
                      Color(0xE6172235),
                      Color(0xCC202F45),
                    ]
                  : [
                      Colors.white.withValues(alpha: .88),
                      const Color(0xFFEDE3FF).withValues(alpha: .62),
                      Colors.white.withValues(alpha: .58),
                    ],
            ),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: _dark
                  ? Colors.white.withValues(alpha: .12)
                  : Colors.white.withValues(alpha: .82),
              width: 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: _purple.withValues(alpha: .09),
                blurRadius: 22,
                offset: const Offset(0, 9),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _statCard(String title, int value, IconData icon, Color color) {
    final numberColor = _textColor;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Container(
          height: 88,
          decoration: BoxDecoration(
            color: _dark
                ? const Color(0xFF1B2A3F)
                : Colors.white.withValues(alpha: .92),
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: color.withValues(alpha: .22), width: 1),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF35105F).withValues(alpha: .055),
                blurRadius: 16,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(height: 3, color: color),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(11, 8, 10, 9),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Color(0xFF625273),
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: .05,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Text(
                                '$value',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: numberColor,
                                  fontSize: 25,
                                  height: 1,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -.7,
                                ),
                              ),
                            ),
                            const SizedBox(width: 7),
                            Container(
                              width: 31,
                              height: 31,
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: .11),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: color.withValues(alpha: .20),
                                ),
                              ),
                              child: Icon(icon, color: color, size: 17),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _statusBadge(String status) {
    final color = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .11),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: color.withValues(alpha: .3)),
      ),
      child: Text(
        _statusLabel(status),
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  Widget _infoChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: _violet.withValues(alpha: .075),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: _violet.withValues(alpha: .13)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: _purple, size: 14),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: _textColor,
            ),
          ),
        ],
      ),
    );
  }

  String _firstText(
    Map<String, dynamic> data,
    List<String> keys, {
    String fallback = '-',
  }) {
    for (final key in keys) {
      final value = data[key];
      if (value != null && value.toString().trim().isNotEmpty) {
        return value.toString().trim();
      }
    }
    return fallback;
  }

  Map<String, dynamic> _bookingEvent(Map<String, dynamic> row) {
    final nested = row['event'];
    if (nested is Map) return Map<String, dynamic>.from(nested);
    final eventId = (row['event_id'] ?? '').toString();
    for (final event in _eventMeta) {
      if ((event['id'] ?? '').toString() == eventId) {
        return event;
      }
    }
    return <String, dynamic>{};
  }

  Widget _detailTile(IconData icon, String label, String value) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _dark
              ? const [Color(0xFF26364D), Color(0xFF1D2B40)]
              : [
                  Colors.white.withValues(alpha: .88),
                  const Color(0xFFEDE3FF).withValues(alpha: .58),
                ],
        ),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: _borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: _violet),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: _mutedColor,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _textColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        children: [
          Icon(icon, color: _violet, size: 17),
          const SizedBox(width: 7),
          Text(
            title,
            style: TextStyle(
              color: _textColor,
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _bookingCard(Map<String, dynamic> row, {required bool transaction}) {
    final status = (row['booking_status'] ?? 'pending').toString();
    final paymentStatus = (row['payment_status'] ?? 'pending').toString();
    final event = _bookingEvent(row);
    final eventName = _firstText(event, [
      'event_name',
      'name',
    ], fallback: 'Event VOCA-TECHXPO');
    final itemCode = _firstText(row, ['item_code']);
    final itemType = row['item_type'] == 'seat' ? 'Kursi' : 'Booth';
    final amount = _toInt(row['amount']);
    final total = amount + _adminFee;
    final approved = status == 'approved';
    final rejected = status == 'rejected';
    final buyer = _firstText(row, [
      'username',
      'client_name',
      'buyer_name',
      'full_name',
    ], fallback: 'Client');
    final buyerEmail = _firstText(row, [
      'email',
      'client_email',
      'buyer_email',
    ]);
    final buyerPhone = _firstText(row, [
      'phone',
      'phone_number',
      'client_phone',
    ]);
    final eventCategory = _firstText(event, [
      'category',
      'event_category',
    ], fallback: 'Tidak dicantumkan');
    final eventDate = _firstText(event, [
      'event_date',
      'date',
    ], fallback: 'Belum ditentukan');
    final eventLocation = _eventLocation(event);
    final paymentMethod = _firstText(row, [
      'payment_method',
      'payment_channel',
      'payment_provider',
    ], fallback: 'DANA');
    final paymentReference = _firstText(row, [
      'payment_reference',
      'transaction_id',
      'reference_id',
    ]);
    final paymentLabel = paymentStatus == 'approved'
        ? 'Terverifikasi'
        : paymentStatus == 'rejected'
        ? 'Ditolak'
        : 'Menunggu verifikasi';
    final paymentColor = paymentStatus == 'approved'
        ? const Color(0xFF16A34A)
        : paymentStatus == 'rejected'
        ? const Color(0xFFDC2626)
        : const Color(0xFFD97706);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: _glass(
        padding: const EdgeInsets.all(16),
        radius: 24,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF9B6BFF), Color(0xFF581C87)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: _purple.withValues(alpha: .20),
                        blurRadius: 13,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Icon(
                    transaction
                        ? Icons.account_balance_wallet_rounded
                        : Icons.receipt_long_rounded,
                    color: Colors.white,
                    size: 23,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        eventName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: _textColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$buyer  •  $itemType $itemCode',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10,
                          color: Color(0xFF514263),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 7),
                _statusBadge(status),
              ],
            ),
            const SizedBox(height: 15),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                _infoChip(Icons.storefront_rounded, '$itemType $itemCode'),
                _infoChip(Icons.payments_rounded, _money(total)),
                _infoChip(Icons.account_balance_wallet_outlined, paymentMethod),
              ],
            ),
            const SizedBox(height: 17),
            _sectionLabel('Informasi pemesanan', Icons.event_note_rounded),
            LayoutBuilder(
              builder: (context, constraints) {
                final tileWidth = (constraints.maxWidth - 9) / 2;
                return Wrap(
                  spacing: 9,
                  runSpacing: 9,
                  children: [
                    SizedBox(
                      width: tileWidth,
                      child: _detailTile(
                        Icons.person_outline_rounded,
                        'Username pembeli',
                        buyer,
                      ),
                    ),
                    SizedBox(
                      width: tileWidth,
                      child: _detailTile(
                        Icons.confirmation_number_outlined,
                        'Nomor posisi',
                        '$itemType $itemCode',
                      ),
                    ),
                    SizedBox(
                      width: tileWidth,
                      child: _detailTile(
                        Icons.category_outlined,
                        'Kategori event',
                        eventCategory,
                      ),
                    ),
                    SizedBox(
                      width: tileWidth,
                      child: _detailTile(
                        Icons.calendar_month_outlined,
                        'Tanggal event',
                        eventDate,
                      ),
                    ),
                    SizedBox(
                      width: constraints.maxWidth,
                      child: _detailTile(
                        Icons.location_on_outlined,
                        'Lokasi event',
                        eventLocation,
                      ),
                    ),
                    if (buyerEmail != '-')
                      SizedBox(
                        width: tileWidth,
                        child: _detailTile(
                          Icons.email_outlined,
                          'Email pembeli',
                          buyerEmail,
                        ),
                      ),
                    if (buyerPhone != '-')
                      SizedBox(
                        width: tileWidth,
                        child: _detailTile(
                          Icons.phone_outlined,
                          'Nomor telepon',
                          buyerPhone,
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 17),
            _sectionLabel('Rincian pembayaran', Icons.receipt_long_rounded),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: _dark
                      ? const [Color(0xFF26364D), Color(0xFF1B2A3F)]
                      : [
                          Colors.white.withValues(alpha: .90),
                          const Color(0xFFEDE3FF).withValues(alpha: .62),
                        ],
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: _borderColor),
                boxShadow: [
                  BoxShadow(
                    color: _purple.withValues(alpha: .045),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Column(
                children: [
                  _detailLine('Harga posisi', _money(amount)),
                  const SizedBox(height: 8),
                  _detailLine('Biaya admin', _money(_adminFee)),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 9),
                    child: Divider(height: 1, color: Color(0xFFDCCCF3)),
                  ),
                  _detailLine('Total pembayaran', _money(total), strong: true),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Text(
                        'Status pembayaran',
                        style: TextStyle(
                          color: Color(0xFF514263),
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: paymentColor.withValues(alpha: .10),
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: paymentColor.withValues(alpha: .28),
                          ),
                        ),
                        child: Text(
                          paymentLabel,
                          style: TextStyle(
                            color: paymentColor,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (paymentReference != '-') ...[
                    const SizedBox(height: 10),
                    _detailLine('ID / Referensi pembayaran', paymentReference),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 13),
            _sectionLabel('Riwayat aktivitas', Icons.history_rounded),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _dark
                    ? const Color(0xFF202F45)
                    : Colors.white.withValues(alpha: .58),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _borderColor),
              ),
              child: Column(
                children: [
                  _detailLine('Dibuat', _dateLabel(row['created_at'])),
                  if (row['paid_at'] != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 7),
                      child: _detailLine('Dibayar', _dateLabel(row['paid_at'])),
                    ),
                  if (row['approved_at'] != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 7),
                      child: _detailLine(
                        'Disetujui',
                        _dateLabel(row['approved_at']),
                      ),
                    ),
                  if (row['updated_at'] != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 7),
                      child: _detailLine(
                        'Terakhir diperbarui',
                        _dateLabel(row['updated_at']),
                      ),
                    ),
                ],
              ),
            ),
            if ((row['payment_note'] ?? '').toString().trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _dark
                      ? const Color(0xFF2A3150)
                      : const Color(0xFFEDE9FE).withValues(alpha: .70),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: _violet.withValues(alpha: .12)),
                ),
                child: Text(
                  'Catatan client: ${row['payment_note']}',
                  style: TextStyle(
                    fontSize: 11,
                    color: _textColor,
                    height: 1.45,
                  ),
                ),
              ),
            ],
            if (rejected &&
                (row['rejection_reason'] ?? '')
                    .toString()
                    .trim()
                    .isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _dark
                      ? const Color(0xFF3B2632)
                      : const Color(0xFFFEE2E2).withValues(alpha: .75),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: Colors.red.withValues(alpha: .16)),
                ),
                child: Text(
                  'Alasan penolakan: ${row['rejection_reason']}',
                  style: TextStyle(
                    fontSize: 11,
                    color: _dark
                        ? const Color(0xFFFCA5A5)
                        : const Color(0xFFB91C1C),
                    height: 1.4,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
            if (!transaction && status == 'pending') ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busyAction ? null : () => _reject(row),
                      icon: const Icon(Icons.close_rounded, size: 17),
                      label: const Text('Tolak'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red.shade700,
                        backgroundColor: Colors.white.withValues(alpha: .28),
                        side: BorderSide(
                          color: Colors.red.shade300.withValues(alpha: .75),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF7C3AED), Color(0xFF581C87)],
                        ),
                        borderRadius: BorderRadius.circular(15),
                        boxShadow: [
                          BoxShadow(
                            color: _purple.withValues(alpha: .20),
                            blurRadius: 12,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: FilledButton.icon(
                        onPressed: _busyAction ? null : () => _approve(row),
                        icon: const Icon(Icons.verified_rounded, size: 17),
                        label: const Text('Approve'),
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          foregroundColor: Colors.white,
                          shadowColor: Colors.transparent,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (approved) ...[
              const SizedBox(height: 13),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: _dark
                        ? const [Color(0xFF26364D), Color(0xFF202F45)]
                        : [
                            Colors.white.withValues(alpha: .82),
                            const Color(0xFFE9D5FF).withValues(alpha: .62),
                          ],
                  ),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: _borderColor),
                ),
                child: Row(
                  children: [
                    Icon(Icons.lock_rounded, color: _textColor, size: 17),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Posisi telah dikunci dan menjadi hitam pada denah client.',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: _dark ? const Color(0xFFF1F5F9) : _deepPurple,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (transaction && approved) ...[
              const SizedBox(height: 10),
              const Row(
                children: [
                  Icon(
                    Icons.check_circle_rounded,
                    color: Color(0xFF16A34A),
                    size: 16,
                  ),
                  SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Transaksi telah disetujui Organizer.',
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(0xFF15803D),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _detailLine(String label, String value, {bool strong = false}) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: strong ? 12 : 11,
              color: _mutedColor,
              fontWeight: strong ? FontWeight.w900 : FontWeight.w600,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: strong ? 14 : 11,
            color: _textColor,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }

  Widget _emptyState() {
    final isTransaction = _tabs.index == 2;
    return _glass(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 30),
      child: Column(
        children: [
          Icon(
            isTransaction
                ? Icons.account_balance_wallet_outlined
                : Icons.inbox_rounded,
            size: 43,
            color: _violet,
          ),
          const SizedBox(height: 10),
          Text(
            isTransaction ? 'Belum ada transaksi' : 'Belum ada pemesanan',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: _textColor,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            isTransaction
                ? 'Data transaksi client akan muncul di sini setelah pesanan dibuat.'
                : 'Pesanan booth atau kursi dari client akan tampil di halaman ini.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, height: 1.5, color: _mutedColor),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pending = _rows
        .where((row) => row['booking_status'] == 'pending')
        .length;
    final approved = _rows
        .where((row) => row['booking_status'] == 'approved')
        .length;
    final total = _rows.length;
    final visible = _visibleRows;

    return Scaffold(
      backgroundColor: _pageColor,
      body: Stack(
        children: [
          const Positioned(
            top: -100,
            right: -80,
            child: _BackgroundOrb(size: 260, color: Color(0xFFB794F4)),
          ),
          const Positioned(
            bottom: -110,
            left: -90,
            child: _BackgroundOrb(size: 260, color: Color(0xFF93C5FD)),
          ),
          SafeArea(
            child: RefreshIndicator(
              color: _purple,
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 30),
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Material(
                        color: _cardColor,
                        shape: const CircleBorder(),
                        child: IconButton(
                          tooltip: 'Kembali ke Dashboard',
                          onPressed: () {
                            if (widget.onBack != null) {
                              widget.onBack!();
                            } else if (Navigator.of(context).canPop()) {
                              Navigator.of(context).pop();
                            } else {
                              _showMessage(
                                'Halaman dashboard tidak tersedia.',
                                error: true,
                              );
                            }
                          },
                          icon: Icon(
                            Icons.arrow_back_rounded,
                            color: _textColor,
                            size: 22,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Booking Management',
                              style: TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w900,
                                color: _textColor,
                                letterSpacing: -.35,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _tabs.index == 2
                                  ? 'Pantau riwayat transaksi dan status pembayaran.'
                                  : _tabs.index == 1
                                  ? 'Periksa pesanan dan setujui posisi tenant.'
                                  : 'Ringkasan seluruh pemesanan event kamu.',
                              style: TextStyle(
                                fontSize: 11,
                                color: _mutedColor,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Material(
                        color: _cardColor,
                        borderRadius: BorderRadius.circular(14),
                        child: IconButton(
                          onPressed: _load,
                          tooltip: 'Muat ulang',
                          icon: Icon(
                            Icons.refresh_rounded,
                            color: _dark ? const Color(0xFFC4B5FD) : _purple,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      _statCard(
                        'Total pesanan',
                        total,
                        Icons.receipt_long_rounded,
                        _purple,
                      ),
                      const SizedBox(width: 9),
                      _statCard(
                        'Menunggu',
                        pending,
                        Icons.hourglass_top_rounded,
                        const Color(0xFFD97706),
                      ),
                      const SizedBox(width: 9),
                      _statCard(
                        'Disetujui',
                        approved,
                        Icons.verified_rounded,
                        const Color(0xFF16A34A),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _glass(
                    padding: const EdgeInsets.all(5),
                    radius: 18,
                    child: TabBar(
                      controller: _tabs,
                      dividerColor: Colors.transparent,
                      indicatorSize: TabBarIndicatorSize.tab,
                      indicatorPadding: const EdgeInsets.all(4),
                      overlayColor: WidgetStateProperty.all(Colors.transparent),
                      splashFactory: NoSplash.splashFactory,
                      labelPadding: EdgeInsets.zero,
                      indicator: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            const Color(0xFF8B5CF6).withValues(alpha: .30),
                            const Color(0xFF581C87).withValues(alpha: .22),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: .72),
                          width: 1,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: _purple.withValues(alpha: .10),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      labelColor: _dark ? const Color(0xFFF5F3FF) : _deepPurple,
                      unselectedLabelColor: _dark
                          ? const Color(0xFFB7C3D5)
                          : _deepPurple.withValues(alpha: .86),
                      labelStyle: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                      ),
                      unselectedLabelStyle: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                      tabs: const [
                        Tab(
                          icon: Icon(Icons.dashboard_rounded, size: 16),
                          text: 'Control',
                        ),
                        Tab(
                          icon: Icon(Icons.receipt_long_rounded, size: 16),
                          text: 'Pemesanan',
                        ),
                        Tab(
                          icon: Icon(
                            Icons.account_balance_wallet_rounded,
                            size: 16,
                          ),
                          text: 'Transaksi',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 15),
                  if (_tabs.index == 1 || _tabs.index == 2) ...[
                    _reportOverview(transaction: _tabs.index == 2),
                    const SizedBox(height: 15),
                  ],
                  if (_tabs.index == 0)
                    _glass(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 5,
                      ),
                      radius: 15,
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _filter,
                          isExpanded: true,
                          icon: Icon(
                            Icons.filter_list_rounded,
                            color: _dark ? const Color(0xFFC4B5FD) : _purple,
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 'all',
                              child: Text('Semua status'),
                            ),
                            DropdownMenuItem(
                              value: 'pending',
                              child: Text('Menunggu persetujuan'),
                            ),
                            DropdownMenuItem(
                              value: 'approved',
                              child: Text('Disetujui'),
                            ),
                            DropdownMenuItem(
                              value: 'rejected',
                              child: Text('Ditolak'),
                            ),
                          ],
                          onChanged: (value) {
                            if (value == null) return;
                            setState(() => _filter = value);
                            _load();
                          },
                        ),
                      ),
                    ),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.all(38),
                      child: Center(
                        child: CircularProgressIndicator(color: _purple),
                      ),
                    )
                  else if (visible.isEmpty)
                    _emptyState()
                  else ...[
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _tabs.index == 2
                                ? 'Riwayat transaksi'
                                : _tabs.index == 1
                                ? 'Daftar pemesanan'
                                : 'Daftar terbaru',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                              color: _textColor,
                            ),
                          ),
                        ),
                        Text(
                          '${visible.length} data',
                          style: TextStyle(
                            fontSize: 10,
                            color: _mutedColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 11),
                    for (final row in visible)
                      _bookingCard(row, transaction: _tabs.index == 2),
                  ],
                  const SizedBox(height: 5),
                  Center(
                    child: Text(
                      'VOCA-TECHXPO  •  Organizer Panel',
                      style: TextStyle(
                        fontSize: 9,
                        color: _mutedColor,
                        letterSpacing: .5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_busyAction)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: .12),
                child: const Center(
                  child: CircularProgressIndicator(color: _purple),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _BackgroundOrb extends StatelessWidget {
  const _BackgroundOrb({required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withValues(alpha: .13),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: .25),
              blurRadius: 55,
              spreadRadius: 18,
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassDialog extends StatelessWidget {
  const _GlassDialog({
    required this.title,
    required this.message,
    required this.confirmText,
    required this.confirmColor,
    required this.onCancel,
    required this.onConfirm,
  });

  final String title;
  final String message;
  final String confirmText;
  final Color confirmColor;
  final VoidCallback onCancel;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = dark ? const Color(0xFFF1F5F9) : const Color(0xFF35105F);
    final bodyColor = dark ? const Color(0xFFB7C3D5) : const Color(0xFF675477);
    return AlertDialog(
      backgroundColor: dark ? const Color(0xFF172235) : const Color(0xFFF9F5FF),
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        side: BorderSide(
          color: dark ? const Color(0xFF34445A) : const Color(0xFFE5DDF2),
        ),
        borderRadius: BorderRadius.circular(25),
      ),
      title: Text(
        title,
        style: TextStyle(fontWeight: FontWeight.w900, color: titleColor),
      ),
      content: Text(message, style: TextStyle(height: 1.45, color: bodyColor)),
      actions: [
        TextButton(onPressed: onCancel, child: const Text('Periksa lagi')),
        FilledButton(
          onPressed: onConfirm,
          style: FilledButton.styleFrom(
            backgroundColor: confirmColor,
            foregroundColor: Colors.white,
          ),
          child: Text(confirmText),
        ),
      ],
    );
  }
}
