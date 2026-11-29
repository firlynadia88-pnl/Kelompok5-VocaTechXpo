import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/booking_service.dart';

class ClientOrdersScreen extends StatefulWidget {
  const ClientOrdersScreen({
    super.key,
    required this.isDarkMode,
    required this.onExploreEvents,
    required this.onPayAgain,
  });

  final bool isDarkMode;
  final VoidCallback onExploreEvents;
  final Future<void> Function(Map<String, dynamic> booking, Map<String, dynamic> event) onPayAgain;

  @override
  State<ClientOrdersScreen> createState() => _ClientOrdersScreenState();
}

class _ClientOrdersScreenState extends State<ClientOrdersScreen> {
  final BookingService _service = BookingService();
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  String? _error;
  String? _cancellingBookingId;
  RealtimeChannel? _channel;

  static const Color _purple = Color(0xFF7C3AED);
  static const Color _deepPurple = Color(0xFF4C1D95);

  @override
  void initState() {
    super.initState();
    _load();
    _channel = Supabase.instance.client
        .channel('client-my-bookings-live')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'event_bookings',
          callback: (_) => _load(),
        )
        .subscribe();
  }

  @override
  void dispose() {
    final channel = _channel;
    if (channel != null) Supabase.instance.client.removeChannel(channel);
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await _service.fetchMyBookings();
      if (mounted) setState(() => _rows = rows);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  int _toInt(dynamic value) {
    if (value is num) return value.round();
    return int.tryParse((value ?? '0').toString()) ?? 0;
  }

  String _money(dynamic raw) {
    final digits = _toInt(raw).toString();
    final output = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) output.write('.');
      output.write(digits[i]);
    }
    return 'Rp${output.toString()}';
  }

  Future<void> _cancelBooking(Map<String, dynamic> row) async {
    final id = (row['id'] ?? '').toString().trim();
    if (id.isEmpty || _cancellingBookingId != null) return;

    final eventRaw = row['booth_events'] ?? row['event'];
    final event = eventRaw is Map
        ? Map<String, dynamic>.from(eventRaw)
        : <String, dynamic>{};
    final eventName = (event['event_name'] ?? 'event ini').toString();
    final itemCode = (row['item_code'] ?? '-').toString();

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        final dialogDark = widget.isDarkMode;
        return AlertDialog(
          backgroundColor: dialogDark
              ? const Color(0xFF1B2638)
              : const Color(0xFFFBF9FF),
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(
              color: dialogDark
                  ? const Color(0xFF35465E)
                  : const Color(0xFFE7DDF7),
            ),
          ),
          title: Text(
            'Batalkan pesanan?',
            style: TextStyle(
              color: dialogDark ? Colors.white : _deepPurple,
              fontWeight: FontWeight.w900,
            ),
          ),
          content: Text(
            'Pesanan $itemCode untuk $eventName akan dibatalkan dan posisi '
            'dapat dipilih kembali oleh pengguna lain. Tindakan ini hanya '
            'tersedia sebelum pembayaran terverifikasi.',
            style: TextStyle(
              color: dialogDark
                  ? const Color(0xFFCBD5E1)
                  : const Color(0xFF655777),
              height: 1.45,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(
                'Jangan batalkan',
                style: TextStyle(
                  color: dialogDark
                      ? const Color(0xFFCBD5E1)
                      : _deepPurple,
                ),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Ya, batalkan'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() => _cancellingBookingId = id);
    try {
      await _service.cancelMyBooking(id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pesanan berhasil dibatalkan.'),
          backgroundColor: Color(0xFF15803D),
          behavior: SnackBarBehavior.floating,
        ),
      );
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal membatalkan pesanan: $error'),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _cancellingBookingId = null);
    }
  }

  void _goBack() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      widget.onExploreEvents();
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = widget.isDarkMode;
    final background = dark ? const Color(0xFF100B1D) : const Color(0xFFF7F5FC);
    final foreground = dark ? Colors.white : const Color(0xFF24143F);
    final muted = dark ? Colors.white60 : const Color(0xFF81758F);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xFF100B1D), Color(0xFF19102A), Color(0xFF100B1D)]
              : const [Color(0xFFFBFAFF), Color(0xFFF1EAFE), Color(0xFFF8F7FC)],
        ),
      ),
      child: Stack(
        children: [
          Positioned(top: -95, right: -75, child: _orb(230, const Color(0xFF8B5CF6))),
          Positioned(bottom: -100, left: -90, child: _orb(240, const Color(0xFF60A5FA))),
          RefreshIndicator(
            onRefresh: _load,
            color: _purple,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
              children: [
                Row(
                  children: [
                    _backButton(dark, onPressed: _goBack),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Pesanan Saya', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: foreground)),
                          const SizedBox(height: 3),
                          Text('Semua pesanan dan status pembayaranmu', style: TextStyle(fontSize: 11, color: muted)),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Muat ulang',
                      onPressed: _load,
                      icon: Icon(Icons.refresh_rounded, color: foreground),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                _summaryCard(_rows.length),
                const SizedBox(height: 17),
                if (_loading && _rows.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(38),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_error != null)
                  _messageCard('Pesanan belum dapat dimuat', _error!, dark, isError: true)
                else if (_rows.isEmpty)
                  _messageCard('Belum ada pesanan', 'Pesanan booth atau kursi yang kamu buat akan muncul di sini.', dark)
                else ...[
                  Row(
                    children: [
                      Text('Riwayat pemesanan', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: foreground)),
                      const Spacer(),
                      Text('${_rows.length} pesanan', style: TextStyle(fontSize: 11, color: muted)),
                    ],
                  ),
                  const SizedBox(height: 11),
                  for (final row in _rows) _bookingCard(row, dark, foreground, muted),
                ],
                const SizedBox(height: 8),
                SizedBox(
                  height: 49,
                  child: OutlinedButton.icon(
                    onPressed: widget.onExploreEvents,
                    icon: const Icon(Icons.explore_rounded),
                    label: const Text('Jelajahi Event'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _purple,
                      side: BorderSide(color: _purple.withOpacity(.65)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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

  Widget _backButton(bool dark, {required VoidCallback onPressed}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Material(
          color: dark ? Colors.white.withOpacity(.09) : Colors.white.withOpacity(.75),
          child: InkWell(
            onTap: onPressed,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _purple.withOpacity(.22)),
              ),
              child: Icon(Icons.arrow_back_rounded, color: dark ? Colors.white : _deepPurple),
            ),
          ),
        ),
      ),
    );
  }

  Widget _summaryCard(int count) {
    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF8B5CF6), Color(0xFF5B21B6), Color(0xFF43158C)],
        ),
        borderRadius: BorderRadius.circular(23),
        boxShadow: const [
          BoxShadow(color: Color(0x338B5CF6), blurRadius: 22, offset: Offset(0, 10)),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: Colors.white.withOpacity(.17), borderRadius: BorderRadius.circular(15)),
            child: const Icon(Icons.receipt_long_rounded, color: Colors.white, size: 27),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Total pesanan', style: TextStyle(color: Colors.white70, fontSize: 12)),
                const SizedBox(height: 3),
                Text('$count pesanan tercatat', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
              ],
            ),
          ),
          const Icon(Icons.auto_awesome_rounded, color: Colors.white70, size: 25),
        ],
      ),
    );
  }

  Widget _bookingCard(Map<String, dynamic> row, bool dark, Color foreground, Color muted) {
    final eventRaw = row['booth_events'] ?? row['event'];
    final event = eventRaw is Map ? Map<String, dynamic>.from(eventRaw) : <String, dynamic>{};
    final name = (event['event_name'] ?? 'Event VOCA-TECHXPO').toString();
    final code = (row['item_code'] ?? '-').toString();
    final bookingStatus = (row['booking_status'] ?? 'pending').toString();
    final paymentStatus = (row['payment_status'] ?? 'pending').toString();
    final approved = bookingStatus == 'approved';
    final rejected = bookingStatus == 'rejected';
    final cancelled = bookingStatus == 'cancelled';
    final pending = bookingStatus == 'pending';
    final statusText = approved
        ? 'Disetujui Organizer'
        : rejected
            ? 'Ditolak'
            : cancelled
                ? 'Dibatalkan'
                : 'Menunggu persetujuan';
    final statusColor = approved
        ? const Color(0xFF16A34A)
        : rejected || cancelled
            ? const Color(0xFFEF4444)
            : const Color(0xFFF59E0B);
    final poster = (event['poster_url'] ?? '').toString();
    final paymentEvent = event.isEmpty ? <String, dynamic>{'event_name': name} : event;
    final amount = _toInt(row['amount']);
    const adminFee = 2500;
    final totalAmount = amount + adminFee;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 15, sigmaY: 15),
          child: Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: dark ? const Color(0xCC25183B) : const Color(0xEFFFFFFF),
              borderRadius: BorderRadius.circular(23),
              border: Border.all(color: _purple.withOpacity(.22)),
              boxShadow: [
                BoxShadow(color: _purple.withOpacity(.06), blurRadius: 18, offset: const Offset(0, 7)),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(15),
                      child: poster.isNotEmpty
                          ? Image.network(
                              poster,
                              width: 76,
                              height: 88,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => _posterFallback(),
                            )
                          : _posterFallback(),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: foreground)),
                          const SizedBox(height: 6),
                          Text('Posisi $code  ·  ${row['item_type'] == 'seat' ? 'Kursi' : 'Booth'}', style: TextStyle(fontSize: 11, color: muted)),
                          const SizedBox(height: 8),
                          Text(_money(totalAmount), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: _purple)),
                          const SizedBox(height: 3),
                          Text('Termasuk biaya admin Rp2.500', style: TextStyle(fontSize: 10, color: muted)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    _statusChip(
                      {'approved', 'paid', 'success'}.contains(paymentStatus.toLowerCase())
                          ? 'Pembayaran terverifikasi'
                          : {'rejected', 'failed'}.contains(paymentStatus.toLowerCase())
                              ? 'Pembayaran ditolak'
                              : paymentStatus.toLowerCase() == 'expired'
                                  ? 'Pembayaran kedaluwarsa'
                                  : 'Pembayaran menunggu',
                      {'approved', 'paid', 'success'}.contains(paymentStatus.toLowerCase())
                          ? const Color(0xFF16A34A)
                          : {'rejected', 'failed', 'expired'}.contains(paymentStatus.toLowerCase())
                              ? const Color(0xFFEF4444)
                              : const Color(0xFFF59E0B),
                    ),
                    _statusChip(statusText, statusColor),
                  ],
                ),
                if ((row['rejection_reason'] ?? '').toString().trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text('Catatan Organizer: ${row['rejection_reason']}', style: const TextStyle(color: Color(0xFFEF4444), fontSize: 11, height: 1.4)),
                ],
                const SizedBox(height: 13),
                if (pending && paymentStatus == 'pending') ...[
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton.icon(
                      onPressed: () => widget.onPayAgain(
                        Map<String, dynamic>.from(row),
                        paymentEvent,
                      ),
                      icon: const Icon(
                        Icons.account_balance_wallet_rounded,
                        size: 19,
                      ),
                      label: const Text(
                        'Lihat Pembayaran DANA',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _purple,
                        foregroundColor: Colors.white,
                        elevation: 3,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 9),
                  SizedBox(
                    width: double.infinity,
                    height: 43,
                    child: OutlinedButton.icon(
                      onPressed: _cancellingBookingId == row['id'].toString()
                          ? null
                          : () => _cancelBooking(row),
                      icon: _cancellingBookingId == row['id'].toString()
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.cancel_outlined, size: 18),
                      label: Text(
                        _cancellingBookingId == row['id'].toString()
                            ? 'Membatalkan...'
                            : 'Batalkan Pesanan',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: dark
                            ? const Color(0xFFFCA5A5)
                            : const Color(0xFFDC2626),
                        side: BorderSide(
                          color: dark
                              ? const Color(0xFF85404A)
                              : const Color(0xFFF0B8BE),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                    ),
                  ),
                ] else
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(.09),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: statusColor.withOpacity(.2)),
                    ),
                    child: Row(
                      children: [
                        Icon(approved ? Icons.verified_rounded : rejected ? Icons.info_outline_rounded : cancelled ? Icons.cancel_rounded : Icons.hourglass_top_rounded, color: statusColor, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            approved ? 'Posisi sudah dikonfirmasi Organizer.' : rejected ? 'Silakan periksa catatan penolakan.' : cancelled ? 'Pesanan ini sudah dibatalkan.' : 'Pesanan sedang diproses.',
                            style: TextStyle(fontSize: 11, color: foreground, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _posterFallback() {
    return Container(
      width: 76,
      height: 88,
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [Color(0xFFEDE9FE), Color(0xFFDDD6FE)]),
      ),
      child: const Icon(Icons.event_rounded, color: _purple, size: 30),
    );
  }

  Widget _statusChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withOpacity(.10),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: color.withOpacity(.35)),
      ),
      child: Text(label, style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.w800)),
    );
  }

  Widget _messageCard(String title, String message, bool dark, {bool isError = false}) {
    final foreground = dark ? Colors.white : const Color(0xFF34234D);
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: dark ? const Color(0xCC25183B) : const Color(0xEFFFFFFF),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: (isError ? Colors.redAccent : _purple).withOpacity(.25)),
          ),
          child: Column(
            children: [
              Icon(isError ? Icons.error_outline_rounded : Icons.event_available_rounded, size: 38, color: isError ? Colors.redAccent : _purple),
              const SizedBox(height: 10),
              Text(title, style: TextStyle(fontWeight: FontWeight.w900, color: foreground)),
              const SizedBox(height: 5),
              Text(message, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, height: 1.45, color: dark ? Colors.white60 : Colors.black54)),
              if (isError) TextButton(onPressed: _load, child: const Text('Coba lagi')),
            ],
          ),
        ),
      ),
    );
  }

  Widget _orb(double size, Color color) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: color.withOpacity(.10),
          boxShadow: [BoxShadow(color: color.withOpacity(.19), blurRadius: 55, spreadRadius: 17)],
        ),
      ),
    );
  }
}
