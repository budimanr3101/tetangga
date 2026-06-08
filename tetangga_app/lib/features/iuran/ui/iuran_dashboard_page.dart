import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import 'package:tetangga_app/core/modules/core_services.dart';
import 'package:tetangga_app/features/iuran/bloc/balance_bloc.dart';
import 'package:tetangga_app/features/iuran/bloc/community_dashboard_bloc.dart';
import 'package:tetangga_app/features/iuran/bloc/expenditure_bloc.dart';
import 'package:tetangga_app/features/iuran/bloc/my_payments_bloc.dart';
import 'package:tetangga_app/features/iuran/data/category_repository.dart';
import 'package:tetangga_app/features/iuran/data/expenditure_repository.dart';
import 'package:tetangga_app/features/iuran/data/payment_repository.dart';

/// Main Iuran dashboard page with tabs:
/// - "Status Saya" — personal payment status
/// - "Komunitas" — aggregate stats + balance
/// - "Pengeluaran" — expenditure history
class IuranDashboardPage extends StatelessWidget {
  final CoreServices services;

  const IuranDashboardPage({super.key, required this.services});

  @override
  Widget build(BuildContext context) {
    final paymentRepository = PaymentRepository(services.supabase);
    final categoryRepository = CategoryRepository(services.supabase);
    final expenditureRepository = ExpenditureRepository(services.supabase);
    final authContext = services.authContext;
    final isAdmin =
        authContext.hasRole('admin') || authContext.hasRole('super_admin');

    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => MyPaymentsBloc(
            paymentRepository: paymentRepository,
            categoryRepository: categoryRepository,
          )..add(LoadMyPayments(authContext.userId)),
        ),
        BlocProvider(
          create: (_) => CommunityDashboardBloc(
            paymentRepository: paymentRepository,
            authContext: authContext,
            totalResidents: 0, // Injected from tenant config at runtime
            expectedPerResident: 0,
          )..add(const LoadCommunityDashboard()),
        ),
        BlocProvider(
          create: (_) => BalanceBloc(
            paymentRepository: paymentRepository,
            expenditureRepository: expenditureRepository,
          )..add(const LoadBalance()),
        ),
        BlocProvider(
          create: (_) => ExpenditureBloc(
            repository: expenditureRepository,
            storageService: services.storage,
            authContext: authContext,
          )..add(const LoadExpenditures()),
        ),
      ],
      child: _IuranDashboardView(isAdmin: isAdmin),
    );
  }
}

class _IuranDashboardView extends StatelessWidget {
  final bool isAdmin;

  const _IuranDashboardView({required this.isAdmin});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Iuran'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Status Saya'),
              Tab(text: 'Komunitas'),
              Tab(text: 'Pengeluaran'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _StatusSayaTab(isAdmin: isAdmin),
            const _KomunitasTab(),
            _PengeluaranTab(),
          ],
        ),
      ),
    );
  }
}

// --- Status Saya Tab ---

class _StatusSayaTab extends StatelessWidget {
  final bool isAdmin;

  const _StatusSayaTab({required this.isAdmin});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MyPaymentsBloc, MyPaymentsState>(
      builder: (context, state) {
        if (state is MyPaymentsLoading) {
          return const Center(
            child: CircularProgressIndicator(strokeWidth: 2),
          );
        }

        if (state is MyPaymentsError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline, size: 48, color: Colors.grey[300]),
                const SizedBox(height: 12),
                Text(state.message, style: const TextStyle(fontSize: 14)),
              ],
            ),
          );
        }

        if (state is MyPaymentsLoaded) {
          return _buildStatusContent(context, state);
        }

        return const SizedBox.shrink();
      },
    );
  }

  Widget _buildStatusContent(BuildContext context, MyPaymentsLoaded state) {
    final summary = state.summary;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Outstanding balance card
        _SummaryCard(
          totalOutstanding: summary.totalOutstanding,
          nextDueDate: summary.nextDueDate,
        ),
        const SizedBox(height: 16),
        // Category statuses
        Text(
          'Status Periode Ini',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 12),
        ...summary.categoryStatuses.map(
          (status) => _PaymentStatusCard(status: status),
        ),
        if (state.history.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(
            'Riwayat Pembayaran',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(height: 12),
          ...state.history.take(10).map(
                (payment) => _PaymentHistoryTile(payment: payment),
              ),
        ],
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final int totalOutstanding;
  final DateTime? nextDueDate;

  const _SummaryCard({
    required this.totalOutstanding,
    this.nextDueDate,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: totalOutstanding > 0
            ? const Color(0xFFFEF2F2)
            : const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: totalOutstanding > 0
              ? const Color(0xFFFECACA)
              : const Color(0xFFBBF7D0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Total Tunggakan',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _formatRupiah(totalOutstanding),
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: totalOutstanding > 0
                  ? const Color(0xFFEF4444)
                  : const Color(0xFF22C55E),
            ),
          ),
          if (nextDueDate != null) ...[
            const SizedBox(height: 8),
            Text(
              'Jatuh tempo: ${DateFormat('d MMMM yyyy', 'id').format(nextDueDate!)}',
              style: TextStyle(fontSize: 12, color: Colors.grey[500]),
            ),
          ],
        ],
      ),
    );
  }
}

