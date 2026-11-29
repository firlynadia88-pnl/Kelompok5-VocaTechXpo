import 'dart:ui';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../services/dana_payment_service.dart';
import '../../widgets/voca_shield_logo.dart';

class BookingPaymentScreen extends StatefulWidget {
  const BookingPaymentScreen({
    super.key,
    required this.booking,
    required this.event,
    required this.isDarkMode,
    required this.onViewOrders,
  });

  final Map<String, dynamic> booking;
  final Map<String, dynamic> event;
  final bool isDarkMode;
  final VoidCallback onViewOrders;

  @override
  State<BookingPaymentScreen> createState() => _BookingPaymentScreenState();
}

class _BookingPaymentScreenState extends State<BookingPaymentScreen> {
  static const Color _purple = Color(0xFF7C3AED);
  static const Color _deepPurple = Color(0xFF4C1D95);
  static const int _adminFee = 2500;

  final DanaPaymentService _paymentService = DanaPaymentService();
  bool _processing = false;
  bool _modeLoading = true;
  String _paymentMode = 'mock';
  Uri? _checkoutUri;
  String? _partnerReferenceNo;

  bool get _isDark => widget.isDarkMode;
  bool get _isMock => _paymentMode == 'mock';

  @override
  void initState() {
    super.initState();
    _loadPaymentMode();
  }

