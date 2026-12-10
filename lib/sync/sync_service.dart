import 'dart:async';
import 'dart:convert';

import 'package:glider/sync/models/sync_config.dart';
import 'package:glider/sync/models/sync_outcome.dart';
import 'package:http/http.dart' as http;

/// Uploads the favorites TSV with a single PUT, replacing the file server-side.
///
/// The server contract (see the receiver in `glider-sync`):
/// `PUT <endpoint>` with `Authorization: Bearer <token>`, body is the TSV as
/// `text/tab-separated-values`, any 2xx response means the file was stored.
class SyncService {
  const SyncService(this._httpClient);

  final http.Client _httpClient;

  static const Duration _timeout = Duration(seconds: 20);

  Future<SyncOutcome> upload({
    required SyncConfig config,
    required String tsv,
  }) async {
    final body = utf8.encode(tsv);

    try {
      final response = await _httpClient
          .put(
            Uri.parse(config.endpoint),
            headers: <String, String>{
              'Authorization': 'Bearer ${config.token}',
              'Content-Type': 'text/tab-separated-values; charset=utf-8',
            },
            body: body,
          )
          .timeout(_timeout);

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return SyncFailure('HTTP ${response.statusCode}');
      }

      return SyncSuccess(bytes: body.length, rows: _countRows(tsv));
    } on TimeoutException {
      return const SyncFailure('timeout');
    } on Object catch (error) {
      return SyncFailure(_reason(error));
    }
  }

  /// Rows follow the header line; the payload always ends with a newline.
  static int _countRows(String tsv) {
    final newlines = '\n'.allMatches(tsv).length;
    return newlines > 0 ? newlines - 1 : 0;
  }

  static String _reason(Object error) => switch (error) {
        http.ClientException(:final message) => message,
        _ => error.toString(),
      };
}
