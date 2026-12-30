import 'dart:async';
import 'dart:convert';

import 'package:glider_domain/glider_domain.dart';
import 'package:http/http.dart' as http;

class TranslatedChunk {
  const TranslatedChunk({
    required this.originals,
    required this.translations,
    this.failed = false,
  });

  final List<String> originals;
  final List<String> translations;
  final bool failed;
}

class TranslationService {
  TranslationService({
    http.Client? client,
    this.tier = TranslationTier.balanced,
    this.provider = TranslationProvider.bilibili,
    this.customUrl,
    this.customModel,
    this.customApiKey,
  }) : _client = client ?? http.Client();

  static const _bilibiliEndpoint =
      'https://index-translate.bilibili.com/v1/chat/completions';
  static const _bilibiliUserAgent = 'Index-Translate-Client/1.0';
  static const _googleEndpoint =
      'https://translate.googleapis.com/translate_a/single';
  static const _targetLanguage = 'Simplified Chinese';
  static const _timeout = Duration(seconds: 20);
  static const _concurrency = 2;
  static const _maxCachedTranslations = 500;

  static final _cache = <String, String>{};

  final http.Client _client;
  final TranslationTier tier;
  final TranslationProvider provider;
  final String? customUrl;
  final String? customModel;
  final String? customApiKey;

  /// Model identity used to key the cache, so switching tiers or endpoints
  /// never reuses a translation produced by another backend.
  String get _backendId => provider == TranslationProvider.custom
      ? '$customUrl|$customModel'
      : '${provider.name}|${tier.model}';

  static void clearCache() => _cache.clear();

  void close() => _client.close();

  /// Translates [text] into Simplified Chinese.
  Future<String> translate(String text) async {
    if (text.trim().isEmpty) {
      throw const TranslationException('Nothing to translate');
    }

    await for (final chunk in translateChunks(<String>[text.trim()])) {
      if (chunk.failed) {
        throw const TranslationException('Translation failed');
      }
      return chunk.translations.single;
    }

    throw const TranslationException('Nothing to translate');
  }

  /// Translates [texts] in batches, emitting each finished batch as soon as
  /// it arrives. A failed batch yields the original texts with `failed` set.
  Stream<TranslatedChunk> translateChunks(List<String> texts) {
    final chunks = _chunk(texts);
    if (chunks.isEmpty) return const Stream.empty();

    final controller = StreamController<TranslatedChunk>();
    var next = 0;

    Future<void> worker() async {
      while (next < chunks.length) {
        final chunk = chunks[next++];
        final translated = await _translateChunk(chunk);
        if (!controller.isClosed) {
          controller.add(translated);
        }
      }
    }

    final workers = <Future<void>>[
      for (var i = 0; i < _concurrency && i < chunks.length; i++) worker(),
    ];
    unawaited(
      Future.wait(workers).whenComplete(controller.close),
    );

    return controller.stream;
  }

  List<List<String>> _chunk(List<String> texts) {
    final chunks = <List<String>>[];
    var current = <String>[];
    var characters = 0;

    for (final text in texts) {
      final oversized = text.length > tier.maxCharacters;
      if (current.isNotEmpty &&
          (current.length >= tier.maxItems ||
              characters + text.length > tier.maxCharacters ||
              oversized)) {
        chunks.add(current);
        current = <String>[];
        characters = 0;
      }
      current.add(text);
      characters += text.length;
      if (oversized) {
        chunks.add(current);
        current = <String>[];
        characters = 0;
      }
    }

    if (current.isNotEmpty) chunks.add(current);
    return chunks;
  }

  Future<TranslatedChunk> _translateChunk(List<String> chunk) async {
    final known = <int, String>{};
    final missing = <int>[];
    for (var i = 0; i < chunk.length; i++) {
      final cached = _cache['$_backendId|${chunk[i]}'];
      if (cached != null) {
        known[i] = cached;
      } else {
        missing.add(i);
      }
    }

    if (missing.isNotEmpty) {
      try {
        final translated = await _request(
          <String>[for (final i in missing) chunk[i]],
        );
        for (var j = 0; j < missing.length; j++) {
          known[missing[j]] = translated[j];
          _cache['$_backendId|${chunk[missing[j]]}'] = translated[j];
        }
        _evictCache();
      } on Object {
        return TranslatedChunk(
          originals: chunk,
          translations: chunk,
          failed: true,
        );
      }
    }

    return TranslatedChunk(
      originals: chunk,
      translations: <String>[for (var i = 0; i < chunk.length; i++) known[i]!],
    );
  }

