import 'package:dio/dio.dart';

/// Configuration for the Nuvola (Madisoft) student API.
///
/// Contract from docs/NUVOLA_API.md — built from public open-source wrappers
/// (Gianlu1107, magior, Mitaka-Bot, dddevid): no credentials, no TLS bypass.
class NuvolaConfig {
  static const baseUrl = 'https://nuvola.madisoft.it/api-studente/v1';
  static const userAgent = 'okhttp/4.9.2';
}

/// Nuvola native login session (flusso A, `POST /login`).
class NuvolaSession {
  final String token;
  final String? refreshToken;
  final String? alunnoId;
  final String nome;
  final String cognome;

  const NuvolaSession({
    required this.token,
    this.refreshToken,
    this.alunnoId,
    this.nome = '',
    this.cognome = '',
  });

  Map<String, dynamic> toMap() => <String, dynamic>{
        'token': token,
        'refreshToken': refreshToken,
        'alunnoId': alunnoId,
        'nome': nome,
        'cognome': cognome,
      };

  static NuvolaSession fromMap(Map<String, dynamic> map) => NuvolaSession(
        token: map['token'] as String,
        refreshToken: map['refreshToken'] as String?,
        alunnoId: map['alunnoId'] as String?,
        nome: (map['nome'] as String?) ?? '',
        cognome: (map['cognome'] as String?) ?? '',
      );
}

/// Envelope parser for Nuvola responses (`valori` is the main payload).
class NuvolaEnvelope {
  static List<dynamic> valori(dynamic data) {
    if (data is Map && data['valori'] is List) return data['valori'] as List;
    // ponytail: alcuni endpoint rispondono direttamente con un array.
    if (data is List) return data;
    return const [];
  }
}

/// Client for the Nuvola student API (Bearer JWT, plain JSON).
class NuvolaClient {
  final Dio dio;
  NuvolaSession? _session;

  NuvolaClient({Dio? dio}) : dio = dio ?? Dio();

  NuvolaSession? get session => _session;

  bool get isLoggedIn => _session != null;

  void setSession(NuvolaSession session) => _session = session;

  /// Native login, then resolves the student id from `/alunni`.
  Future<NuvolaSession> login({
    required String username,
    required String password,
  }) async {
    _session = null;
    final res = await dio.post<Map<String, dynamic>>(
      '${NuvolaConfig.baseUrl}/login',
      data: <String, dynamic>{'username': username, 'password': password},
      options: Options(headers: <String, String>{
        'Accept': 'application/json',
        'User-Agent': NuvolaConfig.userAgent,
      }),
    );
    final data = res.data ?? const <String, dynamic>{};
    final token = data['token'];
    if (token == null || token.toString().isEmpty) {
      throw StateError('Login Nuvola non riuscito: risposta senza token');
    }
    var session = NuvolaSession(
      token: token.toString(),
      refreshToken: data['refreshToken']?.toString(),
      nome: (data['nome'] as String?) ?? '',
      cognome: (data['cognome'] as String?) ?? '',
    );
    _session = session;
    // alunnoId: prima scheda in /alunni (campo id non documentato nei wrapper
    // pubblici — si prova con le chiavi più plausibili).
    try {
      final alunni = await _get('/alunni');
      final first = alunni.isNotEmpty ? alunni.first : null;
      if (first is Map) {
        final map = Map<String, dynamic>.from(first);
        final id = map['idAlunno'] ?? map['id'] ?? map['idAnagrafica'];
        if (id != null) {
          session = NuvolaSession(
            token: session.token,
            refreshToken: session.refreshToken,
            alunnoId: id.toString(),
            nome: session.nome,
            cognome: session.cognome,
          );
          _session = session;
        }
      }
    } catch (_) {
      // ponytail: senza id si usa il login id; il dashboard con contesto
      // vuoto verrà gestito dal 4xx mostrando l'errore.
      if (session.alunnoId == null) {
        session = NuvolaSession(
          token: session.token,
          refreshToken: session.refreshToken,
          alunnoId: data['id']?.toString() ?? data['idAnagrafica']?.toString(),
          nome: session.nome,
          cognome: session.cognome,
        );
        _session = session;
      }
    }
    return session;
  }

  Future<List<dynamic>> _get(String path) async {
    final s = _session;
    if (s == null) throw StateError('Chiamata Nuvola prima del login');
    final res = await dio.get<dynamic>(
      '${NuvolaConfig.baseUrl}$path',
      options: Options(headers: <String, String>{
        'Authorization': 'Bearer ${s.token}',
        'Accept': 'application/json',
        'User-Agent': NuvolaConfig.userAgent,
      }),
    );
    return NuvolaEnvelope.valori(res.data);
  }

  List<String> _context() {
    final id = _session?.alunnoId;
    return id == null ? const [] : <String>['contextAlunno=$id'];
  }

  Future<List<dynamic>> fetch(String path) async {
    final sep = path.contains('?') ? '&' : '?';
    final ctx = _context();
    return _get('$path${ctx.isEmpty ? '' : '$sep${ctx.join('&')}'}');
  }
}
