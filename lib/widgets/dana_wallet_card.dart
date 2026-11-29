import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/dana_wallet_service.dart';

class DanaWalletCard extends StatefulWidget {
  const DanaWalletCard({
    super.key,
    required this.isDark,
    this.compact = false,
  });

  final bool isDark;
  final bool compact;

  @override
  State<DanaWalletCard> createState() => _DanaWalletCardState();
}

class _DanaWalletCardState extends State<DanaWalletCard> {
  final DanaWalletService _service = DanaWalletService();
  bool _loading = true;
  bool _busy = false;
  bool _connected = false;
  num? _balance;
  String? _error;
  DateTime? _checkedAt;

  Color get _text => widget.isDark
      ? const Color(0xFFF8FAFF)
      : const Color(0xFF172554);
  Color get _muted => widget.isDark
      ? const Color(0xFFB8C5DB)
      : const Color(0xFF718096);
  Color get _surface => widget.isDark
      ? const Color(0xFF223149)
      : const Color(0xFFFCFBFF);
  Color get _border => widget.isDark
      ? const Color(0xFF3A4A64)
      : const Color(0xFFE8E6FA);

  @override
  void initState() {
    super.initState();
    _loadStatus();
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  String _rupiah(num value) {
    final rounded = value.round();
    final digits = rounded.toString();
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      buffer.write(digits[i]);
      final remaining = digits.length - i - 1;
      if (remaining > 0 && remaining % 3 == 0) buffer.write('.');
    }
    return 'Rp ${buffer.toString()}';
  }

  Future<void> _loadStatus() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final connected = await _service.checkConnection();
      if (!mounted) return;
      setState(() {
        _connected = connected;
        _loading = false;
      });
      if (connected) await _refreshBalance();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _refreshBalance() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await _service.fetchBalance();
      if (!mounted) return;
      setState(() {
        _connected = result.connected;
        _balance = result.balance;
        _checkedAt = result.checkedAt;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _connect() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final url = await _service.startBinding();
      final opened = await launchUrl(
        url,
        mode: LaunchMode.externalApplication,
      );
      if (!opened) throw Exception('Browser atau aplikasi DANA tidak dapat dibuka.');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Selesaikan persetujuan di DANA. Setelah kembali, tekan Refresh Saldo.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final value = _balance == null ? '—' : _rupiah(_balance!);
    return Container(
      constraints: const BoxConstraints(minHeight: 86),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 35,
                height: 35,
                decoration: BoxDecoration(
                  color: const Color(0xFF3478FF),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: Colors.white,
                  size: 19,
                ),
              ),
              const Spacer(),
              if (_connected)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Refresh saldo DANA',
                  onPressed: _busy ? null : _refreshBalance,
                  icon: _busy
                      ? const SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(Icons.refresh_rounded, color: _muted, size: 19),
                )
              else
                Icon(Icons.chevron_right_rounded, color: _muted, size: 18),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            'DANA',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: _text,
            ),
          ),
          const SizedBox(height: 3),
          if (_loading)
            const SizedBox(
              height: 15,
              width: 15,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else if (_connected)
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Color(0xFF3478FF),
              ),
            )
          else
            InkWell(
              onTap: _busy ? null : _connect,
              child: Text(
                _busy ? 'Menghubungkan...' : 'Hubungkan DANA',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF3478FF),
                ),
              ),
            ),
          if (_error != null) ...[
            const SizedBox(height: 5),
            Text(
              _error!,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 9,
                color: Colors.redAccent,
              ),
            ),
          ],
          if (_connected && _checkedAt != null)
            Text(
              'Diperbarui ${TimeOfDay.fromDateTime(_checkedAt!).format(context)}',
              style: TextStyle(fontSize: 8, color: _muted),
            ),
          if (!_connected && !_loading && _error == null)
            Text(
              'Belum ditautkan',
              style: TextStyle(fontSize: 9, color: _muted),
            ),
        ],
      ),
    );
  }
}