class _PaymentStatusCard extends StatelessWidget {
  final CategoryPaymentStatus status;

  const _PaymentStatusCard({required this.status});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Row(
        children: [
          Icon(
            status.isPaid ? Icons.check_circle : Icons.cancel,
            color: status.isPaid
                ? const Color(0xFF22C55E)
                : const Color(0xFFEF4444),
            size: 32,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  status.categoryName,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  status.isPaid ? 'Lunas' : 'Belum Bayar',
                  style: TextStyle(
                    fontSize: 12,
                    color: status.isPaid
                        ? const Color(0xFF22C55E)
                        : const Color(0xFFEF4444),
                  ),
                ),
              ],
            ),
          ),
          Text(
            _formatRupiah(status.amountDue),
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentHistoryTile extends StatelessWidget {
  final dynamic payment;

  const _PaymentHistoryTile({required this.payment});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  payment.categoryName as String,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  DateFormat('d MMM yyyy', 'id')
                      .format(payment.paymentDate as DateTime),
                  style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                ),
              ],
            ),
          ),
          Text(
            _formatRupiah(payment.amount as int),
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// --- Komunitas Tab ---

class _KomunitasTab extends StatelessWidget {
  const _KomunitasTab();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Community dashboard stats
        BlocBuilder<CommunityDashboardBloc, CommunityDashboardState>(
          builder: (context, state) {
            if (state is CommunityDashboardLoading) {
              return const Center(
                child: CircularProgressIndicator(strokeWidth: 2),
              );
            }

            if (state is CommunityDashboardLoaded) {
              return _CommunityStatsSection(state: state);
            }

            if (state is CommunityDashboardError) {
              return Center(child: Text(state.message));
            }

            return const SizedBox.shrink();
          },
        ),
        const SizedBox(height: 24),
        // Balance section
        BlocBuilder<BalanceBloc, BalanceState>(
          builder: (context, state) {
            if (state is BalanceLoading) {
              return const Center(
                child: CircularProgressIndicator(strokeWidth: 2),
              );
            }

            if (state is BalanceLoaded) {
              return _BalanceSection(state: state);
            }

            if (state is BalanceError) {
              return Center(child: Text(state.message));
            }

            return const SizedBox.shrink();
          },
        ),
      ],
    );
  }
}

class _CommunityStatsSection extends StatelessWidget {
  final CommunityDashboardLoaded state;

  const _CommunityStatsSection({required this.state});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Statistik Komunitas',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                label: 'Terkumpul',
                value: _formatRupiah(state.totalCollected),
                color: const Color(0xFF22C55E),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                label: 'Target',
                value: _formatRupiah(state.totalExpected),
                color: const Color(0xFF3B82F6),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _StatCard(
          label: 'Kepatuhan Pembayaran',
          value: '${state.compliancePercentage.toStringAsFixed(1)}%',
          color: const Color(0xFF0D9488),
        ),
      ],
    );
  }
}

class _BalanceSection extends StatelessWidget {
  final BalanceLoaded state;

