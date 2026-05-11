import 'package:flutter_test/flutter_test.dart';

import 'package:tetangga_app/core/auth/account_transfer_service.dart';
import 'package:tetangga_app/core/auth/transfer_log_repository.dart';

void main() {
  group('AccountTransferService.maskPhone', () {
    test('masks standard Indonesian phone number (11 digits)', () {
      expect(
        AccountTransferService.maskPhone('08123456789'),
        '0812***6789',
      );
    });

    test('masks 12-digit phone number', () {
      expect(
        AccountTransferService.maskPhone('081234567890'),
        '0812***7890',
      );
    });

    test('masks phone with country code prefix', () {
      expect(
        AccountTransferService.maskPhone('628123456789'),
        '6281***6789',
      );
    });

    test('masks 9-digit phone number', () {
      expect(
        AccountTransferService.maskPhone('081234567'),
        '0812***4567',
      );
    });

    test('masks 8-character phone (short number)', () {
      expect(
        AccountTransferService.maskPhone('08123456'),
        '08***56',
      );
    });

    test('masks 5-character phone', () {
      expect(
        AccountTransferService.maskPhone('08123'),
        '08***23',
      );
    });

    test('returns phone as-is when 4 characters or fewer', () {
      expect(AccountTransferService.maskPhone('0812'), '0812');
      expect(AccountTransferService.maskPhone('081'), '081');
    });

    test('strips whitespace before masking', () {
      expect(
        AccountTransferService.maskPhone('0812 3456 789'),
        '0812***6789',
      );
    });
  });

  group('TransferLogEntry', () {
    test('fromMap creates correct instance', () {
      final map = {
        'id': 'entry-1',
        'tenant_id': 'tenant-123',
        'resident_id': 'user-456',
        'old_phone_masked': '0812***6789',
        'new_phone_masked': '0856***2345',
        'performed_by': 'admin-789',
        'created_at': '2024-06-15T10:30:00.000Z',
      };

      final entry = TransferLogEntry.fromMap(map);

      expect(entry.id, 'entry-1');
      expect(entry.tenantId, 'tenant-123');
      expect(entry.residentId, 'user-456');
      expect(entry.oldPhoneMasked, '0812***6789');
      expect(entry.newPhoneMasked, '0856***2345');
      expect(entry.performedBy, 'admin-789');
      expect(entry.createdAt, DateTime.utc(2024, 6, 15, 10, 30));
    });

    test('toInsertMap produces correct map without id and createdAt', () {
      final entry = TransferLogEntry(
        id: 'entry-1',
        tenantId: 'tenant-123',
        residentId: 'user-456',
        oldPhoneMasked: '0812***6789',
        newPhoneMasked: '0856***2345',
        performedBy: 'admin-789',
        createdAt: DateTime.utc(2024, 6, 15, 10, 30),
      );

      final map = entry.toInsertMap();

      expect(map['tenant_id'], 'tenant-123');
      expect(map['resident_id'], 'user-456');
      expect(map['old_phone_masked'], '0812***6789');
      expect(map['new_phone_masked'], '0856***2345');
      expect(map['performed_by'], 'admin-789');
      expect(map.containsKey('id'), false);
      expect(map.containsKey('created_at'), false);
    });

    test('equality works correctly', () {
      final entry1 = TransferLogEntry(
        id: 'entry-1',
        tenantId: 'tenant-123',
        residentId: 'user-456',
        oldPhoneMasked: '0812***6789',
        newPhoneMasked: '0856***2345',
        performedBy: 'admin-789',
        createdAt: DateTime.utc(2024, 6, 15, 10, 30),
      );

      final entry2 = TransferLogEntry(
        id: 'entry-1',
        tenantId: 'tenant-123',
        residentId: 'user-456',
        oldPhoneMasked: '0812***6789',
        newPhoneMasked: '0856***2345',
        performedBy: 'admin-789',
        createdAt: DateTime.utc(2024, 6, 15, 10, 30),
      );

      expect(entry1, equals(entry2));
    });
  });
}
