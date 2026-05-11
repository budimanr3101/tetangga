import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:tetangga_app/core/auth/auth_context.dart';
import 'package:tetangga_app/features/iuran/data/models/payment_model.dart';
import 'package:tetangga_app/features/iuran/data/payment_repository.dart';

// --- Events ---

abstract class CommunityDashboardEvent extends Equatable {
  const CommunityDashboardEvent();

  @override
  List<Object?> get props => [];
}

class LoadCommunityDashboard extends CommunityDashboardEvent {
  final DateTime? periodStart;
  final DateTime? periodEnd;

  const LoadCommunityDashboard({this.periodStart, this.periodEnd});

  @override
  List<Object?> get props => [periodStart, periodEnd];
}

// --- States ---

abstract class CommunityDashboardState extends Equatable {
  const CommunityDashboardState();

  @override
  List<Object?> get props => [];
}

class CommunityDashboardInitial extends CommunityDashboardState {
  const CommunityDashboardInitial();
}

class CommunityDashboardLoading extends CommunityDashboardState {
  const CommunityDashboardLoading();
}

/// Per-unit payment status for the admin matrix view.
class UnitPaymentStatus extends Equatable {
  final String unit;
  final String residentName;
  final bool isPaid;
  final int? amountPaid;

  const UnitPaymentStatus({
    required this.unit,
    required this.residentName,
    required this.isPaid,
    this.amountPaid,
  });

  @override
  List<Object?> get props => [unit, residentName, isPaid, amountPaid];
}

class CommunityDashboardLoaded extends CommunityDashboardState {
  /// Total amount collected in the period.
  final int totalCollected;

  /// Total expected amount (all residents × all categories).
  final int totalExpected;

  /// Percentage of residents who have paid.
  final double compliancePercentage;

  /// Per-unit payment matrix (admin only, empty for residents).
  final List<UnitPaymentStatus> paymentMatrix;

  const CommunityDashboardLoaded({
    required this.totalCollected,
    required this.totalExpected,
    required this.compliancePercentage,
    required this.paymentMatrix,
  });

  @override
  List<Object?> get props => [
        totalCollected,
        totalExpected,
        compliancePercentage,
        paymentMatrix,
      ];
}

class CommunityDashboardError extends CommunityDashboardState {
  final String message;

  const CommunityDashboardError(this.message);

  @override
  List<Object?> get props => [message];
}

// --- BLoC ---

class CommunityDashboardBloc
    extends Bloc<CommunityDashboardEvent, CommunityDashboardState> {
  final PaymentRepository _paymentRepository;
  final AuthContext _authContext;
  final int _totalResidents;
  final int _expectedPerResident;

  CommunityDashboardBloc({
    required PaymentRepository paymentRepository,
    required AuthContext authContext,
    required int totalResidents,
    required int expectedPerResident,
  })  : _paymentRepository = paymentRepository,
        _authContext = authContext,
        _totalResidents = totalResidents,
        _expectedPerResident = expectedPerResident,
        super(const CommunityDashboardInitial()) {
    on<LoadCommunityDashboard>(_onLoadCommunityDashboard);
  }

  bool get _isAdmin =>
      _authContext.hasRole('admin') || _authContext.hasRole('super_admin');

  Future<void> _onLoadCommunityDashboard(
    LoadCommunityDashboard event,
    Emitter<CommunityDashboardState> emit,
  ) async {
    emit(const CommunityDashboardLoading());

    try {
      final payments = await _paymentRepository.getAllPayments(
        periodStart: event.periodStart,
        periodEnd: event.periodEnd,
      );

      final totalCollected =
          payments.fold<int>(0, (sum, p) => sum + p.amount);
      final totalExpected = _totalResidents * _expectedPerResident;
      final uniquePayers = payments.map((p) => p.residentId).toSet().length;
      final compliancePercentage = _totalResidents > 0
          ? (uniquePayers / _totalResidents) * 100
          : 0.0;

      // Build payment matrix for admins only
      final paymentMatrix = <UnitPaymentStatus>[];
      if (_isAdmin) {
        _buildPaymentMatrix(payments, paymentMatrix);
      }

      emit(CommunityDashboardLoaded(
        totalCollected: totalCollected,
        totalExpected: totalExpected,
        compliancePercentage: compliancePercentage,
        paymentMatrix: paymentMatrix,
      ));
    } catch (e) {
      emit(CommunityDashboardError(
        'Gagal memuat dashboard komunitas: ${e.toString()}',
      ));
    }
  }

  void _buildPaymentMatrix(
    List<PaymentModel> payments,
    List<UnitPaymentStatus> matrix,
  ) {
    // Group payments by unit
    final byUnit = <String, List<PaymentModel>>{};
    for (final payment in payments) {
      byUnit.putIfAbsent(payment.residentUnit, () => []).add(payment);
    }

    for (final entry in byUnit.entries) {
      final unitPayments = entry.value;
      final totalPaid =
          unitPayments.fold<int>(0, (sum, p) => sum + p.amount);
      matrix.add(UnitPaymentStatus(
        unit: entry.key,
        residentName: unitPayments.first.residentName,
        isPaid: true,
        amountPaid: totalPaid,
      ));
    }
  }
}
