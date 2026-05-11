import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:tetangga_app/features/iuran/data/models/category_model.dart';
import 'package:tetangga_app/features/iuran/data/models/payment_model.dart';
import 'package:tetangga_app/features/iuran/data/category_repository.dart';
import 'package:tetangga_app/features/iuran/data/payment_repository.dart';

// --- Events ---

abstract class MyPaymentsEvent extends Equatable {
  const MyPaymentsEvent();

  @override
  List<Object?> get props => [];
}

class LoadMyPayments extends MyPaymentsEvent {
  final String residentId;

  const LoadMyPayments(this.residentId);

  @override
  List<Object?> get props => [residentId];
}

// --- States ---

abstract class MyPaymentsState extends Equatable {
  const MyPaymentsState();

  @override
  List<Object?> get props => [];
}

class MyPaymentsInitial extends MyPaymentsState {
  const MyPaymentsInitial();
}

class MyPaymentsLoading extends MyPaymentsState {
  const MyPaymentsLoading();
}

/// Summary of a resident's payment status.
class PaymentSummary extends Equatable {
  /// Total outstanding balance across all categories.
  final int totalOutstanding;

  /// Next due date (earliest unpaid period).
  final DateTime? nextDueDate;

  /// Status per category for the current period.
  final List<CategoryPaymentStatus> categoryStatuses;

  const PaymentSummary({
    required this.totalOutstanding,
    this.nextDueDate,
    required this.categoryStatuses,
  });

  @override
  List<Object?> get props => [totalOutstanding, nextDueDate, categoryStatuses];
}

/// Payment status for a single category in the current period.
class CategoryPaymentStatus extends Equatable {
  final String categoryId;
  final String categoryName;
  final int amountDue;
  final bool isPaid;
  final DateTime? paidDate;

  const CategoryPaymentStatus({
    required this.categoryId,
    required this.categoryName,
    required this.amountDue,
    required this.isPaid,
    this.paidDate,
  });

  @override
  List<Object?> get props => [categoryId, categoryName, amountDue, isPaid, paidDate];
}

class MyPaymentsLoaded extends MyPaymentsState {
  final PaymentSummary summary;
  final List<PaymentModel> history;

  const MyPaymentsLoaded({
    required this.summary,
    required this.history,
  });

  @override
  List<Object?> get props => [summary, history];
}

class MyPaymentsError extends MyPaymentsState {
  final String message;

  const MyPaymentsError(this.message);

  @override
  List<Object?> get props => [message];
}

// --- BLoC ---

class MyPaymentsBloc extends Bloc<MyPaymentsEvent, MyPaymentsState> {
  final PaymentRepository _paymentRepository;
  final CategoryRepository _categoryRepository;

  MyPaymentsBloc({
    required PaymentRepository paymentRepository,
    required CategoryRepository categoryRepository,
  })  : _paymentRepository = paymentRepository,
        _categoryRepository = categoryRepository,
        super(const MyPaymentsInitial()) {
    on<LoadMyPayments>(_onLoadMyPayments);
  }

  Future<void> _onLoadMyPayments(
    LoadMyPayments event,
    Emitter<MyPaymentsState> emit,
  ) async {
    emit(const MyPaymentsLoading());

    try {
      final payments = await _paymentRepository.getMyPayments(event.residentId);
      final categories = await _categoryRepository.getCategories();

      final summary = _computeSummary(payments, categories);

      emit(MyPaymentsLoaded(summary: summary, history: payments));
    } catch (e) {
      emit(MyPaymentsError('Gagal memuat data pembayaran: ${e.toString()}'));
    }
  }

  /// Compute payment summary for the current period.
  PaymentSummary _computeSummary(
    List<PaymentModel> payments,
    List<IuranCategoryModel> categories,
  ) {
    final now = DateTime.now();
    final currentPeriodStart = DateTime(now.year, now.month);
    final currentPeriodEnd = DateTime(now.year, now.month + 1);

    final categoryStatuses = <CategoryPaymentStatus>[];
    var totalOutstanding = 0;
    DateTime? nextDueDate;

    for (final category in categories) {
      // Check if there's a payment for this category in the current period
      final paid = payments.any((p) =>
          p.categoryId == category.id &&
          !p.periodStart.isBefore(currentPeriodStart) &&
          p.periodStart.isBefore(currentPeriodEnd));

      final paidPayment = paid
          ? payments.firstWhere((p) =>
              p.categoryId == category.id &&
              !p.periodStart.isBefore(currentPeriodStart) &&
              p.periodStart.isBefore(currentPeriodEnd))
          : null;

      categoryStatuses.add(CategoryPaymentStatus(
        categoryId: category.id,
        categoryName: category.name,
        amountDue: category.amount,
        isPaid: paid,
        paidDate: paidPayment?.paymentDate,
      ));

      if (!paid) {
        totalOutstanding += category.amount;
        // Next due date is the start of current period for unpaid items
        if (nextDueDate == null || currentPeriodStart.isBefore(nextDueDate)) {
          nextDueDate = currentPeriodStart;
        }
      }
    }

    return PaymentSummary(
      totalOutstanding: totalOutstanding,
      nextDueDate: nextDueDate,
      categoryStatuses: categoryStatuses,
    );
  }
}
