import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';

import '../core/services/notification_service.dart';
import '../core/services/plan_calendar.dart';
import '../core/services/remote_plan_service.dart';
import '../data/offline/hive.dart';
import '../model/checklist_item.dart';
import '../model/pending_plan_change.dart';
import '../model/reminder_settings.dart';
import '../model/workout_plan.dart';

class PlanProvider extends ChangeNotifier with WidgetsBindingObserver {
  PlanProvider({
    required HiveStorage storage,
    RemotePlanService? remotePlanService,
    DateTime Function()? clock,
    Future<void> Function(List<WorkoutPlan>)? syncNotifications,
    bool autoSync = true,
  })  : _storage = storage,
        _remote = remotePlanService ?? RemotePlanService(),
        _clock = clock ?? DateTime.now,
        _notificationOverride = syncNotifications,
        _autoSync = autoSync {
    _reminderDraft = _storage.getReminderDraft();
    _storage.sessionRevision.addListener(_sessionChanged);
    WidgetsBinding.instance.addObserver(this);
    _loadSession();
  }

  final HiveStorage _storage;
  final RemotePlanService _remote;
  final DateTime Function() _clock;
  final Future<void> Function(List<WorkoutPlan>)? _notificationOverride;
  final bool _autoSync;
  final List<WorkoutPlan> _plans = [];
  final Map<String, PendingPlanChange> _pending = {};
  final Map<String, WorkoutPlan?> _conflicts = {};
  late ReminderSettings _reminderDraft;
  late PlanCalendar _calendar;
  String? _owner;
  int _generation = 0;
  int _sequence = 0;
  bool _disposed = false;
  bool _foreground = true;
  bool _creating = false;
  bool _needsSync = false;
  Future<void>? _sync;
  Future<void> _writes = Future.value();
  Future<void> _notifications = Future.value();
  final Set<String> _notifiedIds = {};
  bool _notificationsInitialized = false;
  final Map<String, String> _notificationSnapshots = {};
  Timer? _midnightTimer;
  Timer? _syncTimer;
  DateTime? _lastSyncedAt;
  String? _syncError;
  int _retrySeconds = 30;

  ReminderSettings get reminderDraft => _reminderDraft;
  List<WorkoutPlan> get plans => List.unmodifiable(_plans);
  bool get isSyncing => _sync != null;
  String? get syncError => _syncError;
  int get pendingCount => _pending.length;
  Map<String, WorkoutPlan?> get conflicts => Map.unmodifiable(_conflicts);
  bool isDeletionConflict(String id) =>
      _pending[id]?.plan == null && _pending.containsKey(id);
  DateTime? get lastSyncedAt => _lastSyncedAt;
  WorkoutPlan? get latestPlan => _plans.isEmpty
      ? null
      : _plans.reduce((a, b) => a.createdAt.isAfter(b.createdAt) ? a : b);

  bool _current(int generation) => !_disposed && generation == _generation;

  void _loadSession() {
    _generation++;
    _owner = _storage.getPlanOwnerKey();
    _calendar = PlanCalendar(_storage.getUserTimezone());
    _plans.clear();
    _pending.clear();
    _conflicts.clear();
    _lastSyncedAt = null;
    _syncError = null;
    _sync = null;
    _creating = false;
    _needsSync = false;
    _syncTimer?.cancel();
    final state = _owner == null ? null : _storage.getPlanSyncState(_owner!);
    if (state != null) {
      _plans.addAll((state['plans'] as List).map(
          (p) => _calendar.forToday(WorkoutPlan.fromMap(p as Map), _clock())));
      final pending = state['pending'] as Map;
      for (final entry in pending.entries) {
        final change = PendingPlanChange.fromMap(entry.value as Map);
        _pending[entry.key as String] = change;
        if (change.sequence > _sequence) _sequence = change.sequence;
      }
      _lastSyncedAt =
          DateTime.tryParse(state['last_synced_at'] as String? ?? '');
    }
    // Legacy shared plans have no provable owner. Keep them on disk, but do
    // not assign them to the next account that signs in.
    _scheduleMidnight();
    _scheduleNotifications();
    if (_autoSync && _owner != null) {
      scheduleMicrotask(() {
        if (!_disposed) unawaited(refreshFromBackend());
      });
    }
  }

