import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../services/review_service.dart';
class RatingReviewsScreen extends StatefulWidget {
  const RatingReviewsScreen({
    super.key,
    this.eventId,
    this.eventName,
    this.userName,
    this.isDarkMode = false,
  });
  final bool isDarkMode;
  final String? eventId;
  final String? eventName;
  final String? userName;
  @override
  State<RatingReviewsScreen> createState() => _RatingReviewsScreenState();
}
class _RatingReviewsScreenState extends State<RatingReviewsScreen> {
  final ReviewService _service = ReviewService();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _reviewController = TextEditingController();
  final GlobalKey _targetFieldKey = GlobalKey();
  static const Color purple = Color(0xFF581C87);
  static const Color palePurple = Color(0xFFF3E8FF);
  bool get _dark => widget.isDarkMode;
  Color get _page => _dark ? const Color(0xFF100D19) : const Color(0xFFF8FAFC);
  Color get _surface => _dark ? const Color(0xFF1B1528) : Colors.white;
  Color get _surfaceAlt => _dark ? const Color(0xFF281D35) : const Color(0xFFF8FAFC);
  Color get _ink => _dark ? const Color(0xFFF7EFFA) : const Color(0xFF24143A);
  Color get _muted => _dark ? const Color(0xFFC4B5D0) : const Color(0xFF64748B);
  Color get _border => _dark ? const Color(0xFF49344F) : const Color(0xFFE5E0F4);
  static const List<String> _avatars = [
    '🐰', '🐱', '🐻', '🐼', '🦊', '🐸', '🐥', '🦄',
    '🐧', '🐨', '🐯', '🐹', '🐮', '🐙', '🦋',
  ];
  static const Map<String, String> _legacyAvatars = {
    'bunny': '🐰', 'cat': '🐱', 'bear': '🐻', 'panda': '🐼',
    'fox': '🦊', 'chick': '🐥', 'unicorn': '🦄', 'butterfly': '🦋',
  };
  List<Map<String, dynamic>> _targets = [];
  String? _selectedTargetId;
  String _selectedTargetName = '';
  String _selectedTargetKind = 'event';
  String _avatarEmoji = '🐰';
  String? _avatarImageUrl;
  String? _reviewImageUrl;
  Uint8List? _pendingReviewImageBytes;
  String? _pendingReviewImageName;
  int _rating = 5;
  bool _loading = true;
  bool _saving = false;
  String? _editingId;
  OverlayEntry? _targetMenuEntry;
  String? get _userId => Supabase.instance.client.auth.currentUser?.id;
  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }
  @override
  void dispose() {
    _closeTargetMenu(rebuild: false);
    _nameController.dispose();
    _reviewController.dispose();
    super.dispose();
  }
  Future<void> _loadInitialData() async {
    try {
      final results = await Future.wait([
        _service.fetchReviewTargets(),
        _service.fetchCurrentProfile(),
      ]);
      final targets = results[0] as List<Map<String, dynamic>>;
      final profile = results[1] as Map<String, dynamic>;
      final initialId = widget.eventId;
      final initialMatches = targets.where(
        (item) => item['id'].toString() == initialId,
      );
      if (!mounted) return;
      setState(() {
        _targets = targets;
        _selectedTargetId = initialMatches.isNotEmpty ? initialId : null;
        _selectedTargetName = initialMatches.isNotEmpty
            ? initialMatches.first['name'].toString()
            : (widget.eventName ?? '');
        _selectedTargetKind = initialMatches.isNotEmpty
            ? (initialMatches.first['kind'] ?? 'event').toString()
            : 'event';
        _nameController.text = widget.userName?.trim().isNotEmpty == true
            ? widget.userName!.trim()
            : profile['username'].toString();
        final savedAvatar = (profile['avatar_emoji'] ?? '🐰').toString();
        _avatarEmoji = _legacyAvatars[savedAvatar] ?? savedAvatar;
        _avatarImageUrl = profile['avatar_url']?.toString();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _message('Gagal memuat pilihan event/booth: $e');
    }
  }
  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(value),
        backgroundColor: purple,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
  Future<void> _chooseReviewImage() async {
    try {
      final file = await FilePicker.pickFile(type: FileType.image);
      if (file == null) return;

      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        _message('Gambar tidak dapat dibaca. Coba pilih gambar lain.');
        return;
      }
      if (bytes.length > 5 * 1024 * 1024) {
        _message('Ukuran gambar maksimal 5 MB.');
        return;
      }
      setState(() {
        _pendingReviewImageBytes = bytes;
        _pendingReviewImageName = file.name;
      });
      _message('Gambar ulasan siap diunggah.');
    } catch (e) {
      _message('Gagal memilih gambar ulasan: $e');
    }
  }
  Future<void> _chooseAvatar() async {
    final selected = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _surface,
        title: Text('Pilih Avatar', style: TextStyle(color: _ink)),
        content: SizedBox(
          width: 340,
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: _avatars.map((avatar) {
              final active = avatar == _avatarEmoji;
              return InkWell(
                onTap: () => Navigator.pop(dialogContext, avatar),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 54,
                  height: 54,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: active
                        ? (_dark ? const Color(0xFF563047) : palePurple)
                        : _surfaceAlt,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: active ? const Color(0xFFC084B5) : _border,
                      width: active ? 2 : 1,
                    ),
                  ),
                  child: Text(avatar, style: const TextStyle(fontSize: 29)),
                ),
              );
            }).toList(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
        ],
      ),
    );
    if (selected == null) return;
    try {
      await _service.saveProfileAvatar(selected);
      if (!mounted) return;
      setState(() {
        _avatarEmoji = selected;
        _avatarImageUrl = null;
      });
      _message('Avatar berhasil diperbarui.');
    } catch (e) {
      _message('Gagal menyimpan avatar: $e');
    }
  }

  Future<void> _chooseProfilePhoto() async {
    try {
      final file = await FilePicker.pickFile(type: FileType.image);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        _message('Foto profil tidak dapat dibaca.');
        return;
      }
      if (bytes.length > 5 * 1024 * 1024) {
        _message('Ukuran foto profil maksimal 5 MB.');
        return;
      }
      final url = await _service.uploadProfileAvatar(bytes: bytes, fileName: file.name);
      await _service.saveProfileAvatarImage(url);
      if (!mounted) return;
      setState(() => _avatarImageUrl = url);
      _message('Foto profil berhasil diperbarui.');
    } catch (e) {
      _message('Gagal mengunggah foto profil: $e');
    }
  }

  Future<void> _save() async {
    if (_userId == null) {
      _message('Silakan login untuk mengirim ulasan.');
      return;
    }
    final typedName = _nameController.text.trim();
    if (typedName.isEmpty) {
      _message('Nama pengguna harus diisi.');
      return;
    }
    final targetId = _selectedTargetId;
    if (targetId == null || targetId.isEmpty || _selectedTargetName.trim().isEmpty) {
      _message('Pilih Event atau Booth dari daftar terlebih dahulu.');
      return;
    }
    final reviewText = _reviewController.text.trim();
    if (reviewText.isEmpty) {
      _message('Ulasan tidak boleh kosong.');
      return;
    }
    setState(() => _saving = true);
    try {
      String? imageUrl = _reviewImageUrl;
      if (_pendingReviewImageBytes != null) {
        imageUrl = await _service.uploadReviewImage(
          bytes: _pendingReviewImageBytes!,
          fileName: _pendingReviewImageName ?? 'review-image.jpg',
        );
      }
      if (_editingId == null) {
        await _service.submitReview(
          userName: typedName,
          eventName: _selectedTargetName,
          eventId: targetId,
          targetType: _selectedTargetKind,
          rating: _rating,
          review: reviewText,
          avatarEmoji: _avatarEmoji,
          avatarImageUrl: _avatarImageUrl,
          reviewImageUrl: imageUrl,
        );
        _message('Ulasan berhasil dikirim.');
      } else {
        await _service.updateReview(
          reviewId: _editingId!,
          rating: _rating,
          review: reviewText,
          avatarImageUrl: _avatarImageUrl,
          reviewImageUrl: imageUrl,
        );
        _message('Ulasan berhasil diperbarui.');
      }
      if (!mounted) return;
      setState(() {
        _editingId = null;
        _reviewController.clear();
        _rating = 5;
        _reviewImageUrl = null;
        _pendingReviewImageBytes = null;
        _pendingReviewImageName = null;
      });
    } catch (e) {
      _message('Gagal menyimpan ulasan: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
  void _edit(Map<String, dynamic> row) {
    _closeTargetMenu(rebuild: false);
    setState(() {
      _editingId = row['id'].toString();
      _selectedTargetId =
          row['target_id']?.toString() ?? row['event_id']?.toString();
      _selectedTargetName = row['event_name']?.toString() ?? '';
      _selectedTargetKind = (row['target_type'] ?? 'event').toString();
      _nameController.text = row['user_name']?.toString() ?? '';
      _reviewController.text = row['review']?.toString() ?? '';
      _rating = (row['rating'] as num?)?.toInt() ?? 5;
      final savedAvatar = (row['avatar_emoji'] ?? '🐰').toString();
      _avatarEmoji = _legacyAvatars[savedAvatar] ?? savedAvatar;
      _avatarImageUrl = row['avatar_image_url']?.toString();
      _reviewImageUrl = row['review_image_url']?.toString();
      _pendingReviewImageBytes = null;
      _pendingReviewImageName = null;
    });
  }
  Future<void> _delete(Map<String, dynamic> row) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus ulasan?'),
        content: const Text('Ulasan ini akan dihapus permanen.'),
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
    if (yes != true) return;
    try {
      await _service.deleteReview(row['id'].toString());
      if (_editingId == row['id'].toString() && mounted) {
        setState(() {
          _editingId = null;
          _reviewController.clear();
          _rating = 5;
          _pendingReviewImageBytes = null;
          _pendingReviewImageName = null;
          _reviewImageUrl = null;
        });
      }
      _message('Ulasan berhasil dihapus.');
    } catch (e) {
      _message('Gagal menghapus ulasan: $e');
    }
  }
  Widget _avatar(String value, {double size = 44, String? imageUrl}) {
    final hasImage = imageUrl?.isNotEmpty == true;
    final displayAvatar = _legacyAvatars[value] ?? value;
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: _dark ? const Color(0xFF563047) : palePurple,
      backgroundImage: hasImage ? NetworkImage(imageUrl!) : null,
      child: hasImage
          ? null
          : Text(
              displayAvatar.isEmpty ? '🐰' : displayAvatar,
              style: TextStyle(fontSize: size * .58),
            ),
    );
  }

  void _closeTargetMenu({bool rebuild = true}) {
    if (_targetMenuEntry == null) return;
    _targetMenuEntry?.remove();
    _targetMenuEntry = null;
    if (rebuild && mounted) setState(() {});
  }
  void _toggleTargetMenu() {
    if (_targetMenuEntry != null) {
      _closeTargetMenu();
      return;
    }
    if (_targets.isEmpty || _editingId != null) return;
    final fieldContext = _targetFieldKey.currentContext;
    if (fieldContext == null) return;
    final renderObject = fieldContext.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return;
    final fieldPosition = renderObject.localToGlobal(Offset.zero);
    final fieldSize = renderObject.size;
    final screenSize = MediaQuery.of(context).size;
    final availableBelow =
        screenSize.height - fieldPosition.dy - fieldSize.height - 18;
    final availableAbove = fieldPosition.dy - 18;
    final showBelow =
        availableBelow >= 190 || availableBelow >= availableAbove;
    final availableSpace = showBelow ? availableBelow : availableAbove;
    final menuHeight =
        math.min(330.0, math.max(130.0, availableSpace)).toDouble();
    final menuTop = showBelow
        ? fieldPosition.dy + fieldSize.height + 8
        : math.max(10.0, fieldPosition.dy - menuHeight - 8).toDouble();
    _targetMenuEntry = OverlayEntry(
      builder: (overlayContext) {
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _closeTargetMenu,
                child: Container(color: Colors.black.withValues(alpha: 0.035)),
              ),
            ),
            Positioned(
              left: fieldPosition.dx,
              top: menuTop,
              width: fieldSize.width,
              child: Material(
                type: MaterialType.transparency,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: BackdropFilter(
                    filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                    child: Container(
                      constraints: BoxConstraints(maxHeight: menuHeight),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: _dark
                              ? [
                                  const Color(0xFF54233F),
                                  const Color(0xFF71304F),
                                  const Color(0xFF3B2447),
                                ]
                              : [
                                  Colors.white.withValues(alpha: 0.96),
                                  const Color(0xFFF5EEFF),
                                  const Color(0xFFEDE9FE),
                                ],
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: _dark ? const Color(0xFFB77A9D) : Colors.white.withValues(alpha: 0.88),
                          width: 1.4,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: purple.withValues(alpha: 0.16),
                            blurRadius: 28,
                            spreadRadius: 1,
                            offset: const Offset(0, 12),
                          ),
                          BoxShadow(
                            color: Colors.white.withValues(alpha: 0.55),
                            blurRadius: 8,
                            offset: const Offset(-2, -2),
                          ),
                        ],
                      ),
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: const EdgeInsets.all(8),
                        itemCount: _targets.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 4),
                        itemBuilder: (itemContext, index) {
                          final item = _targets[index];
                          final id = item['id'].toString();
                          final selected = id == _selectedTargetId;
                          final kind =
                              item['kind'] == 'booth' ? 'BOOTH' : 'EVENT';
                          final subtitle = (item['subtitle'] ?? '').toString();
                          return Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () {
                                setState(() {
                                  _selectedTargetId = id;
                                  _selectedTargetName = item['name'].toString();
                                  _selectedTargetKind =
                                      (item['kind'] ?? 'event').toString();
                                });
                                _closeTargetMenu();
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? purple.withValues(alpha: _dark ? 0.32 : 0.13)
                                      : (_dark ? Colors.white.withValues(alpha: 0.06) : Colors.white.withValues(alpha: 0.24)),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: selected
                                        ? purple.withValues(alpha: 0.25)
                                        : Colors.white.withValues(alpha: 0.58),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _dark ? const Color(0xFF75405F) : purple.withValues(alpha: 0.10),
                                        borderRadius: BorderRadius.circular(7),
                                        border: Border.all(
                                          color: _dark ? const Color(0xFF75405F) : purple.withValues(alpha: 0.10),
                                        ),
                                      ),
                                      child: Text(
                                        kind,
                                        style: TextStyle(
                                          color: _dark ? const Color(0xFFF5DDEB) : purple,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.35,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            item['name'].toString(),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: _ink,
                                              fontWeight: selected
                                                  ? FontWeight.w700
                                                  : FontWeight.w500,
                                              fontSize: 14,
                                            ),
                                          ),
                                          if (subtitle.isNotEmpty) ...[
                                            const SizedBox(height: 2),
                                            Text(
                                              subtitle,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: _dark ? const Color(0xFFE8B9D2) : purple.withValues(alpha: 0.78),
                                                fontSize: 10,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    if (selected)
                                      const Icon(
                                        Icons.check_circle_rounded,
                                        color: purple,
                                        size: 19,
                                      )
                                    else
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        color: _dark ? const Color(0xFFE7A7C8) : purple.withValues(alpha: 0.48),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
    Overlay.of(context).insert(_targetMenuEntry!);
    setState(() {});
  }
  Widget _buildTargetDropdown() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: LinearProgressIndicator(
          color: purple,
          backgroundColor: palePurple,
        ),
      );
    }
    if (_targets.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF7ED),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFFED7AA)),
        ),
        child: const Text(
          'Belum ada event yang tersedia. Event akan muncul otomatis setelah Organizer menyimpannya.',
          style: TextStyle(color: Color(0xFF9A3412)),
        ),
      );
    }
    final selectedExists = _targets.any(
      (item) => item['id'].toString() == _selectedTargetId,
    );
    final selectedItem = selectedExists
        ? _targets.firstWhere(
            (item) => item['id'].toString() == _selectedTargetId,
          )
        : null;
    return Container(
      key: _targetFieldKey,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _dark
              ? [
                  const Color(0xFF54233F).withValues(alpha: 0.99),
                  const Color(0xFF71304F).withValues(alpha: 0.98),
                  const Color(0xFF3B2447).withValues(alpha: 0.99),
                ]
              : [
                  Colors.white.withValues(alpha: 0.92),
                  const Color(0xFFF3E8FF).withValues(alpha: 0.82),
                ],
        ),
        border: Border.all(color: _dark ? const Color(0xFFB77A9D) : purple.withValues(alpha: 0.24), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: purple.withValues(alpha: 0.055),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _editingId != null ? null : _toggleTargetMenu,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.storefront_rounded,
                  color: _dark ? const Color(0xFFE7A7C8) : purple.withValues(alpha: 0.82),
                  size: 21,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: selectedItem == null
                      ? Text(
                          'Pilih Event atau Booth',
                          style: TextStyle(
                            color: _muted,
                            fontSize: 14,
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              selectedItem['name'].toString(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: _ink,
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${selectedItem['kind'] == 'booth' ? 'BOOTH' : 'EVENT'}'
                              '${(selectedItem['subtitle'] ?? '').toString().isNotEmpty ? ' • ${selectedItem['subtitle']}' : ''}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: _dark ? const Color(0xFFE8B9D2) : purple.withValues(alpha: 0.78),
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                ),
                const SizedBox(width: 8),
                Icon(
                  _targetMenuEntry == null
                      ? Icons.keyboard_arrow_down_rounded
                      : Icons.keyboard_arrow_up_rounded,
                  color: _dark ? const Color(0xFFE7A7C8) : purple,
                  size: 24,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
  Widget _ratingStars() {
    return Row(
      children: List.generate(5, (index) {
        return IconButton(
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 38),
          onPressed: _saving
              ? null
              : () => setState(() => _rating = index + 1),
          icon: Icon(
            index < _rating ? Icons.star_rounded : Icons.star_outline_rounded,
            color: Colors.amber,
            size: 32,
          ),
        );
      }),
    );
  }

  Widget _glassPanel({
    required Widget child,
    EdgeInsets padding = EdgeInsets.zero,
    double radius = 24,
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
                      base.withValues(alpha: .82),
                      const Color(0xFF34213F).withValues(alpha: .70),
                      const Color(0xFF1B1B35).withValues(alpha: .78),
                    ]
                  : [
                      Colors.white.withValues(alpha: .80),
                      const Color(0xFFF5EEFF).withValues(alpha: .72),
                      const Color(0xFFEAF0FF).withValues(alpha: .68),
                    ],
            ),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: _dark
                  ? const Color(0xFFB68BD8).withValues(alpha: .24)
                  : Colors.white.withValues(alpha: .94),
              width: 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: purple.withValues(alpha: _dark ? .13 : .075),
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

  InputDecoration _glassInputDecoration({
    required String hint,
    String? label,
    IconData? icon,
  }) {
    return InputDecoration(
      hintText: hint,
      labelText: label,
      counterText: '',
      hintStyle: TextStyle(color: _muted.withValues(alpha: .82), fontSize: 12),
      labelStyle: TextStyle(color: _muted, fontSize: 12),
      prefixIcon: icon == null ? null : Icon(icon, color: purple.withValues(alpha: .75), size: 19),
      filled: true,
      fillColor: _dark
          ? Colors.white.withValues(alpha: .055)
          : Colors.white.withValues(alpha: .58),
      contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: _border.withValues(alpha: .75)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: _border.withValues(alpha: .70)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: purple, width: 1.35),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: _border.withValues(alpha: .40)),
      ),
    );
  }

  Widget _reviewCard(Map<String, dynamic> row) {
    final mine = _userId != null && row['user_id']?.toString() == _userId;
    final reply = row['organizer_reply']?.toString().trim() ?? '';
    final stars = (row['rating'] as num?)?.toInt() ?? 0;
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
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [Color(0xFFB69BFF), Color(0xFF78A5F5)],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: purple.withValues(alpha: .13),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: _avatar(
                    (row['avatar_emoji'] ?? 'bunny').toString(),
                    size: 43,
                    imageUrl: row['avatar_image_url']?.toString(),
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
                          fontWeight: FontWeight.w800,
                          color: _ink,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(Icons.storefront_rounded, size: 12, color: _muted),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              (row['event_name'] ?? '').toString(),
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
                        '$stars.0',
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
                    color: i < stars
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
                  width: double.infinity,
                  height: 220,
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
            if (reply.isNotEmpty) ...[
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
                          'Balasan Organizer',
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
                      reply,
                      style: TextStyle(color: _ink, fontSize: 12, height: 1.45),
                    ),
                  ],
                ),
              ),
            ],
            if (mine) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  spacing: 6,
                  children: [
                    TextButton.icon(
                      onPressed: () => _edit(row),
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('Edit'),
                      style: TextButton.styleFrom(foregroundColor: purple),
                    ),
                    TextButton.icon(
                      onPressed: () => _delete(row),
                      style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
                      icon: const Icon(Icons.delete_outline, size: 16),
                      label: const Text('Hapus'),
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
      backgroundColor: _page,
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
                              Icons.rate_review_rounded,
                              color: Colors.white,
                              size: 23,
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
                                  'Bagikan pengalamanmu dan lihat tanggapan Organizer.',
                                  style: TextStyle(
                                    fontSize: 11,
                                    height: 1.4,
                                    color: _muted,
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
                    const SizedBox(height: 16),
                    _glassPanel(
                      radius: 24,
                      padding: const EdgeInsets.all(19),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 35,
                                height: 35,
                                decoration: BoxDecoration(
                                  color: purple.withValues(alpha: _dark ? .22 : .10),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  _editingId == null
                                      ? Icons.rate_review_outlined
                                      : Icons.edit_note_rounded,
                                  color: _dark ? const Color(0xFFD8B4FE) : purple,
                                  size: 19,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  _editingId == null
                                      ? 'Tulis Ulasan Pengalamanmu'
                                      : 'Edit Ulasan',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                    color: _ink,
                                  ),
                                ),
                              ),
                              if (_editingId != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: purple.withValues(alpha: .10),
                                    borderRadius: BorderRadius.circular(30),
                                  ),
                                  child: const Text(
                                    'MODE EDIT',
                                    style: TextStyle(
                                      color: purple,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 18),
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
                                  _avatarEmoji,
                                  size: 52,
                                  imageUrl: _avatarImageUrl,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextField(
                                  controller: _nameController,
                                  style: TextStyle(color: _ink, fontSize: 13),
                                  enabled: !_saving,
                                  decoration: _glassInputDecoration(
                                    hint: 'Ketik nama yang ingin ditampilkan',
                                    label: 'Nama Pengguna',
                                    icon: Icons.person_outline_rounded,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _smallActionButton(
                                    tooltip: 'Pilih emoji',
                                    icon: Icons.emoji_emotions_outlined,
                                    onPressed: _saving ? null : _chooseAvatar,
                                  ),
                                  const SizedBox(height: 5),
                                  _smallActionButton(
                                    tooltip: 'Unggah foto profil',
                                    icon: Icons.add_a_photo_outlined,
                                    onPressed: _saving ? null : _chooseProfilePhoto,
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          _formLabel('Pilih Event / Booth'),
                          const SizedBox(height: 8),
                          _buildTargetDropdown(),
                          const SizedBox(height: 17),
                          Row(
                            children: [
                              _formLabel('Rating'),
                              const Spacer(),
                              Text(
                                '$_rating dari 5',
                                style: TextStyle(
                                  color: _muted,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          _glassPanel(
                            radius: 16,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            tint: _dark
                                ? const Color(0xFF30213F)
                                : const Color(0xFFFFFBEB),
                            child: Row(
                              children: [
                                _ratingStars(),
                                const Spacer(),
                                Text(
                                  _rating >= 4
                                      ? 'Suka sekali'
                                      : _rating == 3
                                          ? 'Cukup baik'
                                          : 'Perlu ditingkatkan',
                                  style: TextStyle(
                                    color: _dark
                                        ? const Color(0xFFFFD98B)
                                        : const Color(0xFF98600C),
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          _formLabel('Ceritakan pengalamanmu'),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _reviewController,
                            style: TextStyle(color: _ink, fontSize: 13),
                            minLines: 4,
                            maxLines: 6,
                            decoration: _glassInputDecoration(
                              hint: 'Tulis ulasanmu dengan jujur dan jelas...',
                              icon: Icons.edit_note_rounded,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: OutlinedButton.icon(
                              onPressed: _saving ? null : _chooseReviewImage,
                              icon: const Icon(
                                Icons.add_photo_alternate_outlined,
                                size: 18,
                              ),
                              label: Text(
                                _pendingReviewImageBytes != null ||
                                        (_reviewImageUrl?.isNotEmpty == true)
                                    ? 'Ganti gambar ulasan'
                                    : 'Tambahkan gambar ke ulasan',
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _dark
                                    ? const Color(0xFFD8B4FE)
                                    : purple,
                                side: BorderSide(
                                  color: purple.withValues(alpha: .32),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                              ),
                            ),
                          ),
                          if (_pendingReviewImageBytes != null ||
                              (_reviewImageUrl?.isNotEmpty == true)) ...[
                            const SizedBox(height: 10),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: _pendingReviewImageBytes != null
                                  ? Image.memory(
                                      _pendingReviewImageBytes!,
                                      height: 155,
                                      width: 230,
                                      fit: BoxFit.cover,
                                    )
                                  : Image.network(
                                      _reviewImageUrl!,
                                      height: 155,
                                      width: 230,
                                      fit: BoxFit.cover,
                                    ),
                            ),
                            TextButton.icon(
                              onPressed: _saving
                                  ? null
                                  : () => setState(() {
                                        _pendingReviewImageBytes = null;
                                        _pendingReviewImageName = null;
                                        _reviewImageUrl = null;
                                      }),
                              icon: const Icon(Icons.delete_outline, size: 17),
                              label: const Text('Hapus gambar'),
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.redAccent,
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              if (_editingId != null)
                                TextButton(
                                  onPressed: _saving
                                      ? null
                                      : () => setState(() {
                                            _editingId = null;
                                            _reviewController.clear();
                                            _rating = 5;
                                            _reviewImageUrl = null;
                                            _pendingReviewImageBytes = null;
                                            _pendingReviewImageName = null;
                                          }),
                                  child: const Text('Batal'),
                                ),
                              const SizedBox(width: 8),
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFF956BEE),
                                      Color(0xFF6134B8),
                                      Color(0xFF496BCB),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(14),
                                  boxShadow: [
                                    BoxShadow(
                                      color: purple.withValues(alpha: .20),
                                      blurRadius: 15,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                child: FilledButton.icon(
                                  onPressed: _saving || _loading ? null : _save,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.transparent,
                                    disabledBackgroundColor: Colors.black12,
                                    shadowColor: Colors.transparent,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 17,
                                      vertical: 13,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  icon: _saving
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Icon(
                                          _editingId == null
                                              ? Icons.send_rounded
                                              : Icons.save_rounded,
                                          size: 17,
                                        ),
                                  label: Text(
                                    _saving
                                        ? 'Menyimpan...'
                                        : _editingId == null
                                            ? 'Kirim Ulasan'
                                            : 'Simpan Perubahan',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF9C72FF), Color(0xFF5A78DF)],
                            ),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: const Icon(
                            Icons.forum_rounded,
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
                                'Ulasan Pengunjung',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                  color: _ink,
                                ),
                              ),
                              Text(
                                'Cerita dan pengalaman komunitas',
                                style: TextStyle(fontSize: 10, color: _muted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    StreamBuilder<List<Map<String, dynamic>>>(
                      stream: _service.watchReviews(),
                      builder: (context, snapshot) {
                        if (snapshot.hasError) {
                          return _glassPanel(
                            padding: const EdgeInsets.all(17),
                            child: Text(
                              'Gagal memuat ulasan: ${snapshot.error}',
                              style: TextStyle(color: _muted),
                            ),
                          );
                        }
                        if (!snapshot.hasData) {
                          return const Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(
                              child: CircularProgressIndicator(color: purple),
                            ),
                          );
                        }
                        final rows = snapshot.data!;
                        if (rows.isEmpty) {
                          return _glassPanel(
                            padding: const EdgeInsets.symmetric(
                              vertical: 38,
                              horizontal: 22,
                            ),
                            child: Column(
                              children: [
                                Container(
                                  width: 62,
                                  height: 62,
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
                                    size: 31,
                                    color: purple,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Belum Ada Ulasan',
                                  style: TextStyle(
                                    color: _ink,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  'Jadilah yang pertama memberikan ulasan.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: _muted, fontSize: 11),
                                ),
                              ],
                            ),
                          );
                        }
                        return Column(
                          children: rows.map(_reviewCard).toList(),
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

  Widget _formLabel(String text) {
    return Text(
      text,
      style: TextStyle(
        color: _ink,
        fontSize: 12,
        fontWeight: FontWeight.w800,
      ),
    );
  }

  Widget _smallActionButton({
    required String tooltip,
    required IconData icon,
    required VoidCallback? onPressed,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(11),
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: purple.withValues(alpha: _dark ? .20 : .08),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: purple.withValues(alpha: .15)),
            ),
            child: Icon(
              icon,
              color: _dark ? const Color(0xFFD8B4FE) : purple,
              size: 18,
            ),
          ),
        ),
      ),
    );
  }
}
