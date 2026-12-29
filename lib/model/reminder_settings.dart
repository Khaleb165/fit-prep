import 'package:flutter/material.dart';

import '../core/utils/utils.dart';

class ReminderSettings {
  const ReminderSettings({
    this.selectedPeriodIndex = 0,
    this.hour = 7,
    this.minute = 0,
    this.remindBefore = true,
    this.workoutDays = const [1, 2, 3, 4, 5, 6, 7],
    this.skipDates = const [],
  });

  final int selectedPeriodIndex;
  final int hour;
  final int minute;
  final bool remindBefore;
  final List<int> workoutDays;
  final List<String> skipDates;

  ReminderSettings copyWith({
    int? selectedPeriodIndex,
    int? hour,
    int? minute,
    bool? remindBefore,
    List<int>? workoutDays,
    List<String>? skipDates,
  }) {
    return ReminderSettings(
      selectedPeriodIndex: selectedPeriodIndex ?? this.selectedPeriodIndex,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      remindBefore: remindBefore ?? this.remindBefore,
      workoutDays: workoutDays ?? this.workoutDays,
      skipDates: skipDates ?? this.skipDates,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'selectedPeriodIndex': selectedPeriodIndex,
      'hour': hour,
      'minute': minute,
      'remindBefore': remindBefore,
      'workoutDays': workoutDays,
      'skipDates': skipDates,
    };
  }

  factory ReminderSettings.fromMap(Map<dynamic, dynamic> map) {
    final int legacyHourIndex = map['selectedHourIndex'] as int? ?? 6;
    final int legacyMinuteIndex = map['selectedMinuteIndex'] as int? ?? 0;
    final int legacyMeridiemIndex = map['selectedMeridiemIndex'] as int? ?? 0;

    return ReminderSettings(
      selectedPeriodIndex: map['selectedPeriodIndex'] as int? ?? 0,
      hour: map['hour'] as int? ??
          _to24Hour(
            legacyHourIndex + 1,
            legacyMeridiemIndex == 0,
          ),
      minute: map['minute'] as int? ?? int.parse(minutes[legacyMinuteIndex]),
      remindBefore: map['remindBefore'] as bool? ?? true,
      workoutDays: (map['workoutDays'] as List?)?.cast<int>() ??
          const [1, 2, 3, 4, 5, 6, 7],
      skipDates: (map['skipDates'] as List?)?.cast<String>() ?? const [],
    );
  }

  String get scheduleLabel {
    if (workoutDays.isEmpty) return 'Reminders paused';
    if (workoutDays.length == 7) return 'Every day';
    const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return workoutDays.map((day) => labels[day - 1]).join(', ');
  }

  String get periodLabel => periods[selectedPeriodIndex];

  TimeOfDay get timeOfDay => TimeOfDay(hour: hour, minute: minute);

  String formatTime(BuildContext context) {
    return MaterialLocalizations.of(context).formatTimeOfDay(
      timeOfDay,
      alwaysUse24HourFormat: MediaQuery.of(context).alwaysUse24HourFormat,
    );
  }

  String get reminderLabel =>
      remindBefore ? '1 hour before' : 'At packing time';

  static int _to24Hour(int hour, bool isAm) {
    if (isAm) {
      return hour == 12 ? 0 : hour;
    }

    return hour == 12 ? 12 : hour + 12;
  }
}
