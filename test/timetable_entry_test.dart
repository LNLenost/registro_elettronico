import 'package:flutter_test/flutter_test.dart';
import 'package:registro_elettronico/feature/timetable/domain/model/timetable_entry_domain_model.dart';

void main() {
  test('stores and renders a manual weekly timetable range', () {
    final entry = TimetableEntryDomainModel.manual(
      id: null,
      dayOfWeek: 0,
      subjectName: 'Italiano',
      startMinutes: 8 * 60 + 30,
      endMinutes: 10 * 60,
    );

    expect(entry.dayOfWeek, 0);
    expect(entry.subjectName, 'Italiano');
    expect(entry.startMinutes, 8 * 60 + 30);
    expect(entry.endMinutes, 10 * 60);
    expect(entry.hasValidTimeRange, isTrue);
  });

  test('rejects a manual weekly timetable range without an end after start', () {
    final entry = TimetableEntryDomainModel.manual(
      id: null,
      dayOfWeek: 5,
      subjectName: 'Fisica',
      startMinutes: 10 * 60,
      endMinutes: 10 * 60,
    );

    expect(entry.hasValidTimeRange, isFalse);
  });

  test('accepts an early-morning range (end before 08:00)', () {
    final entry = TimetableEntryDomainModel.manual(
      id: null,
      dayOfWeek: 0,
      subjectName: 'Italiano',
      startMinutes: 7 * 60 + 10, // 07:10
      endMinutes: 7 * 60 + 55, // 07:55
    );

    expect(entry.hasValidTimeRange, isTrue);
  });

  test('a manual entry maps to a non-null subject (NOT NULL column)', () {
    final local = TimetableEntryDomainModel.manual(
      id: null,
      dayOfWeek: 0,
      subjectName: 'Italiano',
      startMinutes: 8 * 60,
      endMinutes: 9 * 60,
    ).toLocalModel();

    // toColumns(true) omette le colonne nulle: se subject fosse null l'insert
    // fallirebbe con "Missing values for subject" e il salvataggio non riuscirebbe.
    expect(local.toColumns(true).containsKey('subject'), isTrue);
  });
}
