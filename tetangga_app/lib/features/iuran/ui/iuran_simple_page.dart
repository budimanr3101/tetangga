import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/core/modules/core_services.dart';
import 'package:tetangga_app/core/widgets/image_source_picker.dart';
import 'package:tetangga_app/features/iuran/ui/payment_webview_page.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Iuran page with 2 tabs: Status Bayar + Pengeluaran.
class IuranSimplePage extends StatefulWidget {
  final CoreServices services;
  const IuranSimplePage({super.key, required this.services});

  @override
  State<IuranSimplePage> createState() => _IuranSimplePageState();
}

class _IuranSimplePageState extends State<IuranSimplePage> with SingleTickerProviderStateMixin {
  late final TabController _tabController;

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Iuran'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Status Bayar'),
            Tab(text: 'Pengeluaran'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _StatusBayarTab(services: widget.services),
          _PengeluaranTab(services: widget.services),
        ],
      ),
    );
  }
}

// ─── Tab 1: Status Bayar ──────────────────────────────────────────────────────

class _StatusBayarTab extends StatefulWidget {
  final CoreServices services;
  const _StatusBayarTab({required this.services});

  @override
  State<_StatusBayarTab> createState() => _StatusBayarTabState();
}

class _StatusBayarTabState extends State<_StatusBayarTab> {
  Map<int, Set<int>> _paidMonths = {};
  Map<int, Set<int>> _issuedMonths = {};
  Map<String, Map<String, dynamic>> _issuedBillByMonth = {};
  bool _isLoading = true;
  int? _expandedYear;
  int _monthlyAmount = 0;
  bool get _isAdmin =>
      widget.services.authContext.hasRole('admin') ||
      widget.services.authContext.hasRole('super_admin');

  List<int> get _years {
    final now = DateTime.now().year;
    return [now, now - 1, now - 2];
  }

  @override
  void initState() {
    super.initState();
    _expandedYear = DateTime.now().year;
    _loadPayments();
  }

