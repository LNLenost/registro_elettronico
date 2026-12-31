import 'package:dio/dio.dart';

/// Configuration for the Mastercom registro elettronico student API.
///
/// Contract from docs/MASTERCOM_API.md — built from the public open-source
/// client Stypox/quadermas (GPLv3): no credentials, no TLS bypass.
class MastercomConfig {
  static String baseUrl(String apiUrl) =>
      'https://$apiUrl.registroelettronico.com/mastercom';
  static const cookieName = 'PHPSESSID';
}

/// Mastercom login session: PHPSESSID cookie + resolved full name.
class MastercomSession {
  final String apiUrl;
  final String phpsessid;
  final String fullName;

  const MastercomSession({
    required this.apiUrl,
    required this.phpsessid,
    this.fullName = '',
  });

  Map<String, dynamic> toMap() => <String, dynamic>{
        'apiUrl': apiUrl,
        'phpsessid': phpsessid,
        'fullName': fullName,
      };

  static MastercomSession fromMap(Map<String, dynamic> map) =>
      MastercomSession(
        apiUrl: map['apiUrl'] as String,
        phpsessid: map['phpsessid'] as String,
        fullName: (map['fullName'] as String?) ?? '',
      );
}

/// Client for the Mastercom "quaderno elettronico" API (cookie session).
class MastercomClient {
  final Dio dio;
  MastercomSession? _session;

  MastercomClient({Dio? dio}) : dio = dio ?? Dio();

  MastercomSession? get session => _session;

  bool get isLoggedIn => _session != null;

  void setSession(MastercomSession session) => _session = session;

  /// Login: `register_manager.php?user=&password=` returns `{"auth": bool,
  /// "result": {"full_name": ...}}` and sets the PHPSESSID cookie.
  Future<MastercomSession> login({
    required String apiUrl,
    required String username,
    required String password,
  }) async {
    _session = null;
    final res = await dio.get<Map<String, dynamic>>(
      '${MastercomConfig.baseUrl(apiUrl)}/register_manager.php',
      queryParameters: <String, String>{'user': username, 'password': password},
      options: Options(headers: <String, String>{
        'Accept': 'application/json',
      }),
    );
    final data = res.data ?? const <String, dynamic>{};
    if (data['auth'] != true) {
      throw StateError('Login Mastercom non riuscito: credenziali o URL scuola');
    }
    // ponytail: PHPSESSID dal header Set-Cookie grezzo; Dio non espone cookies
    // senza cookie jar, e il formato è fisso "PHPSESSID=..., path=...".
    final setCookie = res.headers.value('set-cookie') ?? '';
    final match = RegExp(r'PHPSESSID=([^;]+)').firstMatch(setCookie);
    final sid = match?.group(1);
    if (sid == null || sid.isEmpty) {
      throw StateError('Login Mastercom: PHPSESSID assente nella risposta');
    }
    final result = Map<String, dynamic>.from(
        (data['result'] as Map?) ?? const <String, dynamic>{});
    final session = MastercomSession(
      apiUrl: apiUrl,
      phpsessid: sid,
      fullName: (result['full_name'] as String?) ?? '',
    );
    _session = session;
    return session;
  }

  /// Authenticated GET returning the `result` payload (array or object).
  Future<dynamic> _get(String action, [Map<String, String>? query]) async {
    final s = _session;
    if (s == null) throw StateError('Chiamata Mastercom prima del login');
    final res = await dio.get<dynamic>(
      '${MastercomConfig.baseUrl(s.apiUrl)}/register_manager.php',
      queryParameters: <String, String>{'action': action, ...?query},
      options: Options(headers: <String, String>{
        'Cookie': '${MastercomConfig.cookieName}=${s.phpsessid}',
        'Accept': 'application/json',
      }),
    );
    final data = res.data;
    if (data is Map) {
      if (data['result'] == null) return const [];
      return data['result'];
    }
    // ponytail: alcuni endpoint rispondono direttamente con un array.
    return data is List ? data : const [];
  }

  Future<List<dynamic>> fetchSubjects() async =>
      (await _get('get_subjects')).whereType<Map>().toList();

  Future<List<dynamic>> fetchGrades(String subjectId) async =>
      (await _get('get_grades_subject',
              <String, String>{'id_materia': subjectId}))
          .whereType<Map>()
          .toList();

  Future<List<dynamic>> fetchAssignments(String subjectId) async =>
      (await _get('get_assignments_subject',
              <String, String>{'id_materia': subjectId}))
          .whereType<Map>()
          .toList();
}
