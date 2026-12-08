import 'package:flutter_test/flutter_test.dart';
import 'package:lapakaian_app/screens/profile.dart';

void main() {
  group('AccountProfile.fromJson', () {
    test('membaca payload profil dari API Django', () {
      final profile = AccountProfile.fromJson({
        'username': 'naurah',
        'bio': 'Suka baju preloved',
        'is_seller': true,
        'has_store': false,
        'date_joined': '2026-12-01T10:20:30Z',
        'product_count': 4,
      });

      expect(profile.username, 'naurah');
      expect(profile.bio, 'Suka baju preloved');
      expect(profile.isSeller, isTrue);
      expect(profile.hasStore, isFalse);
      expect(profile.dateJoined.year, 2026);
      expect(profile.productCount, 4);
    });

    test('memakai nilai aman untuk field yang hilang atau salah format', () {
      final profile = AccountProfile.fromJson({
        'date_joined': 'bukan tanggal',
        'product_count': 'bukan angka',
      });

      expect(profile.username, isEmpty);
      expect(profile.bio, isEmpty);
      expect(profile.isSeller, isFalse);
      expect(profile.hasStore, isFalse);
      expect(profile.productCount, 0);
    });
  });
}
