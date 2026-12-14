import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AuthTokenStore {
  AuthTokenStore({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'the_we_access_token';
  final FlutterSecureStorage _storage;
  String? _memoryToken;

  Future<String?> read() async {
    if (_memoryToken != null) return _memoryToken;
    try {
      _memoryToken = await _storage.read(key: _key);
    } on MissingPluginException {
      // 위젯 테스트에는 플랫폼 저장소 플러그인이 없음
    }
    return _memoryToken;
  }

  Future<void> write(String token) async {
    _memoryToken = token;
    try {
      await _storage.write(key: _key, value: token);
    } on MissingPluginException {
      // 테스트에서는 메모리 값만 유지함
    }
  }

  Future<void> clear() async {
    _memoryToken = null;
    try {
      await _storage.delete(key: _key);
    } on MissingPluginException {
      // 테스트에서는 더 지울 것이 없음
    }
  }
}
