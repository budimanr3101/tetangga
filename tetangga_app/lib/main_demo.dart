import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:tetangga_app/features/papan_warga/data/models/post_model.dart';
import 'package:tetangga_app/features/papan_warga/ui/post_detail_page.dart';

/// Dark theme colors (Kaskus-inspired)
abstract final class DarkColors {
  static const Color background = Color(0xFF121212);
  static const Color surface = Color(0xFF1E1E1E);
  static const Color surfaceVariant = Color(0xFF2A2A2A);
  static const Color cardBorder = Color(0xFF333333);
  static const Color textPrimary = Color(0xFFE8E8E8);
  static const Color textSecondary = Color(0xFF9E9E9E);
  static const Color textTertiary = Color(0xFF6B6B6B);
  static const Color primary = Color(0xFF14B8A6);
  static const Color secondary = Color(0xFFFBBF24);
  static const Color error = Color(0xFFEF4444);
  static const Color divider = Color(0xFF2A2A2A);
}

const _success = Color(0xFF22C55E);

ThemeData _buildDarkTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: DarkColors.background,
    colorScheme: const ColorScheme.dark(
      primary: DarkColors.primary,
      secondary: DarkColors.secondary,
      surface: DarkColors.surface,
      error: DarkColors.error,
      onPrimary: Colors.white,
      onSurface: DarkColors.textPrimary,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: DarkColors.surface,
      foregroundColor: DarkColors.textPrimary,
      elevation: 0,
      systemOverlayStyle: SystemUiOverlayStyle.light,
    ),
    cardTheme: CardThemeData(
      color: DarkColors.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: DarkColors.cardBorder),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: DarkColors.surface,
      height: 64,
      indicatorColor: DarkColors.primary.withValues(alpha: 0.15),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: DarkColors.primary);
        }
        return const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: DarkColors.textSecondary);
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return const IconThemeData(color: DarkColors.primary, size: 24);
        }
        return const IconThemeData(color: DarkColors.textSecondary, size: 24);
      }),
    ),
    dividerColor: DarkColors.divider,
  );
}

void main() {
  runApp(const TetanggaApp());
}

class TetanggaApp extends StatelessWidget {
  const TetanggaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tetangga',
      debugShowCheckedModeBanner: false,
      theme: _buildDarkTheme(),
      home: const _DemoLoginPage(),
    );
  }
}

// ─── Login Page ───────────────────────────────────────────────────────────────

class _DemoLoginPage extends StatefulWidget {
  const _DemoLoginPage();

  @override
  State<_DemoLoginPage> createState() => _DemoLoginPageState();
}

class _DemoLoginPageState extends State<_DemoLoginPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _login() {
    setState(() => _isLoading = true);
    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const DemoHomePage()),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DarkColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Spacer(),
              // Logo & title
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [DarkColors.primary, DarkColors.primary.withValues(alpha: 0.7)],
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(Icons.holiday_village, size: 36, color: Colors.white),
              ),
              const SizedBox(height: 20),
              const Text('Tetangga', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: DarkColors.textPrimary, letterSpacing: -0.5)),
              const SizedBox(height: 8),
              const Text('Masuk ke komunitas Anda', style: TextStyle(fontSize: 15, color: DarkColors.textSecondary)),
              const SizedBox(height: 36),
              // Tab bar
              Container(
                decoration: BoxDecoration(
                  color: DarkColors.surfaceVariant,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: TabBar(
                  controller: _tabController,
                  indicator: BoxDecoration(
                    color: DarkColors.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: DarkColors.cardBorder),
                  ),
                  indicatorSize: TabBarIndicatorSize.tab,
                  dividerColor: Colors.transparent,
                  labelColor: DarkColors.textPrimary,
                  unselectedLabelColor: DarkColors.textTertiary,
                  labelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  tabs: const [Tab(text: 'Telepon'), Tab(text: 'Username')],
                ),
              ),
              const SizedBox(height: 24),
              // Form
              SizedBox(
                height: 320,
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildPhoneForm(),
                    _buildUsernameForm(),
                  ],
                ),
              ),
              // Register link
              TextButton(
                onPressed: () {},
                child: const Text('Belum punya akun? Daftar', style: TextStyle(color: DarkColors.primary, fontSize: 14)),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhoneForm() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _inputField(Icons.phone, 'Nomor Telepon', '08123456789'),
        const SizedBox(height: 14),
        _inputField(Icons.lock_outline, 'Password', '••••••••', obscure: true),
        const SizedBox(height: 24),
        _loginButton(),
      ],
    );
  }

  Widget _buildUsernameForm() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _inputField(Icons.person_outline, 'Username', 'ahmad_fauzi'),
        const SizedBox(height: 14),
        _inputField(Icons.apartment, 'Kode Komunitas', 'HARM2024'),
        const SizedBox(height: 14),
        _inputField(Icons.lock_outline, 'Password', '••••••••', obscure: true),
        const SizedBox(height: 24),
        _loginButton(),
      ],
    );
  }

  Widget _inputField(IconData icon, String label, String hint, {bool obscure = false}) {
    return Container(
      decoration: BoxDecoration(
        color: DarkColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: DarkColors.cardBorder),
      ),
      child: TextField(
        obscureText: obscure,
        style: const TextStyle(color: DarkColors.textPrimary, fontSize: 15),
        decoration: InputDecoration(
          prefixIcon: Icon(icon, color: DarkColors.textTertiary, size: 20),
          hintText: hint,
          labelText: label,
          labelStyle: const TextStyle(color: DarkColors.textSecondary, fontSize: 14),
          hintStyle: const TextStyle(color: DarkColors.textTertiary),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
      ),
    );
  }

  Widget _loginButton() {
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        onPressed: _isLoading ? null : _login,
        style: ElevatedButton.styleFrom(
          backgroundColor: DarkColors.primary,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          elevation: 0,
        ),
        child: _isLoading
            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : const Text('Masuk', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
      ),
    );
  }
}

