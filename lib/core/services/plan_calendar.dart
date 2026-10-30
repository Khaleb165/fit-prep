import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../model/workout_plan.dart';

class PlanCalendar {
  PlanCalendar(String timezone) {
    if (!_initialized) {
      tz_data.initializeTimeZones();
      _initialized = true;
    }
    try {
      location = tz.getLocation(timezone);
    } on tz.LocationNotFoundException {
      location = tz.UTC;
    }
  }

  static bool _initialized = false;
  late final tz.Location location;

  String dateKey(DateTime now) {
    final date = tz.TZDateTime.from(now, location);
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  Duration untilMidnight(DateTime now) {
    final date = tz.TZDateTime.from(now, location);
    return tz.TZDateTime(location, date.year, date.month, date.day + 1)
        .difference(date);
  }

  WorkoutPlan forToday(WorkoutPlan plan, DateTime now) {
    final today = dateKey(now);
    if (plan.lastChecklistResetKey == today) return plan;
    return plan.copyWith(
      items: plan.items.map((item) => item.copyWith(isChecked: false)).toList(),
      lastChecklistResetKey: today,
    );
  }
}
