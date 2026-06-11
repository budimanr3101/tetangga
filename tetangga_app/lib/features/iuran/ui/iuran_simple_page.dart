import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:tetangga_app/core/modules/core_services.dart';
import 'package:tetangga_app/core/widgets/image_source_picker.dart';
import 'package:tetangga_app/features/iuran/ui/payment_webview_page.dart';
import 'package:tetangga_app/shell/theme/app_theme.dart';

class IuranSimplePage extends StatefulWidget {
  final CoreServices services;
   IuranSimplePage({super.key, required this.services});

  @override
  State<IuranSimplePage> createState() => _IuranSimplePageState();
}

class _IuranSimplePageState extends State<IuranSimplePage>
    with SingleTickerProviderStateMixin {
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
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title:  Text(
          'Iuran',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Theme.of(context).colorScheme.onSurface,
            letterSpacing: 0.2,
          ),
        ),
        iconTheme:  IconThemeData(color: Theme.of(context).colorScheme.onSurface),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Theme.of(context).colorScheme.onSurface,
          unselectedLabelColor: Theme.of(context).hintColor,
          indicatorColor: AppColors.primary,
          indicatorWeight: 2.5,
          indicatorSize: TabBarIndicatorSize.label,
          dividerColor: Colors.transparent,
          labelStyle:  TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          unselectedLabelStyle:  TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
          tabs:  [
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

// ─── Helpers ───────────────────────────────────────────────────────────────

String _formatRupiah(int amount) {
  final str = amount.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < str.length; i++) {
    if (i > 0 && (str.length - i) % 3 == 0) buffer.write('.');
    buffer.write(str[i]);
  }
  return '${amount < 0 ? '-' : ''}Rp ${buffer.toString()}';
}

// ─── Tab 1: Status Bayar ────────────────────────────────────────────────────

class _StatusBayarTab extends StatefulWidget {
  final CoreServices services;
   _StatusBayarTab({required this.services});

  @override
  State<_StatusBayarTab> createState() => _StatusBayarTabState();
}

class _StatusBayarTabState extends State<_StatusBayarTab> {
  Map<int, Set<int>> _issuedMonths = {};
  Map<String, List<Map<String, dynamic>>> _issuedBillsByMonth = {};
  Map<String, Set<String>> _paidCategoriesByMonth = {};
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

      final profile =
          await client.from('profiles').select('tenant_id').eq('id', userId).single();
      final categories = await client
          .from('iuran_categories')
          .select('amount')
          .eq('tenant_id', profile['tenant_id'])
          .eq('is_active', true)
          .limit(1);
      if ((categories as List).isNotEmpty) {
        _monthlyAmount = categories[0]['amount'] as int;
      }

      final payments = List<Map<String, dynamic>>.from(response);
      final paidCategoriesByMonth = <String, Set<String>>{};

      for (final p in payments) {
        final date = DateTime.parse(p['period_start'] as String);
        final categoryId = p['category_id'] as String?;
        final monthKey = _monthKey(date.year, date.month);
        if (categoryId != null) {
          paidCategoriesByMonth.putIfAbsent(monthKey, () => {});
          paidCategoriesByMonth[monthKey]!.add(categoryId);
        }
      }

      final periods = await client
          .from('iuran_billing_periods')
          .select('period_start, category_id, iuran_categories(id, name, amount)')
          .eq('tenant_id', profile['tenant_id']);

      final issuedMonths = <int, Set<int>>{};
      final issuedBillsByMonth = <String, List<Map<String, dynamic>>>{};

      for (final period in List<Map<String, dynamic>>.from(periods)) {
        final date = DateTime.parse(period['period_start'] as String);
        final monthKey = _monthKey(date.year, date.month);
        issuedMonths.putIfAbsent(date.year, () => {});
        issuedMonths[date.year]!.add(date.month);
        issuedBillsByMonth.putIfAbsent(monthKey, () => []);
        issuedBillsByMonth[monthKey]!.add(period);
      }

      for (final payment in payments) {
        final date = DateTime.parse(payment['period_start'] as String);
        final monthKey = _monthKey(date.year, date.month);
        issuedMonths.putIfAbsent(date.year, () => {});
        issuedMonths[date.year]!.add(date.month);
        final existing = issuedBillsByMonth[monthKey] ?? [];
        final paymentCatId = payment['category_id'] as String?;
        final alreadyHasCategory = existing.any((b) => b['category_id'] == paymentCatId);
        if (!alreadyHasCategory) {
          issuedBillsByMonth.putIfAbsent(monthKey, () => []);
          issuedBillsByMonth[monthKey]!.add(payment);
        }
      }

