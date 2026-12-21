import 'package:flutter_test/flutter_test.dart';
import 'package:ulvenik/data/media_store.dart';
import 'package:ulvenik/data/sport_store.dart';
import 'package:ulvenik/services/competition_reminders.dart';

void main() {
  group('competition reminders', () {
    final now = DateTime(2026, 12, 20, 12);
    Competition comp({String name = 'Trial', required DateTime at, String status = 'Upcoming'}) => Competition(
        id: 'c1',
        name: name,
        sportId: 's1',
        sportName: 'Agility',
        date: DateTime(2030, 1, 1),
        reminder: 'Custom|${at.toIso8601String()}',
        status: status);
    List<({int id, String? payload})> pendingFor(Competition c) => [
          for (final a in CompetitionReminders.plan([(dog: 'Rex', competition: c)], [],
                  c.reminderAt!.subtract(const Duration(hours: 1)))
              .add)
            (id: a.id, payload: a.payload)
        ];

    test('a due reminder Android has not delivered yet is left alone', () {
      final c = comp(at: now.subtract(const Duration(minutes: 1)));
      final p = CompetitionReminders.plan([(dog: 'Rex', competition: c)], pendingFor(c), now);
      expect(p.cancel, isEmpty);
      expect(p.add, isEmpty);
    });

    test('it is cancelled when the record no longer wants it', () {
      final at = now.subtract(const Duration(minutes: 1));
      final pending = pendingFor(comp(at: at));
      for (final changed in [comp(at: at, status: 'Cancelled'), comp(at: at, name: 'Renamed')]) {
        final p = CompetitionReminders.plan([(dog: 'Rex', competition: changed)], pending, now);
        expect(p.cancel, [pending.single.id]);
        expect(p.add, isEmpty);
      }
      expect(CompetitionReminders.plan([], pending, now).cancel, [pending.single.id]);
    });

    test('a moved reminder is replaced and other notifications are ignored', () {
      final old = pendingFor(comp(at: now.add(const Duration(hours: 1))));
      final p = CompetitionReminders.plan(
          [(dog: 'Rex', competition: comp(at: now.add(const Duration(hours: 2))))],
          [...old, (id: 9, payload: 'something-else')],
          now);
      expect(p.cancel, [old.single.id]);
      expect(p.add.single.at, now.add(const Duration(hours: 2)));
    });
  });

  test('random camera names become readable and real names are kept', () {
    final at = DateTime(2026, 12, 20, 9, 5, 7);
    expect(readableMediaName('3f2a9c1e-7b4d-4e2a-9f10-aa12bb34cc56.jpg', at), 'Photo 2026-12-20 09.05.07.jpg');
    expect(readableMediaName('scaled_3f2a9c1e-7b4d-4e2a-9f10-aa12bb34cc56.mp4', at), 'Video 2026-12-20 09.05.07.mp4');
    expect(readableMediaName('Agility final.jpg', at), 'Agility final.jpg');
  });
}
