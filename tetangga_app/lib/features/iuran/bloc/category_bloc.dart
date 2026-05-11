import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:tetangga_app/features/iuran/data/category_repository.dart';
import 'package:tetangga_app/features/iuran/data/models/category_model.dart';

// --- Events ---

abstract class CategoryEvent extends Equatable {
  const CategoryEvent();

  @override
  List<Object?> get props => [];
}

class LoadCategories extends CategoryEvent {
  const LoadCategories();
}

class CreateCategory extends CategoryEvent {
  final String name;
  final String description;
  final int amount;
  final IuranFrequency frequency;
  final Map<String, int> unitTypeAmounts;

  const CreateCategory({
    required this.name,
    required this.description,
    required this.amount,
    required this.frequency,
    this.unitTypeAmounts = const {},
  });

  @override
  List<Object?> get props => [name, description, amount, frequency, unitTypeAmounts];
}

class UpdateCategory extends CategoryEvent {
  final String id;
  final String name;
  final String description;
  final int amount;
  final IuranFrequency frequency;
  final Map<String, int> unitTypeAmounts;

  const UpdateCategory({
    required this.id,
    required this.name,
    required this.description,
    required this.amount,
    required this.frequency,
    this.unitTypeAmounts = const {},
  });

  @override
  List<Object?> get props => [id, name, description, amount, frequency, unitTypeAmounts];
}

class DeactivateCategory extends CategoryEvent {
  final String id;

  const DeactivateCategory(this.id);

  @override
  List<Object?> get props => [id];
}

// --- States ---

abstract class CategoryState extends Equatable {
  const CategoryState();

  @override
  List<Object?> get props => [];
}

class CategoriesInitial extends CategoryState {
  const CategoriesInitial();
}

class CategoriesLoading extends CategoryState {
  const CategoriesLoading();
}

class CategoriesLoaded extends CategoryState {
  final List<IuranCategoryModel> categories;

  const CategoriesLoaded(this.categories);

  @override
  List<Object?> get props => [categories];
}

class CategoriesError extends CategoryState {
  final String message;

  const CategoriesError(this.message);

  @override
  List<Object?> get props => [message];
}

// --- BLoC ---

class CategoryBloc extends Bloc<CategoryEvent, CategoryState> {
  final CategoryRepository _repository;

  CategoryBloc({required CategoryRepository repository})
      : _repository = repository,
        super(const CategoriesInitial()) {
    on<LoadCategories>(_onLoadCategories);
    on<CreateCategory>(_onCreateCategory);
    on<UpdateCategory>(_onUpdateCategory);
    on<DeactivateCategory>(_onDeactivateCategory);
  }

  Future<void> _onLoadCategories(
    LoadCategories event,
    Emitter<CategoryState> emit,
  ) async {
    emit(const CategoriesLoading());

    try {
      final categories = await _repository.getCategories();
      emit(CategoriesLoaded(categories));
    } catch (e) {
      emit(CategoriesError('Gagal memuat kategori: ${e.toString()}'));
    }
  }

  Future<void> _onCreateCategory(
    CreateCategory event,
    Emitter<CategoryState> emit,
  ) async {
    emit(const CategoriesLoading());

    try {
      await _repository.createCategory(
        name: event.name,
        description: event.description,
        amount: event.amount,
        frequency: event.frequency,
        unitTypeAmounts: event.unitTypeAmounts,
      );
      final categories = await _repository.getCategories();
      emit(CategoriesLoaded(categories));
    } catch (e) {
      emit(CategoriesError('Gagal membuat kategori: ${e.toString()}'));
    }
  }

  Future<void> _onUpdateCategory(
    UpdateCategory event,
    Emitter<CategoryState> emit,
  ) async {
    emit(const CategoriesLoading());

    try {
      await _repository.updateCategory(
        id: event.id,
        name: event.name,
        description: event.description,
        amount: event.amount,
        frequency: event.frequency,
        unitTypeAmounts: event.unitTypeAmounts,
      );
      final categories = await _repository.getCategories();
      emit(CategoriesLoaded(categories));
    } catch (e) {
      emit(CategoriesError('Gagal memperbarui kategori: ${e.toString()}'));
    }
  }

  Future<void> _onDeactivateCategory(
    DeactivateCategory event,
    Emitter<CategoryState> emit,
  ) async {
    emit(const CategoriesLoading());

    try {
      await _repository.deactivateCategory(event.id);
      final categories = await _repository.getCategories();
      emit(CategoriesLoaded(categories));
    } catch (e) {
      emit(CategoriesError('Gagal menonaktifkan kategori: ${e.toString()}'));
    }
  }
}
