import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/core/modules/core_services.dart';
import 'package:tetangga_app/core/widgets/image_source_picker.dart';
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
          .select('period_start')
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

      if (mounted) setState(() { _paidMonths = paidMonths; _isLoading = false; });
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
    return _isLoading
        ? const Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
        : RefreshIndicator(
            onRefresh: _loadPayments,
            color: AppColors.primary,
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: _years.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) => _buildYearCard(_years[i]),
            ),
          );
  }

  Widget _buildYearCard(int year) {
    final paidCount = _paidMonths[year]?.length ?? 0;
    final isExpanded = _expandedYear == year;
    final isCurrentYear = year == DateTime.now().year;
    final totalMonths = isCurrentYear ? DateTime.now().month : 12;
    final isFullyPaid = paidCount >= totalMonths;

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
                    Text('$paidCount/$totalMonths bulan terbayar', style: TextStyle(fontSize: 13, color: isFullyPaid ? AppColors.success : AppColors.textSecondary)),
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
    final isCurrentYear = year == DateTime.now().year;
    final currentMonth = DateTime.now().month;

    return Wrap(
      spacing: 8, runSpacing: 8,
      children: List.generate(12, (i) {
        final month = i + 1;
        final isPaid = paidSet.contains(month);
        final isFuture = isCurrentYear && month > currentMonth;

        return GestureDetector(
          onTap: (_isAdmin && !isPaid && !isFuture) ? () => _markAsPaid(year, month) : null,
          child: Container(
            width: 72, padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: isPaid ? AppColors.success.withValues(alpha: 0.12) : isFuture ? AppColors.surfaceVariant.withValues(alpha: 0.5) : AppColors.error.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: isPaid ? AppColors.success.withValues(alpha: 0.4) : isFuture ? AppColors.border : AppColors.error.withValues(alpha: 0.3)),
            ),
            child: Column(children: [
              Text(monthNames[i], style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: isFuture ? AppColors.textTertiary : isPaid ? AppColors.success : AppColors.error)),
              const SizedBox(height: 2),
              Icon(isPaid ? Icons.check : isFuture ? Icons.remove : Icons.close, size: 14, color: isFuture ? AppColors.textTertiary : isPaid ? AppColors.success : AppColors.error),
            ]),
          ),
        );
      }),
    );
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
  List<_MonthlyData> _monthlyData = [];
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

        // Build monthly data for chart (last 6 months)
        final now = DateTime.now();
        final monthly = <_MonthlyData>[];
        for (int i = 5; i >= 0; i--) {
          final month = DateTime(now.year, now.month - i, 1);
          final monthEnd = DateTime(month.year, month.month + 1, 0);
          final monthStr = '${month.year}-${month.month.toString().padLeft(2, '0')}';

          final income = payList.where((p) {
            final d = DateTime.parse(p['period_start'] as String);
            return d.year == month.year && d.month == month.month;
          }).fold<int>(0, (sum, p) => sum + (p['amount'] as int? ?? 0));

          final expense = expList.where((e) {
            final d = DateTime.parse(e['expenditure_date'] as String);
            return d.year == month.year && d.month == month.month;
          }).fold<int>(0, (sum, e) => sum + (e['amount'] as int? ?? 0));

          final months = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
          monthly.add(_MonthlyData(label: months[month.month - 1], income: income, expense: expense));
        }

        setState(() {
          _expenditures = expList;
          _allPayments = payList;
          _totalSpent = totalSpent;
          _totalCollected = totalCollected;
          _monthlyData = monthly;
          _recalculateSelectedMonth();
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Widget _summaryCard(String label, int amount, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 36, height: 36,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.12)),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
            const SizedBox(height: 2),
            Text(_formatRupiah(amount), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: color)),
          ])),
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

  Future<void> _addExpenditure() async {
    final descController = TextEditingController();
    final amountController = TextEditingController();

    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: Container(width: 36, height: 4, decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 16),
            const Text('Catat Pengeluaran', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            const SizedBox(height: 16),
            TextField(controller: descController, style: const TextStyle(color: AppColors.textPrimary), decoration: const InputDecoration(labelText: 'Keterangan', hintText: 'Gaji satpam Mei')),
            const SizedBox(height: 12),
            TextField(controller: amountController, keyboardType: TextInputType.number, style: const TextStyle(color: AppColors.textPrimary), decoration: const InputDecoration(labelText: 'Jumlah (Rp)', hintText: '5000000', prefixText: 'Rp ')),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () async {
                if (descController.text.trim().isEmpty || amountController.text.trim().isEmpty) return;
                try {
                  final client = Supabase.instance.client;
                  final userId = client.auth.currentUser!.id;
                  final profile = await client.from('profiles').select('tenant_id').eq('id', userId).single();
                  final categories = await client.from('iuran_expenditure_categories').select('id').eq('tenant_id', profile['tenant_id']).eq('is_active', true).limit(1);
                  final categoryId = (categories as List).isNotEmpty ? categories[0]['id'] : null;
                  final amount = int.tryParse(amountController.text.replaceAll(RegExp(r'[^\d]'), '')) ?? 0;

                  await client.from('iuran_expenditures').insert({
                    'tenant_id': profile['tenant_id'],
                    'category_id': categoryId,
                    'description': descController.text.trim(),
                    'amount': amount,
                    'expenditure_date': DateTime.now().toIso8601String().split('T')[0],
                    'recorded_by': userId,
                  });
                  if (ctx.mounted) Navigator.of(ctx).pop(true);
                } catch (e) {
                  if (ctx.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e'), behavior: SnackBarBehavior.floating));
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );

    if (result == true) _loadData();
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
                        // Summary cards: Pemasukan, Pengeluaran, Saldo
                        Row(
                          children: [
                            Expanded(child: _summaryCard('Pemasukan', _totalCollected, AppColors.success, Icons.arrow_downward)),
                            const SizedBox(width: 8),
                            Expanded(child: _summaryCard('Pengeluaran', _totalSpent, AppColors.error, Icons.arrow_upward)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _summaryCard('Saldo Kas', _totalCollected - _totalSpent, AppColors.primary, Icons.account_balance_wallet),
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
                            Text('${_expenditures.length} item', style: const TextStyle(fontSize: 12, color: AppColors.textTertiary)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (_expenditures.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: AppColors.border)),
                            child: const Center(child: Text('Belum ada pengeluaran', style: TextStyle(color: AppColors.textSecondary))),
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

class _MonthlyData {
  final String label;
  final int income;
  final int expense;
  const _MonthlyData({required this.label, required this.income, required this.expense});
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
  final _imagePicker = ImagePicker();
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