  Future<void> _loadPaymentMode() async {
    try {
      final mode = await _paymentService.getPaymentMode();
      if (!mounted) return;
      setState(() => _paymentMode = mode);
    } catch (_) {
      // Mode akan dikoreksi lagi dari respons createCheckout saat tombol ditekan.
    } finally {
      if (mounted) setState(() => _modeLoading = false);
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

  @override
  void dispose() {
    _paymentService.dispose();
    super.dispose();
  }

  bool get _alreadyPaid {
    final status = (widget.booking['payment_status'] ?? '').toString().toLowerCase();
    return status == 'approved' || status == 'paid' || status == 'success';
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

  Future<void> _preparePayment() async {
    if (_processing || _alreadyPaid) return;
    if (_checkoutUri != null) {
      await _openCheckout();
      return;
    }

    final bookingId = (widget.booking['id'] ?? '').toString().trim();
    if (bookingId.isEmpty) {
      _showMessage('ID pesanan tidak ditemukan. Buka kembali dari halaman Pesanan Saya.', error: true);
      return;
    }

    setState(() => _processing = true);
    try {
      final result = await _paymentService.createCheckout(
        bookingId: bookingId,
        platform: kIsWeb ? 'WEB' : 'APP',
      );
      if (!mounted) return;
      setState(() {
        _checkoutUri = result.webRedirectUrl;
        _partnerReferenceNo = result.partnerReferenceNo;
        _paymentMode = result.mode;
      });

      if (kIsWeb) {
        _showMessage(
          result.isMock
              ? 'Checkout simulasi siap. Tekan tombol Buka Checkout Simulasi untuk melanjutkan.'
              : 'Tautan DANA siap. Tekan tombol Buka DANA untuk melanjutkan.',
        );
      } else {
        await _openCheckout();
      }
    } catch (error) {
      _showMessage('Gagal menyiapkan pembayaran: $error', error: true);
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _openCheckout() async {
    final uri = _checkoutUri;
    if (uri == null) return;
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened) {
        final fallbackOpened = await launchUrl(uri, mode: LaunchMode.platformDefault);
        if (!fallbackOpened) {
          throw Exception('Browser tidak dapat membuka halaman checkout.');
        }
      }
    } catch (error) {
      _showMessage('Tidak dapat membuka halaman pembayaran: $error', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = _isDark;
    final foreground = dark ? Colors.white : const Color(0xFF24143F);
    final muted = dark ? Colors.white70 : const Color(0xFF746783);
    final background = dark ? const Color(0xFF100B1D) : const Color(0xFFF7F3FF);
    final subtotal = _toInt(widget.booking['amount']);
    final total = subtotal + _adminFee;
    final eventName = (widget.event['event_name'] ?? 'Event VOCA-TECHXPO').toString();
    final itemCode = (widget.booking['item_code'] ?? '-').toString();
    final bookingId = (widget.booking['id'] ?? '').toString();
    final shortCode = bookingId.isEmpty
        ? '-'
        : bookingId.substring(0, bookingId.length > 8 ? 8 : bookingId.length).toUpperCase();
    final buttonText = _alreadyPaid
        ? 'Pembayaran Diterima'
        : _processing
            ? 'Menyiapkan pembayaran...'
            : _checkoutUri != null
                ? (_isMock ? 'Buka Checkout Simulasi' : 'Buka DANA')
                : _isMock
                    ? 'Lanjutkan Pembayaran Simulasi'
                    : 'Lanjutkan ke DANA';
    final paymentTitle = _modeLoading
        ? 'Pembayaran VOCA-TechXpo'
        : (_isMock ? 'Pembayaran Simulasi' : 'Bayar dengan DANA');
    final methodLabel = _modeLoading
        ? 'Memuat metode...'
        : (_isMock ? 'Mock Payment (Simulasi)' : 'DANA');

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        elevation: 0,
        centerTitle: true,
        backgroundColor: background.withValues(alpha: .88),
        foregroundColor: foreground,
        leading: IconButton(
          tooltip: 'Kembali',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).pop();
            } else {
              widget.onViewOrders();
            }
          },
        ),
        title: const Text('Pembayaran', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: Stack(
        children: [
          Positioned(top: -90, right: -75, child: _orb(230, const Color(0xFF8B5CF6))),
          Positioned(bottom: -100, left: -90, child: _orb(250, const Color(0xFF38BDF8))),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
              children: [
                _glass(
                  dark: dark,
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    children: [
                      Container(
                        width: 66,
                        height: 66,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(colors: [Color(0xFF21A4FF), Color(0xFF0865D8)]),
                          boxShadow: [BoxShadow(color: Color(0x553B82F6), blurRadius: 24, spreadRadius: 2)],
                        ),
                        child: Icon(
                          _isMock ? Icons.science_rounded : Icons.account_balance_wallet_rounded,
                          color: Colors.white,
                          size: 32,
                        ),
                      ),
                      const SizedBox(height: 13),
                      Text(paymentTitle, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: foreground)),
                      const SizedBox(height: 5),
                      Text('Total pembayaran', style: TextStyle(fontSize: 12, color: muted)),
                      const SizedBox(height: 3),
                      Text(_money(total), style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: _purple)),
                      const SizedBox(height: 7),
                      Text('$eventName  ·  Posisi $itemCode', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: muted)),
                      const SizedBox(height: 22),
                      _detailRow(dark, Icons.confirmation_number_outlined, 'Kode pesanan', shortCode),
                      _detailRow(dark, Icons.event_outlined, 'Event', eventName),
                      _detailRow(dark, Icons.storefront_outlined, 'Posisi', itemCode),
                      _detailRow(dark, Icons.account_balance_wallet_outlined, 'Metode', methodLabel),
                      const Divider(height: 24),
                      _priceRow(dark, 'Harga booth/kursi', _money(subtotal)),
                      const SizedBox(height: 9),
                      _priceRow(dark, 'Biaya admin', _money(_adminFee)),
                      const Divider(height: 22),
                      _priceRow(dark, 'Total pembayaran', _money(total), emphasized: true),
                      if (_partnerReferenceNo != null) ...[
                        const SizedBox(height: 12),
                        Text('Referensi pembayaran: $_partnerReferenceNo', textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 9)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _glass(
                  dark: dark,
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Alur pembayaran', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: foreground)),
                      const SizedBox(height: 15),
                      if (_isMock) ...[
                        _step(1, 'Tekan Lanjutkan Pembayaran Simulasi untuk membuat checkout.'),
                        _step(2, 'Pada halaman checkout, pilih simulasi pembayaran berhasil atau gagal.'),
                        _step(3, 'Kembali ke VOCA-TechXpo dan periksa status pesanan di Pesanan Saya.'),
                      ] else ...[
                        _step(1, 'Tekan Lanjutkan ke DANA untuk membuat transaksi pembayaran.'),
                        _step(2, 'Selesaikan pembayaran di aplikasi DANA atau halaman resmi DANA.'),
                        _step(3, 'Kembali ke VOCA-TechXPO dan pantau status setelah notifikasi resmi DANA diterima.'),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _glass(
                  dark: dark,
                  padding: const EdgeInsets.all(15),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const VocaShieldLogo(
                        logoSize: 25,
                        showWordmark: false,
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Text(
                          _isMock
                              ? 'MODE SIMULASI: transaksi ini hanya untuk demonstrasi VOCA-TechXpo. Tidak ada uang sungguhan yang diproses dan ini bukan pembayaran DANA.'
                              : 'Keamanan transaksi: VOCA-TechXPO tidak pernah meminta OTP, PIN, atau password DANA. Jangan masukkan kode rahasia ke chat atau formulir aplikasi ini.',
                          style: TextStyle(color: foreground, fontSize: 11, height: 1.5),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  height: 54,
                  child: ElevatedButton.icon(
                    onPressed: _processing || _alreadyPaid ? null : _preparePayment,
                    icon: _processing
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Icon(_alreadyPaid ? Icons.verified_rounded : (_isMock ? Icons.science_rounded : Icons.account_balance_wallet_rounded)),
                    label: Text(buttonText, style: const TextStyle(fontWeight: FontWeight.w900)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0878E8),
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: const Color(0xFF94A3B8),
                      elevation: 8,
                      shadowColor: const Color(0x550878E8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
                    ),
                  ),
                ),
                if (_checkoutUri != null && kIsWeb) ...[
                  const SizedBox(height: 8),
                  Text(
                    _isMock
                        ? 'Checkout simulasi sudah dibuat. Tekan tombol Buka Checkout Simulasi untuk membuka halaman pilihan berhasil/gagal.'
                        : 'Tautan pembayaran DANA sudah dibuat. Tekan tombol Buka DANA jika tab checkout belum terbuka.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 10, color: muted),
                  ),
                ],
                const SizedBox(height: 10),
                SizedBox(
                  height: 50,
                  child: OutlinedButton.icon(
                    onPressed: widget.onViewOrders,
                    icon: const Icon(Icons.receipt_long_rounded),
                    label: const Text('Lihat Pesanan Saya'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _purple,
                      side: const BorderSide(color: _purple, width: 1.2),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    _alreadyPaid
                        ? 'Pembayaran telah diterima. Status booth tetap menunggu keputusan Organizer.'
                        : _isMock
                            ? 'Status simulasi dicatat oleh backend dan dapat diperiksa kembali melalui Pesanan Saya.'
                            : 'Status pembayaran akan diperbarui setelah server memverifikasi notifikasi resmi DANA.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: muted),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(bool dark, IconData icon, String label, String value) {
    final foreground = dark ? Colors.white : const Color(0xFF34234D);
    final muted = dark ? Colors.white60 : const Color(0xFF81758F);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 17, color: _purple),
          const SizedBox(width: 9),
          SizedBox(width: 105, child: Text(label, style: TextStyle(fontSize: 11, color: muted))),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: foreground),
            ),
          ),
        ],
      ),
    );
  }

  Widget _priceRow(bool dark, String label, String value, {bool emphasized = false}) {
    final foreground = dark ? Colors.white : const Color(0xFF34234D);
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: emphasized ? foreground : (dark ? Colors.white70 : const Color(0xFF746783)),
              fontSize: emphasized ? 13 : 12,
              fontWeight: emphasized ? FontWeight.w900 : FontWeight.w600,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(color: emphasized ? _purple : foreground, fontSize: emphasized ? 17 : 12, fontWeight: FontWeight.w900),
        ),
      ],
    );
  }

  Widget _step(int number, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 25,
            height: 25,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: [_purple, _deepPurple]),
            ),
            child: Text('$number', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 11)),
          ),
          const SizedBox(width: 11),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 12, height: 1.45))),
        ],
      ),
    );
  }

  Widget _glass({required bool dark, required Widget child, EdgeInsets padding = const EdgeInsets.all(18)}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(25),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 17, sigmaY: 17),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: dark ? const Color(0xCC25183B) : const Color(0xDDFBF9FF),
            borderRadius: BorderRadius.circular(25),
            border: Border.all(color: _purple.withValues(alpha: .24)),
            boxShadow: [BoxShadow(color: _purple.withValues(alpha: dark ? .10 : .07), blurRadius: 22, offset: const Offset(0, 9))],
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _orb(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: .13),
        boxShadow: [BoxShadow(color: color.withValues(alpha: .22), blurRadius: 55, spreadRadius: 18)],
      ),
    );
  }
}
