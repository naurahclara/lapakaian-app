import 'package:flutter_test/flutter_test.dart';
import 'package:lapakaian_app/api.dart';

void main() {
  group('API helpers', () {
    test('checks the Django status flag and message fallback', () {
      expect(isOk({'status': true}), isTrue);
      expect(isOk({'success': true}), isFalse);
      expect(apiMessage({'message': 'Gagal.'}, 'Fallback'), 'Gagal.');
      expect(apiMessage({'message': ''}, 'Fallback'), 'Fallback');
    });

    test('converts maps, lists, integers, and filter choices safely', () {
      expect(asMap({'id': 2}), {'id': 2});
      expect(asMap(null), isEmpty);
      expect(
        asMapList([
          {'id': 1},
          'skip',
        ]),
        [
          {'id': 1},
        ],
      );
      expect(asInt('12'), 12);
      expect(asInt('bad', 7), 7);
      expect(asStringList(['M', 2, null]), ['M', '2']);
      expect(
        Choice.listFrom([
          ['new', 'Baru'],
          ['good', 'Baik'],
        ]).map((choice) => choice.value),
        ['new', 'good'],
      );
    });

    test('reads the first field validation message', () {
      expect(
        fieldErrors({
          'errors': {
            'name': [
              {'message': 'Nama wajib diisi.'},
              {'message': 'Error kedua.'},
            ],
            'city': ['Kota tidak valid.'],
          },
        }),
        {'name': 'Nama wajib diisi.', 'city': 'Kota tidak valid.'},
      );
    });

    test('resolves relative media paths and preserves absolute URLs', () {
      expect(mediaUrl('/media/item.jpg'), endsWith('/media/item.jpg'));
      expect(
        mediaUrl('https://cdn.example/item.jpg'),
        'https://cdn.example/item.jpg',
      );
      expect(mediaUrl(null), isEmpty);
    });
  });
}
