import 'package:dio/dio.dart';

/// Configuration for the classic Argo ScuolaNext REST API
/// (https://www.portaleargo.it/famiglia/api/rest/).
///
/// Contract from docs/ARGO_API.md — confirmed against public open-source
/// wrappers (veetaw, agazza, hearot, Fede-26): no credentials, no TLS bypass.
class ArgoConfig {
  static const baseUrl = 'https://www.portaleargo.it/famiglia/api/rest/';

  /// Public app key shipped with the official Argo apps since 2017.
  static const appKey = 'ax6542sdru3217t4eesd9';
  static const appVersion = '2.0.2';
  static const userAgent =
      'Mozilla/5.0 (Windows NT 10.0; WOW64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/57.0.2987.133 Safari/537.36';
}

/// Argo login session: auth token + scheda keys from `schede`.
class ArgoSession {
  final String token;
  final String codMin;
  final num prgAlunno;
  final num prgScuola;
  final num prgScheda;
  final String nome;
  final String cognome;

  const ArgoSession({
    required this.token,
    required this.codMin,
    required this.prgAlunno,
    required this.prgScuola,
    required this.prgScheda,
    this.nome = '',
    this.cognome = '',
  });

  Map<String, dynamic> toMap() => <String, dynamic>{
        'token': token,
        'codMin': codMin,
        'prgAlunno': prgAlunno,
        'prgScuola': prgScuola,
        'prgScheda': prgScheda,
        'nome': nome,
        'cognome': cognome,
      };

  static ArgoSession fromMap(Map<String, dynamic> map) => ArgoSession(
        token: map['token'] as String,
        codMin: map['codMin'] as String,
        prgAlunno: map['prgAlunno'] as num,
        prgScuola: map['prgScuola'] as num,
        prgScheda: (map['prgScheda'] as num?) ?? 1,
        nome: (map['nome'] as String?) ?? '',
        cognome: (map['cognome'] as String?) ?? '',
      );
}

/// Client for the header-based Argo ScuolaNext API.
class ArgoClient {
  final Dio dio;
  ArgoSession? _session;

  ArgoClient({Dio? dio}) : dio = dio ?? Dio();

  ArgoSession? get session => _session;

  bool get isLoggedIn => _session != null;

  void setSession(ArgoSession session) => _session = session;

  Map<String, String> _headers({
    String? codMin,
    String? userId,
    String? pwd,
  }) {
    final headers = <String, String>{
      'x-key-app': ArgoConfig.appKey,
      'x-version': ArgoConfig.appVersion,
      'user-agent': ArgoConfig.userAgent,
      'Accept': 'application/json',
    };
    final s = _session;
    if (s != null) {
      headers['x-cod-min'] = s.codMin;
      headers['x-auth-token'] = s.token;
      headers['x-prg-alunno'] = '${s.prgAlunno}';
      headers['x-prg-scuola'] = '${s.prgScuola}';
      headers['x-prg-scheda'] = '${s.prgScheda}';
    }
    if (codMin != null) headers['x-cod-min'] = codMin;
    if (userId != null) headers['x-user-id'] = userId;
    if (pwd != null) headers['x-pwd'] = pwd;
    return headers;
  }

  /// GET against the API with the standard cache-buster parameter.
  Future<dynamic> _get(String method) async {
    final res = await dio.get<dynamic>(
      '${ArgoConfig.baseUrl}$method',
      queryParameters: <String, dynamic>{
        '_dc': DateTime.now().millisecondsSinceEpoch,
      },
      options: Options(headers: _headers()),
    );
    return res.data;
  }

  /// Login + schede fetch. [codMin] is the school Argo code (e.g. SGxxxxx).
  Future<ArgoSession> login({
    required String codMin,
    required String username,
    required String password,
  }) async {
    _session = null;
    final loginRes = await dio.get<dynamic>(
      '${ArgoConfig.baseUrl}login',
      queryParameters: <String, dynamic>{
        '_dc': DateTime.now().millisecondsSinceEpoch,
      },
      options: Options(headers: _headers(codMin: codMin, userId: username, pwd: password)),
    );
    final loginData = loginRes.data;
    final token = loginData is Map ? loginData['token'] : null;
    if (token == null || token.toString().isEmpty) {
      throw StateError('Login Argo non riuscito: risposta senza token');
    }
    final schedeRes = await dio.get<dynamic>(
      '${ArgoConfig.baseUrl}schede',
      queryParameters: <String, dynamic>{
        '_dc': DateTime.now().millisecondsSinceEpoch,
      },
      options: Options(
        headers: _headers(codMin: codMin)
          ..['x-auth-token'] = token.toString(),
      ),
    );
    final schede = schedeRes.data;
    if (schede is! List || schede.isEmpty) {
      throw StateError('Nessuna scheda studente disponibile (codice scuola o credenziali errate?)');
    }
    final scheda = Map<String, dynamic>.from(schede.first as Map);
    final alunno = scheda['alunno'] is Map
        ? Map<String, dynamic>.from(scheda['alunno'] as Map)
        : const <String, dynamic>{};
    final session = ArgoSession(
      token: token.toString(),
      codMin: (scheda['codMin'] as String?) ?? codMin,
      prgAlunno: (scheda['prgAlunno'] as num?) ?? 0,
      prgScuola: (scheda['prgScuola'] as num?) ?? 0,
      prgScheda: (scheda['prgScheda'] as num?) ?? 1,
      nome: (alunno['nome'] as String?) ?? '',
      cognome: (alunno['cognome'] as String?) ?? '',
    );
    _session = session;
    return session;
  }

  /// GET a data service, returning its `dati` array (empty when missing).
  Future<List<dynamic>> fetch(String service) async {
    if (_session == null) {
      throw StateError('fetch() prima del login Argo');
    }
    final data = await _get(service);
    if (data is Map && data['dati'] is List) {
      return data['dati'] as List;
    }
    // ponytail: alcuni servizi rispondono direttamente con un array.
    if (data is List) return data;
    return const [];
  }
}
