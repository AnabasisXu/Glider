import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:glider/common/translation/translation_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _jsonReply(Object body) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      200,
      headers: {'content-type': 'application/json'},
    );

http.Response _bilibiliReply(String content) => _jsonReply({
      'choices': [
        {
          'message': {'role': 'assistant', 'content': content},
        },
      ],
    });

void main() {
  group(TranslationService, () {
    setUp(TranslationService.clearCache);

    test('translates through the Bilibili endpoint', () async {
      late http.Request captured;
      var calls = 0;
      final service = TranslationService(
        client: MockClient((request) async {
          calls++;
          captured = request;
          return _bilibiliReply('["展示 HN：一个终端计时器"]');
        }),
      );

      expect(
        await service.translate(' Show HN: A terminal timer '),
        '展示 HN：一个终端计时器',
      );

      expect(calls, 1);
      expect(captured.url.host, 'index-translate.bilibili.com');
      expect(captured.headers['User-Agent'], 'Index-Translate-Client/1.0');

      final body = jsonDecode(captured.body) as Map<String, dynamic>;
      expect(body['model'], 'Index-Translate-9B');
      expect(body['temperature'], 0);
      expect(body['chat_template_kwargs'], {'enable_thinking': false});

      final messages =
          (body['messages'] as List<dynamic>).cast<Map<String, dynamic>>();
      expect(messages, hasLength(2));
      expect(jsonDecode(messages.last['content'] as String), [
        'Show HN: A terminal timer',
      ]);
    });

    test('falls back to Google when Bilibili fails', () async {
      final hosts = <String>[];
      final service = TranslationService(
        client: MockClient((request) async {
          hosts.add(request.url.host);
          if (request.url.host.contains('bilibili')) {
            return http.Response('rate limited', 503);
          }
          return _jsonReply([
            [
              ['译文', 'source', null, null, 10],
              [' 续句', 'source2', null, null, 10],
            ],
          ]);
        }),
      );

      expect(await service.translate('source'), '译文 续句');
      expect(hosts, [
        'index-translate.bilibili.com',
        'index-translate.bilibili.com',
        'translate.googleapis.com',
      ]);
    });

    test('accepts markdown fenced arrays', () async {
      final service = TranslationService(
        client: MockClient(
          (request) async => _bilibiliReply('```json\n["港口在黎明时开放。"]\n```'),
        ),
      );

      expect(
          await service.translate('The harbour opens at dawn.'), '港口在黎明时开放。');
    });

    test('rejects arrays with the wrong number of items', () async {
      final service = TranslationService(
        client: MockClient(
          (request) async => _bilibiliReply('["一","二"]'),
        ),
      );

      await expectLater(
        service.translate('one'),
        throwsA(isA<TranslationException>()),
      );
    });

    test('throws when both backends fail', () async {
      final service = TranslationService(
        client: MockClient((request) async => http.Response('down', 500)),
      );

      await expectLater(
        service.translate('hello'),
        throwsA(isA<TranslationException>()),
      );
    });

    test('rejects empty input without calling the network', () async {
      var calls = 0;
      final service = TranslationService(
        client: MockClient((request) async {
          calls++;
          return _bilibiliReply('["x"]');
        }),
      );

      await expectLater(
        service.translate('   '),
        throwsA(isA<TranslationException>()),
      );
      expect(calls, 0);
    });
  });
}
