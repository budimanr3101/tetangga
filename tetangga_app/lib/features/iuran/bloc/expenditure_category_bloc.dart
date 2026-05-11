import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:tetangga_app/features/iuran/data/expenditure_category_repository.dart';
import 'package:tetangga_app/features/iuran/data/models/expenditure_category_model.dart';

// --- Events ---

abstract class ExpenditureCategoryEvent extends Equatable {
  const ExpenditureCategoryEvent();

  @override
  List<Object?> get props => [];
}

class LoadExpenditureCategories extends ExpenditureCategoryEvent {
  const LoadExpenditureCategories();
}

class CreateExpenditureCategory extends ExpenditureCategoryEvent {
  final String name;
  final String description;

  const CreateExpenditureCategory({
    required this.name,
    required this.description,
  });

  @override
  List<Object?> get props => [name, description];
}

class UpdateExpenditureCategory extends ExpenditureCategoryEvent {
  final String id;
  final String name;
  final String description;

  const UpdateExpenditureCategory({
    required this.id,
    required this.name,
    required this.description,
  });

  @override
  List<Object?> get props => [id, name, description];
}

class DeactivateExpenditureCategory extends ExpenditureCategoryEvent {
  final String id;

  const DeactivateExpenditureCategory(this.id);

  @override
  List<Object?> get props => [id];
}

// --- States ---

abstract class ExpenditureCategoryState extends Equatable {
  const ExpenditureCategoryState();

  @override
  List<Object?> get props => [];
}

class ExpenditureCategoriesInitial extends ExpenditureCategoryState {
  const ExpenditureCategoriesInitial();
}

class ExpenditureCategoriesLoading extends ExpenditureCategoryState {
  const ExpenditureCategoriesLoading();
}

class ExpenditureCategoriesLoaded extends ExpenditureCategoryState {
  final List<ExpenditureCategoryModel> categories;

  const ExpenditureCategoriesLoaded(this.categories);

  @override
  List<Object?> get props => [categories];
}

class ExpenditureCategoriesError extends ExpenditureCategoryState {
  final String message;

  const ExpenditureCategoriesError(this.message);

  @override
  List<Object?> get props => [message];
}

// --- BLoC ---

class ExpenditureCategoryBloc
    extends Bloc<ExpenditureCategoryEvent, ExpenditureCategoryState> {
  final ExpenditureCategoryRepository _repository;

  ExpenditureCategoryBloc({required ExpenditureCategoryRepository repository})
      : _repository = repository,
        super(const ExpenditureCategoriesInitial()) {
    on<LoadExpenditureCategories>(_onLoad);
    on<CreateExpenditureCategory>(_onCreate);
    on<UpdateExpenditureCategory>(_onUpdate);
    on<DeactivateExpenditureCategory>(_onDeactivate);
  }

  Future<void> _onLoad(
    LoadExpenditureCategories event,
    Emitter<ExpenditureCategoryState> emit,
  ) async {
    emit(const ExpenditureCategoriesLoading());

    try {
      final categories = await _repository.getCategories();
      emit(ExpenditureCategoriesLoaded(categories));
    } catch (e) {
      emit(ExpenditureCategoriesError(
        'Gagal memuat kategori pengeluaran: ${e.toString()}',
      ));
    }
  }

  Future<void> _onCreate(
    CreateExpenditureCategory event,
    Emitter<ExpenditureCategoryState> emit,
  ) async {
    emit(const ExpenditureCategoriesLoading());

    try {
      await _repository.createCategory(
        name: event.name,
        description: event.description,
      );
      final categories = await _repository.getCategories();
      emit(ExpenditureCategoriesLoaded(categories));
    } catch (e) {
      emit(ExpenditureCategoriesError(
        'Gagal membuat kategori pengeluaran: ${e.toString()}',
      ));
    }
  }

  Future<void> _onUpdate(
    UpdateExpenditureCategory event,
    Emitter<ExpenditureCategoryState> emit,
  ) async {
    emit(const ExpenditureCategoriesLoading());

    try {
      await _repository.updateCategory(
        id: event.id,
        name: event.name,
        description: event.description,
      );
      final categories = await _repository.getCategories();
      emit(ExpenditureCategoriesLoaded(categories));
    } catch (e) {
      emit(ExpenditureCategoriesError(
        'Gagal memperbarui kategori pengeluaran: ${e.toString()}',
      ));
    }
  }

  Future<void> _onDeactivate(
    DeactivateExpenditureCategory event,
    Emitter<ExpenditureCategoryState> emit,
  ) async {
    emit(const ExpenditureCategoriesLoading());

    try {
      await _repository.deactivateCategory(event.id);
      final categories = await _repository.getCategories();
      emit(ExpenditureCategoriesLoaded(categories));
    } catch (e) {
      emit(ExpenditureCategoriesError(
        'Gagal menonaktifkan kategori pengeluaran: ${e.toString()}',
      ));
    }
  }
}
