import 'package:equatable/equatable.dart';

/// Represents an expenditure record from community funds.
///
/// Amounts are stored as BIGINT in Rupiah (no decimals).
class ExpenditureModel extends Equatable {
  final String id;
  final String tenantId;
  final String categoryId;
  final String categoryName;
  final String description;
  final int amount;
  final DateTime expenditureDate;
  final String? proofImageUrl;
  final String recordedBy;
  final DateTime createdAt;

  const ExpenditureModel({
    required this.id,
    required this.tenantId,
    required this.categoryId,
    required this.categoryName,
    required this.description,
    required this.amount,
    required this.expenditureDate,
    this.proofImageUrl,
    required this.recordedBy,
    required this.createdAt,
  });

  factory ExpenditureModel.fromJson(Map<String, dynamic> json) {
    return ExpenditureModel(
      id: json['id'] as String,
      tenantId: json['tenant_id'] as String,
      categoryId: json['category_id'] as String,
      categoryName: json['category_name'] as String,
      description: json['description'] as String? ?? '',
      amount: (json['amount'] as num).toInt(),
      expenditureDate: DateTime.parse(json['expenditure_date'] as String),
      proofImageUrl: json['proof_image_url'] as String?,
      recordedBy: json['recorded_by'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'tenant_id': tenantId,
      'category_id': categoryId,
      'category_name': categoryName,
      'description': description,
      'amount': amount,
      'expenditure_date': expenditureDate.toIso8601String(),
      'proof_image_url': proofImageUrl,
      'recorded_by': recordedBy,
      'created_at': createdAt.toIso8601String(),
    };
  }

  @override
  List<Object?> get props => [
        id,
        tenantId,
        categoryId,
        categoryName,
        description,
        amount,
        expenditureDate,
        proofImageUrl,
        recordedBy,
        createdAt,
      ];
}
