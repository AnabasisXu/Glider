import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:glider/sync/models/sync_config.dart';
import 'package:glider/sync/models/sync_outcome.dart';
import 'package:glider/sync/sync_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _endpoint = 'http://192.0.2.10/glider-sync/abc/glider_favorites.tsv';

const _tsv = 'id\ttitle\turl\thn_url\tscore\tauthor\tcomments\ttype\n'
    '1\tA story\thttps://a.example/x\t'
    'https://news.ycombinator.com/item?id=1\t5\tpg\t2\tstory\n'
    '2\t\t\thttps://news.ycombinator.com/item?id=2\t\tbob\t\tcomment\n';

void main() {
  group('SyncService.upload', () {
    test('PUTs the TSV with a bearer token and counts rows', () async {
      late http.Request captured;
      final service = SyncService(
        MockClient((request) async {
          captured = request;
          return http.Response('{"ok":true}', 200);
        }),
      );

      final outcome = await service.upload(
        config: const SyncConfig(endpoint: _endpoint, token: 'secret'),
        tsv: _tsv,
      );

      expect(captured.method, 'PUT');
      expect(captured.url.toString(), _endpoint);
      expect(captured.headers['Authorization'], 'Bearer secret');
      expect(
        captured.headers['Content-Type'],
        startsWith('text/tab-separated-values'),
      );
      expect(utf8.decode(captured.bodyBytes), _tsv);
      expect(outcome, isA<SyncSuccess>());
      final success = outcome as SyncSuccess;
      expect(success.rows, 2);
      expect(success.bytes, utf8.encode(_tsv).length);
    });

    test('reports the status code when the server rejects the upload',
        () async {
      final service = SyncService(
        MockClient((_) async => http.Response('unauthorized', 401)),
      );

      final outcome = await service.upload(
        config: const SyncConfig(endpoint: _endpoint, token: 'wrong'),
        tsv: _tsv,
      );

      expect(outcome, isA<SyncFailure>());
      expect((outcome as SyncFailure).message, 'HTTP 401');
    });

    test('reports a transport error instead of throwing', () async {
      final service = SyncService(
        MockClient(
          (_) async => throw http.ClientException('connection refused'),
        ),
      );

      final outcome = await service.upload(
        config: const SyncConfig(endpoint: _endpoint, token: 'secret'),
        tsv: _tsv,
      );

      expect(outcome, isA<SyncFailure>());
      expect((outcome as SyncFailure).message, 'connection refused');
    });
  });
}
