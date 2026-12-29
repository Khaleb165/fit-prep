import 'package:flutter/material.dart';

import '../../model/reminder_settings.dart';

class ReminderScheduleEditor extends StatelessWidget {
  const ReminderScheduleEditor({
    super.key,
    required this.settings,
    required this.onChanged,
  });

  final ReminderSettings settings;
  final ValueChanged<ReminderSettings> onChanged;

  @override
  Widget build(BuildContext context) {
    const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Workout days', style: Theme.of(context).textTheme.titleSmall),
        Wrap(
          spacing: 6,
          children: List.generate(7, (index) {
            final day = index + 1;
            return FilterChip(
              label: Text(labels[index]),
              selected: settings.workoutDays.contains(day),
              onSelected: (selected) {
                final days = settings.workoutDays.toSet();
                selected ? days.add(day) : days.remove(day);
                onChanged(
                    settings.copyWith(workoutDays: days.toList()..sort()));
              },
            );
          }),
        ),
        if (settings.workoutDays.isEmpty) const Text('Reminders paused'),
        TextButton(
          onPressed: () =>
              onChanged(settings.copyWith(workoutDays: [1, 2, 3, 4, 5])),
          child: const Text('Select weekdays'),
        ),
        Text('Skip dates', style: Theme.of(context).textTheme.titleSmall),
        const Text('No reminders for these workout dates.'),
        const Text(
            'Open Fit Prep regularly to keep future reminders scheduled.'),
        Wrap(
          spacing: 6,
          children: settings.skipDates
              .map((date) => InputChip(
                    label: Text(date),
                    onDeleted: () => onChanged(settings.copyWith(
                      skipDates:
                          settings.skipDates.where((d) => d != date).toList(),
                    )),
                  ))
              .toList(),
        ),
        TextButton.icon(
          onPressed: settings.skipDates.length >= 366
              ? null
              : () async {
                  final now = DateTime.now();
                  final selected = await showDatePicker(
                    context: context,
                    initialDate: now,
                    firstDate: DateTime(now.year, now.month, now.day),
                    lastDate: DateTime(now.year + 5),
                  );
                  if (selected == null || !context.mounted) return;
                  final date =
                      '${selected.year.toString().padLeft(4, '0')}-${selected.month.toString().padLeft(2, '0')}-${selected.day.toString().padLeft(2, '0')}';
                  final dates = settings.skipDates.toSet()..add(date);
                  onChanged(
                      settings.copyWith(skipDates: dates.toList()..sort()));
                },
          icon: const Icon(Icons.event_busy_outlined),
          label: const Text('Add skip date'),
        ),
      ],
    );
  }
}