class DemoHomePage extends StatefulWidget {
  const DemoHomePage({super.key});

  @override
  State<DemoHomePage> createState() => _DemoHomePageState();
}

class _DemoHomePageState extends State<DemoHomePage>
    with TickerProviderStateMixin {
  int _currentIndex = 0;
  late final AnimationController _animController;
  late final Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  void _switchTab(int index) {
    setState(() => _currentIndex = index);
    _animController.reset();
    _animController.forward();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DarkColors.background,
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Halo, Ahmad 👋', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            Text('Cluster Harmoni', style: TextStyle(fontSize: 12, color: DarkColors.textSecondary)),
          ],
        ),
        toolbarHeight: 64,
        actions: [
          IconButton(
              icon: const Icon(Icons.search_outlined),
              onPressed: () {}),
          IconButton(
              icon: const Icon(Icons.notifications_outlined),
              onPressed: () {}),
        ],
      ),
      body: FadeTransition(
        opacity: _fadeAnim,
        child: IndexedStack(
          index: _currentIndex,
          children: [
            _TimelineTab(fadeAnim: _fadeAnim),
            const _PengumumanTab(),
            const _IuranTab(),
            const _LainnyaTab(),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: _switchTab,
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Beranda'),
          NavigationDestination(
              icon: Icon(Icons.campaign_outlined),
              selectedIcon: Icon(Icons.campaign),
              label: 'Pengumuman'),
          NavigationDestination(
              icon: Icon(Icons.account_balance_wallet_outlined),
              selectedIcon: Icon(Icons.account_balance_wallet),
              label: 'Iuran'),
          NavigationDestination(
              icon: Icon(Icons.more_horiz_outlined),
              selectedIcon: Icon(Icons.more_horiz),
              label: 'Lainnya'),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {},
        backgroundColor: DarkColors.primary,
        elevation: 4,
        shape: const CircleBorder(),
        child: const Icon(Icons.add, color: Colors.white, size: 28),
      ),
    );
  }
}

// ─── Staggered animation helper ───────────────────────────────────────────────

class _StaggeredItem extends StatelessWidget {
  final int index;
  final Widget child;
  const _StaggeredItem({required this.index, required this.child});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 300 + (index * 80)),
      curve: Curves.easeOut,
      builder: (context, value, child) => Transform.translate(
        offset: Offset(0, 12 * (1 - value)),
        child: Opacity(opacity: value, child: child),
      ),
      child: child,
    );
  }
}

// ─── Tab 1: Beranda (Timeline) ────────────────────────────────────────────────

class _TimelineTab extends StatefulWidget {
  final Animation<double> fadeAnim;
  const _TimelineTab({required this.fadeAnim});

