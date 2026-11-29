import 'dart:async';
import 'dart:ui';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:file_picker/file_picker.dart';

import '../../widgets/realistic_tree_3d_painter.dart';
import '../shared/chat_rooms_screen.dart';
import '../organizer/booth_onboarding_screen.dart';
import '../auth/login_screen.dart';
import 'rating_reviews_screen.dart';
import '../../services/booking_service.dart';
import '../../services/profile_media_service.dart';
import '../../config/app_appearance.dart';
import '../../widgets/notification_bell.dart';
import '../shared/notifications_screen.dart';
import 'client_orders_screen.dart';
import 'booking_payment_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with TickerProviderStateMixin {
  int _currentIndex = 0;
  int _selectedTabFilter = 0;
  int _currentBannerIndex = 0;
  int _currentPosterIndex = 0;

  bool _hasUnreadMessages = true;
  bool _isDarkMode = false;
  int _membershipTab = 0;
  String _selectedFont = 'Poppins';
  String _profileName = 'Pengguna Voca-TechXpo';
  String _profileEmail = '';
  String? _profileAvatarUrl;
  bool _uploadingProfileAvatar = false;
  final ProfileMediaService _profileMediaService = ProfileMediaService();

  late final AnimationController _shimmerController = AnimationController(
    duration: const Duration(seconds: 2),
    vsync: this,
  )..repeat();

  final List<Map<String, dynamic>> _incomingMessages = [
    {
      'sender': 'Panitia Expo 2026',
      'message': 'Halo tenant, mohon konfirmasi kehadiran pitching.',
      'time': '10:15',
    },
    {
      'sender': 'Klien - Budi Santoso',
      'message': 'Apakah stok Smart Hydroponic ready?',
      'time': '09:30',
    },
    {
      'sender': 'Organizer Utama',
      'message': 'Pemberitahuan: Setup booth dimulai pukul 08.00.',
      'time': 'Kemarin',
    },
  ];

  final PageController _bannerController = PageController();
  final PageController _posterController = PageController();

  Timer? _posterTimer;
  RealtimeChannel? _promotionChannel;
  RealtimeChannel? _eventChannel;
  RealtimeChannel? _heroBannerChannel;
  List<String> _heroBannerUrls = [];
  // Jika banner dari Organizer tersedia, tampilkan hanya banner tersebut.
  // Banner aset bawaan dipakai sebagai fallback saat belum ada banner upload.
  int get _visibleHeroBannerCount =>
      _heroBannerUrls.isNotEmpty ? _heroBannerUrls.length : _bannerImages.length;

  List<Map<String, dynamic>> _uploadedEvents = [];
  Map<String, dynamic>? _selectedClientEvent;
  String? _selectedClientLayoutItem;
  final BookingService _bookingService = BookingService();
  Set<String> _bookedClientItems = <String>{};
  Set<String> _pendingClientItems = <String>{};
  RealtimeChannel? _bookingChannel;

  List<Map<String, dynamic>> get _filteredUploadedEvents {
    final section = _selectedTabFilter == 0 ? 'unggulan' : 'ukm_startup';
    return _uploadedEvents.where((event) =>
      (event['display_section'] ?? 'ukm_startup').toString() == section &&
      (event['poster_url'] ?? '').toString().trim().isNotEmpty
    ).toList();
  }

  int get _visiblePosterCount {
    if (_uploadedEvents.isEmpty) return _posterImages.length;
    return _filteredUploadedEvents.isEmpty ? 1 : _filteredUploadedEvents.length;
  }

  Future<void> _loadHeroBanners() async {
    try {
      final rows = await Supabase.instance.client
          .from('hero_banners')
          .select('image_url')
          .eq('is_active', true)
          .order('created_at', ascending: true);

      final urls = (rows as List)
          .map((row) => (row['image_url'] ?? '').toString().trim())
          .where((url) => url.isNotEmpty)
          .toList();

      if (!mounted) return;
      setState(() {
        _heroBannerUrls = urls;
        _currentBannerIndex = 0;
      });
      if (_bannerController.hasClients) {
        _bannerController.jumpToPage(0);
      }
    } catch (e) {
      // Jika tabel belum dimigrasikan, banner bawaan tetap ditampilkan.
      debugPrint('Gagal memuat banner utama: $e');
    }
  }

  Future<void> _loadUploadedEvents() async {
    try {
      final rows = await Supabase.instance.client
          .from('booth_events')
          .select('id, owner_id, event_name, category, event_date, booth_count, location, price, description, poster_url, display_section, ukm_name, layout_config, status, created_at')
          .order('created_at', ascending: true);
      if (!mounted) return;
      setState(() {
        _uploadedEvents = (rows as List)
            .map((row) => Map<String, dynamic>.from(row as Map))
            .where((event) => (event['poster_url'] ?? '').toString().trim().isNotEmpty)
            .toList();
        _currentPosterIndex = 0;
      });
      if (_posterController.hasClients) _posterController.jumpToPage(0);
    } catch (e) {
      debugPrint('Gagal memuat poster event: $e');
    }
  }

  final List<String> _bannerImages = [
    'assets/images/banner_1.PNG',
    'assets/images/banner_2.PNG',
    'assets/images/banner_3.PNG',
  ];

  final List<String> _posterImages = [
    'assets/images/poster_tenant_sanggar.png',
    'assets/images/poster_umkm_pom.jpeg',
    'assets/images/poster_bisnis_fest.jpeg',
  ];

  List<Map<String, dynamic>> _boothList = [
    {
      'title': 'Pastry Larana Booth',
      'category': 'Kuliner & F&B',
      'owner': 'UKM IECLOP',
      'price': 'Rp 10.000',
      'badge': 'Promo Hangat',
      'image': 'assets/images/Promo_Booth_Kue_Larana.png',
    },
    {
      'title': 'Open Koperasi Booth',
      'category': 'Koperasi UKM',
      'owner': 'UKM LDK-Fordima',
      'price': 'Rp 10.000',
      'badge': '',
      'image': 'assets/images/Poster_Promosi_Open_Koperasi.png',
    },
  ];

  @override
  void initState() {
    super.initState();
    _isDarkMode = AppAppearance.isDarkMode.value;
    _selectedFont = AppAppearance.fontFamily.value;
    _loadClientProfile();
    _loadPromotionsFromSupabase();
    _loadUploadedEvents();
    _loadHeroBanners();
    _eventChannel = Supabase.instance.client
        .channel('client-booth-events-live')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'booth_events',
          callback: (_) => _loadUploadedEvents(),
        )
        .subscribe();
    _bookingChannel = Supabase.instance.client
        .channel('client-event-bookings-live')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'event_bookings',
          callback: (_) {
            final eventId = _selectedClientEvent?['id']?.toString();
            if (eventId != null) _loadClientBookingPositions(eventId);
          },
        )
        .subscribe();
    _heroBannerChannel = Supabase.instance.client
        .channel('client-hero-banners-live')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'hero_banners',
          callback: (_) => _loadHeroBanners(),
        )
        .subscribe();
    _promotionChannel = Supabase.instance.client
        .channel('client-promotions-live')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'promotions',
          callback: (_) => _loadPromotionsFromSupabase(),
        )
        .subscribe();
    _posterTimer = Timer.periodic(const Duration(milliseconds: 3500), (timer) {
      if (_posterController.hasClients) {
        int nextPage = _currentPosterIndex + 1;
        if (nextPage >= _visiblePosterCount) {
          nextPage = 0;
        }
        _posterController.animateToPage(
          nextPage,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  Future<void> _loadClientProfile() async {
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) return;
    var name = (user.userMetadata?['username'] ??
            user.userMetadata?['full_name'] ??
            user.email?.split('@').first ??
            'Pengguna Voca-TechXpo')
        .toString();
    var email = user.email ?? '';
    String? avatar = user.userMetadata?['avatar_url']?.toString();
    try {
      final row = await Supabase.instance.client
          .from('profiles')
          .select('username,email,avatar_url')
          .eq('id', user.id)
          .maybeSingle();
      if (row != null) {
        final dbName = (row['username'] ?? '').toString().trim();
        final dbEmail = (row['email'] ?? '').toString().trim();
        final dbAvatar = (row['avatar_url'] ?? '').toString().trim();
        if (dbName.isNotEmpty) name = dbName;
        if (dbEmail.isNotEmpty) email = dbEmail;
        if (dbAvatar.isNotEmpty) avatar = dbAvatar;
      }
    } catch (error) {
      debugPrint('Gagal memuat profil Client: $error');
    }
    if (!mounted) return;
    setState(() {
      _profileName = name;
      _profileEmail = email;
      _profileAvatarUrl = avatar;
    });
  }

  Future<void> _pickAndUploadClientAvatar() async {
    if (_uploadingProfileAvatar) return;
    final user = Supabase.instance.client.auth.currentUser;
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
      setState(() => _uploadingProfileAvatar = true);
      final url = await _profileMediaService.uploadAvatar(
        userId: user.id,
        bytes: bytes,
        fileName: file.name,
      );
      if (!mounted) return;
      setState(() => _profileAvatarUrl = url);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Foto profil berhasil diperbarui.')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengunggah foto profil: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingProfileAvatar = false);
    }
  }

  Future<void> _loadPromotionsFromSupabase() async {
    try {
      final rows = await Supabase.instance.client
          .from('promotions')
          .select('title, banner_url, owner_id, ukm')
          .eq('is_active', true)
          .order('created_at', ascending: false);
      final loaded = (rows as List)
          .map<Map<String, dynamic>>((row) {
            final item = Map<String, dynamic>.from(row as Map);
            return {
              'title': (item['title'] ?? 'Promosi Organizer').toString(),
              'category': 'Promosi Spesial',
              'owner': (item['ukm'] ?? 'Organizer Voca-TechXpo').toString(),
              'price': '',
              'badge': 'Promosi Spesial',
              'image': (item['banner_url'] ?? '').toString(),
              'isNetwork': true,
            };
          })
          .where((item) => (item['image'] as String).isNotEmpty)
          .toList();
      if (!mounted || loaded.isEmpty) return;
      setState(() => _boothList = loaded);
    } catch (_) {
      // Jika tabel/bucket belum disiapkan, dashboard tetap memakai konten demo.
    }
  }

  @override
  void dispose() {
    _bannerController.dispose();
    _posterController.dispose();
    _shimmerController.dispose();
    _posterTimer?.cancel();
    final channel = _promotionChannel;
    if (channel != null) {
      Supabase.instance.client.removeChannel(channel);
    }
    final eventChannel = _eventChannel;
    if (eventChannel != null) {
      Supabase.instance.client.removeChannel(eventChannel);
    }
    final bookingChannel = _bookingChannel;
    if (bookingChannel != null) {
      Supabase.instance.client.removeChannel(bookingChannel);
    }
    final heroBannerChannel = _heroBannerChannel;
    if (heroBannerChannel != null) {
      Supabase.instance.client.removeChannel(heroBannerChannel);
    }
    super.dispose();
  }

  void _handleLogout(BuildContext context) async {
    try {
      await Supabase.instance.client.auth.signOut();
    } catch (_) {}

    if (mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    }
  }

  void _openNotifications() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NotificationCenterScreen(
          isOrganizer: false,
          isDarkMode: _isDarkMode,
          onNotificationSelected: _handleNotificationSelected,
        ),
      ),
    );
  }

  void _handleNotificationSelected(Map<String, dynamic> notification) {
    final type = (notification['notification_type'] ?? '').toString();
    final int targetIndex;
    if (type.startsWith('chat_')) {
      targetIndex = 2;
    } else if (type.startsWith('booking_') || type == 'payment_status') {
      targetIndex = 4;
    } else if (type.startsWith('review_')) {
      targetIndex = 97;
    } else {
      targetIndex = 0;
    }
    if (!mounted) return;
    setState(() => _currentIndex = targetIndex);
  }

  @override
  Widget build(BuildContext context) {
    final bool isDesktop = MediaQuery.sizeOf(context).width > 900;

    final Color bgColor = _isDarkMode
        ? const Color(0xFF0F172A)
        : const Color(0xFFF8FAFC);
    final Color cardColor = _isDarkMode
        ? const Color(0xFF1E293B)
        : Colors.white;
    final Color textColor = _isDarkMode
        ? Colors.white
        : const Color(0xFF1E293B);
    final Color searchBgColor = _isDarkMode
        ? const Color(0xFF334155)
        : const Color(0xFFF1F5F9);

    return Scaffold(
      backgroundColor: bgColor,
      drawer: isDesktop ? null : _buildSidebarContent(context, isMobile: true),
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(70),
        child: Container(
          decoration: BoxDecoration(
            color: cardColor,
            border: Border(
              bottom: BorderSide(color: Colors.grey.withOpacity(0.2), width: 1),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.03),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 12.0,
              ),
              child: Row(
                children: [
                  if (!isDesktop) ...[
                    Builder(
                      builder: (context) => IconButton(
                        icon: Icon(Icons.menu_rounded, color: textColor),
                        onPressed: () => Scaffold.of(context).openDrawer(),
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                  Text(
                    'VOCA-TECHXPO',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                      color: textColor,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    width: isDesktop ? 260 : 130,
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: searchBgColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.withOpacity(0.2)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.search, color: Colors.grey, size: 16),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            onChanged: (val) {},
                            style: TextStyle(color: textColor, fontSize: 12),
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              hintText: 'Cari ...',
                              hintStyle: TextStyle(
                                color: Colors.black38,
                                fontSize: 12,
                              ),
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  NotificationBell(onPressed: _openNotifications, isDarkMode: _isDarkMode),
                  const SizedBox(width: 10),
                  if (isDesktop) ...[
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          _isDarkMode = !_isDarkMode;
                        });
                        AppAppearance.setDarkMode(_isDarkMode);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: searchBgColor,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.grey.withOpacity(0.2),
                          ),
                        ),
                        child: Icon(
                          _isDarkMode
                              ? Icons.dark_mode_rounded
                              : Icons.light_mode_rounded,
                          color: textColor,
                          size: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  GestureDetector(
                    onTap: () => setState(() => _currentIndex = 1),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _currentIndex == 1
                            ? Color(0xFF8B5CF6).withOpacity(0.2)
                            : searchBgColor,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _currentIndex == 1
                              ? const Color(0xFF8B5CF6)
                              : Colors.transparent,
                        ),
                      ),
                      child: Icon(
                        Icons.person_outline,
                        color: _currentIndex == 1
                            ? const Color(0xFF8B5CF6)
                            : textColor,
                        size: 18,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: Row(
        children: [
          if (isDesktop)
            SizedBox(
              width: 260,
              child: _buildSidebarContent(context, isMobile: false),
            ),
          Expanded(child: _getSelectedBodyContent()),
        ],
      ),
    );
  }

  Widget _getSelectedBodyContent() {
    switch (_currentIndex) {
      case 0:
        return _buildHomeContent(MediaQuery.sizeOf(context).width > 900);
      case 1:
        return _buildProfileContent(context);
      case 2:
      case 3:
        return ChatRoomsScreen(
          isOrganizer: false,
          onBack: () {
            if (!mounted) return;
            setState(() => _currentIndex = 0);
          },
        );
      case 4:
        return _buildClientOrdersPage();
      case 5:
        return _buildClientEventDetailPage();
      case 97:
        return _buildClientRatingPage();
      default:
        return _buildHomeContent(MediaQuery.sizeOf(context).width > 900);
    }
  }

  Widget _buildSidebarContent(BuildContext context, {required bool isMobile}) {
    return Container(
      color: const Color(0xFF581C87),
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isMobile) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          const Text(
            'Menu',
            style: TextStyle(
              fontSize: 11,
              color: Colors.white60,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 12),
          _buildDrawerItem(0, Icons.home_rounded, 'Dashboard', isMobile),
          const SizedBox(height: 8),
          _buildDrawerItem(
            4,
            Icons.receipt_long_rounded,
            'Pesanan Saya',
            isMobile,
          ),
          const SizedBox(height: 8),
          _buildDrawerItem(
            97,
            Icons.star_border_rounded,
            'Rating & Ulasan',
            isMobile,
          ),
          const SizedBox(height: 24),
          Divider(color: Colors.white.withOpacity(0.2), thickness: 1),
          const SizedBox(height: 16),
          const Text(
            'Komunikasi & Layanan',
            style: TextStyle(
              fontSize: 11,
              color: Colors.white60,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 12),
          _buildDrawerItem(
            2,
            Icons.forum_rounded,
            'Pesan',
            isMobile,
            showRedDot: _hasUnreadMessages,
          ),
          const SizedBox(height: 24),
          Divider(color: Colors.white.withOpacity(0.2), thickness: 1),
          const SizedBox(height: 16),
          const Text(
            'Akun',
            style: TextStyle(
              fontSize: 11,
              color: Colors.white60,
              letterSpacing: 1.1,
            ),
          ),
          const SizedBox(height: 12),
          _buildDrawerItem(
            1,
            Icons.person_outline_rounded,
            'Profile',
            isMobile,
          ),
          const SizedBox(height: 8),
          _buildDrawerItem(
            95,
            Icons.logout_rounded,
            'Keluar',
            isMobile,
            isLogout: true,
          ),
        ],
      ),
    );
  }

  Widget _buildDrawerItem(
    int index,
    IconData icon,
    String label,
    bool isMobile, {
    bool hasDropdown = false,
    bool isLogout = false,
    bool showRedDot = false,
  }) {
    bool isSelected = (_currentIndex == index);
    return GestureDetector(
      onTap: () {
        if (isLogout) {
          _handleLogout(context);
          return;
        }
        if ((index >= 0 && index <= 4) || index == 97) {
          setState(() {
            _currentIndex = index;
            if (index == 2) {
              _hasUnreadMessages = false;
            }
          });
        }
        if (isMobile) {
          Navigator.pop(context);
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeInOut,
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : const [],
        ),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: isSelected ? const Color(0xFF2E1065) : Colors.white70,
                ),
                if (showRedDot)
                  Positioned(
                    right: -2,
                    top: -3,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Colors.redAccent,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? const Color(0xFF2E1065) : Colors.white,
                ),
              ),
            ),
            if (hasDropdown)
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 16,
                color: Colors.white70,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildChatOrganizerContent() {
    final Color cardColor = _isDarkMode
        ? const Color(0xFF1E293B)
        : Colors.white;
    final Color textColor = _isDarkMode
        ? Colors.white
        : const Color(0xFF1E293B);

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Chat',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Kelola komunikasi langsung dengan panitia event dan calon pembeli/klien booth Anda.',
            style: TextStyle(fontSize: 13, color: Colors.grey),
          ),
          const SizedBox(height: 20),
          Expanded(
            child: ListView.builder(
              itemCount: _incomingMessages.length,
              itemBuilder: (context, index) {
                final chat = _incomingMessages[index];
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.grey.withOpacity(0.15)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.02),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      const CircleAvatar(
                        backgroundColor: Color(0xFF8B5CF6),
                        child: Icon(Icons.person, color: Colors.white),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  chat['sender']!,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: textColor,
                                  ),
                                ),
                                Text(
                                  chat['time']!,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              chat['message']!,
                              style: TextStyle(
                                fontSize: 12,
                                color: _isDarkMode
                                    ? Colors.white70
                                    : Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChatbotAIContent() {
    final Color cardColor = _isDarkMode
        ? const Color(0xFF1E293B)
        : Colors.white;
    final Color textColor = _isDarkMode
        ? Colors.white
        : const Color(0xFF1E293B);
    final Color chatBubbleColor = _isDarkMode
        ? const Color(0xFF334155)
        : const Color(0xFFF1F5F9);

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'AI Chatbot Assistant',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Tanyakan seputar panduan pameran, tips promosi UMKM, atau bantuan teknis booth.',
            style: TextStyle(fontSize: 13, color: Colors.grey),
          ),
          const SizedBox(height: 20),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.withOpacity(0.15)),
              ),
              child: Column(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: chatBubbleColor,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Halo! Ada yang bisa saya bantu terkait persiapan booth atau informasi event Voca-techXpo 2026?',
                          style: TextStyle(fontSize: 13, color: textColor),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          style: TextStyle(color: textColor, fontSize: 12),
                          decoration: InputDecoration(
                            hintText: 'Ketik pesan ke AI Assistant...',
                            hintStyle: const TextStyle(fontSize: 12),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide.none,
                            ),
                            filled: true,
                            fillColor: chatBubbleColor,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        onPressed: () {},
                        icon: const Icon(
                          Icons.send_rounded,
                          color: Color(0xFF8B5CF6),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openClientEventDetail(Map<String, dynamic> event) {
    final config = event['layout_config'];
    final layout = config is Map ? Map<String, dynamic>.from(config) : <String, dynamic>{};
    final available = (layout['available_items'] is List)
        ? (layout['available_items'] as List).map((e) => e.toString()).toList()
        : <String>[];
    setState(() {
      _selectedClientEvent = Map<String, dynamic>.from(event);
      final label = (layout['item_label'] ?? (layout['layout_type'] == 'seating' ? 'seat' : 'booth')).toString();
      final prefix = label == 'seat' ? 'K' : 'B';
      _selectedClientLayoutItem = available.isNotEmpty ? '$prefix${available.first.replaceAll(RegExp(r'[^0-9]'), '')}' : null;
      _currentIndex = 5;
    });
    _loadClientBookingPositions((event['id'] ?? '').toString());
  }

  Future<void> _loadClientBookingPositions(String eventId) async {
    try {
      final rows = await _bookingService.fetchEventBookingPositions(eventId);
      final approved = <String>{};
      final pending = <String>{};
      for (final row in rows) {
        final code = (row['item_code'] ?? '').toString();
        final status = (row['booking_status'] ?? '').toString();
        if (code.isEmpty) continue;
        if (status == 'approved') approved.add(code);
        if (status == 'pending') pending.add(code);
      }
      if (!mounted) return;
      setState(() {
        _bookedClientItems = approved;
        _pendingClientItems = pending;
        if (_selectedClientLayoutItem != null &&
            (_bookedClientItems.contains(_selectedClientLayoutItem) ||
             _pendingClientItems.contains(_selectedClientLayoutItem))) {
          _selectedClientLayoutItem = null;
        }
      });
    } catch (e) {
      debugPrint('Gagal memuat status posisi tenant: $e');
    }
  }

  Future<void> _submitClientBooking() async {
    final event = _selectedClientEvent;
    final itemCode = _selectedClientLayoutItem;
    if (event == null || itemCode == null) return;
    final eventId = (event['id'] ?? '').toString();
    final organizerId = (event['owner_id'] ?? '').toString();
    if (eventId.isEmpty || organizerId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Data event atau organizer tidak lengkap.')),
      );
      return;
    }
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Silakan login terlebih dahulu.')),
      );
      return;
    }
    final metadata = user.userMetadata ?? <String, dynamic>{};
    String clientName = (metadata['full_name'] ?? metadata['name'] ??
        user.email?.split('@').first ?? 'Client').toString();
    try {
      final profile = await Supabase.instance.client.from('profiles')
          .select('username').eq('id', user.id).maybeSingle();
      clientName = (profile?['username'] ?? clientName).toString();
    } catch (_) {}
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Konfirmasi posisi $itemCode'),
        content: Text(
          'Kamu akan memesan posisi $itemCode untuk event '
          '${event['event_name'] ?? 'Voca-TechXpo'}. '
          'Setelah pesanan dibuat, lanjutkan ke halaman pembayaran DANA.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Periksa lagi'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF581C87),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Konfirmasi Pesanan'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final rawPrice = (event['price'] ?? '0').toString();
      final amount = int.tryParse(
            rawPrice.replaceAll(RegExp(r'[^0-9]'), ''),
          ) ?? 0;
      final booking = await _bookingService.createBooking(
        eventId: eventId,
        organizerId: organizerId,
        itemCode: itemCode,
        itemType: itemCode.startsWith('K') ? 'seat' : 'booth',
        amount: amount,
        clientName: clientName,
        clientEmail: user.email,
        paymentMethod: 'DANA',
        paymentNote: 'Menunggu pembayaran melalui kanal resmi DANA.',
      );
      if (!mounted) return;
      setState(() => _selectedClientLayoutItem = null);
      await _loadClientBookingPositions(eventId);
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => BookingPaymentScreen(
            booking: booking,
            event: event,
            isDarkMode: _isDarkMode,
            onViewOrders: () {
              Navigator.pop(context);
              if (mounted) setState(() => _currentIndex = 4);
            },
          ),
        ),
      );
      if (mounted) {
        await _loadClientBookingPositions(eventId);
        setState(() => _currentIndex = 4);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Pemesanan gagal: $e')),
        );
      }
      await _loadClientBookingPositions(eventId);
    }
  }

  String _clientMoneyLabel(dynamic raw) {
    final value = (raw ?? '').toString().trim();
    if (value.isEmpty || value.toLowerCase() == 'gratis' || value == '0') return 'Gratis';
    if (value.toLowerCase().startsWith('rp')) return value;
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return value;
    final number = int.tryParse(digits);
    if (number == null) return value;
    final formatted = number.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => '.',
    );
    return 'Rp$formatted';
  }

  bool _clientIsSeatCategory(String category) {
    final normalized = category.trim().toLowerCase();
    return normalized == 'musik' ||
        normalized == 'teater' ||
        normalized == 'seminar';
  }

  Set<int> _clientAvailableNumbers(dynamic rawItems) {
    if (rawItems is! List) return <int>{};
    return rawItems
        .map((item) {
          final digits = item.toString().replaceAll(RegExp(r'[^0-9]'), '');
          return int.tryParse(digits);
        })
        .whereType<int>()
        .toSet();
  }

  Widget _clientBoothTile(
    int number,
    int count,
    Set<int> availableItems,
    String? selectedItem,
  ) {
    if (number > count) return const SizedBox.shrink();
    final itemId = 'B$number';
    final isBooked = _bookedClientItems.contains(itemId);
    final isPending = _pendingClientItems.contains(itemId);
    final isAvailable = availableItems.contains(number) && !isBooked && !isPending;
    final isSelected = selectedItem == itemId;
    final base = isBooked
        ? Colors.black
        : isPending
            ? const Color(0xFFD97706)
            : isAvailable
                ? const Color(0xFF7C3AED)
                : const Color(0xFF9CA3AF);

    return InkWell(
      borderRadius: BorderRadius.circular(7),
      onTap: isAvailable
          ? () => setState(() => _selectedClientLayoutItem = itemId)
          : null,
      child: SizedBox(
        width: 47,
        height: 54,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 8,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [base.withValues(alpha: .65), base],
                ),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(4),
                ),
              ),
            ),
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isBooked
                        ? const [Color(0xFF111111), Color(0xFF000000)]
                        : isPending
                            ? const [Color(0xFFFFE7B3), Color(0xFFFBBF24)]
                            : isAvailable
                                ? const [Color(0xFFEDE4FF), Color(0xFFC4B5FD)]
                                : const [Color(0xFFE5E7EB), Color(0xFFCBD5E1)],
                  ),
                  border: Border.all(
                    color: isSelected
                        ? const Color(0xFF4C1D95)
                        : base,
                    width: isSelected ? 2.2 : 1.2,
                  ),
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(4),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: .18),
                      blurRadius: 3,
                      offset: const Offset(2, 3),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.storefront_rounded,
                      size: 16,
                      color: isBooked ? Colors.white : isPending
                          ? const Color(0xFF92400E)
                          : isAvailable ? const Color(0xFF581C87) : const Color(0xFF6B7280),
                    ),
                    Text(
                      itemId,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        color: isBooked ? Colors.white : isPending
                            ? const Color(0xFF92400E)
                            : isAvailable ? const Color(0xFF581C87) : const Color(0xFF6B7280),
                      ),
                    ),
                    if (isSelected)
                      const Icon(
                        Icons.check_circle,
                        size: 10,
                        color: Color(0xFF4C1D95),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _clientLivingTree({double size = 28}) {
    return SizedBox(
      width: size + 22,
      height: size * 1.48,
      child: CustomPaint(
        painter: RealisticTree3DPainter(),
        isComplex: true,
        willChange: false,
      ),
    );
  }

  Widget _buildClient3DBoothMap(
    int count,
    Set<int> availableItems,
    String? selectedItem,
  ) {
    Widget booth(int number) => _clientBoothTile(
          number,
          count,
          availableItems,
          selectedItem,
        );

    Widget boothRow(List<int> numbers) => Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final number in numbers)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 3,
                ),
                child: booth(number),
              ),
          ],
        );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFE8F5E9),
            Color(0xFFDCEFE0),
            Color(0xFFF3F4F6),
          ],
        ),
        border: Border.all(color: const Color(0xFFB7D9BE)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 7,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFAFAFA), Color(0xFFE5E7EB)],
              ),
              border: Border.all(
                color: const Color(0xFF64748B),
                width: 1.5,
              ),
              borderRadius: BorderRadius.circular(5),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 4,
                  offset: Offset(3, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF6D28D9), Color(0xFF4C1D95)],
                    ),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'PANGGUNG / AREA BELAKANG',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: .6,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  height: 72,
                  width: double.infinity,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    border: Border.all(color: const Color(0xFF94A3B8)),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.account_balance_rounded,
                        color: Color(0xFF64748B),
                        size: 24,
                      ),
                      SizedBox(height: 3),
                      Text(
                        'AREA GEDUNG / RUANG BELAJAR',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF475569),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 5),
                Container(
                  height: 27,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0),
                    border: Border.all(color: const Color(0xFF94A3B8)),
                  ),
                  child: const Text(
                    'LOBI',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF475569),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Column(
                children: [
                  for (var number = 19; number <= 22; number++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: booth(number),
                    ),
                ],
              ),
              Expanded(
                child: Column(
                  children: [
                    boothRow([9, 10, 11]),
                    Container(
                      height: 44,
                      margin: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFD6E8F9), Color(0xFFB7D5F0)],
                        ),
                        border: Border.all(color: const Color(0xFF8AAFCF)),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        'JALUR UTAMA',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF315C80),
                        ),
                      ),
                    ),
                    boothRow([12, 13, 14]),
                  ],
                ),
              ),
              Column(
                children: [
                  for (var number = 1; number <= 2; number++)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: booth(number),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _clientLivingTree(size: 30),
              booth(15),
              booth(16),
              booth(17),
              booth(18),
              _clientLivingTree(size: 34),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _clientLivingTree(size: 28),
              booth(8),
              booth(7),
              booth(6),
              _clientLivingTree(size: 28),
            ],
          ),
          const SizedBox(height: 3),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _clientLivingTree(size: 28),
              booth(5),
              booth(4),
              booth(3),
              _clientLivingTree(size: 28),
            ],
          ),
          const SizedBox(height: 5),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFFD6E8F9),
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: const Color(0xFF8AAFCF)),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.directions_walk_rounded,
                  size: 14,
                  color: Color(0xFF315C80),
                ),
                SizedBox(width: 5),
                Text(
                  'PINTU MASUK / JALUR PENGUNJUNG',
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF315C80),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          if (count > 22)
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 5,
              runSpacing: 5,
              children: [
                for (var number = 23; number <= count; number++)
                  booth(number),
              ],
            ),
          const SizedBox(height: 4),
          const Text(
            '🌳 Pohon taman   ·   Booth 3D   ·   Lorong pengunjung',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 9,
              color: Color(0xFF47734D),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _clientSeatTile(
    int number,
    Set<int> availableItems,
    String? selectedItem,
  ) {
    final itemId = 'K$number';
    final isBooked = _bookedClientItems.contains(itemId);
    final isPending = _pendingClientItems.contains(itemId);
    final isAvailable = availableItems.contains(number) && !isBooked && !isPending;
    final isSelected = selectedItem == itemId;

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: isAvailable
          ? () => setState(() => _selectedClientLayoutItem = itemId)
          : null,
      child: Container(
        constraints: const BoxConstraints(minHeight: 42),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF7C3AED)
              : isBooked
                  ? Colors.black
                  : isPending
                      ? const Color(0xFFFBBF24)
                      : isAvailable
                          ? const Color(0xFFEDE4FF)
                          : const Color(0xFFE5E7EB),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF4C1D95)
                : isBooked
                    ? Colors.black
                    : isPending
                        ? const Color(0xFFD97706)
                        : isAvailable
                            ? const Color(0xFF8050F6)
                            : const Color(0xFF9CA3AF),
            width: isSelected ? 2 : 1.2,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.event_seat_rounded,
              size: 16,
              color: isSelected
                  ? Colors.white
                  : isBooked
                      ? Colors.white
                      : isPending
                          ? const Color(0xFF92400E)
                          : isAvailable ? const Color(0xFF581C87) : const Color(0xFF8A8A95),
            ),
            const SizedBox(height: 2),
            Text(
              itemId,
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w900,
                color: isSelected
                    ? Colors.white
                    : isBooked
                        ? Colors.white
                        : isPending
                            ? const Color(0xFF92400E)
                            : isAvailable ? const Color(0xFF581C87) : const Color(0xFF777783),
              ),
            ),
            Text(
              isBooked ? 'Terjual' : isPending ? 'Pending' : isAvailable ? 'Tersedia' : 'Ditutup',
              style: TextStyle(
                fontSize: 7,
                color: isSelected
                    ? Colors.white70
                    : isBooked
                        ? Colors.white
                        : isPending
                            ? const Color(0xFF92400E)
                            : isAvailable ? const Color(0xFF581C87) : const Color(0xFF777783),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClientSeatingMap(Set<int> availableItems, String? selectedItem) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: 680,
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    children: List.generate(10, (rowIndex) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: Row(
                          children: List.generate(5, (columnIndex) {
                            final number = rowIndex * 10 + columnIndex + 1;
                            return Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                ),
                                child: _clientSeatTile(
                                  number,
                                  availableItems,
                                  selectedItem,
                                ),
                              ),
                            );
                          }),
                        ),
                      );
                    }),
                  ),
                ),
                Container(
                  width: 24,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    children: [
                      for (var row = 0; row < 10; row++)
                        Container(
                          height: 49,
                          margin: const EdgeInsets.only(bottom: 7),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _isDarkMode
                                ? const Color(0xFF34445A)
                                : const Color(0xFFE7DDF8),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: const Icon(
                            Icons.more_vert,
                            size: 13,
                            color: Color(0xFF581C87),
                          ),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    children: List.generate(10, (rowIndex) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 7),
                        child: Row(
                          children: List.generate(5, (columnIndex) {
                            final number = rowIndex * 10 + columnIndex + 6;
                            return Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 2,
                                ),
                                child: _clientSeatTile(
                                  number,
                                  availableItems,
                                  selectedItem,
                                ),
                              ),
                            );
                          }),
                        ),
                      );
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Center(
              child: Text(
                'LORONG TENGAH',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                  color: Color(0xFF581C87),
                  letterSpacing: 1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildClientEventDetailPage() {
    final event = _selectedClientEvent;
    if (event == null) {
      return _buildHomeContent(MediaQuery.sizeOf(context).width > 900);
    }

    final configRaw = event['layout_config'];
    final config = configRaw is Map
        ? Map<String, dynamic>.from(configRaw)
        : <String, dynamic>{};
    final category = (event['category'] ?? '').toString();
    final configuredLayoutType = (config['layout_type'] ?? 'booth').toString();
    final isSeating = _clientIsSeatCategory(category) ||
        configuredLayoutType == 'seating';
    final count = isSeating
        ? 100
        : (int.tryParse(
                  (config['item_count'] ?? event['booth_count'] ?? 20)
                      .toString(),
                ) ??
                20)
            .clamp(1, 200)
            .toInt();
    final availableItems = _clientAvailableNumbers(config['available_items']);
    final location = (event['location'] ?? '').toString().trim();
    final eventName = (event['event_name'] ?? 'Event Voca TechXpo').toString();
    final price = _clientMoneyLabel(event['price']);
    final selectedItem = _selectedClientLayoutItem;
    final posterUrl = (event['poster_url'] ?? '').toString();
    final eventDate = (event['event_date'] ?? '-').toString();
    final description = (event['description'] ?? '').toString().trim();
    final surface = _isDarkMode
        ? const Color(0xCC1E293B)
        : const Color(0xDDFBFAFF);
    final foreground = _isDarkMode
        ? Colors.white
        : const Color(0xFF24143F);
    final muted = _isDarkMode ? Colors.white70 : const Color(0xFF716783);

    Widget glassPanel({required Widget child, EdgeInsets padding = const EdgeInsets.all(16)}) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: _isDarkMode
                    ? Colors.white.withOpacity(.13)
                    : const Color(0xFFBFA8F5).withOpacity(.48),
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF5B21B6).withOpacity(.10),
                  blurRadius: 22,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: child,
          ),
        ),
      );
    }

    Widget metaPill(IconData icon, String text) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(_isDarkMode ? .10 : .72),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: Colors.white.withOpacity(.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: _isDarkMode ? Colors.white : const Color(0xFF6D28D9)),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _isDarkMode ? Colors.white : const Color(0xFF39245B),
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: _isDarkMode
              ? const [Color(0xFF111827), Color(0xFF17122A)]
              : const [Color(0xFFF3EDFF), Color(0xFFF9F7FC), Color(0xFFF8FAFC)],
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          // Poster hero: image backdrop, gradient veil, and floating glass controls.
          ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: SizedBox(
              height: 300,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (posterUrl.isNotEmpty)
                    Image.network(
                      posterUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const ColoredBox(
                        color: Color(0xFF4C1D95),
                        child: Icon(Icons.event_rounded, color: Colors.white54, size: 64),
                      ),
                    )
                  else
                    const ColoredBox(color: Color(0xFF4C1D95)),
                  if (posterUrl.isNotEmpty)
                    BackdropFilter(
                      filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                      child: Container(color: Colors.black.withOpacity(.18)),
                    ),
                  Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x660D0718),
                          Color(0x220D0718),
                          Color(0xE610071F),
                        ],
                        stops: [0, .38, 1],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 14,
                    left: 14,
                    child: _glassCircleButton(
                      icon: Icons.arrow_back_rounded,
                      onTap: () => setState(() => _currentIndex = 0),
                    ),
                  ),
                  Positioned(
                    top: 14,
                    right: 14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(.18),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(color: Colors.white.withOpacity(.38)),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(30),
                        child: BackdropFilter(
                          filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                          child: Text(
                            category.isEmpty ? 'EVENT' : category.toUpperCase(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 18,
                    right: 18,
                    bottom: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'VOCA TECHXPO  •  EVENT EXPERIENCE',
                          style: TextStyle(
                            color: Color(0xFFDCCBFF),
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          eventName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 25,
                            height: 1.12,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -.4,
                            shadows: [Shadow(color: Colors.black45, blurRadius: 12)],
                          ),
                        ),
                        const SizedBox(height: 13),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            metaPill(Icons.calendar_month_rounded, eventDate),
                            if (location.isNotEmpty)
                              metaPill(Icons.location_on_rounded, location),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),

          // Event information in a translucent glass card.
          glassPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF9B72F2), Color(0xFF5B21B6)],
                        ),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 19),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Tentang event', style: TextStyle(color: foreground, fontSize: 15, fontWeight: FontWeight.w900)),
                          Text('Informasi yang dibagikan oleh organizer', style: TextStyle(color: muted, fontSize: 10)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF7C3AED).withOpacity(.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        price,
                        style: const TextStyle(color: Color(0xFF7C3AED), fontSize: 12, fontWeight: FontWeight.w900),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _clientInfoTile(Icons.category_outlined, 'Kategori', category.isEmpty ? '-' : category),
                _clientInfoTile(Icons.calendar_month_outlined, 'Tanggal', eventDate),
                _clientInfoTile(
                  Icons.location_on_outlined,
                  'Lokasi',
                  location.isEmpty ? 'Lokasi belum dicantumkan organizer' : location,
                ),
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Divider(color: muted.withOpacity(.18)),
                  const SizedBox(height: 8),
                  Text('Deskripsi', style: TextStyle(color: foreground, fontWeight: FontWeight.w800, fontSize: 12)),
                  const SizedBox(height: 5),
                  Text(description, style: TextStyle(color: muted, height: 1.55, fontSize: 12)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 24),

          Row(
            children: [
              Container(
                width: 4,
                height: 30,
                decoration: BoxDecoration(
                  color: const Color(0xFF8B5CF6),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(isSeating ? 'Pilih tempat duduk' : 'Pilih booth favoritmu',
                        style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: foreground)),
                    Text('Denah interaktif mengikuti pengaturan Organizer',
                        style: TextStyle(fontSize: 11, color: muted)),
                  ],
                ),
              ),
              const Icon(Icons.touch_app_rounded, color: Color(0xFF8B5CF6), size: 22),
            ],
          ),
          const SizedBox(height: 14),

          if (count <= 0)
            _clientEmptyCard(
              'Denah belum tersedia',
              'Organizer belum mengatur jumlah booth atau kursi untuk event ini.',
            )
          else
            glassPanel(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF7C3AED), Color(0xFF4C1D95)],
                      ),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(color: const Color(0xFF6D28D9).withOpacity(.24), blurRadius: 14, offset: const Offset(0, 5)),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(isSeating ? Icons.event_seat_rounded : Icons.storefront_rounded, color: Colors.white, size: 16),
                        const SizedBox(width: 8),
                        Text(
                          isSeating ? 'PANGGUNG / AREA DEPAN' : 'PETA AREA EVENT · ${category.toUpperCase()}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 10, letterSpacing: .8),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (isSeating)
                    _buildClientSeatingMap(availableItems, selectedItem)
                  else
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: 680,
                        child: _buildClient3DBoothMap(count, availableItems, selectedItem),
                      ),
                    ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      _clientLegend(const Color(0xFFEDE4FF), 'Tersedia'),
                      _clientLegend(Colors.black, 'Terjual / Approved'),
                      _clientLegend(const Color(0xFFFBBF24), 'Menunggu approval'),
                      _clientLegend(const Color(0xFFE5E7EB), 'Ditutup Organizer'),
                      if (selectedItem != null)
                        _clientLegend(const Color(0xFF7C3AED), 'Dipilih: $selectedItem'),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF8B5CF6).withOpacity(.09),
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: const Color(0xFF8B5CF6).withOpacity(.16)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.event_available_rounded, color: Color(0xFF7C3AED), size: 19),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            '${(availableItems.length - _bookedClientItems.length - _pendingClientItems.length).clamp(0, count)} dari $count ${isSeating ? 'kursi' : 'booth'} tersedia',
                            style: TextStyle(color: foreground, fontWeight: FontWeight.w900, fontSize: 12),
                          ),
                        ),
                        Text('LIVE STATUS', style: TextStyle(color: muted, fontSize: 8, fontWeight: FontWeight.w900, letterSpacing: .8)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),

          glassPanel(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: const Color(0xFF8B5CF6).withOpacity(.13),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(Icons.map_rounded, color: Color(0xFF7C3AED)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Lokasi event', style: TextStyle(color: foreground, fontWeight: FontWeight.w900, fontSize: 13)),
                      const SizedBox(height: 5),
                      Text(
                        location.isEmpty ? 'Alamat belum diisi organizer.' : location,
                        style: TextStyle(color: muted, fontSize: 12, height: 1.4),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          Container(
            height: 54,
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF8B5CF6), Color(0xFF581C87)]),
              borderRadius: BorderRadius.circular(17),
              boxShadow: [
                BoxShadow(color: const Color(0xFF6D28D9).withOpacity(.28), blurRadius: 18, offset: const Offset(0, 8)),
              ],
            ),
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                disabledBackgroundColor: Colors.black12,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
              ),
              onPressed: _selectedClientLayoutItem == null ? null : _submitClientBooking,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.confirmation_num_outlined, size: 18),
                  const SizedBox(width: 9),
                  Text(
                    _selectedClientLayoutItem == null
                        ? 'Pilih booth/kursi tersedia'
                        : 'Lanjutkan dengan $_selectedClientLayoutItem',
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _glassCircleButton({required IconData icon, required VoidCallback onTap}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: Material(
          color: Colors.white.withOpacity(.18),
          child: InkWell(
            onTap: onTap,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white.withOpacity(.42)),
              ),
              child: Icon(icon, color: Colors.white, size: 21),
            ),
          ),
        ),
      ),
    );
  }

  Widget _clientInfoTile(IconData icon, String title, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: const Color(0xFF8050F6), size: 19),
        const SizedBox(width: 10),
        SizedBox(width: 88, child: Text(title, style: TextStyle(fontSize: 12, color: _isDarkMode ? Colors.white60 : Colors.black54))),
        Expanded(child: Text(value, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _isDarkMode ? Colors.white : const Color(0xFF31234A)))),
      ]),
    );
  }

  Widget _clientLegend(Color color, String label) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 11, height: 11, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3), border: Border.all(color: Colors.black12))),
      const SizedBox(width: 5),
      Text(label, style: TextStyle(fontSize: 10, color: _isDarkMode ? Colors.white70 : Colors.black54)),
    ]);
  }

  Widget _clientEmptyCard(String title, String message) {
    return Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: _isDarkMode ? const Color(0xFF1E293B) : Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x338B5CF6))), child: Column(children: [const Icon(Icons.event_busy_outlined, size: 34, color: Color(0xFF8B5CF6)), const SizedBox(height: 8), Text(title, style: const TextStyle(fontWeight: FontWeight.bold)), const SizedBox(height: 4), Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: Colors.grey))]));
  }

  // Halaman Rating & Ulasan Client terhubung ke Supabase.
  Widget _buildClientRatingPage() {
    final brightness = _isDarkMode ? Brightness.dark : Brightness.light;
    final scheme = ColorScheme.fromSeed(
      seedColor: const Color(0xFF6B21A8),
      brightness: brightness,
    );
    return Theme(
      data: Theme.of(context).copyWith(
        brightness: brightness,
        colorScheme: scheme,
        scaffoldBackgroundColor: _isDarkMode
            ? const Color(0xFF0F172A)
            : const Color(0xFFF8FAFC),
        cardColor: _isDarkMode ? const Color(0xFF1E293B) : Colors.white,
        textTheme: Theme.of(context).textTheme.apply(
          bodyColor: _isDarkMode ? Colors.white : const Color(0xFF1E293B),
          displayColor: _isDarkMode ? Colors.white : const Color(0xFF1E293B),
        ),
      ),
      child: RatingReviewsScreen(isDarkMode: _isDarkMode),
    );
  }

  Widget _buildClientOrdersPage() {
    return ClientOrdersScreen(
      isDarkMode: _isDarkMode,
      onExploreEvents: () => setState(() => _currentIndex = 0),
      onPayAgain: (booking, event) async {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => BookingPaymentScreen(
              booking: booking,
              event: event,
              isDarkMode: _isDarkMode,
              onViewOrders: () => Navigator.pop(context),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHomeContent(bool isDesktop) {
    final Color textColor = _isDarkMode
        ? Colors.white
        : const Color(0xFF1E293B);
    final Color cardColor = _isDarkMode
        ? const Color(0xFF1E293B)
        : Colors.white;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: 24.0),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Column(
                  children: [
                    SizedBox(
                      height: isDesktop ? 340 : 200,
                      child: Stack(
                        children: [
                          PageView.builder(
                            controller: _bannerController,
                            onPageChanged: (index) {
                              setState(() {
                                _currentBannerIndex = index;
                              });
                            },
                            itemCount: _visibleHeroBannerCount,
                            itemBuilder: (context, index) {
                              final isUploadedHero = _heroBannerUrls.isNotEmpty;
                              final heroImage = isUploadedHero
                                  ? _heroBannerUrls[index]
                                  : _bannerImages[index];
                              return ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child: Container(
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(20),
                                    color: const Color(0xFF060409),
                                  ),
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      isUploadedHero
                                          ? Image.network(
                                              heroImage,
                                              fit: BoxFit.cover,
                                              cacheWidth: 1800,
                                              filterQuality: FilterQuality.low,
                                              loadingBuilder: (context, child, progress) {
                                                if (progress == null) return child;
                                                final total = progress.expectedTotalBytes;
                                                final loaded = progress.cumulativeBytesLoaded;
                                                return Container(
                                                  color: const Color(0xFFEEE7F8),
                                                  alignment: Alignment.center,
                                                  child: Column(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      const SizedBox(
                                                        width: 25,
                                                        height: 25,
                                                        child: CircularProgressIndicator(
                                                          strokeWidth: 2.5,
                                                          color: Color(0xFF8050F6),
                                                        ),
                                                      ),
                                                      const SizedBox(height: 9),
                                                      Text(
                                                        total == null
                                                            ? 'Memuat banner...'
                                                            : 'Memuat ${(loaded / total * 100).clamp(0, 100).toStringAsFixed(0)}%',
                                                        style: const TextStyle(
                                                          color: Color(0xFF581C87),
                                                          fontSize: 11,
                                                          fontWeight: FontWeight.w600,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                );
                                              },
                                              errorBuilder: (context, error, stackTrace) =>
                                                  const ColoredBox(
                                                color: Color(0xFF8B5CF6),
                                                child: Center(
                                                  child: Icon(
                                                    Icons.broken_image_outlined,
                                                    color: Colors.white,
                                                    size: 34,
                                                  ),
                                                ),
                                              ),
                                            )
                                          : Image.asset(
                                              heroImage,
                                              fit: BoxFit.cover,
                                              errorBuilder: (context, error, stackTrace) {
                                                return Container(
                                                  color: const Color(0xFF8B5CF6),
                                                  child: Center(
                                                    child: Text(
                                                      'Banner tidak ditemukan:\n$heroImage',
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 11,
                                                ),
                                              ),
                                                    ),
                                                  );
                                                },
                                              ),
                                      Container(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            colors: [
                                              Colors.black.withOpacity(0.85),
                                              Colors.black.withOpacity(0.55),
                                              Colors.transparent,
                                            ],
                                            stops: const [0.0, 0.5, 1.0],
                                            begin: Alignment.centerLeft,
                                            end: Alignment.centerRight,
                                          ),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.all(28.0),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 4,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius:
                                                    BorderRadius.circular(6),
                                              ),
                                              child: const Text(
                                                'EXPO & MARKETPLACE 2026',
                                                style: TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.bold,
                                                  color: Color(0xFF8B5CF6),
                                                  letterSpacing: 1.1,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(height: 10),
                                            const Text(
                                              'Pameran Wirausaha &\nInovasi UKM Mahasiswa',
                                              style: TextStyle(
                                                fontSize: 22,
                                                fontWeight: FontWeight.w900,
                                                color: Colors.white,
                                                height: 1.2,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                          Positioned(
                            right: 16,
                            top: 0,
                            bottom: 0,
                            child: Center(
                              child: GestureDetector(
                                onTap: () {
                                  if (_currentBannerIndex < _visibleHeroBannerCount - 1) {
                                    _bannerController.nextPage(
                                      duration: const Duration(
                                        milliseconds: 400,
                                      ),
                                      curve: Curves.easeInOut,
                                    );
                                  } else {
                                    _bannerController.animateToPage(
                                      0,
                                      duration: const Duration(
                                        milliseconds: 400,
                                      ),
                                      curve: Curves.easeInOut,
                                    );
                                  }
                                },
                                child: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: const LinearGradient(
                                      colors: [
                                        Color(0xFF3B82F6),
                                        Color(0xFF8B5CF6),
                                      ],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.3),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    Icons.arrow_forward_rounded,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(_visibleHeroBannerCount, (index) {
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: _currentBannerIndex == index ? 20 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: _currentBannerIndex == index
                                ? const Color(0xFF8B5CF6)
                                : Colors.grey.withOpacity(0.3),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        );
                      }),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Jelajahi Booth & Inovasi',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () {
                            setState(() { _selectedTabFilter = 0; _currentPosterIndex = 0; });
                            if (_posterController.hasClients) _posterController.jumpToPage(0);
                          },
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Booth Wirausaha Unggulan',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: _selectedTabFilter == 0
                                      ? const Color(0xFF8B5CF6)
                                      : Colors.grey,
                                ),
                              ),
                              const SizedBox(height: 4),
                              if (_selectedTabFilter == 0)
                                Container(
                                  width: 40,
                                  height: 3,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF8B5CF6),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 28),
                        GestureDetector(
                          onTap: () {
                            setState(() { _selectedTabFilter = 1; _currentPosterIndex = 0; });
                            if (_posterController.hasClients) _posterController.jumpToPage(0);
                          },
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'UKM & Startup Mahasiswa',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                  color: _selectedTabFilter == 1
                                      ? const Color(0xFF8B5CF6)
                                      : Colors.grey,
                                ),
                              ),
                              const SizedBox(height: 4),
                              if (_selectedTabFilter == 1)
                                Container(
                                  width: 40,
                                  height: 3,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF8B5CF6),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: isDesktop ? 500 : 540,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    PageView.builder(
                      controller: _posterController,
                      onPageChanged: (index) {
                        setState(() {
                          _currentPosterIndex = index;
                        });
                      },
                      itemCount: _visiblePosterCount,
                      itemBuilder: (context, index) {
                        bool isCurrentActive = _currentPosterIndex == index;
                        final uploadedEvents = _filteredUploadedEvents;
                        final hasUploadedEvents = uploadedEvents.isNotEmpty;
                        final event = hasUploadedEvents ? uploadedEvents[index] : null;
                        final posterUrl = (event?['poster_url'] ?? '').toString();
                        final showEmptyCategory = _uploadedEvents.isNotEmpty && uploadedEvents.isEmpty;

                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 350),
                          curve: Curves.easeInOut,
                          margin: EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: isCurrentActive ? 0 : 16,
                          ),
                          child: GestureDetector(
                            onTap: event == null ? null : () => _openClientEventDetail(event),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                            child: showEmptyCategory
                                ? Container(
                                    color: const Color(0xFFF7F3FF),
                                    child: Center(
                                      child: Padding(
                                        padding: const EdgeInsets.all(24),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(Icons.photo_library_outlined, size: 48, color: Color(0xFF8B5CF6)),
                                            const SizedBox(height: 12),
                                            Text(
                                              _selectedTabFilter == 0
                                                  ? 'Belum ada poster Booth Wirausaha Unggulan'
                                                  : 'Belum ada poster UKM & Startup Mahasiswa',
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(color: Color(0xFF6D5A91), fontWeight: FontWeight.w600),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  )
                                : hasUploadedEvents
                                ? Image.network(
                                    posterUrl,
                                    fit: BoxFit.contain,
                                    width: double.infinity,
                                    height: double.infinity,
                                    cacheWidth: 1000,
                                    filterQuality: FilterQuality.low,
                                    loadingBuilder: (context, child, progress) {
                                      if (progress == null) return child;
                                      return const Center(
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            SizedBox(
                                              width: 24,
                                              height: 24,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2.5,
                                                color: Color(0xFF8050F6),
                                              ),
                                            ),
                                            SizedBox(height: 8),
                                            Text(
                                              'Memuat poster...',
                                              style: TextStyle(
                                                color: Color(0xFF777493),
                                                fontSize: 11,
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                    errorBuilder: (context, error, stackTrace) =>
                                        const Center(child: Text('Poster tidak dapat dimuat')),
                                  )
                                : Image.asset(
                                    _posterImages[index],
                                    fit: BoxFit.contain,
                                    width: double.infinity,
                                    height: double.infinity,
                                    errorBuilder: (context, error, stackTrace) =>
                                        const Center(child: Text('Poster demo tidak ditemukan')),
                                  ),
                            ),
                          ),
                        );
                      },
                    ),
                    Positioned(
                      left: isDesktop ? 24 : 4,
                      child: GestureDetector(
                        onTap: () {
                          if (_currentPosterIndex > 0) {
                            _posterController.previousPage(
                              duration: const Duration(milliseconds: 400),
                              curve: Curves.easeInOut,
                            );
                          } else {
                            _posterController.animateToPage(
                              _visiblePosterCount - 1,
                              duration: const Duration(milliseconds: 400),
                              curve: Curves.easeInOut,
                            );
                          }
                        },
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.2),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            color: Color(0xFF8B5CF6),
                            size: 16,
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: isDesktop ? 24 : 4,
                      child: GestureDetector(
                        onTap: () {
                          if (_currentPosterIndex < _visiblePosterCount - 1) {
                            _posterController.nextPage(
                              duration: const Duration(milliseconds: 400),
                              curve: Curves.easeInOut,
                            );
                          } else {
                            _posterController.animateToPage(
                              0,
                              duration: const Duration(milliseconds: 400),
                              curve: Curves.easeInOut,
                            );
                          }
                        },
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.2),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.arrow_forward_ios_rounded,
                            color: Color(0xFF8B5CF6),
                            size: 16,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Promo Spesial',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: textColor,
                      ),
                    ),
                    TextButton(
                      onPressed: () {},
                      child: const Text(
                        'Lihat Semua',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF8B5CF6),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 360,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  itemCount: _boothList.length,
                  itemBuilder: (context, index) {
                    final booth = _boothList[index];
                    final String badgeText = booth['badge'] ?? '';

                    return Container(
                      width: 320,
                      margin: const EdgeInsets.only(right: 14),
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.grey.withOpacity(0.15),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.04),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    width: double.infinity,
                                    height: 170,
                                    color: Colors.transparent,
                                    child:
                                        (booth['image'] != null &&
                                            (booth['image'] as String)
                                                .isNotEmpty)
                                        ? (booth['isNetwork'] == true
                                              ? Image.network(
                                                  booth['image'].toString(),
                                                  fit: BoxFit.cover,
                                                  cacheWidth: 700,
                                                  filterQuality: FilterQuality.low,
                                                  loadingBuilder: (context, child, progress) {
                                                    if (progress == null) return child;
                                                    return const Center(
                                                      child: SizedBox(
                                                        width: 22,
                                                        height: 22,
                                                        child: CircularProgressIndicator(
                                                          strokeWidth: 2,
                                                          color: Color(0xFF8050F6),
                                                        ),
                                                      ),
                                                    );
                                                  },
                                                  errorBuilder:
                                                      (
                                                        context,
                                                        error,
                                                        stackTrace,
                                                      ) => const Center(
                                                        child: Icon(
                                                          Icons.storefront,
                                                          color: Color(
                                                            0xFF8B5CF6,
                                                          ),
                                                          size: 40,
                                                        ),
                                                      ),
                                                )
                                              : Image.asset(
                                                  booth['image'].toString(),
                                                  fit: BoxFit.cover,
                                                  errorBuilder:
                                                      (
                                                        context,
                                                        error,
                                                        stackTrace,
                                                      ) => const Center(
                                                        child: Icon(
                                                          Icons.storefront,
                                                          color: Color(
                                                            0xFF8B5CF6,
                                                          ),
                                                          size: 40,
                                                        ),
                                                      ),
                                                ))
                                        : const Center(
                                            child: Icon(
                                              Icons.storefront,
                                              color: Color(0xFF8B5CF6),
                                              size: 40,
                                            ),
                                          ),
                                  ),
                                ),
                                if (badgeText.isNotEmpty)
                                  Positioned(
                                    top: 8,
                                    left: 8,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF8B5CF6),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        badgeText,
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              booth['title'],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: textColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              booth['owner'],
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFF8B5CF6),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              booth['price'],
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: textColor,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              width: double.infinity,
                              height: 34,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF3B82F6),
                                    Color(0xFF8B5CF6),
                                  ],
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () {},
                                  child: const Center(
                                    child: Text(
                                      'Kunjungi Booth',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 40),
              SizedBox(
                width: double.infinity,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned(
                      child: ImageFiltered(
                        imageFilter: ImageFilter.blur(sigmaX: 70, sigmaY: 70),
                        child: Container(
                          width: 650,
                          height: 220,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(150),
                            color: Color(0xFF8B5CF6)
                                .withOpacity(_isDarkMode ? 0.22 : 0.12),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      child: ImageFiltered(
                        imageFilter: ImageFilter.blur(sigmaX: 45, sigmaY: 45),
                        child: Container(
                          width: 350,
                          height: 150,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(100),
                            color: Color(0xFF8B5CF6)
                                .withOpacity(_isDarkMode ? 0.18 : 0.08),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 50,
                        horizontal: 20,
                      ),
                      child: Column(
                        children: [
                          Align(
                            alignment: Alignment.center,
                            child: TextButton(
                              onPressed: () {},
                              child: const Text(
                                'Lihat Lainnya',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF8B5CF6),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Gabung Membership',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 12),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _buildMembershipTabItem('Kumpulkan Koin', 0),
                                const SizedBox(width: 20),
                                _buildMembershipTabItem('Penawaran Tiket', 1),
                              ],
                            ),
                          ),
                          const SizedBox(height: 35),
                          AnimatedBuilder(
                            animation: _shimmerController,
                            builder: (context, child) {
                              return ShaderMask(
                                shaderCallback: (bounds) {
                                  return LinearGradient(
                                    colors: const [
                                      Color(0xFF3B82F6),
                                      Color(0xFF8B5CF6),
                                      Color(0xFFFFFFFF),
                                      Color(0xFF8B5CF6),
                                      Color(0xFF3B82F6),
                                    ],
                                    stops: [
                                      0.0,
                                      _shimmerController.value - 0.3,
                                      _shimmerController.value,
                                      _shimmerController.value + 0.3,
                                      1.0,
                                    ].map((s) => s.clamp(0.0, 1.0)).toList(),
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ).createShader(bounds);
                                },
                                child: const Text(
                                  'VOCA-TECHXPO',
                                  style: TextStyle(
                                    fontSize: 32,
                                    fontWeight: FontWeight.w900,
                                    color: Colors.white,
                                    letterSpacing: 2.0,
                                  ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'EVENT WIRAUSAHA MAHASISWA MARKETPLACE BOOTH',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: _isDarkMode ? Colors.white : Colors.black,
                              letterSpacing: 1.2,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Dapatkan poin lebih banyak dengan melakukan transaksi di booth pameran.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: _isDarkMode
                                  ? Colors.white70
                                  : Colors.black54,
                            ),
                          ),
                          const SizedBox(height: 24),
                          Wrap(
                            spacing: 12,
                            runSpacing: 12,
                            alignment: WrapAlignment.center,
                            children: [
                              ElevatedButton(
                                onPressed: () {},
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF8B5CF6),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 24,
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  elevation: 0,
                                ),
                                child: const Text(
                                  'Daftar Sekarang',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              OutlinedButton(
                                onPressed: () {},
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF8B5CF6),
                                  side: const BorderSide(
                                    color: Color(0xFF8B5CF6),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 24,
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                child: const Text(
                                  'Pelajari Lebih Lanjut',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMembershipTabItem(String title, int index) {
    bool isSelected = _membershipTab == index;
    return GestureDetector(
      onTap: () => setState(() => _membershipTab = index),
      child: Column(
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: isSelected ? const Color(0xFF8B5CF6) : Colors.grey,
            ),
          ),
          const SizedBox(height: 4),
          if (isSelected)
            Container(
              width: 24,
              height: 2,
              decoration: BoxDecoration(
                color: const Color(0xFF8B5CF6),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
        ],
      ),
    );
  }

  void _openBoothFlow() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) {
          final brightness = _isDarkMode ? Brightness.dark : Brightness.light;
          final scheme = ColorScheme.fromSeed(
            seedColor: const Color(0xFF6B21A8),
            brightness: brightness,
          );
          return Theme(
            data: Theme.of(context).copyWith(
              brightness: brightness,
              colorScheme: scheme,
              scaffoldBackgroundColor: _isDarkMode
                  ? const Color(0xFF0F172A)
                  : const Color(0xFFF8FAFC),
              cardColor: _isDarkMode ? const Color(0xFF1E293B) : Colors.white,
              textTheme: Theme.of(context).textTheme.apply(
                bodyColor: _isDarkMode ? Colors.white : const Color(0xFF1E293B),
                displayColor: _isDarkMode ? Colors.white : const Color(0xFF1E293B),
              ),
            ),
            child: const BoothOnboardingScreen(),
          );
        },
      ),
    );
  }

  Widget _buildProfileContent(BuildContext context) {
    final bool isDark = _isDarkMode;
    final Color bgColor = isDark
        ? const Color(0xFF081225)
        : const Color(0xFFF8FAFF);
    final Color cardColor = isDark ? const Color(0xFF17263B) : Colors.white;
    final Color textColor = isDark
        ? const Color(0xFFF8FAFF)
        : const Color(0xFF111B45);
    final Color subTextColor = isDark
        ? const Color(0xFFB8C5DB)
        : const Color(0xFF727D9B);
    final Color borderColor = isDark
        ? const Color(0xFF34445F)
        : const Color(0xFFE5E4FA);
    final Color purple = const Color(0xFF8B5CF6);

    return Container(
      color: bgColor,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 650),
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              // Header profil dengan tombol kembali seperti referensi.
              Row(
                children: [
                  Material(
                    color: isDark
                        ? const Color(0xFF17243B)
                        : Colors.white.withOpacity(0.9),
                    shape: CircleBorder(
                      side: BorderSide(color: borderColor, width: 1.2),
                    ),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => setState(() => _currentIndex = 0),
                      child: SizedBox(
                        width: 38,
                        height: 38,
                        child: Icon(
                          Icons.arrow_back_rounded,
                          color: isDark
                              ? Colors.white
                              : const Color(0xFF4C1D95),
                          size: 21,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      CircleAvatar(
                        radius: 38,
                        backgroundColor: const Color(0xFF6D28D9),
                        backgroundImage: (_profileAvatarUrl != null &&
                                _profileAvatarUrl!.startsWith('http'))
                            ? NetworkImage(_profileAvatarUrl!)
                            : null,
                        child: (_profileAvatarUrl == null ||
                                !_profileAvatarUrl!.startsWith('http'))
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
                            onTap: _uploadingProfileAvatar
                                ? null
                                : _pickAndUploadClientAvatar,
                            child: Padding(
                              padding: const EdgeInsets.all(7),
                              child: _uploadingProfileAvatar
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
                          _profileName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 17,
                            height: 1.2,
                            fontWeight: FontWeight.w800,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _profileEmail.isEmpty ? 'Email belum tersedia' : _profileEmail,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: subTextColor),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),

              // Dompet Saya
              _buildProfilePanel(
                cardColor: cardColor,
                borderColor: borderColor,
                isDark: isDark,
                child: Column(
                  children: [
                    _buildProfileSectionHeader(
                      'Dompet Saya',
                      textColor,
                      subTextColor,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _buildWalletCard(
                            'Dana',
                            'Rp 0',
                            Icons.account_balance_wallet_rounded,
                            const Color(0xFF3478FF),
                            cardColor,
                            textColor,
                            isDark: isDark,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: _buildWalletCard(
                            'Koin VocaTech',
                            '0 Koin',
                            Icons.monetization_on_rounded,
                            const Color(0xFFFFB52E),
                            cardColor,
                            textColor,
                            isDark: isDark,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: _buildWalletCard(
                            'Voucher Saya',
                            '0 Voucher',
                            Icons.confirmation_num_rounded,
                            const Color(0xFFEC64C8),
                            cardColor,
                            textColor,
                            isDark: isDark,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Keuangan / Vpaylater dengan gradien ungu.
              _buildProfilePanel(
                cardColor: cardColor,
                borderColor: borderColor,
                isDark: isDark,
                child: Column(
                  children: [
                    _buildProfileSectionHeader(
                      'Keuangan',
                      textColor,
                      subTextColor,
                    ),
                    const SizedBox(height: 12),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(15),
                        onTap: () {},
                        child: Ink(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: isDark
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
                              color: isDark
                                  ? Color(0xFF9A79FF).withOpacity(0.8)
                                  : const Color(0xFFDCCBFF),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color:
                                    (isDark
                                            ? const Color(0xFF7C3AED)
                                            : const Color(0xFFB89AFF))
                                        .withOpacity(isDark ? 0.25 : 0.12),
                                blurRadius: 16,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          child: Stack(
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 15,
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
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                        borderRadius: BorderRadius.circular(13),
                                        border: Border.all(
                                          color: Colors.white.withOpacity(0.65),
                                          width: 1.2,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withOpacity(
                                              0.2,
                                            ),
                                            blurRadius: 8,
                                            offset: const Offset(0, 4),
                                          ),
                                        ],
                                      ),
                                      child: const Icon(
                                        Icons.account_balance_wallet_rounded,
                                        size: 31,
                                        color: Color(0xFF5723B8),
                                      ),
                                    ),
                                    const SizedBox(width: 13),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Vpaylater',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 17,
                                              color: isDark
                                                  ? Colors.white
                                                  : const Color(0xFF682BC7),
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Cicilan Pasti 0% + Diskon Khusus untuk Organizer',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11,
                                              height: 1.35,
                                              color: isDark
                                                  ? Colors.white.withOpacity(
                                                      0.88,
                                                    )
                                                  : const Color(0xFF8172A8),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    const Icon(
                                      Icons.arrow_forward_ios_rounded,
                                      color: Color(0xFFD8CCFF),
                                      size: 16,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Aktivitas Saya
              _buildProfilePanel(
                cardColor: cardColor,
                borderColor: borderColor,
                isDark: isDark,
                child: Column(
                  children: [
                    _buildProfileSectionHeader(
                      'Aktivitas Saya',
                      textColor,
                      subTextColor,
                    ),
                    const SizedBox(height: 12),
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 2.8,
                      children: [
                        _buildActivityCard(
                          'Buka Booth Anda',
                          'Mulai berjualan dan perkenalkan event Anda',
                          Icons.storefront_rounded,
                          const Color(0xFFC084FC),
                          cardColor,
                          textColor,
                          isDark: isDark,
                          onTap: _openBoothFlow,
                        ),
                        _buildActivityCard(
                          'Favorit Saya',
                          '',
                          Icons.favorite_rounded,
                          const Color(0xFFFF4FA3),
                          cardColor,
                          textColor,
                          isDark: isDark,
                        ),
                        _buildActivityCard(
                          'VocaTechVIP',
                          '',
                          Icons.workspace_premium_rounded,
                          const Color(0xFFFFC857),
                          cardColor,
                          textColor,
                          isDark: isDark,
                        ),
                        _buildActivityCard(
                          'Terakhir Dilihat',
                          '',
                          Icons.history_rounded,
                          const Color(0xFF9B7CFF),
                          cardColor,
                          textColor,
                          isDark: isDark,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Pilihan tema
              _buildProfilePanel(
                cardColor: cardColor,
                borderColor: borderColor,
                isDark: isDark,
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    _buildPreferenceIcon(
                      Icons.palette_rounded,
                      const Color(0xFF9B5CFF),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Choose your mode',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Change the colors that appear in apps',
                            style: TextStyle(fontSize: 10, color: subTextColor),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF1A2B43)
                            : const Color(0xFFFAF9FF),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<bool>(
                          value: _isDarkMode,
                          isDense: true,
                          dropdownColor: cardColor,
                          icon: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 17,
                            color: subTextColor,
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            color: textColor,
                            fontWeight: FontWeight.w600,
                          ),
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
                                  Text(
                                    'Light',
                                    style: TextStyle(color: textColor),
                                  ),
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
                                    color: isDark
                                        ? const Color(0xFFE0D7FF)
                                        : const Color(0xFF5B6478),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Dark',
                                    style: TextStyle(color: textColor),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => _isDarkMode = value);
                              AppAppearance.setDarkMode(value);
                            }
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // Pilihan font
              _buildProfilePanel(
                cardColor: cardColor,
                borderColor: borderColor,
                isDark: isDark,
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    _buildPreferenceIcon(
                      Icons.text_fields_rounded,
                      const Color(0xFFB084FF),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Choose your available font',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Set the font style in the application',
                            style: TextStyle(fontSize: 10, color: subTextColor),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF1A2B43)
                            : const Color(0xFFFAF9FF),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: borderColor),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _selectedFont,
                          isDense: true,
                          dropdownColor: cardColor,
                          icon: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 17,
                            color: subTextColor,
                          ),
                          style: TextStyle(
                            fontSize: 12,
                            color: textColor,
                            fontWeight: FontWeight.w600,
                          ),
                          items: const [
                            DropdownMenuItem(value: 'Poppins', child: Text('Poppins')),
                            DropdownMenuItem(value: 'Roboto', child: Text('Roboto')),
                            DropdownMenuItem(value: 'Space Grotesk', child: Text('Space Grotesk')),
                            DropdownMenuItem(value: 'Californian', child: Text('Californian')),
                          ],
                          onChanged: (value) {
                            if (value != null) {
                              setState(() => _selectedFont = value);
                              AppAppearance.setFontFamily(value);
                            }
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Tombol keluar
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFFF343F),
                    backgroundColor: isDark
                        ? Color(0xFF200F20).withOpacity(0.35)
                        : const Color(0xFFFFF7F7),
                    side: const BorderSide(
                      color: Color(0xFFFF343F),
                      width: 1.2,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  onPressed: () => _handleLogout(context),
                  icon: const Icon(Icons.logout_rounded, size: 19),
                  label: const Text(
                    'Keluar (Log Out)',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProfilePanel({
    required Color cardColor,
    required Color borderColor,
    required bool isDark,
    required Widget child,
    EdgeInsets padding = const EdgeInsets.all(10),
  }) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(
          color: borderColor.withOpacity(isDark ? 0.95 : 0.8),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.10 : 0.035),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildProfileSectionHeader(
    String title,
    Color textColor,
    Color subTextColor,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: textColor,
          ),
        ),
        GestureDetector(
          onTap: () {},
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Lihat Semua',
                style: TextStyle(
                  fontSize: 11,
                  color: subTextColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(width: 3),
              Icon(Icons.chevron_right_rounded, size: 17, color: subTextColor),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPreferenceIcon(IconData icon, Color color) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withOpacity(0.12),
        border: Border.all(color: color.withOpacity(0.22)),
      ),
      child: Icon(icon, color: color, size: 24),
    );
  }

  Widget _buildWalletCard(
    String title,
    String value,
    IconData icon,
    Color iconColor,
    Color cardColor,
    Color textColor, {
    bool isDark = false,
  }) {
    final Color borderColor = isDark
        ? const Color(0xFF3A4A64)
        : const Color(0xFFE8E6FA);

    return Container(
      constraints: const BoxConstraints(minHeight: 78),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: isDark
            ? Color(0xFF223149).withOpacity(0.88)
            : const Color(0xFFFCFBFF),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: borderColor),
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
                    colors: [
                      iconColor.withOpacity(0.95),
                      iconColor,
                      Color.lerp(iconColor, Colors.black, 0.12)!,
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(
                    title == 'Koin VocaTech' ? 50 : 9,
                  ),
                  border: Border.all(
                    color: Colors.white.withOpacity(0.45),
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: iconColor.withOpacity(0.22),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(
                  icon,
                  color: Colors.white,
                  size: title == 'Koin VocaTech' ? 24 : 22,
                ),
              ),
              const Spacer(),
              Icon(
                Icons.chevron_right_rounded,
                size: 17,
                color: isDark
                    ? const Color(0xFF9CAED0)
                    : const Color(0xFF8791B0),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: textColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: title == 'Koin VocaTech'
                  ? const Color(0xFFFFBE45)
                  : const Color(0xFFB17BFF),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActivityCard(
    String title,
    String subtitle,
    IconData icon,
    Color iconColor,
    Color cardColor,
    Color textColor, {
    bool isDark = false,
    VoidCallback? onTap,
  }) {
    final Color borderColor = isDark
        ? const Color(0xFF3A4A64)
        : const Color(0xFFE8E6FA);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
        decoration: BoxDecoration(
          color: isDark
              ? Color(0xFF223149).withOpacity(0.88)
              : const Color(0xFFFCFBFF),
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Container(
              width: 39,
              height: 39,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color.lerp(Colors.white, iconColor, isDark ? 0.22 : 0.12)!,
                    Color.lerp(
                      iconColor,
                      isDark ? const Color(0xFF18263D) : Colors.white,
                      0.62,
                    )!,
                    iconColor.withOpacity(isDark ? 0.18 : 0.10),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: iconColor.withOpacity(isDark ? 0.28 : 0.20),
                  width: 0.8,
                ),
                boxShadow: [
                  BoxShadow(
                    color: iconColor.withOpacity(isDark ? 0.14 : 0.10),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                  const BoxShadow(
                    color: Colors.white12,
                    blurRadius: 1,
                    offset: Offset(-1, -1),
                  ),
                ],
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(icon, color: iconColor.withOpacity(0.18), size: 31),
                  Transform.translate(
                    offset: const Offset(-0.8, -1.1),
                    child: Icon(
                      icon,
                      color: iconColor,
                      size: 27,
                      shadows: [
                        Shadow(
                          color: iconColor.withOpacity(0.42),
                          blurRadius: 7,
                          offset: const Offset(0, 2),
                        ),
                        const Shadow(
                          color: Colors.white30,
                          blurRadius: 1,
                          offset: Offset(-1, -1),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                      color: textColor,
                    ),
                  ),
                  if (subtitle.trim().isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9,
                        height: 1.25,
                        color: isDark
                            ? const Color(0xFFB8C5DB)
                            : const Color(0xFF7A84A2),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 2),
            Icon(
              Icons.chevron_right_rounded,
              size: 17,
              color: isDark ? const Color(0xFF9CAED0) : const Color(0xFF8791B0),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================== 5. DASHBOARD SCREEN ORGANIZER ====================
// Dashboard Organizer terpisah dari Dashboard Client.
// Role akun dibaca dari public.profiles pada proses login.
