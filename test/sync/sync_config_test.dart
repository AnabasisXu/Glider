import 'package:flutter_test/flutter_test.dart';
import 'package:glider/sync/models/sync_config.dart';

void main() {
  group('SyncConfig.tryParse', () {
    test('accepts an http URL with a token, trimming whitespace', () {
      final config = SyncConfig.tryParse(
        endpoint: '  http://192.0.2.10/glider-sync/abc/glider_favorites.tsv  ',
        token: ' secret ',
      );

      expect(config, isNotNull);
      expect(
        config!.endpoint,
        'http://192.0.2.10/glider-sync/abc/glider_favorites.tsv',
      );
      expect(config.token, 'secret');
    });

    test('rejects a missing scheme, a missing path, and an empty token', () {
      expect(
        SyncConfig.tryParse(
          endpoint: '192.0.2.10/glider-sync/abc/glider_favorites.tsv',
          token: 'secret',
        ),
        isNull,
      );
      expect(
        SyncConfig.tryParse(endpoint: 'http://192.0.2.10', token: 'secret'),
        isNull,
      );
      expect(
        SyncConfig.tryParse(endpoint: 'http://192.0.2.10/x.tsv', token: '  '),
        isNull,
      );
    });

    test('rejects a non-HTTP scheme', () {
      expect(
        SyncConfig.tryParse(endpoint: 'ftp://192.0.2.10/x.tsv', token: 'k'),
        isNull,
      );
    });
  });
}