  @override
  State<_TimelineTab> createState() => _TimelineTabState();
}

class _TimelineTabState extends State<_TimelineTab> {
  int _selectedTagIndex = 0;

  @override
  Widget build(BuildContext context) {
    final posts = <Widget>[
      _buildPostCard(context, 'Bu Sari', 'Blok C No. 5', '3 jam lalu',
          'Ada yang liat kucing oren? Hilang dari kemarin sore, biasanya main di taman blok C.',
          'kehilangan', 4),
      const SizedBox(height: 12),
      _buildPostCard(context, 'Pak Budi', 'Blok A No. 2', '5 jam lalu',
          'Jual sofa L bekas, kondisi 90%. Harga 2jt nego. Yang minat bisa WA langsung.',
          'jual-beli', 2),
      const SizedBox(height: 12),
      _buildPostCard(context, 'Mas Andi', 'Blok B No. 8', '1 hari lalu',
          'Info: air PDAM mati mulai jam 10 pagi sampai sore. Siap-siap tampung air ya.',
          'info', 7),
      const SizedBox(height: 12),
      _buildPostCard(context, 'Bu Dewi', 'Blok D No. 3', '2 hari lalu',
          'Ada yang tau tukang AC bagus? AC kamar anak udah 3 hari gak dingin. Butuh yang bisa dateng hari ini atau besok.',
          'info', 11),
      const SizedBox(height: 12),
      _buildPostCard(context, 'Pak Hendra', 'Blok A No. 7', '2 hari lalu',
          'Mohon perhatian warga blok A: jangan parkir mobil di depan rumah orang lain. Sudah beberapa kali terjadi dan mengganggu akses keluar masuk.',
          'keamanan', 15),
      const SizedBox(height: 12),
      _buildPostCard(context, 'Mbak Rina', 'Blok B No. 1', '3 hari lalu',
          'Jual stroller bayi merk Joie, kondisi 95%, baru pakai 6 bulan. Harga 1.5jt (beli baru 3.5jt). Minat DM ya!',
          'jual-beli', 5),
      const SizedBox(height: 12),
      _buildPostCard(context, 'Pak Wahyu', 'Blok C No. 9', '3 hari lalu',
          'Kemarin malam sekitar jam 11 ada orang mencurigakan mondar-mandir di area parkir blok C. Sudah lapor ke security. Warga harap waspada.',
          'keamanan', 23),
      const SizedBox(height: 12),
      _buildPostCard(context, 'Bu Ratna', 'Blok D No. 6', '4 hari lalu',
          'Buat yang mau ikut arisan ibu-ibu blok D, pendaftaran masih dibuka sampai akhir minggu ini. Iuran 200rb/bulan. Hubungi saya di WA.',
          'diskusi', 8),
      const SizedBox(height: 12),
      _buildPostCard(context, 'Mas Yoga', 'Blok A No. 11', '5 hari lalu',
          'Ada yang kehilangan dompet warna coklat? Ditemukan di area jogging track pagi tadi. Bisa diambil di pos security.',
          'kehilangan', 3),
      const SizedBox(height: 12),
      _buildPostCard(context, 'Pak Darmawan', 'Blok B No. 4', '1 minggu lalu',
          'Terima kasih kepada seluruh warga yang sudah ikut kerja bakti kemarin. Taman kita sekarang jauh lebih bersih dan rapi. Semoga bisa rutin setiap bulan.',
          'diskusi', 19),
    ];

    return Column(
      children: [
        // Sticky: announcement + tags
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            children: [
              _buildAnnouncementBanner(),
              const SizedBox(height: 12),
              _buildTagFilters(),
              const SizedBox(height: 12),
            ],
          ),
        ),
        // Scrollable posts
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: posts.length,
            itemBuilder: (_, i) => _StaggeredItem(index: i, child: posts[i]),
          ),
        ),
      ],
    );
  }

  Widget _buildAnnouncementBanner() {
    return Container(
      decoration: BoxDecoration(
        color: DarkColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: DarkColors.cardBorder),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Container(
          decoration: const BoxDecoration(
            border: Border(left: BorderSide(color: DarkColors.secondary, width: 4)),
          ),
          padding: const EdgeInsets.all(16),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Text('📌', style: TextStyle(fontSize: 12)),
                SizedBox(width: 4),
                Text('PENTING', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: DarkColors.secondary, letterSpacing: 0.5)),
              ]),
              SizedBox(height: 8),
              Text('Pemadaman Listrik Besok', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: DarkColors.textPrimary)),
              SizedBox(height: 4),
              Text('PLN akan melakukan pemadaman bergilir besok Senin, 5 Mei 2025 pukul 09:00-12:00 WIB.', style: TextStyle(fontSize: 14, color: DarkColors.textSecondary, height: 1.5), maxLines: 2, overflow: TextOverflow.ellipsis),
              SizedBox(height: 8),
              Text('2 jam lalu · Ketua RT', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: DarkColors.textTertiary)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTagFilters() {
    const tags = ['Semua', 'info', 'jual-beli', 'kehilangan', 'diskusi', 'keamanan'];
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: tags.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final sel = i == _selectedTagIndex;
          return GestureDetector(
            onTap: () => setState(() => _selectedTagIndex = i),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: sel ? DarkColors.primary.withValues(alpha: 0.15) : DarkColors.surfaceVariant,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: sel ? DarkColors.primary : DarkColors.cardBorder),
              ),
              child: Text(tags[i], style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: sel ? DarkColors.primary : DarkColors.textSecondary)),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPostCard(BuildContext context, String name, String unit, String time, String content, String tag, int comments) {
    // Random avatar color based on name
    final avatarColors = [
      const Color(0xFF6366F1), // indigo
      const Color(0xFFEC4899), // pink
      const Color(0xFFF97316), // orange
      const Color(0xFF8B5CF6), // violet
      const Color(0xFF06B6D4), // cyan
    ];
    final avatarColor = avatarColors[name.hashCode % avatarColors.length];

    // Create a PostModel for navigation to detail
    final post = PostModel(
      id: name.hashCode.toString(),
      tenantId: 'demo',
      authorId: 'demo-user',
      authorName: name,
      authorUnit: unit,
      content: content,
      images: const [],
      tag: tag,
      commentCount: comments,
      likeCount: 12,
      isLiked: false,
      createdAt: DateTime.now().subtract(const Duration(hours: 3)),
    );

    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => PostDetailPage(post: post, isLiked: false, likeCount: 12),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: DarkColors.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 8, offset: const Offset(0, 2)),
          ],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(width: 36, height: 36, decoration: BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [avatarColor, avatarColor.withValues(alpha: 0.7)])), child: Center(child: Text(name[0], style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.white)))),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: DarkColors.textPrimary)),
              Text('$unit · $time', style: const TextStyle(fontSize: 12, color: DarkColors.textTertiary)),
            ])),
            const Icon(Icons.more_horiz, size: 18, color: DarkColors.textTertiary),
          ]),
          const SizedBox(height: 12),
          Text(content, style: const TextStyle(fontSize: 15, color: DarkColors.textPrimary, height: 1.5), maxLines: 4, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 14),
          // Engagement row
          Row(children: [
            _engagementBtn(Icons.arrow_upward_rounded, '12'),
            const SizedBox(width: 16),
            _engagementBtn(Icons.chat_bubble_outline, '$comments'),
            const SizedBox(width: 16),
            _engagementBtn(Icons.share_outlined, ''),
            const Spacer(),
            Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: DarkColors.surfaceVariant), child: Text(tag, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: DarkColors.textSecondary))),
          ]),
        ]),
      ),
    );
  }

  Widget _engagementBtn(IconData icon, String count) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 18, color: DarkColors.textSecondary),
      if (count.isNotEmpty) ...[
        const SizedBox(width: 4),
        Text(count, style: const TextStyle(fontSize: 12, color: DarkColors.textSecondary)),
      ],
    ]);
  }
}

