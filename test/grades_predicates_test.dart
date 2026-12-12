import 'package:flutter_test/flutter_test.dart';
import 'package:registro_elettronico/feature/grades/data/repository/grades_repository_impl.dart';
import 'package:registro_elettronico/feature/grades/domain/model/grade_domain_model.dart';

GradeDomainModel grade({
  double? decimal,
  String? display,
  bool? cancelled,
  bool? locallyCancelled,
  int? periodPos,
}) =>
    GradeDomainModel(
      decimalValue: decimal,
      displayValue: display,
      cancelled: cancelled,
      localllyCancelled: locallyCancelled,
      periodPos: periodPos,
    );

void main() {
  // ClasseViva manda decimalValue: null per i voti non numerici ("5½", "(8)"):
  // GradeRemoteModel li mappa a -1.0 e il filtro li nascondeva.
  group('isValidGrade', () {
    test('voto solo testuale resta visibile', () {
      expect(
        GradesRepositoryImpl.isValidGrade(grade(decimal: -1, display: '5½')),
        isTrue,
      );
    });

    test('voto numerico visibile', () {
      expect(
        GradesRepositoryImpl.isValidGrade(grade(decimal: 7, display: '7')),
        isTrue,
      );
    });

    test('voto cancellato nascosto anche se testuale', () {
      expect(
        GradesRepositoryImpl.isValidGrade(
            grade(decimal: -1, display: '5½', cancelled: true)),
        isFalse,
      );
      expect(
        GradesRepositoryImpl.isValidGrade(
            grade(decimal: -1, display: '5½', locallyCancelled: true)),
        isFalse,
      );
    });

    test('senza valore e senza testo nascosto', () {
      expect(
        GradesRepositoryImpl.isValidGrade(grade(decimal: -1, display: '   ')),
        isFalse,
      );
    });
  });

  // Un periodPos assente da /periods lasciava i voti fuori da ogni sezione:
  // la pagina risultava vuota pur avendo i voti scaricati.
  group('normalizePeriodPositions', () {
    test('periodPos sconosciuto finisce nell ultimo periodo noto', () {
      final grades = [
        grade(decimal: 8, display: '8', periodPos: 2),
        grade(decimal: 7, display: '7', periodPos: 1),
      ];
      GradesRepositoryImpl.normalizePeriodPositions(grades, [1, 3]);
      expect(grades[0].periodPos, 3);
      expect(grades[1].periodPos, 1);
    });

    test('senza periodi noti non tocca niente', () {
      final grades = [grade(decimal: 8, display: '8', periodPos: 2)];
      GradesRepositoryImpl.normalizePeriodPositions(grades, [-1]);
      expect(grades[0].periodPos, 2);
    });

    test('periodPos null resta null', () {
      final grades = [grade(decimal: 8, display: '8')];
      GradesRepositoryImpl.normalizePeriodPositions(grades, [1]);
      expect(grades[0].periodPos, isNull);
    });
  });

  // I voti con solo displayValue hanno decimalValue -1.0: se entrano in medie o
  // grafici abbassano tutto (segnalato: medie 4.67 e 4.5 inesistenti).
  group('hasNumericValue', () {
    test('vero solo per un valore numerico', () {
      expect(GradesRepositoryImpl.hasNumericValue(grade(decimal: 7, display: '7')), isTrue);
      expect(GradesRepositoryImpl.hasNumericValue(grade(decimal: -1, display: '5½')), isFalse);
      expect(GradesRepositoryImpl.hasNumericValue(grade(display: '(8)')), isFalse);
    });
  });

  group('describeGrades', () {
    test('conta scaricati, validi e posizioni', () {
      final line = GradesRepositoryImpl.describeGrades([
        grade(decimal: 8, display: '8', periodPos: 1),
        grade(decimal: -1, display: '5½', periodPos: 1),
        grade(decimal: 7, display: '7', periodPos: 7),
      ], [1, 3, null]);
      expect(line, contains('scaricati=3'));
      expect(line, contains('validi=3'));
      expect(line, contains('periodPos_nei_voti=[1, 7]'));
      expect(line, contains('periodi=[1, 3]'));
    });
  });

  group('averageForPeriod', () {
    test('ignora i voti senza valore numerico', () {
      final average = GradesRepositoryImpl.averageForPeriod([
        grade(decimal: 6, display: '6'),
        grade(decimal: 8, display: '8'),
        grade(decimal: -1, display: '5½'),
      ]);
      expect(average, 7.0);
    });

    test('ignora i voti cancellati', () {
      final average = GradesRepositoryImpl.averageForPeriod([
        grade(decimal: 6, display: '6'),
        grade(decimal: 10, display: '10', cancelled: true),
      ]);
      expect(average, 6.0);
    });

    test('periodo senza voti numerici vale 0, non NaN', () {
      expect(
        GradesRepositoryImpl.averageForPeriod([grade(decimal: -1, display: '5½')]),
        0,
      );
    });
  });
}
