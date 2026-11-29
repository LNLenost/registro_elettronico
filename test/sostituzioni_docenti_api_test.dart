import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:registro_elettronico/feature/substitutions/data/sostituzioni_docenti_api.dart';

/// Adapter che risponde con le pagine reali del portale e registra le richieste.
class _FakePortal implements HttpClientAdapter {
  _FakePortal({required this.loginBody, required this.pageBody});

  final String loginBody;
  final String pageBody;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (options.path.contains('controllaCodice.php')) {
      return ResponseBody.fromString(
        loginBody,
        200,
        headers: {
          Headers.contentTypeHeader: ['text/html'],
          'set-cookie': ['PHPSESSID=abc123; path=/; SameSite=Lax'],
        },
      );
    }
    return ResponseBody.fromString(pageBody, 200, headers: {
      Headers.contentTypeHeader: ['text/html'],
    });
  }

  @override
  void close({bool force = false}) {}
}

const _successPage = '''
  <table><tbody><tr>
    <td>1<br>(8.00-8.50)</td><td>2A (A1)</td><td>Docente assente</td>
    <td>Docente sostituto</td><td>-</td><td>NO</td><td>Nota</td><td></td>
  </tr></tbody></table>
''';

// Corpi copiati dalla risposta reale del portale (2026-11-29).
const _needsCredentials = '''
  <h2 class="text-warning-emphasis mb-3">Accesso non consentito</h2>
  <p class="fs-5 mb-4">Inserire username e password.</p>
''';
const _badSchoolCode = '''
  <h2 class="text-warning-emphasis mb-3">Accesso non consentito</h2>
  <p class="fs-5 mb-4">Codice scuola errato o non abilitato.</p>
''';

// Tabella reale della sala docenti (29/11/2026: nessuna sostituzione in tabella).
// L'intestazione vera ha 8 colonne: l'ottava ("Firma") non ci interessa.
const _realEmptyPage = '''
  <table class="table table-striped table-bordered">
    <thead class="table-header"><tr>
      <th>Ora</th><th>Classe</th><th>Doc. Assente</th><th>Sost. 1</th>
      <th>Sost. 2</th><th>Pagam.</th><th>Note</th><th>Firma</th>
    </tr></thead>
    <tbody>
    </tbody>
  </table>
''';
const _realRowWithSignature = '''
  <table><tbody><tr>
    <td>3<br>(10.00-10.50)</td><td>4B</td><td>Assente</td><td>Sostituto</td>
    <td>-</td><td>SI</td><td>-</td><td>firmato</td>
  </tr></tbody></table>
''';

void main() {
  test('parses teacher-room substitution rows', () {
    expect(parseSubstitutionRows(_successPage), [
      {
        'Ora': '1 (8.00-8.50)',
        'Classe': '2A (A1)',
        'Doc. Assente': 'Docente assente',
        'Sost. 1': 'Docente sostituto',
        'Sost. 2': '-',
        'Pagam.': 'NO',
        'Note': 'Nota',
      },
    ]);
  });

  test('surfaces the portal rejection message', () {
    expect(loginDeniedMessage(_needsCredentials), 'Inserire username e password.');
    expect(loginDeniedMessage(_badSchoolCode), 'Codice scuola errato o non abilitato.');
    expect(loginDeniedMessage(_successPage), isNull);
  });

  test('handles the real empty table and the eighth column', () {
    expect(parseSubstitutionRows(_realEmptyPage), isEmpty);
    expect(parseSubstitutionRows(_realRowWithSignature).single['Classe'], '4B');
  });

  test('posts school code, user and password, then reads the table', () async {
    final portal = _FakePortal(
      loginBody: '<html><body>ok</body></html>',
      pageBody: _successPage,
    );
    final api = SostituzioniDocentiApi(dio: Dio()..httpClientAdapter = portal);

    final rows = await api.fetchToday('AB123');

    final login = portal.requests.first;
    expect(login.path, contains('controllaCodice.php'));
    final body = Uri.splitQueryString(login.data as String);
    expect(body['pass'], 'AB123');
    expect(body['user'], defaultRoomUser);
    expect(body['pwd'], defaultRoomPassword);
    // "Accesso automatico" resta spento: niente password nei cookie del portale.
    expect(body.containsKey('conCookie'), isFalse);

    final page = portal.requests.last;
    expect(page.path, contains('sostituzioni.php'));
    expect(page.headers['Cookie'], contains('PHPSESSID=abc123'));
    expect(rows.single['Classe'], '2A (A1)');
  });

  test('throws instead of showing an empty list when the login is refused', () async {
    final portal = _FakePortal(
      loginBody: _badSchoolCode,
      pageBody: _successPage,
    );
    final api = SostituzioniDocentiApi(dio: Dio()..httpClientAdapter = portal);

    expect(
      () => api.fetchToday('AB123'),
      throwsA(isA<SubstitutionsLoginException>().having(
        (error) => error.message,
        'message',
        'Codice scuola errato o non abilitato.',
      )),
    );
  });

  test('custom credentials override the school defaults', () async {
    final portal = _FakePortal(
      loginBody: '<html><body>ok</body></html>',
      pageBody: _successPage,
    );
    final api = SostituzioniDocentiApi(dio: Dio()..httpClientAdapter = portal);

    await api.fetchToday('AB123', user: 'altro', password: 'segreta');

    final body = Uri.splitQueryString(portal.requests.first.data as String);
    expect(body['user'], 'altro');
    expect(body['pwd'], 'segreta');
  });
}