  Future<void> _loadPayments() async {
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;
      final response = await client
          .from('iuran_payments')
          .select('period_start, category_id, iuran_categories(id, name, amount)')
          .eq('resident_id', userId);

      // Load monthly amount from active category
      final profile = await client.from('profiles').select('tenant_id').eq('id', userId).single();
      final categories = await client.from('iuran_categories').select('amount').eq('tenant_id', profile['tenant_id']).eq('is_active', true).limit(1);
      if ((categories as List).isNotEmpty) {
        _monthlyAmount = categories[0]['amount'] as int;
      }

      final payments = List<Map<String, dynamic>>.from(response);
      final paidMonths = <int, Set<int>>{};
      for (final p in payments) {
        final date = DateTime.parse(p['period_start'] as String);
        paidMonths.putIfAbsent(date.year, () => {});
        paidMonths[date.year]!.add(date.month);
      }

      final periods = await client
          .from('iuran_billing_periods')
          .select('period_start, category_id, iuran_categories(id, name, amount)')
          .eq('tenant_id', profile['tenant_id']);

      final issuedMonths = <int, Set<int>>{};
      final issuedBillByMonth = <String, Map<String, dynamic>>{};

      for (final period in List<Map<String, dynamic>>.from(periods)) {
        final date = DateTime.parse(period['period_start'] as String);
        issuedMonths.putIfAbsent(date.year, () => {});
        issuedMonths[date.year]!.add(date.month);
        issuedBillByMonth[_monthKey(date.year, date.month)] = period;
      }

      for (final payment in payments) {
        final date = DateTime.parse(payment['period_start'] as String);
        issuedMonths.putIfAbsent(date.year, () => {});
        issuedMonths[date.year]!.add(date.month);
        issuedBillByMonth.putIfAbsent(_monthKey(date.year, date.month), () => payment);
      }

      if (mounted) setState(() { _paidMonths = paidMonths; _issuedMonths = issuedMonths; _issuedBillByMonth = issuedBillByMonth; _isLoading = false; });
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _markAsPaid(int year, int month) async {
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;
      final profile = await client.from('profiles').select('tenant_id').eq('id', userId).single();
      final categories = await client.from('iuran_categories').select('id, amount').eq('tenant_id', profile['tenant_id']).eq('is_active', true).limit(1);

      String? categoryId;
      int amount = 150000;
      if ((categories as List).isNotEmpty) { categoryId = categories[0]['id'] as String; amount = categories[0]['amount'] as int; }

      final periodStart = DateTime(year, month, 1);
      final periodEnd = DateTime(year, month + 1, 0);

      await client.from('iuran_payments').insert({
        'tenant_id': profile['tenant_id'], 'resident_id': userId, 'category_id': categoryId,
        'amount': amount, 'period_start': periodStart.toIso8601String().split('T')[0],
        'period_end': periodEnd.toIso8601String().split('T')[0],
        'payment_date': DateTime.now().toIso8601String().split('T')[0], 'recorded_by': userId,
      });
      await _loadPayments();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pembayaran dicatat'), behavior: SnackBarBehavior.floating, duration: Duration(seconds: 1)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e'), behavior: SnackBarBehavior.floating));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary));
    }

    final currentYear = DateTime.now().year;
    final paidThisYear = _paidMonths[currentYear]?.length ?? 0;
    final issuedThisYear = _issuedMonths[currentYear]?.length ?? 0;
    final unpaidThisYear = issuedThisYear - paidThisYear;

    return RefreshIndicator(
      onRefresh: _loadPayments,
      color: AppColors.primary,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Summary card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.primary, AppColors.primary.withValues(alpha: 0.85)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.account_balance_wallet, size: 20, color: Colors.white70),
                    const SizedBox(width: 8),
                    const Text('Iuran Bulanan', style: TextStyle(fontSize: 13, color: Colors.white70, fontWeight: FontWeight.w500)),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: unpaidThisYear == 0 ? Colors.white24 : Colors.red.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        unpaidThisYear == 0 ? 'Lunas' : '$unpaidThisYear belum bayar',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_monthlyAmount > 0)
                  Text(
                    'Rp ${_monthlyAmount.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}',
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: -1),
                  ),
                const SizedBox(height: 4),
                Text(
                  issuedThisYear == 0 ? 'Belum ada tagihan terbit di $currentYear' : '$paidThisYear dari $issuedThisYear tagihan terbayar di $currentYear',
                  style: const TextStyle(fontSize: 13, color: Colors.white70),
                ),
                const SizedBox(height: 12),
                // Progress bar
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: issuedThisYear > 0 ? paidThisYear / issuedThisYear : 0,
                    backgroundColor: Colors.white24,
                    valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                    minHeight: 6,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          // Year cards
          ..._years.map((year) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _buildYearCard(year),
          )),
        ],
      ),
    );
  }

  Widget _buildYearCard(int year) {
    final paidCount = _paidMonths[year]?.length ?? 0;
    final issuedCount = _issuedMonths[year]?.length ?? 0;
    final isExpanded = _expandedYear == year;
    final isFullyPaid = issuedCount > 0 && paidCount >= issuedCount;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isFullyPaid ? AppColors.success.withValues(alpha: 0.5) : paidCount == 0 ? AppColors.error.withValues(alpha: 0.3) : AppColors.border),
      ),
      child: Column(
        children: [
          GestureDetector(
            onTap: () => setState(() => _expandedYear = isExpanded ? null : year),
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 44, height: 44,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: (isFullyPaid ? AppColors.success : paidCount > 0 ? AppColors.secondary : AppColors.error).withValues(alpha: 0.12)),
                    child: Icon(isFullyPaid ? Icons.check_circle : paidCount > 0 ? Icons.timelapse : Icons.cancel, color: isFullyPaid ? AppColors.success : paidCount > 0 ? AppColors.secondary : AppColors.error, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('$year', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                    const SizedBox(height: 2),
                    Text(issuedCount == 0 ? 'Belum ada tagihan terbit' : '$paidCount/$issuedCount tagihan terbayar', style: TextStyle(fontSize: 13, color: isFullyPaid ? AppColors.success : AppColors.textSecondary)),
                    if (_monthlyAmount > 0) ...[
                      const SizedBox(height: 2),
                      Text('Rp ${_monthlyAmount.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}/bulan', style: const TextStyle(fontSize: 11, color: AppColors.textTertiary)),
                    ],
                  ])),
                  Icon(isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down, color: AppColors.textSecondary),
                ],
              ),
            ),
          ),
          if (isExpanded) ...[
            const Divider(height: 1, color: AppColors.border),
            Padding(padding: const EdgeInsets.all(12), child: _buildMonthGrid(year)),
          ],
        ],
      ),
    );
  }

  Widget _buildMonthGrid(int year) {
    final monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
    final paidSet = _paidMonths[year] ?? {};
    final issuedSet = _issuedMonths[year] ?? {};
    final isCurrentYear = year == DateTime.now().year;
    final currentMonth = DateTime.now().month;

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.4,
      ),
      itemCount: 12,
      itemBuilder: (_, i) {
        final month = i + 1;
        final isPaid = paidSet.contains(month);
        final isIssued = issuedSet.contains(month);
        final isFuture = isCurrentYear && month > currentMonth;
        final isCurrent = isCurrentYear && month == currentMonth && isIssued && !isPaid;

        return GestureDetector(
          onTap: (isIssued && !isPaid && !isFuture) ? () => _handleMonthTap(year, month) : null,
          child: Container(
            decoration: BoxDecoration(
              color: isPaid
                  ? AppColors.success.withValues(alpha: 0.12)
                  : isCurrent
                      ? AppColors.error.withValues(alpha: 0.1)
                      : (!isIssued || isFuture)
                          ? AppColors.surfaceVariant.withValues(alpha: 0.4)
                          : AppColors.error.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isPaid
                    ? AppColors.success.withValues(alpha: 0.4)
                    : isCurrent
                        ? AppColors.error.withValues(alpha: 0.5)
                        : (!isIssued || isFuture)
                            ? AppColors.border.withValues(alpha: 0.5)
                            : AppColors.error.withValues(alpha: 0.2),
                width: isCurrent ? 1.5 : 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  monthNames[i],
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: (!isIssued || isFuture) ? AppColors.textTertiary : isPaid ? AppColors.success : AppColors.error,
                  ),
                ),
                const SizedBox(height: 3),
                Icon(
                  isPaid ? Icons.check_circle : (!isIssued || isFuture) ? Icons.circle_outlined : Icons.cancel,
                  size: 16,
                  color: (!isIssued || isFuture) ? AppColors.textTertiary.withValues(alpha: 0.4) : isPaid ? AppColors.success : AppColors.error,
                ),
                if (isIssued && !isPaid && !isFuture) ...[
                  const SizedBox(height: 2),
                  Text(
                    _isAdmin ? 'Catat' : 'Bayar',
                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: _isAdmin ? AppColors.primary : AppColors.error),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  String _monthKey(int year, int month) => '$year-${month.toString().padLeft(2, '0')}';

  Future<void> _handleMonthTap(int year, int month) async {
    if (_isAdmin) {
      // Admin: show options — record manually or pay online
      final choice = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(width: 36, height: 4, decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2))),
                const SizedBox(height: 16),
                ListTile(
                  leading: Container(
                    width: 44, height: 44,
                    decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
                    child: const Icon(Icons.payment, color: AppColors.primary),
                  ),
                  title: const Text('Bayar Online', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                  subtitle: const Text('Via QRIS, Transfer, E-Wallet', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  onTap: () => Navigator.of(ctx).pop('online'),
                ),
                ListTile(
                  leading: Container(
                    width: 44, height: 44,
                    decoration: BoxDecoration(color: AppColors.success.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
                    child: const Icon(Icons.check_circle_outline, color: AppColors.success),
                  ),
                  title: const Text('Catat Manual', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                  subtitle: const Text('Tandai sudah bayar (admin)', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  onTap: () => Navigator.of(ctx).pop('manual'),
                ),
              ],
            ),
          ),
        ),
      );

      if (choice == 'online') {
        await _openPayment(year, month);
      } else if (choice == 'manual') {
        await _markAsPaid(year, month);
      }
    } else {
      // Resident: open online payment directly
      await _openPayment(year, month);
    }
  }

  Future<void> _openPayment(int year, int month) async {
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser!.id;
    final profile = await client.from('profiles').select('tenant_id').eq('id', userId).single();
    final issuedBill = _issuedBillByMonth[_monthKey(year, month)];
    final issuedCategory = issuedBill?['iuran_categories'];
    final categories = issuedCategory != null ? [issuedCategory] : await client.from('iuran_categories').select('id, name, amount').eq('tenant_id', profile['tenant_id']).eq('is_active', true).limit(1);

    if (categories.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Belum ada kategori iuran aktif'), behavior: SnackBarBehavior.floating),
        );
      }
      return;
    }

    final category = categories[0];
    final categoryId = category['id'] as String;
    final categoryName = category['name'] as String;
    final amount = category['amount'] as int;

    if (!mounted) return;

    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PaymentWebViewPage(
          categoryId: categoryId,
          categoryName: categoryName,
          amount: amount,
          year: year,
          month: month,
        ),
      ),
    );

    if (result == true) {
      await _loadPayments();
    }
  }
}

