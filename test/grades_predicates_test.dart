import 'package:flutter_test/flutter_test.dart';
import 'package:registro_elettronico/feature/grades/data/repository/grades_repository_impl.dart';
import 'package:registro_elettronico/feature/grades/domain/model/grade_domain_model.dart';

GradeDomainModel grade({
  double? decimal,
  String? display,
  bool? cancelled,
  bool? locallyCancelled,
}) =>
    GradeDomainModel(
      decimalValue: decimal,
      displayValue: display,
      cancelled: cancelled,
      localllyCancelled: locallyCancelled,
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
