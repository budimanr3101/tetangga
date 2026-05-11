import 'package:equatable/equatable.dart';

/// Payment frequency for a dues category.
enum IuranFrequency {
  monthly,
  quarterly,
  annual,
  oneTime;

  String get displayName {
    switch (this) {
      case IuranFrequency.monthly:
        return 'Bulanan';
      case IuranFrequency.quarterly:
        return 'Triwulan';
      case IuranFrequency.annual:
        return 'Tahunan';
      case IuranFrequency.oneTime:
        return 'Sekali Bayar';
    }
  }

  static IuranFrequency fromString(String value) {
    switch (value) {
      case 'monthly':
        return IuranFrequency.monthly;
      case 'quarterly':
        return IuranFrequency.quarterly;
      case 'annual':
        return IuranFrequency.annual;
      case 'one_time':
        return IuranFrequency.oneTime;
      default:
        return IuranFrequency.monthly;
    }
  }

  String toJsonString() {
    switch (this) {
      case IuranFrequency.monthly:
        return 'monthly';
      case IuranFrequency.quarterly:
        return 'quarterly';
      case IuranFrequency.annual:
        return 'annual';
      case IuranFrequency.oneTime:
        return 'one_time';
    }
  }
}

/// Represents a dues category (e.g., Iuran Keamanan, Iuran Kebersihan).
///
/// Amounts are stored as BIGINT in Rupiah (no decimals).
class IuranCategoryModel extends Equatable {
  final String id;
  final String tenantId;
  final String name;
  final String description;
  final int amount;
  final IuranFrequency frequency;

  /// Optional per-unit-type amounts (e.g., {"rumah": 150000, "ruko": 200000}).
  final Map<String, int> unitTypeAmounts;
  final bool isActive;
  final DateTime createdAt;

  const IuranCategoryModel({
    required this.id,
    required this.tenantId,
    required this.name,
    required this.description,
    required this.amount,
    required this.frequency,
    this.unitTypeAmounts = const {},
    required this.isActive,
    required this.createdAt,
  });

  factory IuranCategoryModel.fromJson(Map<String, dynamic> json) {
    final rawUnitAmounts = json['unit_type_amounts'];
    final unitTypeAmounts = <String, int>{};
    if (rawUnitAmounts is Map) {
      for (final entry in rawUnitAmounts.entries) {
        unitTypeAmounts[entry.key as String] = (entry.value as num).toInt();
      }
    }

    return IuranCategoryModel(
      id: json['id'] as String,
      tenantId: json['tenant_id'] as String,
      name: json['name'] as String,
      description: json['description'] as String? ?? '',
      amount: (json['amount'] as num).toInt(),
      frequency: IuranFrequency.fromString(json['frequency'] as String),
      unitTypeAmounts: unitTypeAmounts,
      isActive: json['is_active'] as bool? ?? true,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'tenant_id': tenantId,
      'name': name,
      'description': description,
      'amount': amount,
      'frequency': frequency.toJsonString(),
      'unit_type_amounts': unitTypeAmounts,
      'is_active': isActive,
      'created_at': createdAt.toIso8601String(),
    };
  }

  @override
  List<Object?> get props => [
        id,
        tenantId,
        name,
        description,
        amount,
        frequency,
        unitTypeAmounts,
        isActive,
        createdAt,
      ];
}
