import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// Configuration constants for the Axios Italia cloud API
/// (registro elettronico Axios Cloud).
class AxiosApiConfig {
  static const String endpoint =
      'https://wsalu.axioscloud.it/webservice/AxiosCloud_Ws_Rest.svc';

  /// RC4 key extracted from the official Axios students app
  /// (com.axiositalia.re.students).
  static const String rc4Key = 'Cf4G8nepTqwyp2Y4suvQMdQJ';

  /// Legacy key, still accepted by the server for older apps.
  static const String oldRc4Key = 'ppepsflssc05102017';

  /// Vendor token shipped with the official students app (ALU_APP).
  static const String vendorTokenAlu =
      '5ed95c58-fbc2-4db8-92cb-7e1e73ba2065';

  static const String appNameAlu = 'ALU_APP';

  /// Headers observed from the official students app.
  static const Map<String, String> baseHeaders = <String, String>{
    'Accept': 'application/json, text/javascript, */*; q=0.01',
    'Content-Type': 'text/plain; charset=utf-8',
    'User-Agent':
        'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 (KHTML, like Gecko) '
            'Version/4.0 Chrome/122.0.0.0 Mobile Safari/537.36',
    'X-Requested-With': 'com.axiositalia.re.students',
  };
}

/// Service names accepted by `RetrieveDataInformation`.
class AxiosServiceName {
  static const String structural = 'GET_STRUCTURAL';
  static const String timeline = 'GET_TIMELINE';
  static const String students = 'GET_STUDENTI';
  static const String communications = 'GET_COMUNICAZIONI';
  static const String homework = 'GET_COMPITI_MASTER';
  static const String timetable = 'GET_ORARIO_MASTER';
  static const String materials = 'GET_MATERIALE_MASTER';
  static const String lessons = 'GET_ARGOMENTI_MASTER';
  static const String grades = 'GET_VOTI_LIST_DETAIL';
  static const String absences = 'GET_ASSENZE_MASTER';
  static const String notes = 'GET_NOTE_MASTER';
  static const String authorizations = 'GET_AUTORIZZAZIONI_MASTER';
  static const String reportCard = 'GET_PAGELLA_MASTER';
  static const String curriculum = 'GET_CURRICULUM_MASTER';
  static const String schoolMoney = 'GET_PAGOSCUOLA_MASTER';
  static const String documents = 'GET_DOCUMENTI_MASTER';
}

/// RC4 (ARC4/ARCFOUR) stream cipher implemented in pure Dart.
/// Both encryption and decryption use the same XOR keystream.
class Rc4 {
  Rc4(String key)
      : key = utf8.encode(key),
        _state = _initialize(utf8.encode(key));

  final List<int> key;
  final List<int> _state;
  int _i = 0;
  int _j = 0;

  static List<int> _initialize(List<int> key) {
    final state = List<int>.generate(256, (i) => i);
    var j = 0;
    for (var i = 0; i < 256; i++) {
      j = (j + state[i] + key[i % key.length]) & 0xff;
      final t = state[i];
      state[i] = state[j];
      state[j] = t;
    }
    return state;
  }

  /// Xor-cipher [bytes] with the keystream, mutating the cipher state.
  List<int> apply(List<int> bytes) {
    final out = List<int>.filled(bytes.length, 0);
    for (var k = 0; k < bytes.length; k++) {
      _i = (_i + 1) & 0xff;
      _j = (_j + _state[_i]) & 0xff;
      final t = _state[_i];
      _state[_i] = _state[_j];
      _state[_j] = t;
      out[k] = bytes[k] ^ _state[(_state[_i] + _state[_j]) & 0xff];
    }
    return out;
  }
}

/// Obfuscation layer used by the Axios Cloud API:
/// RC4 -> Base64 -> URL encoding (outgoing), the reverse for responses.
/// A fresh RC4 keystream is used for each operation (as the official app does).
class AxiosCrypto {
  AxiosCrypto({this.key = AxiosApiConfig.rc4Key});

  final String key;

  /// Encrypt [data]: RC4 with a fresh keystream, Base64, URL encode.
  String encrypt(String data) {
    final bytes = Rc4(key).apply(utf8.encode(data));
    final b64 = base64.encode(bytes);
    return Uri.encodeComponent(b64);
  }

  /// Decrypt a server response: strip quotes/escapes, URL decode until
  /// stable, Base64 decode, RC4 with a fresh keystream, decode as latin1.
  String decrypt(String data) {
    var s = data.replaceAll('"', '').replaceAll('\\/', '/');
    var old = '';
    while (s != old) {
      old = s;
      s = Uri.decodeComponent(s);
    }
    final bytes = Rc4(key).apply(base64.decode(s));
    return latin1.decode(bytes, allowInvalid: true);
  }
}

/// Response of the login call.
class AxiosLoginResponse {
  AxiosLoginResponse({
    required this.success,
    this.userSession,
    this.students = const <Map<String, dynamic>>[],
    this.errorCode,
    this.errorMessage,
    this.raw,
  });

