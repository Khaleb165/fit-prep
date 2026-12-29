import 'package:fit_prep/core/services/reminder_schedule.dart';
import 'package:fit_prep/model/reminder_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(tz_data.initializeTimeZones);

  test('uses workout day and excludes manually skipped dates', () {
    final results = upcomingReminderOccurrences(
      settings: const ReminderSettings(
        hour: 0,
        minute: 30,
        workoutDays: [1, 3],
        skipDates: ['2026-12-28'],
      ),
      location: tz.getLocation('Africa/Accra'),
      now: DateTime.utc(2026, 12, 27, 10),
      daysAhead: 4,
    );
    expect(results.map((e) => e.workoutDate), ['2026-12-30']);
    expect(results.single.reminderAt,
        tz.TZDateTime(tz.getLocation('Africa/Accra'), 2026, 12, 29, 23, 30));
  });

  test('empty weekdays pause all reminders', () {
    expect(
        upcomingReminderOccurrences(
          settings: const ReminderSettings(workoutDays: []),
          location: tz.UTC,
          now: DateTime.utc(2026, 12, 27),
        ),
        isEmpty);
  });

  test('retains local wall time across daylight saving changes', () {
    final results = upcomingReminderOccurrences(
      settings: const ReminderSettings(
          hour: 8, remindBefore: false, workoutDays: [7]),
      location: tz.getLocation('America/New_York'),
      now: DateTime.utc(2026, 3, 1),
      daysAhead: 15,
    );
    expect(results.map((e) => e.reminderAt.hour), everyElement(8));
    expect(results.first.reminderAt.timeZoneOffset,
        isNot(results.last.reminderAt.timeZoneOffset));
  });

  test('legacy stored reminders remain daily and paused schedules round trip',
      () {
    expect(ReminderSettings.fromMap({}).workoutDays, [1, 2, 3, 4, 5, 6, 7]);
    final settings = ReminderSettings.fromMap(
        const ReminderSettings(workoutDays: [], skipDates: ['2026-12-25'])
            .toMap());
    expect(settings.workoutDays, isEmpty);
    expect(settings.skipDates, ['2026-12-25']);
  });
}
