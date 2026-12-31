import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../data/datasource/didup_remote_datasource.dart';
import '../data/datasource/didup_session_store.dart';

/// OAuth2/PKCE login for didUP: opens the Argo authorize page in a WebView and
/// intercepts the custom-scheme redirect to exchange the code. No credentials
/// are typed into the app and tokens never pass through the UI.
class DidUpLoginWebView extends StatefulWidget {
  const DidUpLoginWebView({Key? key}) : super(key: key);

  @override
  State<DidUpLoginWebView> createState() => _DidUpLoginWebViewState();
}

class _DidUpLoginWebViewState extends State<DidUpLoginWebView> {
  final DidUpRemoteDatasource _ds = DidUpRemoteDatasource();
  DidUpPkceRequest? _pkce;
  bool _handlingCallback = false;

  @override
  void initState() {
    super.initState();
    _pkce = _ds.createPkceRequest();
  }

  Future<NavigationDecision> _onNavigation(NavigationRequest request) async {
    final url = request.url;
    if (!url.startsWith(DidUpConfig.redirectUri)) {
      return NavigationDecision.navigate;
    }
    if (_handlingCallback) return NavigationDecision.prevent;
    _handlingCallback = true;
    await _completeLogin(Uri.parse(url));
    return NavigationDecision.prevent;
  }

  Future<void> _completeLogin(Uri callback) async {
    try {
      final code = callback.queryParameters['code'];
      if (code == null || _pkce == null) {
        throw StateError('Callback didUP senza codice di autorizzazione');
      }
      final session = await _ds.exchangeCode(
        code: code,
        codeVerifier: _pkce!.verifier,
      );
      final profile = await _ds.applicationLogin();
      await DidUpSessionStore(const FlutterSecureStorage()).write(profile);
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => DidUpDashboardPage(session: profile),
      ));
    } catch (e) {
      _handlingCallback = false;
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('didUP'),
          content: Text('Login non riuscito: ${e.toString()}'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pkce = _pkce;
    return Scaffold(
      appBar: AppBar(title: const Text('Accesso didUP')),
      body: pkce == null
          ? const Center(child: CircularProgressIndicator())
          : WebView(
              initialUrl: _ds
                  .authorizationUri(
                    state: pkce.state,
                    nonce: pkce.nonce,
                    codeChallenge: pkce.challenge,
                  )
                  .toString(),
              javascriptMode: JavascriptMode.unrestricted,
              navigationDelegate: _onNavigation,
            ),
    );
  }
}

/// Post-login didUP screen backed by the aggregated dashboard endpoint.
/// ponytail: sessione non persistita tra riavvii, si rifà il login OAuth.
class DidUpDashboardPage extends StatefulWidget {
  final DidUpSession session;

  const DidUpDashboardPage({Key? key, required this.session})
      : super(key: key);

  @override
  State<DidUpDashboardPage> createState() => _DidUpDashboardPageState();
}

class _DidUpDashboardPageState extends State<DidUpDashboardPage> {
  late DidUpRemoteDatasource _ds;
  DidUpDashboard? _dashboard;
  String? _error;

  @override
  void initState() {
    super.initState();
    _ds = DidUpRemoteDatasource()..setSession(widget.session);
    _load();
  }

  Future<void> _load() async {
    try {
      if (_ds.session?.isExpired ?? false) {
        _ds.setSession(await _ds.refresh());
      }
      final dashboard = await _ds.dashboard();
      if (!mounted) return;
      setState(() => _dashboard = dashboard);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = _dashboard;
    return Scaffold(
      appBar: AppBar(title: const Text('didUP')),
      body: _error != null
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  ElevatedButton(onPressed: _load, child: const Text('Riprova')),
                ],
              ),
            )
          : dashboard == null
              ? const Center(child: CircularProgressIndicator())
              : _DashboardList(dashboard: dashboard),
    );
  }
}

class _DashboardList extends StatelessWidget {
  final DidUpDashboard dashboard;

  const _DashboardList({required this.dashboard});

  static String _field(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      final value = map[key];
      if (value != null && value.toString().isNotEmpty) {
        return value.toString();
      }
    }
    return '';
  }

  List<Widget> _section(BuildContext context, String title, List<Widget> tiles) {
    if (tiles.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(title,
            style: Theme.of(context).textTheme.headline6),
      ),
      ...tiles,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final grades = dashboard.grades
        .map((voto) => ListTile(
              title: Text(_field(voto, const ['desMateria'])),
              subtitle: Text([
                _field(voto, const ['docente']),
                _field(voto, const ['descrizioneVoto', 'desCommento']),
                _field(voto, const ['datGiorno']),
              ].where((s) => s.isNotEmpty).join(' — ')),
              trailing: Text(_field(voto, const ['valore', 'codVotoPratico']),
                  style: Theme.of(context).textTheme.headline6),
            ))
        .toList();
    final absences = dashboard.absences
        .map((a) => ListTile(
              title: Text(_field(a, const ['desTipoVoto', 'desEvento', 'codEvento'])),
              subtitle: Text(_field(a, const ['datGiorno', 'datAssenza'])),
            ))
        .toList();
    final notices = dashboard.notices
        .map((n) => ListTile(
              title: Text(_field(n, const ['desTitolo', 'titolo', 'desOggetto'])),
              subtitle: Text(_field(n, const ['datGiorno', 'datScadenza'])),
            ))
        .toList();

    return ListView(
      children: [
        ..._section(context, 'Voti', grades),
        ..._section(context, 'Assenze', absences),
        ..._section(context, 'Bacheca', notices),
        if (grades.isEmpty && absences.isEmpty && notices.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: Text('Nessun dato in dashboard')),
          ),
      ],
    );
  }
}
