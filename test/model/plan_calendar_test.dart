import 'package:fit_prep/core/services/plan_calendar.dart';
import 'package:fit_prep/model/workout_plan.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/plan_test_support.dart';

void main() {
  test('calendar reset catches missed days, keeps items, and is idempotent',
      () {
    final calendar = PlanCalendar('Africa/Accra');
    final now = DateTime.utc(2026, 10, 29, 16);
    final reset = calendar.forToday(testPlan(checked: true), now);
    expect(reset.items.single.title, 'Water bottle');
    expect(reset.items.single.isChecked, isFalse);
    expect(reset.lastChecklistResetKey, '2026-10-29');
    final checkedToday =
        reset.copyWith(items: [reset.items.single.copyWith(isChecked: true)]);
    expect(calendar.forToday(checkedToday, now).items.single.isChecked, isTrue);
  });

  test('midnight uses the account timezone and handles 23/25-hour days', () {
    final calendar = PlanCalendar('America/New_York');
    expect(calendar.dateKey(DateTime.utc(2026, 3, 8, 4, 59)), '2026-03-07');
    expect(calendar.dateKey(DateTime.utc(2026, 3, 8, 5)), '2026-03-08');
    expect(calendar.untilMidnight(DateTime.utc(2026, 3, 8, 5)),
        const Duration(hours: 23));
    expect(calendar.untilMidnight(DateTime.utc(2026, 11, 1, 4)),
        const Duration(hours: 25));
  });

  test('server date is read and an explicitly empty item list stays empty', () {
    final plan = WorkoutPlan.fromApiJson({
      'id': 'plan-1',
      'items': [],
      'completion_date': '2026-10-28',
      'revision': 4,
    }, localFallback: testPlan(checked: true));
    expect(plan.items, isEmpty);
    expect(plan.lastChecklistResetKey, '2026-10-28');
    expect(plan.revision, 4);
    expect(plan.toApiJson()['completion_date'], '2026-10-28');
  });
}