// ─── Tab 2: Pengumuman ────────────────────────────────────────────────────────

class _PengumumanTab extends StatelessWidget {
  const _PengumumanTab();

  @override
  Widget build(BuildContext context) {
    final items = [
      _AnnData('DARURAT', 'Waspada Banjir', 'BMKG mengeluarkan peringatan dini cuaca ekstrem. Warga di area rendah harap waspada dan siapkan barang penting.', '1 jam lalu', 'Ketua RT', DarkColors.error, true, true),
      _AnnData('PENTING', 'Pemadaman Listrik Besok', 'PLN akan melakukan pemadaman bergilir besok Senin pukul 09:00-12:00 WIB untuk perbaikan jaringan.', '3 jam lalu', 'Ketua RT', DarkColors.secondary, true, false),
      _AnnData('PENGUMUMAN', 'Jadwal Kerja Bakti', 'Kerja bakti bulanan akan dilaksanakan hari Minggu, 11 Mei 2025 mulai pukul 07:00 WIB di area taman.', '1 hari lalu', 'Sekretaris RT', DarkColors.primary, false, true),
      _AnnData('PENGUMUMAN', 'Rapat RT Bulanan', 'Rapat rutin warga akan diadakan Sabtu, 17 Mei 2025 pukul 19:30 di Balai Warga. Agenda: laporan keuangan.', '2 hari lalu', 'Ketua RT', DarkColors.primary, false, false),
    ];

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      itemBuilder: (_, i) => _StaggeredItem(
        index: i,
        child: Padding(
          padding: EdgeInsets.only(bottom: i < items.length - 1 ? 12 : 0),
          child: _buildAnnCard(items[i]),
        ),
      ),
    );
  }

  Widget _buildAnnCard(_AnnData d) {
    return Stack(children: [
      Container(
        decoration: BoxDecoration(color: DarkColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: DarkColors.cardBorder)),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Container(
            decoration: BoxDecoration(border: Border(left: BorderSide(color: d.color, width: 4))),
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                if (d.pinned) ...[const Text('📌', style: TextStyle(fontSize: 12)), const SizedBox(width: 4)],
                Text(d.label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: d.color, letterSpacing: 0.5)),
              ]),
              const SizedBox(height: 8),
              Text(d.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: DarkColors.textPrimary)),
              const SizedBox(height: 4),
              Text(d.body, style: const TextStyle(fontSize: 14, color: DarkColors.textSecondary, height: 1.5), maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 8),
              Text('${d.time} · ${d.author}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: DarkColors.textTertiary)),
            ]),
          ),
        ),
      ),
      if (d.unread)
        Positioned(top: 8, right: 8, child: Container(width: 8, height: 8, decoration: const BoxDecoration(color: DarkColors.primary, shape: BoxShape.circle))),
    ]);
  }
}