// ─── Tab 2: Pengeluaran ───────────────────────────────────────────────────────

class _PengeluaranTab extends StatefulWidget {
  final CoreServices services;
  const _PengeluaranTab({required this.services});

  @override
  State<_PengeluaranTab> createState() => _PengeluaranTabState();
}

class _PengeluaranTabState extends State<_PengeluaranTab> {
  List<Map<String, dynamic>> _expenditures = [];
  List<Map<String, dynamic>> _allPayments = [];
  bool _isLoading = true;
  int _totalSpent = 0;
  int _totalCollected = 0;
  int _selectedMonth = DateTime.now().month;
  int _selectedYear = DateTime.now().year;
  int _selectedMonthIncome = 0;
  int _selectedMonthExpense = 0;
  bool get _isAdmin =>
      widget.services.authContext.hasRole('admin') ||
      widget.services.authContext.hasRole('super_admin');

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final client = Supabase.instance.client;

      // Load expenditures
      final expResponse = await client
          .from('iuran_expenditures')
          .select('*, iuran_expenditure_categories(name)')
          .order('expenditure_date', ascending: false)
          .limit(50);

      // Load total collected (all payments)
      final payResponse = await client
          .from('iuran_payments')
          .select('amount, period_start');

      if (mounted) {
        final expList = List<Map<String, dynamic>>.from(expResponse);
        final payList = List<Map<String, dynamic>>.from(payResponse);
        final totalSpent = expList.fold<int>(0, (sum, e) => sum + (e['amount'] as int? ?? 0));
        final totalCollected = payList.fold<int>(0, (sum, p) => sum + (p['amount'] as int? ?? 0));

        setState(() {
          _expenditures = expList;
          _allPayments = payList;
          _totalSpent = totalSpent;
          _totalCollected = totalCollected;
          _recalculateSelectedMonth();
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _financeItem(String label, int amount, Color color, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          const SizedBox(height: 2),
          Text(
            _formatRupiah(amount),
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthlyChart() {
    final total = _selectedMonthIncome + _selectedMonthExpense;
    final incomePercent = total > 0 ? _selectedMonthIncome / total : 0.5;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          // Month filter
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left, size: 20),
                onPressed: () => _changeMonth(-1),
                color: AppColors.textSecondary,
              ),
              Text(
                '${_monthNames[_selectedMonth - 1]} $_selectedYear',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right, size: 20),
                onPressed: () => _changeMonth(1),
                color: AppColors.textSecondary,
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Pie chart (simple donut)
          SizedBox(
            width: 120,
            height: 120,
            child: CustomPaint(
              painter: _DonutChartPainter(
                incomePercent: incomePercent,
                incomeColor: AppColors.success,
                expenseColor: AppColors.error,
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Saldo', style: TextStyle(fontSize: 10, color: AppColors.textTertiary)),
                    Text(
                      _shortAmount(_selectedMonthIncome - _selectedMonthExpense),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Legend with amounts
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _chartLegend('Pemasukan', _selectedMonthIncome, AppColors.success),
              _chartLegend('Pengeluaran', _selectedMonthExpense, AppColors.error),
            ],
          ),
        ],
      ),
    );
  }

  Widget _chartLegend(String label, int amount, Color color) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 4),
            Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          ],
        ),
        const SizedBox(height: 2),
        Text(_formatRupiah(amount), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color)),
      ],
    );
  }

  void _changeMonth(int delta) {
    setState(() {
      _selectedMonth += delta;
      if (_selectedMonth > 12) { _selectedMonth = 1; _selectedYear++; }
      if (_selectedMonth < 1) { _selectedMonth = 12; _selectedYear--; }
      _recalculateSelectedMonth();
    });
  }

  void _recalculateSelectedMonth() {
    _selectedMonthIncome = _allPayments.where((p) {
      final d = DateTime.parse(p['period_start'] as String);
      return d.year == _selectedYear && d.month == _selectedMonth;
    }).fold<int>(0, (sum, p) => sum + (p['amount'] as int? ?? 0));

    _selectedMonthExpense = _expenditures.where((e) {
      final d = DateTime.parse(e['expenditure_date'] as String);
      return d.year == _selectedYear && d.month == _selectedMonth;
    }).fold<int>(0, (sum, e) => sum + (e['amount'] as int? ?? 0));
  }

  static const _monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];

  String _shortAmount(int amount) {
    if (amount >= 1000000) return '${(amount / 1000000).toStringAsFixed(1)}jt';
    if (amount >= 1000) return '${(amount / 1000).toStringAsFixed(0)}rb';
    return '$amount';
  }

  @override
  Widget build(BuildContext context) {
    return _isLoading
        ? const Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
        : Column(
            children: [
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _loadData,
                  color: AppColors.primary,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Finance summary card
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(child: _financeItem('Pemasukan', _totalCollected, AppColors.success, Icons.trending_up)),
                                  Container(width: 1, height: 40, color: AppColors.border),
                                  Expanded(child: _financeItem('Pengeluaran', _totalSpent, AppColors.error, Icons.trending_down)),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(alpha: 0.06),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.account_balance_wallet, size: 18, color: AppColors.primary),
                                    const SizedBox(width: 8),
                                    const Text('Saldo Kas: ', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                                    Text(
                                      _formatRupiah(_totalCollected - _totalSpent),
                                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.primary),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Monthly chart
                        const Text('Grafik Bulanan', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                        const SizedBox(height: 12),
                        _buildMonthlyChart(),
                        const SizedBox(height: 20),

                        // Expenditure list
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Riwayat Pengeluaran', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(10)),
                              child: Text('${_expenditures.length} item', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: AppColors.textTertiary)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (_expenditures.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(32),
                            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.border)),
                            child: const Center(
                              child: Column(
                                children: [
                                  Icon(Icons.receipt_long_outlined, size: 36, color: AppColors.textTertiary),
                                  SizedBox(height: 8),
                                  Text('Belum ada pengeluaran', style: TextStyle(fontSize: 14, color: AppColors.textSecondary)),
                                ],
                              ),
                            ),
                          )
                        else
                          ...List.generate(_expenditures.length, (i) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _buildExpenditureItem(_expenditures[i]),
                          )),
                      ],
                    ),
                  ),
                ),
              ),
              // Admin: add expenditure button
              if (_isAdmin)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton.icon(
                      onPressed: () async {
                        final result = await Navigator.of(context).push<bool>(
                          MaterialPageRoute(builder: (_) => _CatatPengeluaranPage(services: widget.services)),
                        );
                        if (result == true) _loadData();
                      },
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Catat Pengeluaran', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
            ],
          );
  }

  Widget _buildExpenditureItem(Map<String, dynamic> exp) {
    final description = exp['description'] as String? ?? '';
    final amount = exp['amount'] as int? ?? 0;
    final date = DateTime.parse(exp['expenditure_date'] as String);
    final category = (exp['iuran_expenditure_categories'] as Map<String, dynamic>?)?['name'] as String? ?? '';

    final monthNames = ['', 'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(description, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppColors.textPrimary)),
            const SizedBox(height: 2),
            Text('${category.isNotEmpty ? "$category · " : ""}${date.day} ${monthNames[date.month]} ${date.year}', style: const TextStyle(fontSize: 12, color: AppColors.textTertiary)),
          ])),
          Text(_formatRupiah(amount), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.error)),
        ],
      ),
    );
  }

  String _formatRupiah(int amount) {
    final str = amount.abs().toString();
    final buffer = StringBuffer();
    for (var i = 0; i < str.length; i++) {
      if (i > 0 && (str.length - i) % 3 == 0) buffer.write('.');
      buffer.write(str[i]);
    }
    return '${amount < 0 ? '-' : ''}Rp $buffer';
  }
}

