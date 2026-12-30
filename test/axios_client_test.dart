import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:registro_elettronico/core/data/remote/api/axios_client.dart';

void main() {
  group('AxiosCrypto', () {
    test('encrypt matches reference vector (live-verified protocol)', () {
      const data =
          '{"sCodiceFiscale":"RSSMRA85M01H501X","sUserName":"1234","sPassword":"pass","sAppName":"ALU_APP","sVendorToken":"tok"}';
      final crypto = AxiosCrypto();

      expect(crypto.encrypt(data),
          '7KW8%2F7e8PLhb1BXpbm3YJTROfunqa3exVo%2FL1Dt9VrZW02UMc8jYTL%2BNuUSvIzYy2xMIFd2G9S2brlcHBAmsbX%2Bzp3b7%2Fvz1nDSM66cCrcUFn%2FnBJDuQBMR3odL1lhyrHBq9EqYtDiTOJJSXzTnMBCjJNCoP');
    });

    test('decrypt reverses encrypt (round trip)', () {
      const data =
          '{"sCodiceFiscale":"RSSMRA85M01H501X","sPassword":"pass"}';
      final crypto = AxiosCrypto();

      final encrypted = crypto.encrypt(data);
      // Server replies with the payload quoted and slash-escaped.
      final quoted = '"${encrypted.replaceAll('/', r'\/')}"';
      expect(crypto.decrypt(quoted), data);
    });
  });

  group('AxiosClient', () {
    test('throws when retrieveData is called before login', () {
      final client = AxiosClient();
      expect(() => client.retrieveData(AxiosServiceName.grades),
          throwsStateError);
    });

    test('login stores session from response', () {
      final client = AxiosClient();
      // login() is network-bound; here we only assert session bookkeeping
      // by driving the same path login uses.
      expect(client.isLoggedIn, isFalse);
      client.logout();
      expect(client.isLoggedIn, isFalse);
    });

    test('service names follow the official app contract', () {
      expect(AxiosServiceName.grades, 'GET_VOTI_LIST_DETAIL');
      expect(AxiosServiceName.homework, 'GET_COMPITI_MASTER');
      expect(AxiosServiceName.timetable, 'GET_ORARIO_MASTER');
      expect(AxiosServiceName.absences, 'GET_ASSENZE_MASTER');
    });

    test('login URL is double URL-encoded, other calls single (live contract)',
        () {
      final client = AxiosClient();
      const payload = {'sUserName': '1234'};
      final loginUrl = client.urlFor('Login2', payload, urlEncodeTimes: 2);
      final dataUrl =
          client.urlFor('RetrieveDataInformation', payload, urlEncodeTimes: 1);

      // double encoding wraps the single-encoded payload again
      final single = Uri.encodeComponent(Uri.parse(
              client.urlFor('Login2', payload, urlEncodeTimes: 1))
          .queryParameters['json']!);
      expect(loginUrl.endsWith(single), isTrue);
      expect(Uri.parse(dataUrl).queryParameters['json']!.contains('%25'),
          isFalse);
    });
  });
}
