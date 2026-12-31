import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/data/remote/api/argo_client.dart';
import '../../../core/data/remote/api/mastercom_client.dart';
import '../../../core/data/remote/api/nuvola_client.dart';

/// Generic JSON-blob session store backed by secure storage, shared by the
/// "simple" registry providers (Argo ScuolaNext, Nuvola). Tokens only: no
/// credentials are ever stored.
class ProviderSessionStore {
  final String key;
  final FlutterSecureStorage storage;

  ProviderSessionStore(this.key, {FlutterSecureStorage? storage})
      : storage = storage ?? const FlutterSecureStorage();

  Future<Map<String, dynamic>?> read() async {
    final raw = await storage.read(key: key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> write(Map<String, dynamic> map) =>
      storage.write(key: key, value: jsonEncode(map));

  Future<void> clear() => storage.delete(key: key);
}

/// Display-ready dashboard entry.
class SimpleDashboardEntry {
  final String title;
  final String subtitle;
  final String trailing;

  const SimpleDashboardEntry({
    required this.title,
    this.subtitle = '',
    this.trailing = '',
  });
}

/// One titled section of the dashboard.
class SimpleDashboardSection {
  final String title;
  final List<SimpleDashboardEntry> entries;

  const SimpleDashboardSection(this.title, this.entries);
}

/// Data loaded for the generic dashboard page.
class SimpleDashboardData {
  final String student;
  final List<SimpleDashboardSection> sections;

  const SimpleDashboardData({this.student = '', required this.sections});
}

String _firstField(Map<String, dynamic> map, List<String> keys) {
  for (final key in keys) {
    final value = map[key];
    if (value != null && value.toString().isNotEmpty) {
      return value.toString();
    }
  }
  return '';
}

/// Argo dashboard loader: voti giornalieri, assenze, compiti.
Future<SimpleDashboardData> argoDashboardLoader(ArgoClient client) async {
  final session = client.session;
  final grades = (await client.fetch('votigiornalieri'))
      .whereType<Map>()
      .map((m) => Map<String, dynamic>.from(m))
      .toList();
  final absences = (await client.fetch('assenze'))
      .whereType<Map>()
      .map((m) => Map<String, dynamic>.from(m))
      .toList();
  final homework = (await client.fetch('compiti'))
      .whereType<Map>()
      .map((m) => Map<String, dynamic>.from(m))
      .toList();
  return SimpleDashboardData(
    student: '${session?.nome ?? ''} ${session?.cognome ?? ''}'.trim(),
    sections: [
      SimpleDashboardSection(
        'Voti',
        grades
            .map((v) => SimpleDashboardEntry(
                  title: _firstField(v, const ['desMateria']),
                  subtitle: [
                    _firstField(v, const ['docente']),
                    _firstField(v, const ['desProva', 'desCommento']),
                    _firstField(v, const ['datGiorno']),
                  ].where((s) => s.isNotEmpty).join(' — '),
                  trailing: _firstField(v, const ['codVoto', 'decValore']),
                ))
            .toList(),
      ),
      SimpleDashboardSection(
        'Assenze',
        absences
            .map((a) => SimpleDashboardEntry(
                  title: _firstField(a, const ['codEvento']),
                  subtitle: [
                    _firstField(a, const ['registrataDa']),
                    _firstField(a, const ['oraAssenza']),
                    _firstField(a, const ['datAssenza']),
                  ].where((s) => s.isNotEmpty).join(' — '),
                ))
            .toList(),
      ),
      SimpleDashboardSection(
        'Compiti',
        homework
            .map((h) => SimpleDashboardEntry(
                  title: _firstField(h, const ['desMateria']),
                  subtitle: [
                    _firstField(h, const ['desCompiti']),
                    _firstField(h, const ['datCompiti']),
                  ].where((s) => s.isNotEmpty).join(' — '),
                ))
            .toList(),
      ),
    ],
  );
}

/// Nuvola dashboard loader: voti (ultimi), assenze, note.
Future<SimpleDashboardData> nuvolaDashboardLoader(NuvolaClient client) async {
  final s = client.session;
  final alunnoId = s?.alunnoId;
  final grades = (await client.fetch('/alunno/$alunnoId/voti?limit=50'))
      .whereType<Map>()
      .map((m) => Map<String, dynamic>.from(m))
      .toList();
  final absences = (await client.fetch('/alunno/$alunnoId/assenze'))
      .whereType<Map>()
      .map((m) => Map<String, dynamic>.from(m))
      .toList();
  final notes = (await client.fetch('/alunno/$alunnoId/note'))
      .whereType<Map>()
      .map((m) => Map<String, dynamic>.from(m))
      .toList();
  return SimpleDashboardData(
    student: '${s?.nome ?? ''} ${s?.cognome ?? ''}'.trim(),
    sections: [
      SimpleDashboardSection(
        'Voti',
        grades
            .map((v) => SimpleDashboardEntry(
                  title: _firstField(v, const ['nomeMateria', 'materia']),
                  subtitle: [
                    _firstField(v, const ['docente']),
                    _firstField(v, const ['tipologia', 'descrizione']),
                    _firstField(v, const ['data']),
                  ].where((str) => str.isNotEmpty).join(' — '),
                  trailing: _firstField(v,
                      const ['valutazione', 'valutazioneMatematica']),
                ))
            .toList(),
      ),
      SimpleDashboardSection(
        'Assenze',
        absences
            .map((a) => SimpleDashboardEntry(
                  title: _firstField(a, const ['tipologia', 'evento', 'motivo']),
                  subtitle: _firstField(a, const ['data', 'dataOra']),
                ))
            .toList(),
      ),
      SimpleDashboardSection(
        'Note',
        notes
            .map((n) => SimpleDashboardEntry(
                  title: _firstField(n, const ['tipologia', 'motivo']),
                  subtitle: [
                    _firstField(n, const ['docente']),
                    _firstField(n, const ['descrizione', 'testo']),
                    _firstField(n, const ['data']),
                  ].where((str) => str.isNotEmpty).join(' — '),
                ))
            .toList(),
      ),
    ],
  );
}

/// Mastercom dashboard loader: voti e argomenti/compiti per materia.
Future<SimpleDashboardData> mastercomDashboardLoader(
    MastercomClient client) async {
  final session = client.session;
  final subjects = await client.fetchSubjects();
  final grades = <Map<String, dynamic>>[];
  final assignments = <Map<String, dynamic>>[];
  for (final raw in subjects) {
    final subject = Map<String, dynamic>.from(raw);
    final id = _firstField(subject, const ['id', 'idMateria']);
    if (id.isEmpty) continue;
    final materia = _firstField(subject, const ['nome']);
    for (final g in await client.fetchGrades(id)) {
      final grade = Map<String, dynamic>.from(g)..['materia'] = materia;
      grades.add(grade);
    }
    for (final a in await client.fetchAssignments(id)) {
      final assignment = Map<String, dynamic>.from(a)..['materia'] = materia;
      assignments.add(assignment);
    }
  }
  String date(Map<String, dynamic> m) =>
      _firstField(m, const ['data']).split(' ').first;
  return SimpleDashboardData(
    student: session?.fullName ?? '',
    sections: [
      SimpleDashboardSection(
        'Voti',
        grades
            .map((v) => SimpleDashboardEntry(
                  title: _firstField(v, const ['materia']),
                  subtitle: [
                    _firstField(v, const ['docente']),
                    _firstField(v, const ['note']),
                    date(v),
                  ].where((s) => s.isNotEmpty).join(' — '),
                  trailing: _firstField(v, const ['valore']),
                ))
            .toList(),
      ),
      SimpleDashboardSection(
        'Compiti',
        assignments
            .map((a) => SimpleDashboardEntry(
                  title: _firstField(a, const ['materia', 'modulo']),
                  subtitle: [
                    _firstField(a, const ['docente']),
                    _firstField(a, const ['descrizione', 'assegnazioni']),
                    date(a),
                  ].where((s) => s.isNotEmpty).join(' — '),
                ))
            .toList(),
      ),
    ],
  );
}

/// Generic post-login screen for the simple registry providers.
/// ponytail: niente persistenza di navigazione; al riavvio si riparte
/// dalla sessione salvata (quando prevista dal provider).
class SimpleRegisterDashboardPage extends StatefulWidget {
  final String title;
  final Future<SimpleDashboardData> Function() load;

  const SimpleRegisterDashboardPage({
    Key? key,
    required this.title,
    required this.load,
  }) : super(key: key);

  @override
  State<SimpleRegisterDashboardPage> createState() =>
      _SimpleRegisterDashboardPageState();
}

class _SimpleRegisterDashboardPageState
    extends State<SimpleRegisterDashboardPage> {
  SimpleDashboardData? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final data = await widget.load();
      if (!mounted) return;
      setState(() {
        _data = data;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _refresh,
          ),
        ],
      ),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final data = _data;
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(_error!, textAlign: TextAlign.center),
            ),
            ElevatedButton(onPressed: _refresh, child: const Text('Riprova')),
          ],
        ),
      );
    }
    if (data == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final children = <Widget>[];
    if (data.student.isNotEmpty) {
      children.add(Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Text(data.student, style: Theme.of(context).textTheme.caption),
      ));
    }
    for (final section in data.sections) {
      if (section.entries.isEmpty) continue;
      children.add(Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(section.title,
            style: Theme.of(context).textTheme.headline6),
      ));
      children.addAll(section.entries.map((e) => ListTile(
            title: Text(e.title),
            subtitle: e.subtitle.isEmpty
                ? null
                : Text(e.subtitle, maxLines: 2, overflow: TextOverflow.ellipsis),
            trailing: e.trailing.isEmpty
                ? null
                : Text(e.trailing,
                    style: Theme.of(context).textTheme.headline6),
          )));
    }
    if (children.isEmpty) {
      return const Center(child: Text('Nessun dato in dashboard'));
    }
    return ListView(children: children);
  }
}
