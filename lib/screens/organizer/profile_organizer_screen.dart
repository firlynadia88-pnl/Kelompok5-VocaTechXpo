import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/app_appearance.dart';
import '../../services/profile_media_service.dart';
import '../../widgets/dana_wallet_card.dart';

/// Profile Organizer dengan susunan dan gaya visual yang mengikuti
/// halaman Profile Client: header, dompet, keuangan, aktivitas,
/// pengaturan tampilan, dan tombol keluar.
///
/// Data identitas dibaca dari tabel `profiles` berdasarkan user yang login.
/// Kolom yang digunakan: id, username, email, ukm, role, avatar_url.
class ProfileOrganizerScreen extends StatefulWidget {
  const ProfileOrganizerScreen({
    super.key,
    required this.onNavigate,
    required this.onLogout,
    required this.isDarkMode,
    required this.onThemeChanged,
  });

  /// Index menu OrganizerDashboardScreen:
  /// 0 Dashboard, 1 Control Center, 2 Produk, 3 Insight,
  /// 4 Rating & Ulasan, 5/6 Pesan, 7 Profile, 8 Pemesanan, 9 Transaksi.
  final ValueChanged<int> onNavigate;
  final VoidCallback onLogout;
  final bool isDarkMode;
  final ValueChanged<bool> onThemeChanged;

  @override
  State<ProfileOrganizerScreen> createState() =>
      _ProfileOrganizerScreenState();
}

class _ProfileOrganizerScreenState extends State<ProfileOrganizerScreen> {
  final SupabaseClient _supabase = Supabase.instance.client;

  static const Color _purple = Color(0xFF8B5CF6);
  static const Color _deepPurple = Color(0xFF6D28D9);

  bool _loading = true;
  String _fontFamily = AppAppearance.fontFamily.value;
  bool _uploadingAvatar = false;
  final ProfileMediaService _profileMediaService = ProfileMediaService();

  String _name = 'Organizer';
  String _email = '';
  String _ukm = '';
  String _role = 'Organizer';
  String? _avatarUrl;

