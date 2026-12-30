import 'dart:convert';

import 'package:http/http.dart' as http;

class TranslationService {
  TranslationService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  void close() => _client.close();

  static const _bilibiliEndpoint =
      'https://index-translate.bilibili.com/v1/chat/completions';
  static const _bilibiliModel = 'Index-Translate-9B';
  static const _bilibiliUserAgent = 'Index-Translate-Client/1.0';
  static const _googleEndpoint =
      'https://translate.googleapis.com/translate_a/single';
  static const _targetLanguage = 'Simplified Chinese';
  static const _timeout = Duration(seconds: 30);

  /// Translates [text] into Simplified Chinese.
  ///
  /// Bilibili's Index-Translate endpoint is tried first, Google's free
  /// translate endpoint second.
  Future<String> translate(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      throw const TranslationException('Nothing to translate');
    }

    final failures = <Object>[];
    for (final attempt in <Future<String> Function(String)>[
      _translateWithBilibili,
      _translateWithGoogle,
    ]) {
      try {
        return await attempt(trimmed);
      } on Object catch (error) {
        failures.add(error);
      }
    }

    throw TranslationException('Translation failed: $failures');
  }

  Future<String> _translateWithBilibili(String text) async {
    final response = await _client
        .post(
          Uri.parse(_bilibiliEndpoint),
          headers: const <String, String>{
            'Content-Type': 'application/json',
            'User-Agent': _bilibiliUserAgent,
          },
          body: jsonEncode(<String, Object>{
            'model': _bilibiliModel,
            'temperature': 0,
            'chat_template_kwargs': <String, bool>{'enable_thinking': false},
            'messages': <Map<String, String>>[
              <String, String>{
                'role': 'system',
                'content': 'You translate Hacker News text into '
                    '$_targetLanguage. Reply with only a JSON array of '
                    'strings with the translations, in the same order and '
                    'number of items as the input array. No notes, no '
                    'markdown.',
              },
              <String, String>{
                'role': 'user',
                'content': jsonEncode(<String>[text]),
              },
            ],
          }),
        )
        .timeout(_timeout);
    if (response.statusCode != 200) {
      throw TranslationException('Bilibili returned ${response.statusCode}');
    }

    final body =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    final choices =
        (body['choices'] as List<dynamic>).cast<Map<String, dynamic>>();
    final message = choices.first['message'] as Map<String, dynamic>;
    return _parseTranslation(message['content'] as String);
  }

  Future<String> _translateWithGoogle(String text) async {
    final uri = Uri.parse(_googleEndpoint).replace(
      queryParameters: <String, String>{
        'client': 'gtx',
        'sl': 'auto',
        'tl': 'zh-CN',
        'dt': 't',
        'q': text,
      },
    );
    final response = await _client.get(uri).timeout(_timeout);
    if (response.statusCode != 200) {
      throw TranslationException('Google returned ${response.statusCode}');
    }

    final body = jsonDecode(utf8.decode(response.bodyBytes)) as List<dynamic>;
    final segments = (body.first as List<dynamic>).cast<List<dynamic>>();
    return segments.map((segment) => segment.first as String).join();
  }

  static String _parseTranslation(String content) {
    final text = content
        .replaceFirst(RegExp(r'^```[a-zA-Z]*\s*'), '')
        .replaceFirst(RegExp(r'\s*```$'), '');
    final start = text.indexOf('[');
    final end = text.lastIndexOf(']');
    if (start != -1 && end > start) {
      final decoded = jsonDecode(text.substring(start, end + 1));
      if (decoded is List<dynamic> &&
          decoded.length == 1 &&
          decoded.first is String) {
        return decoded.first as String;
      }
    }
    throw const TranslationException('Unexpected translation reply');
  }
}

class TranslationException implements Exception {
  const TranslationException(this.message);

  final String message;

  @override
  String toString() => message;
}