  Future<List<String>> _request(List<String> texts) async {
    final attempts = <Future<List<String>> Function()>[
      if (provider == TranslationProvider.custom)
        () => _requestCustom(texts)
      else ...[
        () => _requestBilibili(texts),
        () => _requestGoogle(texts),
      ],
    ];

    final failures = <Object>[];
    for (final attempt in attempts) {
      for (var retry = 0; retry < 2; retry++) {
        try {
          return await attempt();
        } on Object catch (error) {
          failures.add(error);
        }
      }
    }

    throw TranslationException('Translation failed: $failures');
  }

  Future<List<String>> _requestBilibili(List<String> texts) async {
    final response = await _client
        .post(
          Uri.parse(_bilibiliEndpoint),
          headers: const <String, String>{
            'Content-Type': 'application/json',
            'User-Agent': _bilibiliUserAgent,
          },
          body: jsonEncode(<String, Object>{
            'model': tier.model,
            'temperature': 0,
            'chat_template_kwargs': <String, bool>{'enable_thinking': false},
            'messages': <Map<String, String>>[
              <String, String>{
                'role': 'system',
                'content': _instructions,
              },
              <String, String>{
                'role': 'user',
                'content': jsonEncode(texts),
              },
            ],
          }),
        )
        .timeout(_timeout);
    if (response.statusCode != 200) {
      throw TranslationException('Bilibili returned ${response.statusCode}');
    }

    return _parseTranslations(
      _chatCompletionContent(utf8.decode(response.bodyBytes)),
      texts.length,
    );
  }

  Future<List<String>> _requestCustom(List<String> texts) async {
    final url = customUrl?.trim();
    final model = customModel?.trim();
    if (url == null || url.isEmpty) {
      throw const TranslationException('Custom endpoint is not configured');
    }
    if (model == null || model.isEmpty) {
      throw const TranslationException('Custom model is not configured');
    }

    final apiKey = customApiKey?.trim();
    final response = await _client
        .post(
          Uri.parse(url),
          headers: <String, String>{
            'Content-Type': 'application/json',
            if (apiKey != null && apiKey.isNotEmpty)
              'Authorization': 'Bearer $apiKey',
          },
          body: jsonEncode(<String, Object>{
            'model': model,
            'temperature': 0,
            'messages': <Map<String, String>>[
              <String, String>{'role': 'system', 'content': _instructions},
              <String, String>{'role': 'user', 'content': jsonEncode(texts)},
            ],
          }),
        )
        .timeout(_timeout);
    if (response.statusCode != 200) {
      throw TranslationException('Custom API returned ${response.statusCode}');
    }

    return _parseTranslations(
      _chatCompletionContent(utf8.decode(response.bodyBytes)),
      texts.length,
    );
  }

  Future<List<String>> _requestGoogle(List<String> texts) async {
    final translations = <String>[];
    for (final text in texts) {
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
      translations.add(
        segments.map((segment) => segment.first as String).join(),
      );
    }
    return translations;
  }

  static String get _instructions =>
      'You translate Hacker News text into $_targetLanguage. Reply with only '
      'a JSON array of strings with the translations, in the same order and '
      'number of items as the input array. No notes, no markdown.';

  static String _chatCompletionContent(String body) {
    final decoded = jsonDecode(body) as Map<String, dynamic>;
    final choices =
        (decoded['choices'] as List<dynamic>).cast<Map<String, dynamic>>();
    final message = choices.first['message'] as Map<String, dynamic>;
    return message['content'] as String;
  }

  static List<String> _parseTranslations(String content, int expected) {
    final text = content
        .replaceFirst(RegExp(r'^```[a-zA-Z]*\s*'), '')
        .replaceFirst(RegExp(r'\s*```$'), '');
    final start = text.indexOf('[');
    final end = text.lastIndexOf(']');
    if (start != -1 && end > start) {
      final decoded = jsonDecode(text.substring(start, end + 1));
      if (decoded is List<dynamic> &&
          decoded.length == expected &&
          decoded.every((item) => item is String)) {
        return decoded.cast<String>();
      }
    }
    throw const TranslationException('Unexpected translation reply');
  }

  static void _evictCache() {
    while (_cache.length > _maxCachedTranslations) {
      _cache.remove(_cache.keys.first);
    }
  }
}

class TranslationException implements Exception {
  const TranslationException(this.message);

  final String message;

  @override
  String toString() => message;
}
