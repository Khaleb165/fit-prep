import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../model/checklist_item.dart';
import '../../model/workout_plan.dart';
import '../theme/app_colors.dart';
import 'reminder_schedule.dart';

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const String _channelId = 'fit_prep_notifications';
  static const String _channelName = 'Fit Prep Notifications';
  static const String _channelDescription =
      'Notifications for workout plans, reminders, and packing alerts.';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _isInitialized = false;

  Future<void> init() async {
    if (_isInitialized) {
      return;
    }

    tz.initializeTimeZones();
    await _configureLocalTimezone();

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const DarwinInitializationSettings iosSettings =
        DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    const InitializationSettings settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _plugin.initialize(settings: settings);
    _isInitialized = true;
  }

  Future<void> ensurePermissions() async {
    if (!_isInitialized) {
      await init();
    }

    try {
      await _requestPermissions();
    } catch (_) {
      // Permission requests should never block app usage.
    }
  }

  Future<void> showPlanCreatedNotification(WorkoutPlan plan) async {
    try {
      await _plugin.show(
        id: _successNotificationId(plan.id),
        title: 'Plan created',
        body: '${plan.title} has been saved successfully.',
        notificationDetails: _notificationDetails(),
      );
    } catch (_) {
      // Notification failures should not block the save flow.
    }
  }

  static const _scheduledPrefix = 'fit-prep-reminder:';
  static const _maxScheduledNotifications = 60;

  Future<void> cancelPlanNotifications(String planId) async {
    for (final request in await _plugin.pendingNotificationRequests()) {
      if (request.payload?.startsWith('$_scheduledPrefix$planId:') ?? false) {
        await _plugin.cancel(id: request.id);
      }
    }
    await _cancelLegacy(planId);
  }

  Future<void> _cancelLegacy(String planId) async {
    await _plugin.cancel(id: _reminderNotificationId(planId));
    await _plugin.cancel(id: _packingNotificationId(planId));
    await _plugin.cancel(id: _forgotPackingNotificationId(planId));
  }

  /// iOS permits only a limited number of pending requests. Rebuild the nearest
  /// 60 across all plans on launch, resume, midnight and schedule changes.
  Future<void> syncPlans(List<WorkoutPlan> plans,
      {required String timezone}) async {
    if (!_isInitialized) await init();
    tz.Location location;
    try {
      location = tz.getLocation(timezone);
    } catch (_) {
      location = tz.UTC;
    }
    final now = DateTime.now();
    final candidates = <_ScheduledReminder>[];
    final localNow = tz.TZDateTime.from(now, location);
    final today =
        '${localNow.year.toString().padLeft(4, '0')}-${localNow.month.toString().padLeft(2, '0')}-${localNow.day.toString().padLeft(2, '0')}';
    for (final plan in plans) {
      for (final occurrence in upcomingReminderOccurrences(
          settings: plan.reminderSettings, location: location, now: now)) {
        final when = occurrence.reminderAt;
        final unchecked = occurrence.workoutDate == today
            ? plan.items.where((item) => !item.isChecked).toList()
            : plan.items;
        final settings = plan.reminderSettings;
        if (when.isAfter(now)) {
          candidates.add(_ScheduledReminder(
              plan.id,
              occurrence.workoutDate,
              0,
              when,
              'Gym reminder',
              settings.remindBefore
                  ? 'Your ${settings.periodLabel.toLowerCase()} workout is in 1 hour.'
                  : 'It is time for your ${settings.periodLabel.toLowerCase()} workout.'));
          if (unchecked.isNotEmpty) {
            candidates.add(_ScheduledReminder(
                plan.id,
                occurrence.workoutDate,
                1,
                when,
                'Pack your gym bag',
                _packingReminderBody(
                    uncheckedItems: unchecked,
                    totalItemCount: plan.items.length)));
          }
        }
        final followUp = when.add(const Duration(minutes: 90));
        if (unchecked.isNotEmpty && followUp.isAfter(now)) {
          candidates.add(_ScheduledReminder(
              plan.id,
              occurrence.workoutDate,
              3,
              followUp,
              'Packing reminder',
              _formatForgottenItemsMessage(unchecked)));
        }
      }
    }
    candidates.sort((a, b) {
      final byTime = a.when.compareTo(b.when);
      return byTime != 0 ? byTime : a.key.compareTo(b.key);
    });
    for (final request in await _plugin.pendingNotificationRequests()) {
      if (request.payload?.startsWith(_scheduledPrefix) ?? false) {
        await _plugin.cancel(id: request.id);
      }
    }
    for (final plan in plans) {
      await _cancelLegacy(plan.id);
    }
    final canScheduleExact = await _canScheduleExactAlarms();
    final usedIds = <int>{};
    for (final reminder in candidates.take(_maxScheduledNotifications)) {
      var id = _stableId(reminder.key);
      while (!usedIds.add(id)) {
        id = (id + 1) & 0x7fffffff;
      }
      await _plugin.zonedSchedule(
        id: id,
        title: reminder.title,
        body: reminder.body,
        scheduledDate: reminder.when,
        payload:
            '$_scheduledPrefix${reminder.planId}:${reminder.workoutDate}:${reminder.kind}',
        notificationDetails: _notificationDetails(),
        androidScheduleMode: canScheduleExact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  int _stableId(String value) {
    var hash = 0x811c9dc5;
    for (final unit in value.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0x7fffffff;
    }
    return hash;
  }

  Future<bool> _canScheduleExactAlarms() async {
    final AndroidFlutterLocalNotificationsPlugin? androidPlugin =
        _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    return await androidPlugin?.canScheduleExactNotifications() ?? false;
  }

  Future<void> _configureLocalTimezone() async {
    try {
      final String timezoneName = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(timezoneName));
    } catch (_) {
      tz.setLocalLocation(tz.UTC);
    }
  }

  Future<void> _requestPermissions() async {
    final AndroidFlutterLocalNotificationsPlugin? androidPlugin =
        _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.requestNotificationsPermission();
    await androidPlugin?.requestExactAlarmsPermission();

    await _plugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
  }

  NotificationDetails _notificationDetails() {
    const AndroidNotificationDetails androidDetails =
        AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.max,
      priority: Priority.high,
      color: AppColors.deepBlue,
    );

    const DarwinNotificationDetails iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    return const NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );
  }

  String _packingReminderBody({
    required List<ChecklistItem> uncheckedItems,
    required int totalItemCount,
  }) {
    final List<String> itemTitles =
        uncheckedItems.map((item) => item.title).toList();

    if (itemTitles.isEmpty || uncheckedItems.length == totalItemCount) {
      return 'Pack for the gym today.';
    }

    final String packedItems = _formatItems(itemTitles);

    return itemTitles.length == 1
        ? 'You forgot to pack $packedItems for the gym.'
        : 'You forgot to pack these items for the gym: $packedItems.';
  }

  String _formatItems(List<String> items) {
    if (items.length == 1) {
      return items.first;
    }

    if (items.length == 2) {
      return '${items.first} and ${items.last}';
    }

    final String firstItems = items.sublist(0, items.length - 1).join(', ');
    return '$firstItems, and ${items.last}';
  }

  int _successNotificationId(String planId) =>
      (_baseNotificationId(planId) + 2) & 0x7fffffff;

  int _reminderNotificationId(String planId) =>
      _baseNotificationId(planId) & 0x7fffffff;

  int _packingNotificationId(String planId) =>
      (_baseNotificationId(planId) + 1) & 0x7fffffff;

  int _forgotPackingNotificationId(String planId) =>
      (_baseNotificationId(planId) + 3) & 0x7fffffff;

  int _baseNotificationId(String planId) => planId.hashCode.abs() * 10;

  String _formatForgottenItemsMessage(List<ChecklistItem> uncheckedItems) {
    final List<String> itemTitles =
        uncheckedItems.map((item) => item.title).toList();

    if (itemTitles.isEmpty) {
      return 'You still haven\'t packed for the gym.';
    }

    final String items = itemTitles.join(', ');
    return 'You forgot: $items.';
  }
}

class _ScheduledReminder {
  const _ScheduledReminder(this.planId, this.workoutDate, this.kind, this.when,
      this.title, this.body);
  final String planId;
  final String workoutDate;
  final int kind;
  final tz.TZDateTime when;
  final String title;
  final String body;
  String get key => '$planId:$workoutDate:$kind';
}
