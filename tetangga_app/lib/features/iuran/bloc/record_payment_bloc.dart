import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:tetangga_app/core/auth/auth_context.dart';
import 'package:tetangga_app/core/events/app_event.dart';
import 'package:tetangga_app/core/events/event_bus.dart';
import 'package:tetangga_app/core/storage/storage_service.dart';
import 'package:tetangga_app/features/iuran/data/models/payment_model.dart';
import 'package:tetangga_app/features/iuran/data/payment_repository.dart';

// --- Events ---

abstract class RecordPaymentEvent extends Equatable {
  const RecordPaymentEvent();

  @override
  List<Object?> get props => [];
}

class RecordSinglePayment extends RecordPaymentEvent {
  final String residentId;
  final String residentName;
  final String residentUnit;
  final String categoryId;
  final String categoryName;
  final int amount;
  final DateTime periodStart;
  final DateTime periodEnd;
  final DateTime paymentDate;
  final List<int>? proofImageBytes;
  final String? proofImageContentType;

  const RecordSinglePayment({
    required this.residentId,
    required this.residentName,
    required this.residentUnit,
    required this.categoryId,
    required this.categoryName,
    required this.amount,
    required this.periodStart,
    required this.periodEnd,
    required this.paymentDate,
    this.proofImageBytes,
    this.proofImageContentType,
  });

  @override
  List<Object?> get props => [
        residentId,
        residentName,
        residentUnit,
        categoryId,
        categoryName,
        amount,
        periodStart,
        periodEnd,
        paymentDate,
      ];
}

class RecordBulkPayment extends RecordPaymentEvent {
  final List<Map<String, dynamic>> payments;

  const RecordBulkPayment(this.payments);

  @override
  List<Object?> get props => [payments];
}

// --- States ---

abstract class RecordPaymentState extends Equatable {
  const RecordPaymentState();

  @override
  List<Object?> get props => [];
}

class RecordPaymentInitial extends RecordPaymentState {
  const RecordPaymentInitial();
}

class RecordPaymentLoading extends RecordPaymentState {
  const RecordPaymentLoading();
}

class RecordPaymentSuccess extends RecordPaymentState {
  final List<PaymentModel> payments;

  const RecordPaymentSuccess(this.payments);

  @override
  List<Object?> get props => [payments];
}

class RecordPaymentError extends RecordPaymentState {
  final String message;

  const RecordPaymentError(this.message);

  @override
  List<Object?> get props => [message];
}

// --- BLoC ---

class RecordPaymentBloc extends Bloc<RecordPaymentEvent, RecordPaymentState> {
  final PaymentRepository _paymentRepository;
  final StorageService _storageService;
  final EventBus _eventBus;
  final AuthContext _authContext;

  RecordPaymentBloc({
    required PaymentRepository paymentRepository,
    required StorageService storageService,
    required EventBus eventBus,
    required AuthContext authContext,
  })  : _paymentRepository = paymentRepository,
        _storageService = storageService,
        _eventBus = eventBus,
        _authContext = authContext,
        super(const RecordPaymentInitial()) {
    on<RecordSinglePayment>(_onRecordSinglePayment);
    on<RecordBulkPayment>(_onRecordBulkPayment);
  }

  /// Checks if the current user has admin privileges.
  bool get _isAdmin =>
      _authContext.hasRole('admin') || _authContext.hasRole('super_admin');

  Future<void> _onRecordSinglePayment(
    RecordSinglePayment event,
    Emitter<RecordPaymentState> emit,
  ) async {
    if (!_isAdmin) {
      emit(const RecordPaymentError(
        'Hanya admin yang dapat mencatat pembayaran',
      ));
      return;
    }

    emit(const RecordPaymentLoading());

    try {
      // Validate uniqueness
      final isDuplicate = await _paymentRepository.isDuplicate(
        residentId: event.residentId,
        categoryId: event.categoryId,
        periodStart: event.periodStart,
      );

      if (isDuplicate) {
        emit(const RecordPaymentError(
          'Pembayaran untuk warga, kategori, dan periode ini sudah tercatat',
        ));
        return;
      }

      // Upload proof image if provided
      String? proofImageUrl;
      if (event.proofImageBytes != null) {
        final path =
            '${_authContext.tenantId}/${event.residentId}/${event.categoryId}_${event.periodStart.toIso8601String()}.jpg';
        await _storageService.upload(
          bucket: StorageBuckets.paymentProofs,
          path: path,
          fileBytes: Uint8List.fromList(event.proofImageBytes!),
          contentType: event.proofImageContentType,
        );
        proofImageUrl = await _storageService.getSignedUrl(
          bucket: StorageBuckets.paymentProofs,
          path: path,
        );
      }

      // Insert payment
      final payment = await _paymentRepository.recordPayment(
        residentId: event.residentId,
        residentName: event.residentName,
        residentUnit: event.residentUnit,
        categoryId: event.categoryId,
        categoryName: event.categoryName,
        amount: event.amount,
        periodStart: event.periodStart,
        periodEnd: event.periodEnd,
        paymentDate: event.paymentDate,
        proofImageUrl: proofImageUrl,
        recordedBy: _authContext.userId,
      );

      // Publish event
      _eventBus.publish(PaymentRecordedEvent(
        tenantId: _authContext.tenantId,
        paymentId: payment.id,
        payerId: event.residentId,
        amount: event.amount,
      ));

      emit(RecordPaymentSuccess([payment]));
    } catch (e) {
      emit(RecordPaymentError('Gagal mencatat pembayaran: ${e.toString()}'));
    }
  }

  Future<void> _onRecordBulkPayment(
    RecordBulkPayment event,
    Emitter<RecordPaymentState> emit,
  ) async {
    if (!_isAdmin) {
      emit(const RecordPaymentError(
        'Hanya admin yang dapat mencatat pembayaran',
      ));
      return;
    }

    emit(const RecordPaymentLoading());

    try {
      // Add recorded_by to each payment
      final paymentsWithRecorder = event.payments.map((p) {
        return {...p, 'recorded_by': _authContext.userId};
      }).toList();

      final payments =
          await _paymentRepository.recordBulkPayments(paymentsWithRecorder);

      // Publish events for each payment
      for (final payment in payments) {
        _eventBus.publish(PaymentRecordedEvent(
          tenantId: _authContext.tenantId,
          paymentId: payment.id,
          payerId: payment.residentId,
          amount: payment.amount,
        ));
      }

      emit(RecordPaymentSuccess(payments));
    } catch (e) {
      emit(RecordPaymentError(
        'Gagal mencatat pembayaran massal: ${e.toString()}',
      ));
    }
  }
}
