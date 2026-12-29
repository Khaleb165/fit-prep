import 'package:fit_prep/core/widgets/reminder_schedule_editor.dart';
import 'package:fit_prep/model/reminder_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('select weekdays and clear every day to pause', (tester) async {
    var settings = const ReminderSettings();
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: StatefulBuilder(
      builder: (context, setState) => SingleChildScrollView(
        child: ReminderScheduleEditor(
          settings: settings,
          onChanged: (value) => setState(() => settings = value),
        ),
      ),
    ))));
    await tester.tap(find.text('Select weekdays'));
    await tester.pumpAndSettle();
    expect(settings.workoutDays, [1, 2, 3, 4, 5]);
    for (final day in ['Mon', 'Tue', 'Wed', 'Thu', 'Fri']) {
      await tester.tap(find.text(day));
      await tester.pumpAndSettle();
    }
    expect(settings.workoutDays, isEmpty);
    expect(find.text('Reminders paused'), findsOneWidget);
  });
}
