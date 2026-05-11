import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:tetangga_app/core/auth/auth_context.dart';
import 'package:tetangga_app/core/storage/storage_service.dart';
import 'package:tetangga_app/features/iuran/data/expenditure_repository.dart';
import 'package:tetangga_app/features/iuran/data/models/expenditure_model.dart';

// --- Events ---

abstract class ExpenditureEvent extends Equatable {
  const ExpenditureEvent();

  @override
  List<Object?> get props => [];
}

class LoadExpenditures extends ExpenditureEvent {
  final String? categoryId;
  final DateTime? startDate;
  final DateTime? endDate;

  const LoadExpenditures({this.categoryId, this.startDate, this.endDate});

  @override
  List<Object?> get props => [categoryId, startDate, endDate];
}

class LogExpenditureEvent extends ExpenditureEvent {
  final String categoryId;
  final String categoryName;
  final String description;
  final int amount;
  final DateTime expenditureDate;
  final List<int>? proofImageBytes;
  final String? proofImageContentType;

  const LogExpenditureEvent({
    required this.categoryId,
    required this.categoryName,
    required this.description,
    required this.amount,
    required this.expenditureDate,
    this.proofImageBytes,
    this.proofImageContentType,
  });

  @override
  List<Object?> get props => [
        categoryId,
        categoryName,
        description,
        amount,
        expenditureDate,
      ];
}

// --- States ---

abstract class ExpenditureState extends Equatable {
  const ExpenditureState();

  @override
  List<Object?> get props => [];
}

class ExpenditureInitial extends ExpenditureState {
  const ExpenditureInitial();
}

class ExpenditureLoading extends ExpenditureState {
  const ExpenditureLoading();
}

class ExpenditureLoaded extends ExpenditureState {
  final List<ExpenditureModel> expenditures;

  const ExpenditureLoaded(this.expenditures);

  @override
  List<Object?> get props => [expenditures];
}

class ExpenditureLogSuccess extends ExpenditureState {
  final ExpenditureModel expenditure;

  const ExpenditureLogSuccess(this.expenditure);

  @override
  List<Object?> get props => [expenditure];
}

class ExpenditureError extends ExpenditureState {
  final String message;

  const ExpenditureError(this.message);

  @override
  List<Object?> get props => [message];
}

// --- BLoC ---

class ExpenditureBloc extends Bloc<ExpenditureEvent, ExpenditureState> {
  final ExpenditureRepository _repository;
  final StorageService _storageService;
  final AuthContext _authContext;

  ExpenditureBloc({
    required ExpenditureRepository repository,
    required StorageService storageService,
    required AuthContext authContext,
  })  : _repository = repository,
        _storageService = storageService,
        _authContext = authContext,
        super(const ExpenditureInitial()) {
    on<LoadExpenditures>(_onLoadExpenditures);
    on<LogExpenditureEvent>(_onLogExpenditure);
  }

  bool get _isAdmin =>
      _authContext.hasRole('admin') || _authContext.hasRole('super_admin');

  Future<void> _onLoadExpenditures(
    LoadExpenditures event,
    Emitter<ExpenditureState> emit,
  ) async {
    emit(const ExpenditureLoading());

    try {
      final expenditures = await _repository.getExpenditures(
        categoryId: event.categoryId,
        startDate: event.startDate,
        endDate: event.endDate,
      );
      emit(ExpenditureLoaded(expenditures));
    } catch (e) {
      emit(ExpenditureError('Gagal memuat pengeluaran: ${e.toString()}'));
    }
  }

  Future<void> _onLogExpenditure(
    LogExpenditureEvent event,
    Emitter<ExpenditureState> emit,
  ) async {
    if (!_isAdmin) {
      emit(const ExpenditureError(
        'Hanya admin yang dapat mencatat pengeluaran',
      ));
      return;
    }

    emit(const ExpenditureLoading());

    try {
      // Upload proof image if provided
      String? proofImageUrl;
      if (event.proofImageBytes != null) {
        final path =
            '${_authContext.tenantId}/expenditures/${event.categoryId}_${event.expenditureDate.toIso8601String()}.jpg';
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

      final expenditure = await _repository.logExpenditure(
        categoryId: event.categoryId,
        categoryName: event.categoryName,
        description: event.description,
        amount: event.amount,
        expenditureDate: event.expenditureDate,
        proofImageUrl: proofImageUrl,
        recordedBy: _authContext.userId,
      );

      emit(ExpenditureLogSuccess(expenditure));
    } catch (e) {
      emit(ExpenditureError('Gagal mencatat pengeluaran: ${e.toString()}'));
    }
  }
}
