import 'package:dio/dio.dart';
import 'package:html/parser.dart' as html;

const _headers = <String>[
  'Ora',
  'Classe',
  'Doc. Assente',
  'Sost. 1',
  'Sost. 2',
  'Pagam.',
  'Note',
];

/// Credenziali di default della sala docenti: quasi tutte le scuole usano
/// queste (sono pubbliche, non segreti d'istituto). Restano sovrascrivibili
/// perché qualche istituto le cambia.
const defaultRoomUser = 'saladoc';
const defaultRoomPassword = 'nopwd123';

const _deniedMarker = 'Accesso non consentito';

/// Login rifiutato dal portale: il messaggio è quello mostrato dal server, così
/// l'utente capisce se il problema è la password o il codice scuola.
class SubstitutionsLoginException implements Exception {
  final String message;

  const SubstitutionsLoginException(this.message);

  @override
  String toString() => message;
}

/// Read-only client for the public Sostituzioni Docenti teacher room.
class SostituzioniDocentiApi {
  static const _base = 'https://www.sostituzionidocenti.net/fe/';
  final Dio dio;

  SostituzioniDocentiApi({Dio? dio}) : dio = dio ?? Dio();

  Future<List<Map<String, String>>> fetchToday(
    String schoolCode, {
    String user = defaultRoomUser,
    String password = defaultRoomPassword,
  }) async {
    final code = schoolCode.trim();
    if (code.isEmpty) throw ArgumentError('schoolCode cannot be empty');

    // Il modulo della sala docenti chiede tre campi: codice scuola ("pass"),
    // utente ("user") e password ("pwd"). "conCookie" (Accesso automatico) non
    // serve: con la sola sessione PHPSESSID la GET successiva funziona già, e
    // senza quella casella il portale non ci salva la password nei suoi cookie.
    final login = await dio.post<String>(
      '$_base' 'controllaCodice.php',
      data: 'pass=${Uri.encodeQueryComponent(code)}'
          '&user=${Uri.encodeQueryComponent(user)}'
          '&pwd=${Uri.encodeQueryComponent(password)}',
      options: Options(
        contentType: Headers.formUrlEncodedContentType,
        followRedirects: false,
        // Il portale risponde 200 anche quando rifiuta: il verdetto è nel corpo.
        validateStatus: (status) => status != null && status < 500,
      ),
    );
    final loginPage = login.data ?? '';
    final denied = loginDeniedMessage(loginPage);
    if (denied != null) throw SubstitutionsLoginException(denied);

    final cookies = loginCookies(login.headers.map);
    if (cookies.isEmpty) {
      throw StateError('Login accepted but no session cookie was returned');
    }

    final page = await dio.get<String>(
      '$_base' 'sostituzioni.php?offset=0',
      options: Options(
        headers: {'Cookie': cookies},
        validateStatus: (status) => status != null && status < 500,
      ),
    );
    final body = page.data ?? '';
    final pageDenied = loginDeniedMessage(body);
    if (pageDenied != null) throw SubstitutionsLoginException(pageDenied);
    return parseSubstitutionRows(body);
  }
}

/// Messaggio di rifiuto contenuto nelle pagine "Accesso non consentito",
/// oppure null quando la pagina non segnala un rifiuto.
String? loginDeniedMessage(String page) {
  if (!page.contains(_deniedMarker)) return null;
  final document = html.parse(page);
  for (final paragraph in document.querySelectorAll('p')) {
    final text = _text(paragraph);
    if (text.isNotEmpty) return text;
  }
  return _deniedMarker;
}

String loginCookies(Map<String, dynamic> headers) {
  final raw = headers['set-cookie'];
  final values = raw is List ? raw : (raw == null ? const <dynamic>[] : [raw]);
  return values
      .map((value) => value.toString().split(';').first)
      .where((value) => value.isNotEmpty)
      .join('; ');
}

List<Map<String, String>> parseSubstitutionRows(String page) {
  return html
      .parse(page)
      .querySelectorAll('table tbody tr')
      .map((row) => row.querySelectorAll('td').map(_text).toList())
      .where((cells) => cells.length >= _headers.length)
      .map((cells) {
        final record = <String, String>{};
        for (var index = 0; index < _headers.length; index++) {
          final value = cells[index];
          if (value.isNotEmpty) record[_headers[index]] = value;
        }
        return record;
      })
      .where((record) => record.isNotEmpty)
      .toList();
}

String _text(dynamic element) {
  final text = html.parseFragment(
    element.innerHtml.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), ' '),
  ).text ?? '';
  return text.replaceAll(RegExp(r'\s+'), ' ').trim();
}