class _AnnData {
  final String label, title, body, time, author;
  final Color color;
  final bool pinned, unread;
  const _AnnData(this.label, this.title, this.body, this.time, this.author, this.color, this.pinned, this.unread);
}

// ─── Tab 3: Iuran ─────────────────────────────────────────────────────────────

class _IuranTab extends StatelessWidget {
  const _IuranTab();

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[
      _summaryCard(),
      const SizedBox(height: 16),
      const Text('Status Iuran', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DarkColors.textPrimary)),
      const SizedBox(height: 8),
      _iuranItem('Iuran Keamanan', 'Rp 150.000', true),
      const SizedBox(height: 8),
      _iuranItem('Iuran Kebersihan', 'Rp 100.000', false),
      const SizedBox(height: 8),
      _iuranItem('Iuran Parkir', 'Rp 50.000', false),
      const SizedBox(height: 24),
      const Text('Saldo Kas RT', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DarkColors.textPrimary)),
      const SizedBox(height: 8),
      _kasCard(),
      const SizedBox(height: 24),
      const Text('Pengeluaran Terakhir', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: DarkColors.textPrimary)),
      const SizedBox(height: 8),
      _expenseItem('Perbaikan pompa air', 'Rp 2.500.000', '3 hari lalu'),
      const SizedBox(height: 8),
      _expenseItem('Gaji satpam Mei', 'Rp 5.000.000', '1 minggu lalu'),
      const SizedBox(height: 8),
      _expenseItem('Cat pagar cluster', 'Rp 5.000.000', '2 minggu lalu'),
    ];

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: items.length,
      itemBuilder: (_, i) => _StaggeredItem(index: i, child: items[i]),
    );
  }

  Widget _summaryCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: DarkColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: DarkColors.cardBorder)),
      child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Total Tunggakan', style: TextStyle(fontSize: 14, color: DarkColors.textSecondary)),
        SizedBox(height: 4),
        Text('Rp 300.000', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: DarkColors.error)),
      ]),
    );
  }

  Widget _iuranItem(String name, String amount, bool lunas) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: DarkColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: DarkColors.cardBorder)),
      child: Row(children: [
        Icon(lunas ? Icons.check_circle : Icons.cancel, color: lunas ? _success : DarkColors.error, size: 24),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: DarkColors.textPrimary)),
          const SizedBox(height: 2),
          Text(amount, style: const TextStyle(fontSize: 12, color: DarkColors.textSecondary)),
        ])),
        Text(lunas ? 'Lunas' : 'Belum Bayar', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: lunas ? _success : DarkColors.error)),
      ]),
    );
  }

  Widget _kasCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: DarkColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: DarkColors.cardBorder)),
      child: const Column(children: [
        _KasRow(label: 'Total Pemasukan', value: 'Rp 45.000.000', color: _success),
        SizedBox(height: 12),
        _KasRow(label: 'Total Pengeluaran', value: 'Rp 12.500.000', color: DarkColors.error),
        SizedBox(height: 12),
        Divider(color: DarkColors.cardBorder, height: 1),
        SizedBox(height: 12),
        _KasRow(label: 'Sisa Saldo', value: 'Rp 32.500.000', color: DarkColors.primary),
      ]),
    );
  }

  Widget _expenseItem(String title, String amount, String time) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: DarkColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: DarkColors.cardBorder)),
      child: Row(children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: DarkColors.textPrimary)),
          const SizedBox(height: 2),
          Text(time, style: const TextStyle(fontSize: 12, color: DarkColors.textTertiary)),
        ])),
        Text(amount, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: DarkColors.error)),
      ]),
    );
  }
}

