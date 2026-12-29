import 'package:timezone/timezone.dart' as tz;

import '../../model/reminder_settings.dart';

/// A reminder belongs to the workout date even when its time crosses midnight.
class ReminderOccurrence {
  const ReminderOccurrence(this.workoutDate, this.reminderAt);
  final String workoutDate;
  final tz.TZDateTime reminderAt;
}

List<ReminderOccurrence> upcomingReminderOccurrences({
  required ReminderSettings settings,
  required tz.Location location,
  required DateTime now,
  int daysAhead = 366,
}) {
  final localNow = tz.TZDateTime.from(now, location);
  final occurrences = <ReminderOccurrence>[];
  for (var offset = -1; offset <= daysAhead; offset++) {
    final date = tz.TZDateTime(
        location, localNow.year, localNow.month, localNow.day + offset);
    final key =
        '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    if (!settings.workoutDays.contains(date.weekday) ||
        settings.skipDates.contains(key)) {
      continue;
    }
    final workout = tz.TZDateTime(location, date.year, date.month, date.day,
        settings.hour, settings.minute);
    final reminder = settings.remindBefore
        ? workout.subtract(const Duration(hours: 1))
        : workout;
    // Include a recent reminder whose 90-minute follow-up is still in the future.
    if (reminder.add(const Duration(minutes: 90)).isAfter(localNow)) {
      occurrences.add(ReminderOccurrence(key, reminder));
    }
  }
  return occurrences;
}
