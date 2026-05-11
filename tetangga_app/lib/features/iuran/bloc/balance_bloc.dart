import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:tetangga_app/features/iuran/data/expenditure_repository.dart';
import 'package:tetangga_app/features/iuran/data/payment_repository.dart';

// --- Events ---

abstract class BalanceEvent extends Equatable {
  const BalanceEvent();

  @override
  List<Object?> get props => [];
}

class LoadBalance extends BalanceEvent {
  const LoadBalance();
}

// --- States ---

abstract class BalanceState extends Equatable {
  const BalanceState();

  @override
  List<Object?> get props => [];
}

class BalanceInitial extends BalanceState {
  const BalanceInitial();
}

class BalanceLoading extends BalanceState {
  const BalanceLoading();
}

class BalanceLoaded extends BalanceState {
  /// Total amount collected from all payments.
  final int totalCollected;

  /// Total amount spent on expenditures.
  final int totalSpent;

  /// Remaining balance: totalCollected - totalSpent.
  final int remainingBalance;

  const BalanceLoaded({
    required this.totalCollected,
    required this.totalSpent,
    required this.remainingBalance,
  });

  @override
  List<Object?> get props => [totalCollected, totalSpent, remainingBalance];
}

class BalanceError extends BalanceState {
  final String message;

  const BalanceError(this.message);

  @override
  List<Object?> get props => [message];
}

// --- BLoC ---

class BalanceBloc extends Bloc<BalanceEvent, BalanceState> {
  final PaymentRepository _paymentRepository;
  final ExpenditureRepository _expenditureRepository;

  BalanceBloc({
    required PaymentRepository paymentRepository,
    required ExpenditureRepository expenditureRepository,
  })  : _paymentRepository = paymentRepository,
        _expenditureRepository = expenditureRepository,
        super(const BalanceInitial()) {
    on<LoadBalance>(_onLoadBalance);
  }

  Future<void> _onLoadBalance(
    LoadBalance event,
    Emitter<BalanceState> emit,
  ) async {
    emit(const BalanceLoading());

    try {
      // Get all payments to compute total collected
      final payments = await _paymentRepository.getAllPayments();
      final totalCollected =
          payments.fold<int>(0, (sum, p) => sum + p.amount);

      // Get all expenditures to compute total spent
      final expenditures = await _expenditureRepository.getExpenditures();
      final totalSpent =
          expenditures.fold<int>(0, (sum, e) => sum + e.amount);

      final remainingBalance = totalCollected - totalSpent;

      emit(BalanceLoaded(
        totalCollected: totalCollected,
        totalSpent: totalSpent,
        remainingBalance: remainingBalance,
      ));
    } catch (e) {
      emit(BalanceError('Gagal memuat saldo: ${e.toString()}'));
    }
  }
}
