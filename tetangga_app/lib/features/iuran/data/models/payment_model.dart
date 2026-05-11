import 'package:equatable/equatable.dart';

/// Represents a payment record in the Iuran module.
///
/// Amounts are stored as BIGINT in Rupiah (no decimals).
class PaymentModel extends Equatable {
  final String id;
  final String tenantId;
  final String residentId;
  final String residentName;
  final String residentUnit;
  final String categoryId;
  final String categoryName;
  final int amount;
  final DateTime periodStart;
  final DateTime periodEnd;
  final DateTime paymentDate;
  final String? proofImageUrl;
  final String recordedBy;
  final DateTime createdAt;

  const PaymentModel({
    required this.id,
    required this.tenantId,
    required this.residentId,
    required this.residentName,
    required this.residentUnit,
    required this.categoryId,
    required this.categoryName,
    required this.amount,
    required this.periodStart,
    required this.periodEnd,
    required this.paymentDate,
    this.proofImageUrl,
    required this.recordedBy,
    required this.createdAt,
  });

  factory PaymentModel.fromJson(Map<String, dynamic> json) {
    return PaymentModel(
      id: json['id'] as String,
      tenantId: json['tenant_id'] as String,
      residentId: json['resident_id'] as String,
      residentName: json['resident_name'] as String,
      residentUnit: json['resident_unit'] as String,
      categoryId: json['category_id'] as String,
      categoryName: json['category_name'] as String,
      amount: (json['amount'] as num).toInt(),
      periodStart: DateTime.parse(json['period_start'] as String),
      periodEnd: DateTime.parse(json['period_end'] as String),
      paymentDate: DateTime.parse(json['payment_date'] as String),
      proofImageUrl: json['proof_image_url'] as String?,
      recordedBy: json['recorded_by'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'tenant_id': tenantId,
      'resident_id': residentId,
      'resident_name': residentName,
      'resident_unit': residentUnit,
      'category_id': categoryId,
      'category_name': categoryName,
      'amount': amount,
      'period_start': periodStart.toIso8601String(),
      'period_end': periodEnd.toIso8601String(),
      'payment_date': paymentDate.toIso8601String(),
      'proof_image_url': proofImageUrl,
      'recorded_by': recordedBy,
      'created_at': createdAt.toIso8601String(),
    };
  }

  @override
  List<Object?> get props => [
        id,
        tenantId,
        residentId,
        residentName,
        residentUnit,
        categoryId,
        categoryName,
        amount,
        periodStart,
        periodEnd,
        paymentDate,
        proofImageUrl,
        recordedBy,
        createdAt,
      ];
}
