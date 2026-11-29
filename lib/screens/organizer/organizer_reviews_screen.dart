import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import '../../services/review_service.dart';
class OrganizerReviewsScreen extends StatefulWidget {
  const OrganizerReviewsScreen({super.key});
  @override
  State<OrganizerReviewsScreen> createState() => _OrganizerReviewsScreenState();
}
class _OrganizerReviewsScreenState extends State<OrganizerReviewsScreen> {
  final ReviewService _service = ReviewService();
  final TextEditingController _reply = TextEditingController();
  static const Color purple = Color(0xFF581C87);
  static const Color palePurple = Color(0xFFF3E8FF);
  bool get _dark => Theme.of(context).brightness == Brightness.dark;
  Color get _surface => _dark ? const Color(0xFF1B1528) : Colors.white;
  Color get _surfaceAlt => _dark ? const Color(0xFF281D35) : const Color(0xFFF3E8FF);
  Color get _ink => _dark ? const Color(0xFFF7EFFA) : const Color(0xFF21163F);
  Color get _muted => _dark ? const Color(0xFFC4B5D0) : const Color(0xFF777493);
  List<String> _myEventIds = [];
  bool _loadingEvents = true;
  bool _saving = false;
  String? _replyingId;
  @override
  void initState() {
    super.initState();
    _loadMyEvents();
  }
  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }
  Future<void> _loadMyEvents() async {
    try {
      final ids = await _service.fetchMyEventIds();
      if (!mounted) return;
      setState(() {
        _myEventIds = ids;
        _loadingEvents = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingEvents = false);
      _message('Gagal memuat event Organizer: $e');
    }
  }
  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: purple,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
  void _startReply(Map<String, dynamic> row) {
    setState(() {
      _replyingId = row['id'].toString();
      _reply.text = row['organizer_reply']?.toString() ?? '';
    });
  }
  Future<void> _sendReply() async {
    final id = _replyingId;
    if (id == null) return;
    if (_reply.text.trim().isEmpty) {
      _message('Balasan tidak boleh kosong.');
      return;
    }
    setState(() => _saving = true);
    try {
      await _service.replyToReview(reviewId: id, reply: _reply.text);
      if (!mounted) return;
      setState(() {
        _replyingId = null;
        _reply.clear();
      });
      _message('Balasan Organizer berhasil dikirim.');
    } catch (e) {
      _message('Gagal mengirim balasan: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
  Future<void> _removeReply(String id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus balasan?'),
        content: const Text('Balasan Organizer akan dihapus.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await _service.deleteReply(id);
      _message('Balasan berhasil dihapus.');
    } catch (e) {
      _message('Gagal menghapus balasan: $e');
    }
  }
  Widget _avatar(String value) {
    return CircleAvatar(
      radius: 23,
      backgroundColor: _surfaceAlt,
      backgroundImage: (value.startsWith('http://') || value.startsWith('https://'))
          ? NetworkImage(value)
          : null,
      child: (value.startsWith('http://') || value.startsWith('https://'))
          ? null
          : Text(value.isEmpty ? '🐰' : value,
              style: const TextStyle(fontSize: 26)),
    );
  }

  Widget _glassPanel({
    required Widget child,
    EdgeInsets padding = EdgeInsets.zero,
    double radius = 23,
    Color? tint,
  }) {
    final base = tint ?? (_dark ? const Color(0xFF241A35) : Colors.white);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: _dark
                  ? [
                      base.withValues(alpha: .84),
                      const Color(0xFF35223F).withValues(alpha: .72),
                      const Color(0xFF1B1C34).withValues(alpha: .80),
                    ]
                  : [
                      Colors.white.withValues(alpha: .82),
                      const Color(0xFFF5EEFF).withValues(alpha: .74),
                      const Color(0xFFEAF0FF).withValues(alpha: .68),
                    ],
            ),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: _dark
                  ? const Color(0xFFB68BD8).withValues(alpha: .25)
                  : Colors.white.withValues(alpha: .94),
              width: 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: purple.withValues(alpha: _dark ? .15 : .075),
                blurRadius: 25,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }

  InputDecoration _replyDecoration() {
    return InputDecoration(
      hintText: 'Tulis balasan untuk pengunjung...',
      hintStyle: TextStyle(color: _muted, fontSize: 12),
      filled: true,
      fillColor: _dark
          ? Colors.white.withValues(alpha: .055)
          : Colors.white.withValues(alpha: .58),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: purple.withValues(alpha: .18)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: purple.withValues(alpha: .16)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: purple, width: 1.3),
      ),
    );
  }

  Widget _reviewItem(Map<String, dynamic> row) {
    final id = row['id'].toString();
    final replying = _replyingId == id;
    final answer = row['organizer_reply']?.toString().trim() ?? '';
    final rating = (row['rating'] as num?)?.toInt() ?? 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      child: _glassPanel(
        padding: const EdgeInsets.all(17),
        radius: 22,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [Color(0xFFB69BFF), Color(0xFF78A5F5)],
                    ),
                  ),
                  child: _avatar(
                    (row['avatar_image_url'] ?? row['avatar_emoji'] ?? '🐰').toString(),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (row['user_name'] ?? 'Pengunjung').toString(),
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: _ink,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(Icons.event_outlined, color: _muted, size: 12),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              (row['event_name'] ?? 'Event').toString(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, color: _muted),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: _dark ? .14 : .16),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: Colors.amber.withValues(alpha: .25)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.star_rounded, color: Colors.amber, size: 15),
                      const SizedBox(width: 3),
                      Text(
                        '$rating.0',
                        style: TextStyle(
                          color: _dark ? const Color(0xFFFFD98B) : const Color(0xFF98600C),
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: List.generate(
                5,
                (i) => Padding(
                  padding: const EdgeInsets.only(right: 2),
                  child: Icon(
                    Icons.star_rounded,
                    size: 17,
                    color: i < rating
                        ? Colors.amber
                        : (_dark ? Colors.white24 : Colors.black12),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              (row['review'] ?? '').toString(),
              style: TextStyle(color: _ink, fontSize: 13, height: 1.5),
            ),
            if ((row['review_image_url'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 13),
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.network(
                  row['review_image_url'].toString(),
                  height: 190,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    height: 90,
                    alignment: Alignment.center,
                    color: _surfaceAlt,
                    child: Text(
                      'Gambar ulasan tidak dapat dimuat',
                      style: TextStyle(color: _muted),
                    ),
                  ),
                ),
              ),
            ],
            if (answer.isNotEmpty && !replying) ...[
              const SizedBox(height: 14),
              _glassPanel(
                radius: 16,
                padding: const EdgeInsets.all(13),
                tint: _dark ? const Color(0xFF3D2949) : const Color(0xFFEDE5FF),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.storefront_rounded, color: purple, size: 15),
                        const SizedBox(width: 6),
                        Text(
                          'Balasan Anda',
                          style: TextStyle(
                            color: _dark ? const Color(0xFFE4C8FF) : purple,
                            fontWeight: FontWeight.w900,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    Text(
                      answer,
                      style: TextStyle(color: _ink, fontSize: 12, height: 1.45),
                    ),
                  ],
                ),
              ),
            ],
            if (replying) ...[
              const SizedBox(height: 13),
              TextField(
                controller: _reply,
                minLines: 2,
                maxLines: 4,
                style: TextStyle(color: _ink, fontSize: 12),
                decoration: _replyDecoration(),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () => setState(() {
                              _replyingId = null;
                              _reply.clear();
                            }),
                    child: const Text('Batal'),
                  ),
                  const SizedBox(width: 6),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xFF956BEE),
                          Color(0xFF6134B8),
                          Color(0xFF496BCB),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: FilledButton(
                      onPressed: _saving ? null : _sendReply,
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      child: Text(
                        _saving ? 'Mengirim...' : 'Kirim Balasan',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11),
                      ),
                    ),
                  ),
                ],
              ),
            ] else ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  spacing: 6,
                  children: [
                    TextButton.icon(
                      onPressed: () => _startReply(row),
                      icon: const Icon(Icons.reply_rounded, size: 16),
                      label: Text(answer.isEmpty ? 'Balas' : 'Edit Balasan'),
                      style: TextButton.styleFrom(foregroundColor: purple),
                    ),
                    if (answer.isNotEmpty)
                      TextButton.icon(
                        onPressed: () => _removeReply(id),
                        style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
                        icon: const Icon(Icons.delete_outline, size: 16),
                        label: const Text('Hapus Balasan'),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _dark ? const Color(0xFF100D19) : const Color(0xFFF7F5FC),
      body: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: _dark
                    ? const [
                        Color(0xFF100D19),
                        Color(0xFF21152D),
                        Color(0xFF11182B),
                      ]
                    : const [
                        Color(0xFFFAF8FF),
                        Color(0xFFF0EAFE),
                        Color(0xFFEDF3FF),
                        Color(0xFFFBF9FF),
                      ],
              ),
            ),
          ),
          Positioned(
            top: -110,
            right: -85,
            child: IgnorePointer(
              child: Container(
                width: 270,
                height: 270,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF9B7BFF).withValues(alpha: .12),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF9B7BFF).withValues(alpha: .17),
                      blurRadius: 75,
                      spreadRadius: 20,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -130,
            left: -100,
            child: IgnorePointer(
              child: Container(
                width: 290,
                height: 290,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF78A8FF).withValues(alpha: .11),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF78A8FF).withValues(alpha: .17),
                      blurRadius: 80,
                      spreadRadius: 20,
                    ),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
                  children: [
                    _glassPanel(
                      radius: 24,
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        children: [
                          Container(
                            width: 49,
                            height: 49,
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [Color(0xFF9C72FF), Color(0xFF5A78DF)],
                              ),
                            ),
                            child: const Icon(
                              Icons.star_rate_rounded,
                              color: Colors.white,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Rating & Ulasan',
                                  style: TextStyle(
                                    fontSize: 23,
                                    fontWeight: FontWeight.w900,
                                    color: _ink,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Pantau penilaian dan balas masukan pengunjung terhadap booth Anda.',
                                  style: TextStyle(
                                    color: _muted,
                                    fontSize: 11,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.auto_awesome_rounded,
                            color: purple.withValues(alpha: .62),
                            size: 23,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 17),
                    if (_loadingEvents)
                      _glassPanel(
                        padding: const EdgeInsets.all(35),
                        child: const Center(
                          child: CircularProgressIndicator(color: purple),
                        ),
                      )
                    else if (_myEventIds.isEmpty)
                      _glassPanel(
                        padding: const EdgeInsets.all(22),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.event_busy_rounded,
                              color: purple,
                              size: 30,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Belum ada event yang terhubung dengan akun Organizer ini.',
                                style: TextStyle(color: _ink, fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      StreamBuilder<List<Map<String, dynamic>>>(
                        stream: _service.watchReviews(eventIds: _myEventIds),
                        builder: (context, snapshot) {
                          if (snapshot.hasError) {
                            return _glassPanel(
                              padding: const EdgeInsets.all(18),
                              child: Text(
                                'Gagal memuat ulasan: ${snapshot.error}',
                                style: TextStyle(color: _muted),
                              ),
                            );
                          }
                          if (!snapshot.hasData) {
                            return _glassPanel(
                              padding: const EdgeInsets.all(30),
                              child: const Center(
                                child: CircularProgressIndicator(color: purple),
                              ),
                            );
                          }
                          final rows = snapshot.data!;
                          if (rows.isEmpty) {
                            return _glassPanel(
                              padding: const EdgeInsets.symmetric(
                                vertical: 42,
                                horizontal: 22,
                              ),
                              child: Column(
                                children: [
                                  Container(
                                    width: 64,
                                    height: 64,
                                    decoration: BoxDecoration(
                                      gradient: const LinearGradient(
                                        colors: [
                                          Color(0xFFE9DEFF),
                                          Color(0xFFDDEAFF),
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(21),
                                    ),
                                    child: const Icon(
                                      Icons.star_outline_rounded,
                                      color: purple,
                                      size: 33,
                                    ),
                                  ),
                                  const SizedBox(height: 13),
                                  Text(
                                    'Belum ada ulasan',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      color: _ink,
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    'Ulasan pengunjung akan muncul di halaman ini.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: _muted, fontSize: 11),
                                  ),
                                ],
                              ),
                            );
                          }
                          final average = rows.fold<double>(
                                0,
                                (sum, row) =>
                                    sum +
                                    ((row['rating'] as num?)?.toDouble() ?? 0),
                              ) /
                              rows.length;
                          return Column(
                            children: [
                              _glassPanel(
                                padding: const EdgeInsets.all(19),
                                radius: 22,
                                tint: _dark
                                    ? const Color(0xFF342342)
                                    : const Color(0xFFF3ECFF),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 55,
                                      height: 55,
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                          colors: [
                                            Color(0xFFFFE8A6),
                                            Color(0xFFFFC85B),
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(18),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.amber.withValues(alpha: .18),
                                            blurRadius: 15,
                                            offset: const Offset(0, 5),
                                          ),
                                        ],
                                      ),
                                      child: const Icon(
                                        Icons.star_rounded,
                                        color: Color(0xFF9A6200),
                                        size: 31,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            average.toStringAsFixed(1),
                                            style: TextStyle(
                                              color: _ink,
                                              fontSize: 28,
                                              fontWeight: FontWeight.w900,
                                              height: 1,
                                            ),
                                          ),
                                          const SizedBox(height: 5),
                                          Text(
                                            'Rata-rata rating dari ${rows.length} ulasan',
                                            style: TextStyle(
                                              color: _muted,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: purple.withValues(alpha: .09),
                                        borderRadius: BorderRadius.circular(30),
                                        border: Border.all(
                                          color: purple.withValues(alpha: .13),
                                        ),
                                      ),
                                      child: Text(
                                        '${rows.length} ULASAN',
                                        style: const TextStyle(
                                          color: purple,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 15),
                              Row(
                                children: [
                                  Container(
                                    width: 37,
                                    height: 37,
                                    decoration: const BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          Color(0xFF9C72FF),
                                          Color(0xFF5A78DF),
                                        ],
                                      ),
                                      borderRadius: BorderRadius.all(
                                        Radius.circular(13),
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.forum_rounded,
                                      color: Colors.white,
                                      size: 18,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Ulasan Pengunjung',
                                      style: TextStyle(
                                        color: _ink,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    'Terbaru',
                                    style: TextStyle(
                                      color: _muted,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 11),
                              ...rows.map(_reviewItem),
                            ],
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
