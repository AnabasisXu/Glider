import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Keeps the sync bearer token out of hydrated state and SharedPreferences.
class SyncTokenStore {
  const SyncTokenStore(this._storage);

  final FlutterSecureStorage _storage;

  static const String _tokenKey = 'sync_token';

  Future<String?> read() => _storage.read(key: _tokenKey);

  Future<void> write(String token) =>
      _storage.write(key: _tokenKey, value: token);

  Future<void> clear() => _storage.delete(key: _tokenKey);
}
