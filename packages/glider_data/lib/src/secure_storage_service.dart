import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureStorageService {
  const SecureStorageService(this._flutterSecureStorage);

  final FlutterSecureStorage _flutterSecureStorage;

  static const String _userCookieKey = 'userCookie';
  static const String _translationApiKeyKey = 'translationApiKey';

  Future<String?> getUserCookie() async =>
      _flutterSecureStorage.read(key: _userCookieKey);

  Future<void> setUserCookie(String value) async =>
      _flutterSecureStorage.write(key: _userCookieKey, value: value);

  Future<void> clearUserCookie() async =>
      _flutterSecureStorage.delete(key: _userCookieKey);

  Future<String?> getTranslationApiKey() async =>
      _flutterSecureStorage.read(key: _translationApiKeyKey);

  Future<void> setTranslationApiKey(String value) async =>
      _flutterSecureStorage.write(key: _translationApiKeyKey, value: value);

  Future<void> clearTranslationApiKey() async =>
      _flutterSecureStorage.delete(key: _translationApiKeyKey);
}
