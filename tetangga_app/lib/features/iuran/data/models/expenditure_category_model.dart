import 'package:equatable/equatable.dart';

/// Represents an expenditure category for community fund spending.
class ExpenditureCategoryModel extends Equatable {
  final String id;
  final String tenantId;
  final String name;
  final String description;
  final bool isActive;

  const ExpenditureCategoryModel({
    required this.id,
    required this.tenantId,
    required this.name,
    required this.description,
    required this.isActive,
  });

  factory ExpenditureCategoryModel.fromJson(Map<String, dynamic> json) {
    return ExpenditureCategoryModel(
      id: json['id'] as String,
      tenantId: json['tenant_id'] as String,
      name: json['name'] as String,
      description: json['description'] as String? ?? '',
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'tenant_id': tenantId,
      'name': name,
      'description': description,
      'is_active': isActive,
    };
  }

  @override
  List<Object?> get props => [id, tenantId, name, description, isActive];
}