  Color get _background =>
      widget.isDarkMode ? const Color(0xFF081225) : const Color(0xFFF8FAFF);
  Color get _surface =>
      widget.isDarkMode ? const Color(0xFF17263B) : Colors.white;
  Color get _surfaceSoft =>
      widget.isDarkMode ? const Color(0xFF1D2D45) : const Color(0xFFFCFBFF);
  Color get _text =>
      widget.isDarkMode ? const Color(0xFFF8FAFF) : const Color(0xFF111B45);
  Color get _muted =>
      widget.isDarkMode ? const Color(0xFFB8C5DB) : const Color(0xFF727D9B);
  Color get _border =>
      widget.isDarkMode ? const Color(0xFF34445F) : const Color(0xFFE5E4FA);

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }

    final metadata = user.userMetadata ?? <String, dynamic>{};
    var name = (metadata['username'] ??
            metadata['full_name'] ??
            metadata['name'] ??
            user.email?.split('@').first ??
            'Organizer')
        .toString();
    var email = user.email ?? '';
    var ukm = (metadata['ukm'] ?? '').toString();
    var role = (metadata['role'] ?? 'organizer').toString();
    String? avatar = metadata['avatar_url']?.toString();

    try {
      final row = await _supabase
          .from('profiles')
          .select('username, email, ukm, role, avatar_url')
          .eq('id', user.id)
          .maybeSingle();

      if (row != null) {
        final dbName = (row['username'] ?? '').toString().trim();
        final dbEmail = (row['email'] ?? '').toString().trim();
        final dbUkm = (row['ukm'] ?? '').toString().trim();
        final dbRole = (row['role'] ?? '').toString().trim();
        final dbAvatar = (row['avatar_url'] ?? '').toString().trim();

        if (dbName.isNotEmpty) name = dbName;
        if (dbEmail.isNotEmpty) email = dbEmail;
        if (dbUkm.isNotEmpty) ukm = dbUkm;
        if (dbRole.isNotEmpty) role = dbRole;
        if (dbAvatar.isNotEmpty) avatar = dbAvatar;
      }
    } catch (error) {
      debugPrint('Gagal memuat profil Organizer: $error');
    }

    if (!mounted) return;
    setState(() {
      _name = name;
      _email = email;
      _ukm = ukm;
      _role = _capitalize(role.isEmpty ? 'Organizer' : role);
      _avatarUrl = avatar;
      _loading = false;
    });
  }

  Future<void> _pickAndUploadAvatar() async {
    if (_uploadingAvatar) return;
    final user = _supabase.auth.currentUser;
    if (user == null) return;
    try {
      // file_picker v12+ memakai API statis FilePicker.pickFile().
      final file = await FilePicker.pickFile(type: FileType.image);
      if (file == null) return;

      final fileLength = await file.length();
      if (fileLength == null || fileLength <= 0) {
        throw Exception('Gambar tidak dapat dibaca. Pilih file lain.');
      }
      if (fileLength > 5 * 1024 * 1024) {
        throw Exception('Ukuran foto maksimal 5 MB.');
      }

      final bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        throw Exception('Gambar kosong atau gagal dibaca.');
      }
      setState(() => _uploadingAvatar = true);
      final url = await _profileMediaService.uploadAvatar(
        userId: user.id,
        bytes: bytes,
        fileName: file.name,
      );
      if (!mounted) return;
      setState(() => _avatarUrl = url);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Foto profil Organizer berhasil diperbarui.')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengunggah foto profil: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  String _capitalize(String value) {
    if (value.isEmpty) return value;
    return value[0].toUpperCase() + value.substring(1);
  }

  TextStyle _style({
    double size = 14,
    FontWeight weight = FontWeight.w500,
    Color? color,
    double? height,
  }) {
    return TextStyle(
      fontFamily: _fontFamily,
      fontSize: size,
      fontWeight: weight,
      color: color ?? _text,
      height: height,
    );
  }

  BoxDecoration _panelDecoration() {
    return BoxDecoration(
      color: _surface,
      borderRadius: BorderRadius.circular(19),
      border: Border.all(color: _border.withValues(alpha: widget.isDarkMode ? 0.95 : 0.8)),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: widget.isDarkMode ? 0.10 : 0.035),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }

  Widget _panel({
    required Widget child,
    EdgeInsets padding = const EdgeInsets.all(10),
  }) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: _panelDecoration(),
      child: child,
    );
  }

  Widget _sectionHeader(String title, {String? action}) {
    return Row(
      children: [
        Expanded(
          child: Text(title, style: _style(size: 16, weight: FontWeight.w800)),
        ),
        if (action != null)
          TextButton(
            onPressed: () => _showInfo(title, action),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text('Lihat Semua  ›',
                style: _style(size: 10, color: _muted)),
          ),
      ],
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        _circleButton(
          icon: Icons.arrow_back_rounded,
          tooltip: 'Kembali ke Dashboard',
          onTap: () => widget.onNavigate(0),
        ),
        const SizedBox(width: 14),
        Stack(
          clipBehavior: Clip.none,
          children: [
            CircleAvatar(
              radius: 38,
              backgroundColor: _deepPurple,
              backgroundImage: (_avatarUrl != null && _avatarUrl!.startsWith('http'))
                  ? NetworkImage(_avatarUrl!)
                  : null,
              child: (_avatarUrl == null || !_avatarUrl!.startsWith('http'))
                  ? const Icon(Icons.person_rounded,
                      size: 43, color: Colors.white)
                  : null,
            ),
            Positioned(
              right: -2,
              bottom: -2,
              child: Material(
                color: const Color(0xFF2563EB),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _uploadingAvatar ? null : _pickAndUploadAvatar,
                  child: Padding(
                    padding: const EdgeInsets.all(7),
                    child: _uploadingAvatar
                        ? const SizedBox(
                            width: 15,
                            height: 15,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.camera_alt_rounded,
                            size: 15, color: Colors.white),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: _style(size: 17, weight: FontWeight.w800, height: 1.2),
              ),
              const SizedBox(height: 6),
              Text(
                _email.isEmpty ? 'Email belum tersedia' : _email,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: _style(size: 12, color: _muted),
              ),
              const SizedBox(height: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: _purple.withValues(alpha: widget.isDarkMode ? 0.22 : 0.11),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'ORGANIZER',
                  style: _style(
                    size: 9,
                    weight: FontWeight.w800,
                    color: widget.isDarkMode ? const Color(0xFFD7C5FF) : _deepPurple,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _circleButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Material(
      color: _surface,
      shape: CircleBorder(side: BorderSide(color: _border, width: 1.2)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 38,
          height: 38,
          child: Tooltip(
            message: tooltip,
            child: Icon(icon, color: _text, size: 21),
          ),
        ),
      ),
    );
  }

  Widget _buildAccountInfo() {
    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader('Informasi Akun'),
          const SizedBox(height: 12),
          _infoRow(Icons.admin_panel_settings_outlined, 'Role', _role),
          Divider(height: 24, color: _border),
          _infoRow(Icons.groups_rounded, 'UKM / Kategori',
              _ukm.isEmpty ? 'Belum diisi' : _ukm),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(width: 2),
        Icon(icon, color: _purple, size: 22),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: _style(size: 11, color: _muted)),
              const SizedBox(height: 4),
              Text(value, style: _style(size: 13, weight: FontWeight.w700)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _walletCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 78),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: _surfaceSoft,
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
                  gradient: LinearGradient(
                    colors: [color.withValues(alpha: 0.95), color],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: Colors.white, size: 19),
              ),
              const Spacer(),
              Icon(Icons.chevron_right_rounded, color: _muted, size: 18),
            ],
          ),
          const SizedBox(height: 8),
          Text(title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _style(size: 10, weight: FontWeight.w600)),
          const SizedBox(height: 3),
          Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _style(size: 12, weight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }

  Widget _buildWallet() {
    return _panel(
      child: Column(
        children: [
          _sectionHeader(
            'Dompet Saya',
            action: 'Saldo dan riwayat dompet belum dihubungkan ke database.',
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final cards = [
                DanaWalletCard(isDark: widget.isDarkMode),
                _walletCard(
                  title: 'Koin VocaTech',
                  value: '0 Koin',
                  icon: Icons.monetization_on_rounded,
                  color: const Color(0xFFFFB52E),
                ),
                _walletCard(
                  title: 'Voucher Saya',
                  value: '0 Voucher',
                  icon: Icons.confirmation_num_rounded,
                  color: const Color(0xFFE65DBD),
                ),
              ];
              if (constraints.maxWidth < 470) {
                return Column(
                  children: [
                    Row(children: [
                      Expanded(child: cards[0]),
                      const SizedBox(width: 8),
                      Expanded(child: cards[1]),
                    ]),
                    const SizedBox(height: 8),
                    SizedBox(width: double.infinity, child: cards[2]),
                  ],
                );
              }
              return Row(children: [
                Expanded(child: cards[0]),
                const SizedBox(width: 9),
                Expanded(child: cards[1]),
                const SizedBox(width: 9),
                Expanded(child: cards[2]),
              ]);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildFinance() {
    return _panel(
      child: Column(
        children: [
          _sectionHeader(
            'Keuangan',
            action: 'Fitur Vpaylater belum terhubung ke layanan transaksi.',
          ),
          const SizedBox(height: 12),
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(15),
              onTap: () => _showInfo(
                'Vpaylater',
                'Fitur Vpaylater masih berupa informasi. Pengajuan cicilan dan transaksi belum diproses dari halaman ini.',
              ),
              child: Ink(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: widget.isDarkMode
                        ? const [
                            Color(0xFF7C35E8),
                            Color(0xFF5528B8),
                            Color(0xFF34269A),
                          ]
                        : const [
                            Color(0xFFF5EDFF),
                            Color(0xFFE8D9FF),
                            Color(0xFFDCCBFF),
                          ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                    color: widget.isDarkMode
                        ? const Color(0xFF9A79FF)
                        : const Color(0xFFDCCBFF),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            Color(0xFFF5E9FF),
                            Color(0xFFBCA4FF),
                            Color(0xFF8B5CF6),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(
                        Icons.account_balance_wallet_rounded,
                        size: 30,
                        color: Color(0xFF5723B8),
                      ),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Vpaylater',
                              style: _style(
                                size: 17,
                                weight: FontWeight.w800,
                                color: widget.isDarkMode
                                    ? Colors.white
                                    : const Color(0xFF682BC7),
                              )),
                          const SizedBox(height: 4),
                          Text(
                            'Cicilan Pasti 0% + Diskon Khusus untuk Organizer',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: _style(
                              size: 11,
                              color: widget.isDarkMode
                                  ? Colors.white.withValues(alpha: 0.88)
                                  : const Color(0xFF8172A8),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 5),
                    const Icon(Icons.arrow_forward_ios_rounded,
                        color: Color(0xFFD8CCFF), size: 16),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _activityCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required int menuIndex,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: () => widget.onNavigate(menuIndex),
        child: Ink(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _surfaceSoft,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: _border),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: widget.isDarkMode ? 0.22 : 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _style(size: 11, weight: FontWeight.w700)),
                    const SizedBox(height: 3),
                    Text(subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: _style(size: 9, color: _muted, height: 1.2)),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: _muted, size: 18),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActivities() {
    return _panel(
      child: Column(
        children: [
          _sectionHeader('Aktivitas Saya'),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth < 520 ? 1 : 2;
              final items = [
                _activityCard(
                  title: 'Kelola Booth',
                  subtitle: 'Atur denah dan booth event Anda',
                  icon: Icons.storefront_rounded,
                  color: const Color(0xFFB879F5),
                  menuIndex: 1,
                ),
                _activityCard(
                  title: 'Produk Saya',
                  subtitle: 'Kelola produk dan poster promosi',
                  icon: Icons.inventory_2_rounded,
                  color: const Color(0xFFFF6EAD),
                  menuIndex: 2,
                ),
                _activityCard(
                  title: 'Insight Penjualan',
                  subtitle: 'Lihat statistik dan performa',
                  icon: Icons.bar_chart_rounded,
                  color: const Color(0xFFFFB83D),
                  menuIndex: 3,
                ),
                _activityCard(
                  title: 'Rating & Ulasan',
                  subtitle: 'Lihat ulasan dari pengunjung',
                  icon: Icons.star_rounded,
                  color: const Color(0xFF9470F5),
                  menuIndex: 4,
                ),
              ];
              return GridView.count(
                crossAxisCount: columns,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 9,
                crossAxisSpacing: 9,
                childAspectRatio: columns == 1 ? 4.0 : 2.8,
                children: items,
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _settingRow({
    required IconData icon,
    required String title,
    required String subtitle,
    required Widget control,
  }) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: _purple.withValues(alpha: widget.isDarkMode ? 0.22 : 0.12),
            shape: BoxShape.circle,
            border: Border.all(color: _purple.withValues(alpha: 0.35)),
          ),
          child: Icon(icon, color: _purple, size: 22),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: _style(size: 12, weight: FontWeight.w800)),
              const SizedBox(height: 3),
              Text(subtitle, style: _style(size: 10, color: _muted)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        control,
      ],
    );
  }

  Widget _dropdown<T>({
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: _surfaceSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          items: items,
          onChanged: onChanged,
          dropdownColor: _surface,
          style: _style(size: 11, weight: FontWeight.w600),
          icon: Icon(Icons.keyboard_arrow_down_rounded, color: _muted),
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  Widget _buildSettings() {
    return Column(
      children: [
        _panel(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          child: _settingRow(
            icon: Icons.palette_rounded,
            title: 'Choose your mode',
            subtitle: 'Change the colors that appear in apps',
            control: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: _surfaceSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _border),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<bool>(
                  value: widget.isDarkMode,
                  isDense: true,
                  dropdownColor: _surface,
                  icon: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 17,
                    color: _muted,
                  ),
                  style: _style(size: 12, weight: FontWeight.w600),
                  borderRadius: BorderRadius.circular(12),
                  items: [
                    DropdownMenuItem(
                      value: false,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.wb_sunny_rounded,
                            size: 16,
                            color: Color(0xFFFFB020),
                          ),
                          const SizedBox(width: 6),
                          Text('Light', style: _style(size: 12)),
                        ],
                      ),
                    ),
                    DropdownMenuItem(
                      value: true,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.nightlight_round,
                            size: 16,
                            color: widget.isDarkMode
                                ? const Color(0xFFE0D7FF)
                                : const Color(0xFF5B6478),
                          ),
                          const SizedBox(width: 6),
                          Text('Dark', style: _style(size: 12)),
                        ],
                      ),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      widget.onThemeChanged(value);
                      AppAppearance.setDarkMode(value);
                    }
                  },
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        _panel(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          child: _settingRow(
            icon: Icons.text_fields_rounded,
            title: 'Choose your available font',
            subtitle: 'Set the font style in the application',
            control: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _surfaceSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _border),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _fontFamily,
                  isDense: true,
                  dropdownColor: _surface,
                  icon: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 17,
                    color: _muted,
                  ),
                  style: _style(size: 12, weight: FontWeight.w600),
                  borderRadius: BorderRadius.circular(12),
                  items: const [
                    DropdownMenuItem(value: 'Poppins', child: Text('Poppins')),
                    DropdownMenuItem(value: 'Roboto', child: Text('Roboto')),
                    DropdownMenuItem(value: 'Space Grotesk', child: Text('Space Grotesk')),
                    DropdownMenuItem(value: 'Californian', child: Text('Californian')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _fontFamily = value);
                      AppAppearance.setFontFamily(value);
                    }
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _showInfo(String title, String message) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _surface,
        title: Text(title, style: _style(size: 17, weight: FontWeight.w800)),
        content: Text(message, style: _style(size: 13, color: _muted)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('Mengerti', style: _style(color: _deepPurple)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Container(
        color: _background,
        alignment: Alignment.center,
        child: const CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(_purple),
        ),
      );
    }

    return Container(
      color: _background,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 650),
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 26),
              children: [
                _buildHeader(),
                const SizedBox(height: 20),
                _buildAccountInfo(),
                const SizedBox(height: 12),
                _buildWallet(),
                const SizedBox(height: 12),
                _buildFinance(),
                const SizedBox(height: 12),
                _buildActivities(),
                const SizedBox(height: 12),
                _buildSettings(),
                const SizedBox(height: 18),
                SizedBox(
                  height: 49,
                  child: OutlinedButton.icon(
                    onPressed: widget.onLogout,
                    icon: const Icon(Icons.logout_rounded,
                        color: Colors.redAccent, size: 19),
                    label: Text(
                      'Keluar (Log Out)',
                      style: _style(
                        size: 13,
                        weight: FontWeight.w800,
                        color: Colors.redAccent,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: widget.isDarkMode
                          ? const Color(0xFF200F20).withValues(alpha: 0.35)
                          : const Color(0xFFFFF7F7),
                      side: const BorderSide(
                          color: Color(0xFFFF343F), width: 1.2),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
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
}
