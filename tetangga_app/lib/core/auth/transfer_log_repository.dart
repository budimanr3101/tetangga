import 'package:equatable/equatable.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A single entry in the account transfer audit log.
class TransferLogEntry extends Equatable {
  final String id;
  final String tenantId;
  final String residentId;
  final String oldPhoneMasked;
  final String newPhoneMasked;
  final String performedBy;
  final DateTime createdAt;

  const TransferLogEntry({
    required this.id,
    required this.tenantId,
    required this.residentId,
    required this.oldPhoneMasked,
    required this.newPhoneMasked,
    required this.performedBy,
    required this.createdAt,
  });

  /// Create a [TransferLogEntry] from a Supabase row map.
  factory TransferLogEntry.fromMap(Map<String, dynamic> map) {
    return TransferLogEntry(
      id: map['id'] as String,
      tenantId: map['tenant_id'] as String,
      residentId: map['resident_id'] as String,
      oldPhoneMasked: map['old_phone_masked'] as String,
      newPhoneMasked: map['new_phone_masked'] as String,
      performedBy: map['performed_by'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  /// Convert to a map for Supabase insert.
  Map<String, dynamic> toInsertMap() {
    return {
      'tenant_id': tenantId,
      'resident_id': residentId,
      'old_phone_masked': oldPhoneMasked,
      'new_phone_masked': newPhoneMasked,
      'performed_by': performedBy,
    };
  }

  @override
  List<Object?> get props => [
        id,
        tenantId,
        residentId,
        oldPhoneMasked,
        newPhoneMasked,
        performedBy,
        createdAt,
      ];
}

/// Repository for managing account transfer audit log entries.
///
/// Audit logs are retained indefinitely (no TTL/cleanup) per requirement O2.3.
class TransferLogRepository {
  final SupabaseClient _client;
  final String _tenantId;

  TransferLogRepository(this._client, {required String tenantId})
      : _tenantId = tenantId;

  /// Get the transfer audit log for the current tenant.
  ///
  /// Returns entries ordered by newest first, limited to [limit] entries.
  Future<List<TransferLogEntry>> getTransferLog({int limit = 50}) async {
    final response = await _client
        .from('account_transfer_log')
        .select()
        .eq('tenant_id', _tenantId)
        .order('created_at', ascending: false)
        .limit(limit);

    return (response as List)
        .map((row) => TransferLogEntry.fromMap(row as Map<String, dynamic>))
        .toList();
  }

  /// Create a new audit log entry for an account transfer.
  Future<void> createEntry({
    required String residentId,
    required String oldPhoneMasked,
    required String newPhoneMasked,
    required String performedBy,
  }) async {
    await _client.from('account_transfer_log').insert({
      'tenant_id': _tenantId,
      'resident_id': residentId,
      'old_phone_masked': oldPhoneMasked,
      'new_phone_masked': newPhoneMasked,
      'performed_by': performedBy,
    });
  }
}
