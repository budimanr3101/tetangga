import 'package:flutter_test/flutter_test.dart';

import 'package:tetangga_app/core/auth/check_phone_service.dart';

void main() {
  group('normalizePhone', () {
    test('removes whitespace from phone number', () {
      expect(normalizePhone('0812 3456 7890'), '081234567890');
    });

    test('removes hyphens from phone number', () {
      expect(normalizePhone('0812-3456-7890'), '081234567890');
    });

    test('removes parentheses from phone number', () {
      expect(normalizePhone('(0812)34567890'), '081234567890');
    });

    test('removes mixed whitespace, hyphens, and parentheses', () {
      expect(normalizePhone('(+62) 812-3456 7890'), '081234567890');
    });

    test('converts +62 prefix to 0', () {
      expect(normalizePhone('+62812345678'), '0812345678');
    });

    test('converts 62 prefix (without plus) to 0', () {
      expect(normalizePhone('62812345678'), '0812345678');
    });

    test('keeps 08xx prefix unchanged', () {
      expect(normalizePhone('081234567890'), '081234567890');
    });

    test('handles +62 with spaces and hyphens', () {
      expect(normalizePhone('+62 812-345-6789'), '08123456789');
    });

    test('handles 62 with spaces', () {
      expect(normalizePhone('62 812 345 6789'), '08123456789');
    });

    test('normalizing already-normalized phone returns same value', () {
      const normalized = '081234567890';
      expect(normalizePhone(normalized), normalized);
    });

    test('handles phone with only parentheses around area code', () {
      expect(normalizePhone('(0812)34567890'), '081234567890');
    });
  });

  group('CheckPhoneResult', () {
    test('fromJson parses unclaimed status with display_name and unit_label', () {
      final json = {
        'status': 'unclaimed',
        'display_name': 'Budi Santoso',
        'unit_label': 'Blok A No. 5',
      };

      final result = CheckPhoneResult.fromJson(json);

      expect(result.status, 'unclaimed');
      expect(result.displayName, 'Budi Santoso');
      expect(result.unitLabel, 'Blok A No. 5');
      expect(result.isUnclaimed, true);
      expect(result.isActive, false);
      expect(result.isNeedsReset, false);
      expect(result.isNotFound, false);
    });

    test('fromJson parses needs_reset status', () {
      final json = {
        'status': 'needs_reset',
        'display_name': 'Siti Rahayu',
        'unit_label': 'Blok B No. 3',
      };

      final result = CheckPhoneResult.fromJson(json);

      expect(result.status, 'needs_reset');
      expect(result.displayName, 'Siti Rahayu');
      expect(result.unitLabel, 'Blok B No. 3');
      expect(result.isNeedsReset, true);
    });

    test('fromJson parses active status', () {
      final json = {
        'status': 'active',
        'display_name': 'Ahmad Wijaya',
        'unit_label': 'Blok C No. 10',
      };

      final result = CheckPhoneResult.fromJson(json);

      expect(result.status, 'active');
      expect(result.displayName, 'Ahmad Wijaya');
      expect(result.unitLabel, 'Blok C No. 10');
      expect(result.isActive, true);
    });

    test('fromJson parses not_found status without optional fields', () {
      final json = {
        'status': 'not_found',
      };

      final result = CheckPhoneResult.fromJson(json);

      expect(result.status, 'not_found');
      expect(result.displayName, isNull);
      expect(result.unitLabel, isNull);
      expect(result.isNotFound, true);
    });

    test('fromJson handles null display_name and unit_label', () {
      final json = {
        'status': 'not_found',
        'display_name': null,
        'unit_label': null,
      };

      final result = CheckPhoneResult.fromJson(json);

      expect(result.displayName, isNull);
      expect(result.unitLabel, isNull);
    });
  });

  group('CheckPhoneException', () {
    test('toString returns the message', () {
      const exception = CheckPhoneException('Tidak ada koneksi internet');
      expect(exception.toString(), 'Tidak ada koneksi internet');
    });

    test('message is accessible', () {
      const exception = CheckPhoneException('Terjadi kesalahan. Coba lagi.');
      expect(exception.message, 'Terjadi kesalahan. Coba lagi.');
    });
  });
}