  void _sessionChanged() {
    _loadSession();
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) {
      _scheduleNotifications(force: true);
      unawaited(checkDailyReset());
      unawaited(refreshFromBackend(onlyIfStale: true));
    } else {
      _syncTimer?.cancel();
      _midnightTimer?.cancel();
    }
  }

  Future<void> _change(void Function() action) {
    final generation = _generation;
    final owner = _owner;
    final work = _writes.then((_) async {
      if (!_current(generation) || owner == null) return;
      final oldPlans = List<WorkoutPlan>.from(_plans);
      final oldPending = Map<String, PendingPlanChange>.from(_pending);
      action();
      final state = <String, dynamic>{
        'plans': _plans.map((p) => p.toMap()).toList(),
        'pending': _pending.map((id, p) => MapEntry(id, p.toMap())),
        'last_synced_at': _lastSyncedAt?.toIso8601String(),
      };
      try {
        await _storage.savePlanSyncState(owner, state);
      } catch (_) {
        if (_current(generation)) {
          _plans
            ..clear()
            ..addAll(oldPlans);
          _pending
            ..clear()
            ..addAll(oldPending);
          _syncError =
              'Could not save changes on this device. Please try again.';
          notifyListeners();
        }
        rethrow;
      }
      if (_current(generation)) {
        notifyListeners();
        _scheduleNotifications();
      }
    });
    _writes = work.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return work;
  }

  void _scheduleNotifications({bool force = false}) {
    final generation = _generation;
    _notifications = _notifications.then((_) async {
      if (!_current(generation)) return;
      final plans = List<WorkoutPlan>.from(_plans);
      final ids = plans.map((p) => p.id).toSet();
      final removed = _notifiedIds.difference(ids);
      final changed = plans.where((plan) {
        final snapshot = jsonEncode({
          'settings': plan.reminderSettings.toMap(),
          'items': plan.items.map((item) => item.toMap()).toList(),
        });
        return _notificationSnapshots[plan.id] != snapshot;
      }).toList();
      if (!force &&
          _notificationsInitialized &&
          changed.isEmpty &&
          removed.isEmpty) {
        return;
      }
      if (_notificationOverride != null) {
        await _notificationOverride(plans);
      } else {
        for (final id in removed) {
          await NotificationService.instance.cancelPlanNotifications(id);
        }
        await NotificationService.instance
            .syncPlans(plans, timezone: _storage.getUserTimezone());
      }
      _notificationsInitialized = true;
      _notifiedIds
        ..clear()
        ..addAll(ids);
      for (final id in removed) {
        _notificationSnapshots.remove(id);
      }
      for (final plan in changed) {
        _notificationSnapshots[plan.id] = jsonEncode({
          'settings': plan.reminderSettings.toMap(),
          'items': plan.items.map((item) => item.toMap()).toList(),
        });
      }
    }).catchError((Object _) {});
  }

  void _scheduleMidnight() {
    _midnightTimer?.cancel();
    if (_disposed || !_foreground || _owner == null) return;
    _midnightTimer = Timer(_calendar.untilMidnight(_clock()), () {
      _scheduleNotifications(force: true);
      unawaited(checkDailyReset());
    });
  }

  Future<void> checkDailyReset() async {
    final today = _calendar.dateKey(_clock());
    if (_plans.any((p) => p.lastChecklistResetKey != today)) {
      await _change(() {
        for (var i = 0; i < _plans.length; i++) {
          _plans[i] = _calendar.forToday(_plans[i], _clock());
        }
        // Pending payloads keep their original date for safe delayed delivery.
      });
    }
    _scheduleMidnight();
  }

  WorkoutPlan? getPlanById(String id) {
    for (final plan in _plans) {
      if (plan.id == id) return plan;
    }
    return null;
  }

  Future<void> updateReminderDraft(ReminderSettings settings) async {
    _reminderDraft = settings;
    await _storage.saveReminderDraft(settings);
    if (!_disposed) notifyListeners();
  }

  Future<void> resetReminderDraft() =>
      updateReminderDraft(const ReminderSettings());

  Future<void> clearLocalPlans() async {
    // Logout hides the account; its durable pending work survives for next login.
    _loadSession();
    if (!_disposed) notifyListeners();
    await _notifications;
  }

  Future<WorkoutPlan?> createPlanFromChecklist(
      List<ChecklistItem> items) async {
    if (items.isEmpty || _creating) return null;
    if (_owner == null) throw StateError('Sign in to create a plan.');
    final generation = _generation;
    _creating = true;
    try {
      final now = _clock();
      final plan = await _remote.createPlan(WorkoutPlan(
        id: now.microsecondsSinceEpoch.toString(),
        title: '${_reminderDraft.periodLabel} Workout Plan',
        items: List.from(items),
        reminderSettings: _reminderDraft,
        createdAt: now,
        lastChecklistResetKey: _calendar.dateKey(now),
      ));
      if (!_current(generation)) return null;
      await _change(() {
        _sequence++;
        _plans.removeWhere((p) => p.id == plan.id);
        _plans.insert(0, _calendar.forToday(plan, _clock()));
      });
      if (!_current(generation)) return null;
      await resetReminderDraft();
      await NotificationService.instance.showPlanCreatedNotification(plan);
      return plan;
    } finally {
      if (_current(generation)) _creating = false;
    }
  }

  Future<void> _edit(
      String planId, WorkoutPlan Function(WorkoutPlan) edit) async {
    await _change(() {
      final index = _plans.indexWhere((p) => p.id == planId);
      if (index == -1) return;
      final plan = edit(_calendar.forToday(_plans[index], _clock()));
      _plans[index] = plan;
      _pending[planId] = PendingPlanChange(sequence: ++_sequence, plan: plan);
    });
    _queueSync();
  }

  Future<void> togglePlanItem(String planId, String itemId) => _edit(
      planId,
      (plan) => plan.copyWith(
          items: plan.items
              .map((item) => item.id == itemId
                  ? item.copyWith(isChecked: !item.isChecked)
                  : item)
              .toList()));

  Future<void> updatePlanItem(
      String planId, String itemId, String title) async {
    if (title.trim().isEmpty) return;
    await _edit(
        planId,
        (plan) => plan.copyWith(
            items: plan.items
                .map((item) => item.id == itemId
                    ? item.copyWith(title: title.trim())
                    : item)
                .toList()));
  }

  Future<void> deletePlanItem(String planId, String itemId) => _edit(
      planId,
      (plan) => plan.copyWith(
          items: plan.items.where((i) => i.id != itemId).toList()));

  Future<void> updatePlanReminder(String planId, ReminderSettings settings) =>
      _edit(
          planId,
          (plan) => plan.copyWith(
                title: '${settings.periodLabel} Workout Plan',
                reminderSettings: settings,
              ));

  Future<void> deletePlan(String planId) async {
    await _change(() {
      final plan = getPlanById(planId);
      if (plan == null) return;
      _plans.removeWhere((p) => p.id == planId);
      _pending[planId] = PendingPlanChange(
          sequence: ++_sequence, deleteRevision: plan.revision);
      _conflicts.remove(planId);
    });
    _queueSync();
  }

  void _queueSync() {
    _needsSync = true;
    if (_autoSync && _foreground) {
      _syncTimer?.cancel();
      _syncTimer = Timer(const Duration(milliseconds: 400), () {
        unawaited(refreshFromBackend());
      });
    }
  }

  Future<void> refreshFromBackend(
      {bool rethrowErrors = false, bool onlyIfStale = false}) {
    if (_disposed || _owner == null) return Future.value();
    if (_sync != null) return _sync!;
    if (onlyIfStale &&
        _pending.isEmpty &&
        _lastSyncedAt != null &&
        _clock().difference(_lastSyncedAt!) < const Duration(minutes: 2)) {
      return Future.value();
    }
    final generation = _generation;
    final future = _runSync(generation);
    _sync = future;
    notifyListeners();
    return future;
  }

  Future<void> _runSync(int generation) async {
    // Allow _sync to be installed before even a synchronous failure completes.
    await Future<void>.value();
    if (!_current(generation)) return;
    _needsSync = false;
    try {
      if (!_storage.hasUserProfile) {
        final profile = await _remote.fetchUserProfile();
        if (!_current(generation)) return;
        await _storage.saveUserProfile(profile);
        if (!_current(generation)) return;
        _calendar = PlanCalendar(_storage.getUserTimezone());
      }
      await checkDailyReset();
      await _writes;
      if (!_current(generation)) return;
      final batch = Map<String, PendingPlanChange>.from(_pending);
      for (final entry in batch.entries) {
        if (!_current(generation)) return;
        if (_conflicts.containsKey(entry.key)) continue;
        WorkoutPlan? saved;
        try {
          if (entry.value.plan == null) {
            final revision = entry.value.deleteRevision;
            if (revision == null) {
              final server = await _remote.fetchPlan(entry.key);
              if (!_current(generation)) return;
              if (server != null) {
                _conflicts[entry.key] = server;
                continue;
              }
            } else {
              await _remote.deletePlan(entry.key, expectedRevision: revision);
            }
          } else {
            saved = await _remote.updatePlan(entry.value.plan!);
          }
        } on DioException catch (error) {
          if (error.response?.statusCode != 409 &&
              error.response?.statusCode != 404) {
            rethrow;
          }
          final server = await _remote.fetchPlan(entry.key);
          if (!_current(generation)) return;
          // A successful write whose response was lost can be acknowledged.
          if (server != null &&
              entry.value.plan != null &&
              jsonEncode(server.toApiJson()) ==
                  jsonEncode(entry.value.plan!.toApiJson())) {
            saved = server;
          } else {
            _conflicts[entry.key] = server;
            continue;
          }
        }
        if (!_current(generation)) return;
        await _change(() {
          final current = _pending[entry.key];
          if (current?.sequence == entry.value.sequence) {
            _pending.remove(entry.key);
            if (saved != null) _setPlan(_calendar.forToday(saved, _clock()));
          } else if (current != null && current.plan == null && saved != null) {
            _pending[entry.key] = PendingPlanChange(
                sequence: current.sequence, deleteRevision: saved.revision);
            _needsSync = true;
          } else if (current?.plan != null && saved != null) {
            // An edit made during the request remains queued on the new revision.
            final rebased = current!.plan!.copyWith(revision: saved.revision);
            _pending[entry.key] =
                PendingPlanChange(sequence: current.sequence, plan: rebased);
            _setPlan(_calendar.forToday(rebased, _clock()));
            _needsSync = true;
          }
        });
      }
      if (!_current(generation)) return;
      final beforeFetch = _sequence;
      final remotePlans = await _remote.fetchPlans();
      if (!_current(generation)) return;
      await _change(() {
        // Preserve local changes and creations that happened while GET was running.
        if (_sequence != beforeFetch || _creating) return;
        final localPending =
            _plans.where((p) => _pending.containsKey(p.id)).toList();
        _plans
          ..clear()
          ..addAll(remotePlans
              .where((p) => !_pending.containsKey(p.id))
              .map((p) => _calendar.forToday(p, _clock())))
          ..addAll(localPending);
        _plans.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        _lastSyncedAt = _clock();
      });
      if (!_current(generation)) return;
      _syncError = _conflicts.isEmpty
          ? null
          : 'Some plans changed on another device. Review your changes.';
      _retrySeconds = 30;
    } catch (error) {
      if (_current(generation)) {
        final status =
            error is DioException ? error.response?.statusCode : null;
        _syncError = status == 401
            ? 'Sign in again to sync. Your changes are saved on this device.'
            : 'Could not sync. Saved plans and pending changes are available on this device.';
      }
    } finally {
      if (_current(generation)) {
        _sync = null;
        notifyListeners();
        if (_autoSync && _foreground) {
          _syncTimer?.cancel();
          final seconds =
              _syncError != null ? _retrySeconds : (_needsSync ? 1 : 120);
          _retrySeconds = (_retrySeconds * 2).clamp(30, 300);
          _syncTimer = Timer(Duration(seconds: seconds),
              () => unawaited(refreshFromBackend()));
        }
      }
    }
  }

  void _setPlan(WorkoutPlan plan) {
    final index = _plans.indexWhere((p) => p.id == plan.id);
    if (index >= 0) {
      _plans[index] = plan;
    } else {
      _plans.add(plan);
    }
  }

  Future<void> resolveConflict(String id, {required bool keepLocal}) async {
    if (!_conflicts.containsKey(id)) return;
    final generation = _generation;
    // Refresh before resolution so the next write is conditional on this version.
    final server = await _remote.fetchPlan(id);
    if (!_current(generation)) return;
    if (keepLocal && server == null) {
      throw StateError('This plan was deleted on the server.');
    }
    await _change(() {
      if (keepLocal) {
        final local = getPlanById(id);
        if (isDeletionConflict(id)) {
          _pending[id] = PendingPlanChange(
              sequence: ++_sequence, deleteRevision: server!.revision);
        } else if (local != null) {
          final plan = _calendar
              .forToday(local, _clock())
              .copyWith(revision: server!.revision);
          _pending[id] = PendingPlanChange(sequence: ++_sequence, plan: plan);
          _setPlan(plan);
        }
      } else {
        _pending.remove(id);
        _plans.removeWhere((p) => p.id == id);
        if (server != null) _setPlan(_calendar.forToday(server, _clock()));
      }
      _conflicts.remove(id);
    });
    _queueSync();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _midnightTimer?.cancel();
    _syncTimer?.cancel();
    _storage.sessionRevision.removeListener(_sessionChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