  final bool success;
  final String? userSession;
  final List<Map<String, dynamic>> students;
  final int? errorCode;
  final String? errorMessage;
  final String? raw;
}

/// Thin client for the Axios Italia cloud registro elettronico API.
///
/// Protocol (verified live, 2026):
///  1. Login: `GET {endpoint}/Login2?json={rc4+b64+url encoded JSON}`
///     with `sCodiceFiscale` (school tax code), `sUserName`, `sPassword`,
///     `sAppName: ALU_APP`, `sVendorToken`.
///  2. Every other call: `GET {endpoint}/RetrieveDataInformation?json=...`
///     with `sCodiceFiscale`, `sSessionGuid` (from login),
///     `sCommandJSON` ({sApplication: FAM, sService, data}), `sVendorToken`.
///  3. Responses are RC4/Base64/URL-encoded JSON.
class AxiosClient {
  AxiosClient({Dio? dio, AxiosCrypto? crypto})
      : _dio = dio ?? Dio(),
        _crypto = crypto ?? AxiosCrypto();

  final Dio _dio;
  final AxiosCrypto _crypto;

  String? _codiceFiscale;
  String? _session;

  bool get isLoggedIn => _session != null;

  String? get session => _session;

  /// Builds the request URL for [service] (visible for tests: pins the
  /// single/double URL-encode contract).
  @visibleForTesting
  String urlFor(
    String service,
    Map<String, dynamic> payload, {
    int urlEncodeTimes = 1,
  }) {
    var encoded = _crypto.encrypt(jsonEncode(payload));
    for (var i = 1; i < urlEncodeTimes; i++) {
      encoded = Uri.encodeComponent(encoded);
    }
    return '${AxiosApiConfig.endpoint}/$service?json=$encoded';
  }

  Future<dynamic> _call(
    String service,
    Map<String, dynamic> payload, {
    int urlEncodeTimes = 1,
  }) async {
    final url = urlFor(service, payload, urlEncodeTimes: urlEncodeTimes);
    final response = await _dio.get<String>(
      url,
      options: Options(headers: AxiosApiConfig.baseHeaders),
    );
    final body = response.data ?? '';
    final decrypted = _crypto.decrypt(body);
    return jsonDecode(decrypted);
  }

  /// Search schools by string (CAP, city, name). No session needed.
  Future<List<Map<String, dynamic>>> searchSchools(String query) async {
    final res = await _call(
      'RetrieveAPPCustomerInformationByString',
      <String, dynamic>{
        'sSearch': query,
        'sVendorToken': AxiosApiConfig.vendorTokenAlu,
      },
    );
    final response = res['response'];
    if (response is List) {
      return response.cast<Map<String, dynamic>>();
    }
    return <Map<String, dynamic>>[];
  }

  /// Login with school tax code + user + password. Stores the session.
  Future<AxiosLoginResponse> login({
    required String codiceFiscale,
    required String username,
    required String password,
  }) async {
    final res = await _call(
      'Login2',
      <String, dynamic>{
        'sCodiceFiscale': codiceFiscale,
        'sUserName': username,
        'sPassword': password,
        'sAppName': AxiosApiConfig.appNameAlu,
        'sVendorToken': AxiosApiConfig.vendorTokenAlu,
      },
      // Login2 alone expects the payload double URL-encoded (verified live:
      // single encoding returns "Parametri non corretti").
      urlEncodeTimes: 2,
    );
    final response = res['response'];
    if (response is Map<String, dynamic>) {
      _codiceFiscale = codiceFiscale;
      _session = response['usersession'] as String?;
      return AxiosLoginResponse(
        success: _session != null,
        userSession: _session,
        students: (response['alunni'] as List?)?.cast<Map<String, dynamic>>() ??
            <Map<String, dynamic>>[],
        raw: jsonEncode(response),
      );
    }
    return AxiosLoginResponse(
      success: false,
      errorCode: res['errorcode'] as int?,
      errorMessage: res['errormessage'] as String?,
      raw: jsonEncode(res),
    );
  }

  /// Generic authenticated data call, e.g.
  /// `retrieveData(AxiosServiceName.grades, {'alunnoId': id})`.
  Future<dynamic> retrieveData(
    String service, [
    Map<String, dynamic> data = const <String, dynamic>{},
  ]) {
    final session = _session;
    final codiceFiscale = _codiceFiscale;
    if (session == null || codiceFiscale == null) {
      throw StateError('Not logged in: call login() first.');
    }
    return _call(
      'RetrieveDataInformation',
      <String, dynamic>{
        'sCodiceFiscale': codiceFiscale,
        'sSessionGuid': session,
        'sVendorToken': AxiosApiConfig.vendorTokenAlu,
        'sCommandJSON': <String, dynamic>{
          'sApplication': 'FAM',
          'sService': service,
          'data': data,
        },
      },
    );
  }

  /// Clear the stored session.
  void logout() {
    _session = null;
    _codiceFiscale = null;
  }
}