      if (mounted) {
        setState(() {
          _issuedMonths = issuedMonths;
          _issuedBillsByMonth = issuedBillsByMonth;
          _paidCategoriesByMonth = paidCategoriesByMonth;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _markAsPaid(int year, int month) async {
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;
      final profile =
          await client.from('profiles').select('tenant_id').eq('id', userId).single();
      final categories = await client
          .from('iuran_categories')
          .select('id, amount')
          .eq('tenant_id', profile['tenant_id'])
          .eq('is_active', true)
          .limit(1);

      String? categoryId;
      int amount = 150000;
      if ((categories as List).isNotEmpty) {
        categoryId = categories[0]['id'] as String;
        amount = categories[0]['amount'] as int;
      }

      final periodStart = DateTime(year, month, 1);
      final periodEnd = DateTime(year, month + 1, 0);

      await client.from('iuran_payments').insert({
        'tenant_id': profile['tenant_id'],
        'resident_id': userId,
        'category_id': categoryId,
        'amount': amount,
        'period_start': periodStart.toIso8601String().split('T')[0],
        'period_end': periodEnd.toIso8601String().split('T')[0],
        'payment_date': DateTime.now().toIso8601String().split('T')[0],
        'recorded_by': userId,
      });
      await _loadPayments();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
           SnackBar(
            content: Text('Pembayaran dicatat', style: TextStyle(fontSize: 13)),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
            backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal: $e', style:  TextStyle(fontSize: 13)),
            behavior: SnackBarBehavior.floating,
            shape:  RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
            backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return  Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.primary),
        ),
      );
    }

    final currentYear = DateTime.now().year;
    final issuedSetThisYear = _issuedMonths[currentYear] ?? {};
    final issuedThisYear = issuedSetThisYear.length;
    int paidThisYear = 0;
    int unpaidAmountThisYear = 0;

    for (final month in issuedSetThisYear) {
      final monthKey = _monthKey(currentYear, month);
      final issuedBills = _issuedBillsByMonth[monthKey] ?? [];
      final paidCats = _paidCategoriesByMonth[monthKey] ?? <String>{};
      final allPaid = issuedBills.isNotEmpty &&
          issuedBills.every((bill) {
            final catId = bill['category_id'] as String?;
            return catId != null && paidCats.contains(catId);
          });
      if (allPaid) {
        paidThisYear++;
      } else {
        // Calculate outstanding amount for this month
        for (final bill in issuedBills) {
          final catId = bill['category_id'] as String?;
          if (catId != null && !paidCats.contains(catId)) {
            final cat = bill['iuran_categories'] as Map<String, dynamic>?;
            final amount = (cat?['amount'] as int?) ?? _monthlyAmount;
            unpaidAmountThisYear += amount;
          }
        }
      }
    }
    final unpaidThisYear = issuedThisYear - paidThisYear;

    return RefreshIndicator(
      onRefresh: _loadPayments,
      color: AppColors.primary,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: ListView(
        padding:  EdgeInsets.all(16),
        children: [
          // Summary card — premium dashboard style
          Container(
            padding:  EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: LinearGradient(
                colors: unpaidThisYear == 0
                    ? [AppColors.primary,  Color(0xFF34D399)] // teal → emerald
                    : [AppColors.primary,  Color(0xFFF59E0B)], // teal → amber
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                  color: unpaidThisYear == 0
                      ? AppColors.primary.withValues(alpha: 0.25)
                      :  Color(0xFFF59E0B).withValues(alpha: 0.25),
                  blurRadius: 20,
                  offset:  Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header row
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Theme.of(context).dividerColor.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Theme.of(context).dividerColor.withValues(alpha: 0.25)),
                      ),
                      child:  Icon(
                        Icons.account_balance_wallet,
                        size: 20,
                        color: Colors.white,
                      ),
                    ),
                     SizedBox(width: 12),
                     Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Iuran Bulanan',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.white70,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Ringkasan tagihan Anda',
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.white54,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Pill badge
                    Container(
                      padding:  EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: Theme.of(context).dividerColor.withValues(alpha: 0.20),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Theme.of(context).dividerColor.withValues(alpha: 0.30)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            unpaidThisYear == 0 ? Icons.check_circle : Icons.warning_amber_rounded,
                            size: 12,
                            color: Colors.white,
                          ),
                           SizedBox(width: 4),
                          Text(
                            unpaidThisYear == 0 ? 'Lunas' : '$unpaidThisYear belum bayar',
                            style:  TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                 SizedBox(height: 16),
                // Amount
                if (issuedThisYear > 0)
                  Text(
                    _formatRupiah(unpaidAmountThisYear),
                    style:  TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: -1.2,
                    ),
                  )
                else
                  Text(
                    _formatRupiah(0),
                    style:  TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: -1.2,
                    ),
                  ),
                 SizedBox(height: 4),
                Text(
                  issuedThisYear == 0
                      ? 'Belum ada tagihan terbit di $currentYear'
                      : '$paidThisYear dari $issuedThisYear tagihan terbayar di $currentYear',
                  style:  TextStyle(fontSize: 12, color: Colors.white70, fontWeight: FontWeight.w500),
                ),
                 SizedBox(height: 14),
                // Progress bar
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: issuedThisYear > 0 ? paidThisYear / issuedThisYear : 0,
                    backgroundColor: Theme.of(context).dividerColor.withValues(alpha: 0.15),
                    valueColor:  AlwaysStoppedAnimation<Color>(Colors.white),
                    minHeight: 8,
                  ),
                ),
                 SizedBox(height: 6),
                // Percentage
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    issuedThisYear > 0 ? '${(paidThisYear / issuedThisYear * 100).round()}% lunas' : '0% lunas',
                    style:  TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.white54),
                  ),
                ),
              ],
            ),
          ),
           SizedBox(height: 20),
          ..._years.map((year) => Padding(
                padding:  EdgeInsets.only(bottom: 12),
                child: _buildYearCard(year),
              )),
        ],
      ),
    );
  }

  Widget _buildYearCard(int year) {
    final issuedSet = _issuedMonths[year] ?? {};
    final issuedCount = issuedSet.length;

    int paidCount = 0;
    for (final month in issuedSet) {
      final monthKey = _monthKey(year, month);
      final issuedBills = _issuedBillsByMonth[monthKey] ?? [];
      final paidCats = _paidCategoriesByMonth[monthKey] ?? <String>{};
      final allPaid = issuedBills.isNotEmpty &&
          issuedBills.every((bill) {
            final catId = bill['category_id'] as String?;
            return catId != null && paidCats.contains(catId);
          });
      if (allPaid) paidCount++;
    }

    final isExpanded = _expandedYear == year;
    final isFullyPaid = issuedCount > 0 && paidCount >= issuedCount;

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isFullyPaid
              ? AppColors.success.withValues(alpha: 0.4)
              : paidCount == 0
                  ? AppColors.error.withValues(alpha: 0.25)
                   : Theme.of(context).dividerColor,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => setState(() => _expandedYear = isExpanded ? null : year),
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding:  EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: (isFullyPaid
                              ? AppColors.success
                              : paidCount > 0
                                  ? AppColors.secondary
                                  : AppColors.error)
                          .withValues(alpha: 0.12),
                    ),
                    child: Icon(
                      isFullyPaid
                          ? Icons.check_circle
                          : paidCount > 0
                              ? Icons.timelapse
                              : Icons.cancel,
                      color: isFullyPaid
                          ? AppColors.success
                          : paidCount > 0
                              ? AppColors.secondary
                              : AppColors.error,
                      size: 24,
                    ),
                  ),
                   SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$year',
                          style:  TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: Theme.of(context).colorScheme.onSurface),
                        ),
                         SizedBox(height: 2),
                        Text(
                          issuedCount == 0
                              ? 'Belum ada tagihan terbit'
                              : '$paidCount/$issuedCount tagihan terbayar',
                          style: TextStyle(
                              fontSize: 13,
                              color: isFullyPaid
                                  ? AppColors.success
                                  : Theme.of(context).colorScheme.onSurfaceVariant),
                        ),
                        if (_monthlyAmount > 0) ...[
                           SizedBox(height: 2),
                          Text(
                            'Rp ${_monthlyAmount.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}/bulan',
                            style:  TextStyle(
                                fontSize: 11, color: Theme.of(context).hintColor),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Icon(
                    isExpanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          if (isExpanded) ...[
            Divider(
                height: 1,
                color: Theme.of(context).dividerColor.withValues(alpha: 0.6)),
            Padding(
              padding:  EdgeInsets.all(12),
              child: _buildMonthGrid(year),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMonthGrid(int year) {
    final monthNames = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
    ];
    final issuedSet = _issuedMonths[year] ?? {};
    final isCurrentYear = year == DateTime.now().year;
    final currentMonth = DateTime.now().month;

    return GridView.builder(
      shrinkWrap: true,
      physics:  NeverScrollableScrollPhysics(),
      gridDelegate:  SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.4,
      ),
      itemCount: 12,
      itemBuilder: (_, i) {
        final month = i + 1;
        final isIssued = issuedSet.contains(month);
        final monthKey = _monthKey(year, month);
        final issuedBills = _issuedBillsByMonth[monthKey] ?? [];
        final paidCats = _paidCategoriesByMonth[monthKey] ?? <String>{};
        final isPaid = isIssued &&
            issuedBills.isNotEmpty &&
            issuedBills.every((bill) {
              final catId = bill['category_id'] as String?;
              return catId != null && paidCats.contains(catId);
            });
        final isFuture = isCurrentYear && month > currentMonth && !isIssued;
        final isCurrent = isCurrentYear && month == currentMonth && isIssued && !isPaid;

        return GestureDetector(
          onTap: (isIssued && !isPaid) ? () => _handleMonthTap(year, month) : null,
          child: Container(
            decoration: BoxDecoration(
              color: isPaid
                  ? AppColors.success.withValues(alpha: 0.12)
                  : isCurrent
                      ? AppColors.error.withValues(alpha: 0.1)
                      : (!isIssued || isFuture)
                          ? Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.4)
                          : AppColors.error.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isPaid
                    ? AppColors.success.withValues(alpha: 0.4)
                    : isCurrent
                        ? AppColors.error.withValues(alpha: 0.5)
                        : (!isIssued || isFuture)
                            ? Theme.of(context).dividerColor.withValues(alpha: 0.5)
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
                    color: (!isIssued || isFuture)
                        ? Theme.of(context).hintColor
                        : isPaid
                            ? AppColors.success
                            : AppColors.error,
                  ),
                ),
                 SizedBox(height: 3),
                if (isIssued && issuedBills.length > 1 && !isPaid && !isFuture) ...[
                  Text(
                    '${paidCats.length}/${issuedBills.length}',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: paidCats.isNotEmpty ? AppColors.secondary : AppColors.error,
                    ),
                  ),
                ] else ...[
                  Icon(
                    isPaid
                        ? Icons.check_circle
                        : (!isIssued || isFuture)
                            ? Icons.circle_outlined
                            : Icons.cancel,
                    size: 18,
                    color: (!isIssued || isFuture)
                        ? Theme.of(context).hintColor.withValues(alpha: 0.4)
                        : isPaid
                            ? AppColors.success
                            : AppColors.error,
                  ),
                ],
                if (isIssued && !isPaid && !isFuture) ...[
                   SizedBox(height: 2),
                  Text(
                    _isAdmin ? 'Catat' : 'Bayar',
                    style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: _isAdmin ? AppColors.primary : AppColors.error),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  String _monthKey(int year, int month) =>
      '$year-${month.toString().padLeft(2, '0')}';

  Future<void> _handleMonthTap(int year, int month) async {
    if (_isAdmin) {
      final choice = await showModalBottomSheet<String>(
        context: context,
        backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        shape:  RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (ctx) => SafeArea(
          child: Padding(
            padding:  EdgeInsets.symmetric(vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Theme.of(context).dividerColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                 SizedBox(height: 16),
                _buildSheetOption(
                  icon: Icons.payment,
                  color: AppColors.primary,
                  title: 'Bayar Online',
                  subtitle: 'Via QRIS, Transfer, E-Wallet',
                  onTap: () => Navigator.of(ctx).pop('online'),
                ),
                _buildSheetOption(
                  icon: Icons.check_circle_outline,
                  color: AppColors.success,
                  title: 'Catat Manual',
                  subtitle: 'Tandai sudah bayar (admin)',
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
      await _openPayment(year, month);
    }
  }

  Widget _buildSheetOption({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(icon, color: color, size: 24),
      ),
      title: Text(title,
          style:  TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurface)),
      subtitle: Text(subtitle,
          style:  TextStyle(
              fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
      onTap: onTap,
    );
  }

  Future<void> _openPayment(int year, int month) async {
    final monthKey = _monthKey(year, month);
    final allBills = _issuedBillsByMonth[monthKey] ?? [];
    final paidCatSet = _paidCategoriesByMonth[monthKey] ?? <String>{};

    final openBills = allBills.where((bill) {
      final catId = bill['category_id'] as String?;
      return catId != null && !paidCatSet.contains(catId);
    }).toList();

    if (openBills.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
           SnackBar(
            content: Text('Tidak ada tagihan terbuka untuk bulan ini',
                style: TextStyle(fontSize: 13)),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(10))),
            backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
          ),
        );
      }
      return;
    }

    if (openBills.length == 1) {
      await _payBills(year, month, openBills);
      return;
    }

    final selectedBills = await _showBillSelectionSheet(year, month, openBills);
    if (selectedBills == null || selectedBills.isEmpty) return;
    await _payBills(year, month, selectedBills);
  }

  Future<List<Map<String, dynamic>>?> _showBillSelectionSheet(
    int year,
    int month,
    List<Map<String, dynamic>> openBills,
  ) async {
    final monthName = ['','Januari','Februari','Maret','April','Mei','Juni','Juli','Agustus','September','Oktober','November','Desember'][month];

    return showModalBottomSheet<List<Map<String, dynamic>>>(
      context: context,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
      isScrollControlled: true,
      shape:  RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final selectedIds = <String>{};
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            int totalSelected = 0;
            for (final bill in openBills) {
              final cat = bill['iuran_categories'] as Map<String, dynamic>?;
              final catId = bill['category_id'] as String?;
              if (catId != null && selectedIds.contains(catId)) {
                totalSelected += (cat?['amount'] as int?) ?? 0;
              }
            }

            return SafeArea(
              child: Padding(
                padding:
                    EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                     SizedBox(height: 12),
                    Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Theme.of(context).dividerColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                     SizedBox(height: 16),
                    Padding(
                      padding:  EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Tagihan $monthName $year',
                                  style:  TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700,
                                      color: Theme.of(context).colorScheme.onSurface),
                                ),
                                 SizedBox(height: 2),
                                Text(
                                  'Pilih tagihan yang ingin dibayar',
                                  style: TextStyle(
                                      fontSize: 13,
                                      color: Theme.of(context).colorScheme.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              setSheetState(() {
                                if (selectedIds.length == openBills.length) {
                                  selectedIds.clear();
                                } else {
                                  selectedIds.clear();
                                  for (final b in openBills) {
                                    final id = b['category_id'] as String?;
                                    if (id != null) selectedIds.add(id);
                                  }
                                }
                              });
                            },
                            child: Text(
                              selectedIds.length == openBills.length
                                  ? 'Batal Semua'
                                  : 'Pilih Semua',
                              style:  TextStyle(
                                  fontSize: 13,
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                     SizedBox(height: 12),
                    Flexible(
                      child: ListView.builder(
                        shrinkWrap: true,
                        padding:  EdgeInsets.symmetric(horizontal: 16),
                        itemCount: openBills.length,
                        itemBuilder: (_, i) {
                          final bill = openBills[i];
                          final cat =
                              bill['iuran_categories'] as Map<String, dynamic>?;
                          final catId = bill['category_id'] as String?;
                          final catName = cat?['name'] as String? ?? '-';
                          final amount = (cat?['amount'] as int?) ?? 0;
                          final isSelected =
                              catId != null && selectedIds.contains(catId);

                          return Padding(
                            padding:  EdgeInsets.only(bottom: 8),
                            child: GestureDetector(
                              onTap: () {
                                if (catId == null) return;
                                setSheetState(() {
                                  if (isSelected) {
                                    selectedIds.remove(catId);
                                  } else {
                                    selectedIds.add(catId);
                                  }
                                });
                              },
                              child: Container(
                                padding:  EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? AppColors.primary.withValues(alpha: 0.06)
                                      : Theme.of(context).colorScheme.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isSelected
                                        ? AppColors.primary
                                         : Theme.of(context).dividerColor,
                                    width: isSelected ? 1.5 : 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      isSelected
                                          ? Icons.check_box
                                          : Icons
                                              .check_box_outline_blank,
                                      color: isSelected
                                          ? AppColors.primary
                                          : Theme.of(context).hintColor,
                                      size: 22,
                                    ),
                                     SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        catName,
                                        style:  TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                            color: Theme.of(context).colorScheme.onSurface),
                                      ),
                                    ),
                                    Text(
                                      'Rp ${amount.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}',
                                      style:  TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: Theme.of(context).colorScheme.onSurface),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                     SizedBox(height: 12),
                    Container(
                      padding:  EdgeInsets.fromLTRB(16, 12, 16, 16),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surfaceContainerHighest,
                        border: Border(
                            top: BorderSide(color: Theme.of(context).dividerColor)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment:
                                MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${selectedIds.length} dari ${openBills.length} tagihan',
                                style:  TextStyle(
                                    fontSize: 13,
                                    color: Theme.of(context).colorScheme.onSurfaceVariant),
                              ),
                              Text(
                                'Rp ${totalSelected.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}',
                                style:  TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: Theme.of(context).colorScheme.onSurface),
                              ),
                            ],
                          ),
                           SizedBox(height: 12),
                          SizedBox(
                            height: 52,
                            child: FilledButton(
                              onPressed: selectedIds.isEmpty
                                  ? null
                                  : () {
                                      final picked = openBills
                                          .where((b) {
                                            final id = b['category_id']
                                                as String?;
                                            return id != null &&
                                                selectedIds.contains(id);
                                          })
                                          .toList();
                                      Navigator.of(ctx).pop(picked);
                                    },
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                disabledBackgroundColor:
                                    AppColors.primary.withValues(alpha: 0.35),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                elevation: 0,
                              ),
                              child: Text(
                                selectedIds.isEmpty
                                    ? 'Pilih tagihan dulu'
                                    : 'Bayar ${selectedIds.length} Tagihan',
                                style:  TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700),
                              ),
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
        );
      },
    );
  }

  Future<void> _payBills(int year, int month,
      List<Map<String, dynamic>> bills) async {
    if (!mounted) return;
    final paymentBills = <PaymentBill>[];
    for (final bill in bills) {
      final cat = bill['iuran_categories'] as Map<String, dynamic>?;
      final catId = bill['category_id'] as String?;
      if (cat == null || catId == null) continue;
      paymentBills.add(PaymentBill(
        categoryId: catId,
        categoryName: cat['name'] as String? ?? '-',
        amount: (cat['amount'] as int?) ?? 0,
      ));
    }
    if (paymentBills.isEmpty) return;
    if (!mounted) return;
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PaymentWebViewPage(
          bills: paymentBills,
          year: year,
          month: month,
        ),
      ),
    );
    if (result == true) await _loadPayments();
  }
}

// ─── Tab 2: Pengeluaran ─────────────────────────────────────────────────────

class _PengeluaranTab extends StatefulWidget {
  final CoreServices services;
   _PengeluaranTab({required this.services});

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
  String? _filterMonth;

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
      final expResponse = await client
          .from('iuran_expenditures')
          .select('*, iuran_expenditure_categories(name)')
          .order('expenditure_date', ascending: false)
          .limit(50);
      final payResponse = await client
          .from('iuran_payments')
          .select('amount, period_start');

      if (mounted) {
        final expList = List<Map<String, dynamic>>.from(expResponse);
        final payList = List<Map<String, dynamic>>.from(payResponse);
        final totalSpent =
            expList.fold<int>(0, (sum, e) => sum + (e['amount'] as int? ?? 0));
        final totalCollected =
            payList.fold<int>(0, (sum, p) => sum + (p['amount'] as int? ?? 0));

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
      padding:  EdgeInsets.symmetric(horizontal: 12),
      child: Column(
        children: [
          Icon(icon, size: 20, color: color),
           SizedBox(height: 6),
          Text(label,
              style:  TextStyle(
                  fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
           SizedBox(height: 2),
          Text(
            _formatRupiah(amount),
            style: TextStyle(
                fontSize: 14, fontWeight: FontWeight.w700, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildMonthlyChart() {
    final total = _selectedMonthIncome + _selectedMonthExpense;
    final incomePercent = total > 0 ? _selectedMonthIncome / total : 0.5;

    return Container(
      padding:  EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon:  Icon(Icons.chevron_left, size: 20),
                onPressed: () => _changeMonth(-1),
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              Text(
                '${_monthNames[_selectedMonth - 1]} $_selectedYear',
                style:  TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.onSurface),
              ),
              IconButton(
                icon:  Icon(Icons.chevron_right, size: 20),
                onPressed: () => _changeMonth(1),
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ],
          ),
           SizedBox(height: 16),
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
                     Text('Saldo',
                        style: TextStyle(
                            fontSize: 10, color: Theme.of(context).hintColor)),
                    Text(
                      _shortAmount(
                          _selectedMonthIncome - _selectedMonthExpense),
                      style:  TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Theme.of(context).colorScheme.onSurface),
                    ),
                  ],
                ),
              ),
            ),
          ),
           SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _chartLegend(
                  'Pemasukan', _selectedMonthIncome, AppColors.success),
              _chartLegend(
                  'Pengeluaran', _selectedMonthExpense, AppColors.error),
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
            Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(2))),
             SizedBox(width: 4),
            Text(label,
                style:  TextStyle(
                    fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ],
        ),
         SizedBox(height: 2),
        Text(_formatRupiah(amount),
            style: TextStyle(
                fontSize: 13, fontWeight: FontWeight.w600, color: color)),
      ],
    );
  }

  void _changeMonth(int delta) {
    setState(() {
      _selectedMonth += delta;
      if (_selectedMonth > 12) {
        _selectedMonth = 1;
        _selectedYear++;
      }
      if (_selectedMonth < 1) {
        _selectedMonth = 12;
        _selectedYear--;
      }
      _recalculateSelectedMonth();
    });
  }

  void _recalculateSelectedMonth() {
    _selectedMonthIncome = _allPayments
        .where((p) {
          final d = DateTime.parse(p['period_start'] as String);
          return d.year == _selectedYear && d.month == _selectedMonth;
        })
        .fold<int>(0, (sum, p) => sum + (p['amount'] as int? ?? 0));
    _selectedMonthExpense = _expenditures
        .where((e) {
          final d = DateTime.parse(e['expenditure_date'] as String);
          return d.year == _selectedYear && d.month == _selectedMonth;
        })
        .fold<int>(0, (sum, e) => sum + (e['amount'] as int? ?? 0));
  }

  static final _monthNames = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
  ];

  String _shortAmount(int amount) {
    if (amount >= 1000000) return '${(amount / 1000000).toStringAsFixed(1)}jt';
    if (amount >= 1000) return '${(amount / 1000).toStringAsFixed(0)}rb';
    return '$amount';
  }

  @override
  Widget build(BuildContext context) {
    return _isLoading
        ?  Center(
            child: SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                  strokeWidth: 2.5, color: AppColors.primary),
            ),
          )
        : Column(
            children: [
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _loadData,
                  color: AppColors.primary,
                  backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: SingleChildScrollView(
                    physics:  AlwaysScrollableScrollPhysics(),
                    padding:  EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Finance summary card
                        Container(
                          padding:  EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Theme.of(context).dividerColor),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: _financeItem('Pemasukan',
                                        _totalCollected, AppColors.success, Icons.trending_up),
                                  ),
                                  Container(
                                      width: 1,
                                      height: 40,
                                      color: Theme.of(context).dividerColor),
                                  Expanded(
                                    child: _financeItem('Pengeluaran',
                                        _totalSpent, AppColors.error, Icons.trending_down),
                                  ),
                                ],
                              ),
                               SizedBox(height: 12),
                              Container(
                                padding:  EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(10),
                                  border:
                                      Border.all(color: Theme.of(context).dividerColor),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                     Icon(Icons.account_balance_wallet,
                                        size: 18, color: AppColors.primary),
                                     SizedBox(width: 8),
                                     Text(
                                      'Saldo Kas: ',
                                      style: TextStyle(
                                          fontSize: 13,
                                          color: Theme.of(context).colorScheme.onSurfaceVariant),
                                    ),
                                    Text(
                                      _formatRupiah(
                                          _totalCollected - _totalSpent),
                                      style:  TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.primary),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                         SizedBox(height: 20),

                        // Monthly chart
                         Text(
                          'Grafik Bulanan',
                          style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: Theme.of(context).colorScheme.onSurface),
                        ),
                         SizedBox(height: 12),
                        _buildMonthlyChart(),
                         SizedBox(height: 20),

                        // Expenditure list header
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                             Text(
                              'Riwayat Pengeluaran',
                              style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: Theme.of(context).colorScheme.onSurface),
                            ),
                            Container(
                              padding:  EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: Theme.of(context).dividerColor),
                              ),
                              child: Text(
                                '${_filteredExpenditures.length} item',
                                style:  TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                    color: Theme.of(context).hintColor),
                              ),
                            ),
                          ],
                        ),
                         SizedBox(height: 10),
                        // Month filter
                        if (_expenditures.isNotEmpty)
                          Container(
                            padding:  EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Theme.of(context).dividerColor),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String?>(
                                isExpanded: true,
                                value: _filterMonth,
                                icon:  Icon(Icons.keyboard_arrow_down, size: 18, color: Theme.of(context).colorScheme.onSurfaceVariant),
                                style:  TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface),
                                hint: Text('Filter berdasarkan bulan', style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                                onChanged: (v) => setState(() => _filterMonth = v),
                                items: [
                                   DropdownMenuItem<String?>(value: null, child: Text('Semua Bulan')),
                                  ..._availableMonths.map((m) {
                                    final p = m.split('-');
                                    final y = p[0];
                                    final idx = int.parse(p[1]);
                                    return DropdownMenuItem<String?>(value: m, child: Text('${_monthNames[idx - 1]} $y'));
                                  }),
                                ],
                              ),
                            ),
                          ),
                         SizedBox(height: 10),
                        if (_filteredExpenditures.isEmpty)
                          Container(
                            padding:  EdgeInsets.all(32),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: Theme.of(context).dividerColor),
                            ),
                            child:  Center(
                              child: Column(
                                children: [
                                  Icon(Icons.receipt_long_outlined,
                                      size: 36, color: Theme.of(context).hintColor),
                                  SizedBox(height: 8),
                                  Text(
                                    'Belum ada pengeluaran',
                                    style: TextStyle(
                                        fontSize: 14,
                                        color: Theme.of(context).colorScheme.onSurfaceVariant),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          ...List.generate(
                            _filteredExpenditures.length,
                            (i) => Padding(
                              padding:  EdgeInsets.only(bottom: 8),
                              child: _buildExpenditureItem(_filteredExpenditures[i]),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              // Admin button
              if (_isAdmin)
                Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    border: Border(
                        top: BorderSide(
                            color: Theme.of(context).colorScheme.surfaceContainerHighest
                                .withValues(alpha: 0.3))),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding:  EdgeInsets.fromLTRB(16, 10, 16, 16),
                      child: SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: FilledButton.icon(
                          onPressed: () async {
                            final result = await Navigator.of(context)
                                .push<bool>(MaterialPageRoute(
                              builder: (_) => _CatatPengeluaranPage(
                                  services: widget.services),
                            ));
                            if (result == true) _loadData();
                          },
                          icon:  Icon(Icons.add, size: 18),
                          label:  Text(
                            'Catat Pengeluaran',
                            style: TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w700),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                            elevation: 0,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
  }

  List<Map<String, dynamic>> get _filteredExpenditures {
    if (_filterMonth == null) return _expenditures;
    return _expenditures.where((e) {
      final d = DateTime.parse(e['expenditure_date'] as String);
      return '${d.year}-${d.month.toString().padLeft(2, '0')}' == _filterMonth;
    }).toList();
  }

  List<String> get _availableMonths {
    final months = <String>{};
    for (final e in _expenditures) {
      final d = DateTime.parse(e['expenditure_date'] as String);
      months.add('${d.year}-${d.month.toString().padLeft(2, '0')}');
    }
    final sorted = months.toList()..sort((a, b) => b.compareTo(a));
    return sorted;
  }

  Widget _buildExpenditureItem(Map<String, dynamic> exp) {
    final description = exp['description'] as String? ?? '';
    final amount = exp['amount'] as int? ?? 0;
    final date = DateTime.parse(exp['expenditure_date'] as String);
    final category =
        (exp['iuran_expenditure_categories'] as Map<String, dynamic>?)?['name']
            as String? ?? '';
    final monthNames = [
      '', 'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
    ];

    return Container(
      padding:  EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  description,
                  style:  TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Theme.of(context).colorScheme.onSurface),
                ),
                 SizedBox(height: 2),
                Text(
                  '${category.isNotEmpty ? "$category \u00B7 " : ""}${date.day} ${monthNames[date.month]} ${date.year}',
                  style:  TextStyle(
                      fontSize: 12, color: Theme.of(context).hintColor),
                ),
              ],
            ),
          ),
          Text(
            _formatRupiah(amount),
            style:  TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.error),
          ),
        ],
      ),
    );
  }
}

