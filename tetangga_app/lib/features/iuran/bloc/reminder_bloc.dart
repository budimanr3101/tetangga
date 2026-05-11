import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:tetangga_app/core/auth/auth_context.dart';
import 'package:tetangga_app/core/notifications/notification_service.dart';
import 'package:tetangga_app/features/iuran/data/category_repository.dart';
import 'package:tetangga_app/features/iuran/data/payment_repository.dart';

// --- Events ---

abstract class ReminderEvent extends Equatable {
  const ReminderEvent();

  @override
  List<Object?> get props => [];
}

class SendReminderEvent extends ReminderEvent {
  final String categoryId;
  final DateTime period;

  const SendReminderEvent({
    required this.categoryId,
    required this.period,
  });

  @override
  List<Object?> get props => [categoryId, period];
}

// --- States ---

abstract class ReminderState extends Equatable {
  const ReminderState();

  @override
  List<Object?> get props => [];
}

class ReminderInitial extends ReminderState {
  const ReminderInitial();
}

class ReminderLoading extends ReminderState {
  const ReminderLoading();
}

class ReminderSent extends ReminderState {
  final int recipientCount;

  const ReminderSent(this.recipientCount);

  @override
  List<Object?> get props => [recipientCount];
}

class ReminderError extends ReminderState {
  final String message;

  const ReminderError(this.message);

  @override
  List<Object?> get props => [message];
}

// --- BLoC ---

class ReminderBloc extends Bloc<ReminderEvent, ReminderState> {
  final PaymentRepository _paymentRepository;
  final CategoryRepository _categoryRepository;
  final NotificationService _notificationService;
  final AuthContext _authContext;

  /// All resident IDs in the tenant (injected for reminder targeting).
  final List<String> _allResidentIds;

  ReminderBloc({
    required PaymentRepository paymentRepository,
    required CategoryRepository categoryRepository,
    required NotificationService notificationService,
    required AuthContext authContext,
    required List<String> allResidentIds,
  })  : _paymentRepository = paymentRepository,
        _categoryRepository = categoryRepository,
        _notificationService = notificationService,
        _authContext = authContext,
        _allResidentIds = allResidentIds,
        super(const ReminderInitial()) {
    on<SendReminderEvent>(_onSendReminder);
  }

  bool get _isAdmin =>
      _authContext.hasRole('admin') || _authContext.hasRole('super_admin');

  Future<void> _onSendReminder(
    SendReminderEvent event,
    Emitter<ReminderState> emit,
  ) async {
    if (!_isAdmin) {
      emit(const ReminderError(
        'Hanya admin yang dapat mengirim pengingat',
      ));
      return;
    }

    emit(const ReminderLoading());

    try {
      // Get category details
      final categories = await _categoryRepository.getCategories();
      final category = categories.firstWhere(
        (c) => c.id == event.categoryId,
        orElse: () => throw Exception('Kategori tidak ditemukan'),
      );

      // Get all payments for this category and period
      final periodStart = DateTime(event.period.year, event.period.month);
      final periodEnd = DateTime(event.period.year, event.period.month + 1);

      final payments = await _paymentRepository.getAllPayments(
        categoryId: event.categoryId,
        periodStart: periodStart,
        periodEnd: periodEnd,
      );

      // Find residents who have NOT paid
      final paidResidentIds = payments.map((p) => p.residentId).toSet();
      final unpaidResidentIds = _allResidentIds
          .where((id) => !paidResidentIds.contains(id))
          .toList();

      if (unpaidResidentIds.isEmpty) {
        emit(const ReminderSent(0));
        return;
      }

      // Send notification to each unpaid resident
      final amountFormatted = _formatRupiah(category.amount);
      var sentCount = 0;

      for (final residentId in unpaidResidentIds) {
        final result = await _notificationService.sendToUser(
          userId: residentId,
          title: 'Pengingat Pembayaran',
          body:
              'Iuran ${category.name} sebesar $amountFormatted belum dibayar untuk periode ini.',
          notificationType: NotificationType.payment,
          data: {
            'category_id': event.categoryId,
            'amount': category.amount,
          },
        );
        sentCount += result.sent;
      }

      emit(ReminderSent(sentCount));
    } catch (e) {
      emit(ReminderError('Gagal mengirim pengingat: ${e.toString()}'));
    }
  }

  /// Format amount as Indonesian Rupiah (e.g., "Rp 150.000").
  String _formatRupiah(int amount) {
    final str = amount.toString();
    final buffer = StringBuffer();
    var count = 0;
    for (var i = str.length - 1; i >= 0; i--) {
      buffer.write(str[i]);
      count++;
      if (count % 3 == 0 && i > 0) {
        buffer.write('.');
      }
    }
    return 'Rp ${buffer.toString().split('').reversed.join()}';
  }
}