/// Custom painter for donut/pie chart showing income vs expense.
class _DonutChartPainter extends CustomPainter {
  final double incomePercent;
  final Color incomeColor;
  final Color expenseColor;

  _DonutChartPainter({
    required this.incomePercent,
    required this.incomeColor,
    required this.expenseColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final strokeWidth = 16.0;
    final rect = Rect.fromCircle(center: center, radius: radius - strokeWidth / 2);

    // Background circle
    final bgPaint = Paint()
      ..color = const Color(0xFF2A2A2A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius - strokeWidth / 2, bgPaint);

    // Income arc (green)
    final incomeSweep = incomePercent * 2 * 3.14159;
    final incomePaint = Paint()
      ..color = incomeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, -3.14159 / 2, incomeSweep, false, incomePaint);

    // Expense arc (red)
    final expenseSweep = (1 - incomePercent) * 2 * 3.14159;
    final expensePaint = Paint()
      ..color = expenseColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, -3.14159 / 2 + incomeSweep, expenseSweep, false, expensePaint);
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) {
    return oldDelegate.incomePercent != incomePercent;
  }
}


/// Full-page form for recording expenditure (admin only).
/// Includes description, amount, photo proof upload.
class _CatatPengeluaranPage extends StatefulWidget {
  final CoreServices services;
  const _CatatPengeluaranPage({required this.services});