class _KasRow extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _KasRow({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(fontSize: 14, color: DarkColors.textSecondary)),
      Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: color)),
    ]);
  }
}

// ─── Tab 4: Lainnya ───────────────────────────────────────────────────────────

class _LainnyaTab extends StatelessWidget {
  const _LainnyaTab();

  @override
  Widget build(BuildContext context) {
    final menuItems = [
      ('Pengaturan Notifikasi', Icons.notifications_outlined),
      ('Bantuan', Icons.help_outline),
      ('Tentang Tetangga', Icons.info_outline),
      ('Keluar', Icons.logout),
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _StaggeredItem(index: 0, child: _profileSection()),
        const SizedBox(height: 24),
        ...List.generate(menuItems.length, (i) {
          final (label, icon) = menuItems[i];
          final isLast = label == 'Keluar';
          return _StaggeredItem(
            index: i + 1,
            child: Padding(
              padding: EdgeInsets.only(bottom: i < menuItems.length - 1 ? 2 : 0),
              child: _menuTile(label, icon, isLast),
            ),
          );
        }),
      ],
    );
  }

  Widget _profileSection() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            DarkColors.primary.withValues(alpha: 0.15),
            DarkColors.surface,
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DarkColors.primary.withValues(alpha: 0.3)),
      ),
      child: Row(children: [
        Container(
          width: 56, height: 56,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [DarkColors.primary, DarkColors.primary.withValues(alpha: 0.7)],
            ),
          ),
          child: const Center(child: Text('A', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Colors.white))),
        ),
        const SizedBox(width: 16),
        const Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Ahmad Fauzi', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: DarkColors.textPrimary)),
            SizedBox(height: 4),
            Text('Blok A No. 12 · Warga', style: TextStyle(fontSize: 14, color: DarkColors.textSecondary)),
          ]),
        ),
        Icon(Icons.edit_outlined, color: DarkColors.textTertiary, size: 20),
      ]),
    );
  }

  Widget _menuTile(String label, IconData icon, bool isDestructive) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: DarkColors.surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {},
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: isDestructive ? DarkColors.error.withValues(alpha: 0.3) : DarkColors.cardBorder),
            ),
            child: Row(children: [
              Container(
                width: 36, height: 36,
                decoration: BoxDecoration(
                  color: isDestructive ? DarkColors.error.withValues(alpha: 0.1) : DarkColors.surfaceVariant,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: isDestructive ? DarkColors.error : DarkColors.primary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: isDestructive ? DarkColors.error : DarkColors.textPrimary))),
              if (!isDestructive) const Icon(Icons.chevron_right, color: DarkColors.textTertiary, size: 20),
            ]),
          ),
        ),
      ),
    );
  }
}