  const _BalanceSection({required this.state});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Saldo Kas',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: Column(
            children: [
              _BalanceRow(
                label: 'Total Pemasukan',
                amount: state.totalCollected,
                color: const Color(0xFF22C55E),
              ),
              const Divider(height: 24),
              _BalanceRow(
                label: 'Total Pengeluaran',
                amount: state.totalSpent,
                color: const Color(0xFFEF4444),
              ),
              const Divider(height: 24),
              _BalanceRow(
                label: 'Sisa Saldo',
                amount: state.remainingBalance,
                color: const Color(0xFF0D9488),
                isBold: true,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BalanceRow extends StatelessWidget {
  final String label;
  final int amount;
  final Color color;
  final bool isBold;

  const _BalanceRow({
    required this.label,
    required this.amount,
    required this.color,
    this.isBold = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: isBold ? FontWeight.w600 : FontWeight.normal,
            color: Colors.grey[700],
          ),
        ),
        Text(
          _formatRupiah(amount),
          style: TextStyle(
            fontSize: isBold ? 18 : 14,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatCard({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

// --- Pengeluaran Tab ---

const _monthNames = [
  '', 'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
];

class _PengeluaranTab extends StatefulWidget {
  const _PengeluaranTab();

  @override
  State<_PengeluaranTab> createState() => _PengeluaranTabState();
}

class _PengeluaranTabState extends State<_PengeluaranTab> {
  String? selectedMonth; // "yyyy-MM" or null = all

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ExpenditureBloc, ExpenditureState>(
      builder: (context, state) {
        if (state is ExpenditureLoading) {
          return const Center(
            child: CircularProgressIndicator(strokeWidth: 2),
          );
        }

        if (state is ExpenditureLoaded) {
          if (state.expenditures.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.receipt_long, size: 48, color: Colors.grey[300]),
                  const SizedBox(height: 12),
                  const Text(
                    'Belum ada pengeluaran tercatat',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Pengeluaran yang dicatat admin akan muncul di sini',
                    style: TextStyle(fontSize: 14, color: Colors.grey[500]),
                  ),
                ],
              ),
            );
          }

          // Extract unique months, sorted descending (newest first)
          final months = <String>{};
          for (final e in state.expenditures) {
            months.add('${e.expenditureDate.year}-${e.expenditureDate.month.toString().padLeft(2, '0')}');
          }
          final sortedMonths = months.toList()..sort((a, b) => b.compareTo(a));

          // Filter expenditures by selected month
          final filtered = selectedMonth == null
              ? state.expenditures.toList()
              : state.expenditures.where((e) {
                  final m = '${e.expenditureDate.year}-${e.expenditureDate.month.toString().padLeft(2, '0')}';
                  return m == selectedMonth;
                }).toList();

          // Sort by date descending
          filtered.sort((a, b) => b.expenditureDate.compareTo(a.expenditureDate));

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Month filter dropdown
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String?>(
                    isExpanded: true,
                    value: selectedMonth,
                    icon: const Icon(Icons.keyboard_arrow_down, size: 20),
                    style: const TextStyle(fontSize: 14, color: Colors.black87),
                    hint: Text(
                      'Filter berdasarkan bulan',
                      style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                    ),
                    onChanged: (value) => setState(() => selectedMonth = value),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Semua Bulan'),
                      ),
                      ...sortedMonths.map((month) {
                        final parts = month.split('-');
                        final year = parts[0];
                        final monthIndex = int.parse(parts[1]);
                        return DropdownMenuItem<String?>(
                          value: month,
                          child: Text('${_monthNames[monthIndex]} $year'),
                        );
                      }),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Total summary chip
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      selectedMonth == null ? 'Total Pengeluaran' : 'Total Bulan Ini',
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),
                    Text(
                      _formatRupiah(filtered.fold(0, (s, e) => s + e.amount)),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFEF4444),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              // List
              ...filtered.map((expenditure) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE5E7EB)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            expenditure.description,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${expenditure.categoryName} · ${DateFormat('d MMM yyyy', 'id').format(expenditure.expenditureDate)}',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[500],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      _formatRupiah(expenditure.amount),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFEF4444),
                      ),
                    ),
                  ],
                ),
              )),
            ],
          );
        }

        if (state is ExpenditureError) {
          return Center(child: Text(state.message));
        }

        return const SizedBox.shrink();
      },
    );
  }
}

// --- Utility ---

/// Format amount as Indonesian Rupiah (e.g., "Rp 150.000").
String _formatRupiah(int amount) {
  final isNegative = amount < 0;
  final absAmount = amount.abs();
  final str = absAmount.toString();
  final buffer = StringBuffer();
  var count = 0;
  for (var i = str.length - 1; i >= 0; i--) {
    buffer.write(str[i]);
    count++;
    if (count % 3 == 0 && i > 0) {
      buffer.write('.');
    }
  }
  final formatted = buffer.toString().split('').reversed.join();
  return '${isNegative ? '-' : ''}Rp $formatted';
}