// ─── Donut chart painter ─────────────────────────────────────────────────────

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
    final rect = Rect.fromCircle(
        center: center, radius: radius - strokeWidth / 2);

    final bgPaint = Paint()
      ..color = AppColors.surfaceVariant
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius - strokeWidth / 2, bgPaint);

    final incomeSweep = incomePercent * 2 * 3.14159;
    final incomePaint = Paint()
      ..color = incomeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, -3.14159 / 2, incomeSweep, false, incomePaint);

    final expenseSweep = (1 - incomePercent) * 2 * 3.14159;
    final expensePaint = Paint()
      ..color = expenseColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
        rect, -3.14159 / 2 + incomeSweep, expenseSweep, false, expensePaint);
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) {
    return oldDelegate.incomePercent != incomePercent;
  }
}

// ─── Catat Pengeluaran Page ──────────────────────────────────────────────────

class _CatatPengeluaranPage extends StatefulWidget {
  final CoreServices services;
   _CatatPengeluaranPage({required this.services});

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
      final profile =
          await client.from('profiles').select('tenant_id').eq('id', userId).single();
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
    if (_descController.text.trim().isEmpty ||
        _amountController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
         SnackBar(
          content: Text('Keterangan dan jumlah wajib diisi',
              style: TextStyle(fontSize: 13)),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(10))),
          backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final client = Supabase.instance.client;
      final userId = client.auth.currentUser!.id;
      final profile =
          await client.from('profiles').select('tenant_id').eq('id', userId).single();
      final tenantId = profile['tenant_id'] as String;