  @override
  State<_CatatPengeluaranPage> createState() => _CatatPengeluaranPageState();
}

class _CatatPengeluaranPageState extends State<_CatatPengeluaranPage> {
  final _descController = TextEditingController();
  final _amountController = TextEditingController();
  XFile? _proofImage;
  bool _isSubmitting = false;
  List<Map<String, dynamic>> _categories = [];
  String? _selectedCategoryId;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;
      final profile = await client.from('profiles').select('tenant_id').eq('id', userId).single();
      final response = await client
          .from('iuran_expenditure_categories')
          .select()
          .eq('tenant_id', profile['tenant_id'])
          .eq('is_active', true)
          .order('name', ascending: true);
      if (mounted) {
        setState(() => _categories = List<Map<String, dynamic>>.from(response));
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _descController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_descController.text.trim().isEmpty || _amountController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Keterangan dan jumlah wajib diisi'), behavior: SnackBarBehavior.floating));
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;
      final profile = await client.from('profiles').select('tenant_id').eq('id', userId).single();
      final tenantId = profile['tenant_id'] as String;

      // Get selected category
      final categoryId = _selectedCategoryId;

      // Upload proof image if provided
      String? proofUrl;
      if (_proofImage != null) {
        final bytes = await _proofImage!.readAsBytes();
        final ext = _proofImage!.name.split('.').last;
        final path = 'expenditures/$userId/${DateTime.now().millisecondsSinceEpoch}.$ext';
        await client.storage.from('post-images').uploadBinary(path, bytes, fileOptions: const FileOptions(upsert: true));
        proofUrl = client.storage.from('post-images').getPublicUrl(path);
      }

      final amount = int.tryParse(_amountController.text.replaceAll(RegExp(r'[^\d]'), '')) ?? 0;

      await client.from('iuran_expenditures').insert({
        'tenant_id': tenantId,
        'category_id': categoryId,
        'description': _descController.text.trim(),
        'amount': amount,
        'expenditure_date': DateTime.now().toIso8601String().split('T')[0],
        'proof_image_url': proofUrl,
        'recorded_by': userId,
      });

      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e'), behavior: SnackBarBehavior.floating));
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Catat Pengeluaran')),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _descController,
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: const InputDecoration(labelText: 'Keterangan', hintText: 'Gaji satpam bulan Mei'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _amountController,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: const InputDecoration(labelText: 'Jumlah (Rp)', hintText: '5000000', prefixText: 'Rp '),
                  ),
                  const SizedBox(height: 16),
                  // Category selector
                  const Text('Kategori', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                  const SizedBox(height: 8),
                  if (_categories.isNotEmpty)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _categories.map((cat) {
                        final catId = cat['id'] as String;
                        final catName = cat['name'] as String;
                        final isSelected = _selectedCategoryId == catId;
                        return GestureDetector(
                          onTap: () => setState(() => _selectedCategoryId = catId),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: isSelected ? AppColors.primary.withValues(alpha: 0.12) : Colors.transparent,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: isSelected ? AppColors.primary : AppColors.border),
                            ),
                            child: Text(catName, style: TextStyle(fontSize: 12, fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400, color: isSelected ? AppColors.primary : AppColors.textSecondary)),
                          ),
                        );
                      }).toList(),
                    ),
                  const SizedBox(height: 20),
                  // Photo proof
                  const Text('Bukti Pengeluaran (opsional)', style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                  const SizedBox(height: 8),
                  if (_proofImage != null) ...[
                    Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: FutureBuilder<Uint8List>(
                            future: _proofImage!.readAsBytes(),
                            builder: (_, snap) => snap.hasData
                                ? Image.memory(snap.data!, height: 180, width: double.infinity, fit: BoxFit.cover)
                                : Container(height: 180, color: AppColors.surfaceVariant),
                          ),
                        ),
                        Positioned(
                          top: 8, right: 8,
                          child: GestureDetector(
                            onTap: () => setState(() => _proofImage = null),
                            child: Container(
                              width: 28, height: 28,
                              decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                              child: const Icon(Icons.close, size: 16, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  GestureDetector(
                    onTap: () async {
                      final image = await showImageSourcePicker(context);
                      if (image != null) setState(() => _proofImage = image);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(8)),
                      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const Icon(Icons.camera_alt_outlined, size: 20, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Text(_proofImage == null ? 'Upload Bukti Foto' : 'Ganti Foto', style: const TextStyle(fontSize: 14, color: AppColors.primary, fontWeight: FontWeight.w500)),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text('Foto nota/kwitansi untuk transparansi ke warga', style: TextStyle(fontSize: 11, color: AppColors.textTertiary)),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: _isSubmitting ? null : _submit,
                child: _isSubmitting
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Simpan Pengeluaran', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
