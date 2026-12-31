import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'didup_remote_datasource.dart';

/// Keeps the didUP OAuth session (access/refresh token, profilo) in secure
/// storage. No credentials are stored: when the session expires the user
/// signs in again through the OAuth web flow.
class DidUpSessionStore {
  static const _key = 'didup_session';

  final FlutterSecureStorage storage;

  DidUpSessionStore(this.storage);

  Future<DidUpSession?> read() async {
    final raw = await storage.read(key: _key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final expires = json['expiresAt'] as String?;
      return DidUpSession(
        accessToken: json['accessToken'] as String,
        refreshToken: json['refreshToken'] as String?,
        appToken: json['appToken'] as String?,
        codMin: json['codMin'] as String?,
        expiresAt: expires == null ? null : DateTime.parse(expires),
      );
    } catch (_) {
      // ponytail: blob corrotto/vecchio formato = nuovo login.
      return null;
    }
  }

  Future<void> write(DidUpSession session) => storage.write(
        key: _key,
        value: jsonEncode(<String, dynamic>{
          'accessToken': session.accessToken,
          'refreshToken': session.refreshToken,
          'appToken': session.appToken,
          'codMin': session.codMin,
          'expiresAt': session.expiresAt?.toIso8601String(),
        }),
      );

  Future<void> clear() => storage.delete(key: _key);
}