      String? proofUrl;
      if (_proofImage != null) {
        final bytes = await _proofImage!.readAsBytes();
        final ext = _proofImage!.name.split('.').last;
        final path =
            'expenditures/$userId/${DateTime.now().millisecondsSinceEpoch}.$ext';
        await client.storage.from('post-images').uploadBinary(
              path,
              bytes,
              fileOptions:  FileOptions(upsert: true),
            );
        proofUrl = client.storage.from('post-images').getPublicUrl(path);
      }

      final amount = int.tryParse(
              _amountController.text.replaceAll(RegExp(r'[^\d]'), '')) ??
          0;

      await client.from('iuran_expenditures').insert({
        'tenant_id': tenantId,
        'category_id': _selectedCategoryId,
        'description': _descController.text.trim(),
        'amount': amount,
        'expenditure_date': DateTime.now().toIso8601String().split('T')[0],
        'proof_image_url': proofUrl,
        'recorded_by': userId,
      });

      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal: $e', style:  TextStyle(fontSize: 13)),
            behavior: SnackBarBehavior.floating,
            shape:  RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(10))),
            backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primary = AppColors.primary;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon:  Icon(Icons.close, color: Theme.of(context).colorScheme.onSurface),
        ),
        centerTitle: true,
        title:  Text(
          'Catat Pengeluaran',
          style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.onSurface),
        ),
        iconTheme:  IconThemeData(color: Theme.of(context).colorScheme.onSurface),
        bottom: PreferredSize(
          preferredSize:  Size.fromHeight(1),
          child: Container(
            height: 0.5,
            color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding:  EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildLabel('Keterangan'),
                   SizedBox(height: 8),
                  _buildInput(
                    controller: _descController,
                    hint: 'Gaji satpam bulan Mei',
                    primary: primary,
                    prefixIcon:  Icon(Icons.notes, size: 20, color: Theme.of(context).hintColor),
                  ),
                   SizedBox(height: 20),

                  _buildLabel('Jumlah (Rp)'),
                   SizedBox(height: 8),
                  _buildInput(
                    controller: _amountController,
                    hint: 'Rp 5.000.000',
                    primary: primary,
                    prefixIcon:  Icon(Icons.payments_outlined, size: 20, color: Theme.of(context).hintColor),
                    keyboard: TextInputType.number,
                  ),
                   SizedBox(height: 20),

                  _buildLabel('Kategori'),
                   SizedBox(height: 10),
                  if (_categories.isNotEmpty)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _categories.map((cat) {
                        final catId = cat['id'] as String;
                        final catName = cat['name'] as String;
                        final isSelected = _selectedCategoryId == catId;
                        return GestureDetector(
                          onTap: () => setState(
                              () => _selectedCategoryId = catId),
                          child: Container(
                            padding:  EdgeInsets.symmetric(
                                horizontal: 14, vertical: 7),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.primary.withValues(alpha: 0.12)
                                  : Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isSelected
                                    ? AppColors.primary.withValues(alpha: 0.4)
                                    : Theme.of(context).dividerColor.withValues(alpha: 0.08),
                              ),
                            ),
                            child: Text(
                              catName,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isSelected
                                    ? AppColors.primary
                                    : Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                   SizedBox(height: 24),

                  _buildLabel('Bukti Pengeluaran (opsional)'),
                   SizedBox(height: 10),
                  if (_proofImage != null) ...[
                    Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: FutureBuilder<Uint8List>(
                            future: _proofImage!.readAsBytes(),
                            builder: (_, snap) => snap.hasData
                                ? Image.memory(
                                    snap.data!,
                                    height: 180,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                  )
                                : Container(
                                    height: 180,
                                    color: Theme.of(context).colorScheme.surfaceContainerHighest,
                                  ),
                          ),
                        ),
                        Positioned(
                          top: 8,
                          right: 8,
                          child: GestureDetector(
                            onTap: () => setState(() => _proofImage = null),
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration:  BoxDecoration(
                                  color: Colors.black54,
                                  shape: BoxShape.circle),
                              child:  Icon(Icons.close,
                                  size: 16, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    ),
                     SizedBox(height: 12),
                  ],
                  GestureDetector(
                    onTap: () async {
                      final image = await showImageSourcePicker(context);
                      if (image != null) {
                        setState(() => _proofImage = image);
                      }
                    },
                    child: Container(
                      height: 52,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Theme.of(context).dividerColor),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                           Icon(Icons.camera_alt_outlined,
                              size: 20, color: AppColors.primary),
                           SizedBox(width: 8),
                          Text(
                            _proofImage == null
                                ? 'Upload Bukti Foto'
                                : 'Ganti Foto',
                            style:  TextStyle(
                                fontSize: 14,
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                   SizedBox(height: 8),
                   Text(
                    'Foto nota/kwitansi untuk transparansi ke warga',
                    style: TextStyle(
                        fontSize: 11, color: Theme.of(context).hintColor),
                  ),
                   SizedBox(height: 24),
                ],
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border(
                  top: BorderSide(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.3))),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding:  EdgeInsets.fromLTRB(24, 10, 24, 16),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    onPressed: _isSubmitting ? null : _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: primary,
                      disabledBackgroundColor:
                          primary.withValues(alpha: 0.35),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                      elevation: 0,
                    ),
                    child: _isSubmitting
                        ?  SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                                strokeWidth: 2.5, color: Colors.white),
                          )
                        :  Text(
                            'Simpan Pengeluaran',
                            style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                letterSpacing: 0.3),
                          ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Text(
      text,
      style:  TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        letterSpacing: 0.2,
      ),
    );
  }

  Widget _buildInput({
    required TextEditingController controller,
    required String hint,
    required Color primary,
    Widget? prefixIcon,
    TextInputType? keyboard,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboard,
      style:  TextStyle(
        fontSize: 15,
        color: Theme.of(context).colorScheme.onSurface,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.2,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle:  TextStyle(
          color: Theme.of(context).hintColor,
          fontSize: 14,
        ),
        prefixIcon: prefixIcon,
        filled: true,
        fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
        contentPadding:  EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:  BorderSide(color: Theme.of(context).dividerColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:  BorderSide(color: Theme.of(context).dividerColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: primary.withValues(alpha: 0.8),
            width: 1.5,
          ),
        ),
      ),
    );
  }
}
