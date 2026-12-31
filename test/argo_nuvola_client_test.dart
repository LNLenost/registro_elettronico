import 'package:flutter_test/flutter_test.dart';
import 'package:registro_elettronico/core/data/remote/api/argo_client.dart';
import 'package:registro_elettronico/core/data/remote/api/nuvola_client.dart';

void main() {
  group('ArgoClient', () {
    test('fetch before login throws', () {
      final client = ArgoClient();
      expect(() => client.fetch('votigiornalieri'), throwsStateError);
    });

    test('session map round-trips', () {
      const session = ArgoSession(
        token: 'tok',
        codMin: 'SG12345',
        prgAlunno: 42,
        prgScuola: 1,
        prgScheda: 1,
        nome: 'Mario',
        cognome: 'Rossi',
      );
      final restored = ArgoSession.fromMap(session.toMap());
      expect(restored.token, 'tok');
      expect(restored.codMin, 'SG12345');
      expect(restored.prgAlunno, 42);
      expect(restored.nome, 'Mario');
    });

    test('missing prgScheda defaults to 1', () {
      final restored = ArgoSession.fromMap(<String, dynamic>{
        'token': 'tok',
        'codMin': 'SG12345',
        'prgAlunno': 42,
        'prgScuola': 1,
      });
      expect(restored.prgScheda, 1);
    });
  });

  group('NuvolaEnvelope', () {
    test('unwraps valori', () {
      expect(
        NuvolaEnvelope.valori(<String, dynamic>{
          'valori': [1, 2],
          'opzioni': [],
        }),
        [1, 2],
      );
    });

    test('accepts a bare list and empty payload', () {
      expect(NuvolaEnvelope.valori([1]), [1]);
      expect(NuvolaEnvelope.valori(null), isEmpty);
      expect(NuvolaEnvelope.valori(<String, dynamic>{}), isEmpty);
    });
  });

  group('NuvolaSession', () {
    test('map round-trips', () {
      const session = NuvolaSession(
        token: 'jwt',
        refreshToken: 'rt',
        alunnoId: 'abc',
        nome: 'Mario',
      );
      final restored = NuvolaSession.fromMap(session.toMap());
      expect(restored.token, 'jwt');
      expect(restored.refreshToken, 'rt');
      expect(restored.alunnoId, 'abc');
    });

    test('client fetch before login throws', () {
      final client = NuvolaClient();
      expect(() => client.fetch('/alunno/x/voti'), throwsStateError);
    });
  });
}
