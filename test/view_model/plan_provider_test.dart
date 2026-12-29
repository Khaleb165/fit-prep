import 'dart:async';
import 'dart:io';

import 'package:fit_prep/model/workout_plan.dart';
import 'package:fit_prep/model/reminder_settings.dart';
import 'package:fit_prep/view_model/plan_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import '../support/plan_test_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late FakePlanService remote;
  late DateTime now;
  final providers = <PlanProvider>[];
  PlanProvider createProvider({
    Future<void> Function(List<WorkoutPlan>)? notifications,
  }) {
    final provider = PlanProvider(
      storage: storage,
      remotePlanService: remote,
      clock: () => now,
      syncNotifications: notifications ?? (_) async {},
      autoSync: false,
    );
    providers.add(provider);
    return provider;
  }

  setUp(() async {
    directory = await openTestStorage();
    now = DateTime.utc(2026, 10, 27, 12);
    remote = FakePlanService()..serverPlans = [testPlan()];
    await seedPlans(remote.serverPlans);
  });

  tearDown(() async {
    for (final provider in providers) {
      provider.dispose();
    }
    providers.clear();
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test('cached plans remain visible while refresh is slow and after failure',
      () async {
    final pending = Completer<List<WorkoutPlan>>();
    final started = Completer<void>();
    remote.onFetch = () {
      started.complete();
      return pending.future;
    };
    final provider = createProvider();
    final first = provider.refreshFromBackend();
    final second = provider.refreshFromBackend();
    expect(identical(first, second), isTrue);
    expect(provider.plans.single.title, 'Saved plan');
    expect(provider.isSyncing, isTrue);
    await started.future;
    pending.completeError(StateError('offline'));
    await first;
    expect(remote.fetches, 1);
    expect(provider.plans, hasLength(1));
    expect(provider.syncError, isNotNull);
  });

  test('failed edits survive storage restart and sync later', () async {
    final provider = createProvider();
    remote.onUpdate = (_) async => throw StateError('offline');
    await provider.togglePlanItem('plan-1', 'water');
    await provider.refreshFromBackend();
    expect(provider.pendingCount, 1);
    provider.dispose();
    providers.remove(provider);
    await Hive.close();
    Hive.init(directory.path);
    await Hive.openBox('settings_box');
    await Hive.openBox('checklist_box');
    final restored = createProvider();
    expect(restored.plans.single.items.single.isChecked, isTrue);
    expect(restored.pendingCount, 1);
    remote.onUpdate = null;
    await restored.refreshFromBackend();
    expect(restored.pendingCount, 0);
    expect(remote.serverPlans.single.items.single.isChecked, isTrue);
  });

  test('paused schedule and skip dates survive offline restart and sync',
      () async {
    final provider = createProvider();
    remote.onUpdate = (_) async => throw StateError('offline');
    await provider.updatePlanReminder('plan-1',
        const ReminderSettings(workoutDays: [], skipDates: ['2026-12-25']));
    await provider.refreshFromBackend();
    provider.dispose();
    providers.remove(provider);
    await Hive.close();
    Hive.init(directory.path);
    await Hive.openBox('settings_box');
    await Hive.openBox('checklist_box');
    final restored = createProvider();
    expect(restored.plans.single.reminderSettings.workoutDays, isEmpty);
    expect(restored.plans.single.reminderSettings.skipDates, ['2026-12-25']);
    expect(restored.pendingCount, 1);
    remote.onUpdate = null;
    await restored.refreshFromBackend();
    expect(restored.pendingCount, 0);
    expect(remote.serverPlans.single.reminderSettings.workoutDays, isEmpty);
    expect(
        remote.serverPlans.single.reminderSettings.skipDates, ['2026-12-25']);
  });

  test('a deletion stays hidden while offline and after restart', () async {
    final provider = createProvider();
    remote.onDelete = (_) async => throw StateError('offline');
    await provider.deletePlan('plan-1');
    await provider.refreshFromBackend();
    expect(provider.plans, isEmpty);
    final restored = createProvider();
    expect(restored.plans, isEmpty);
    expect(restored.pendingCount, 1);
    remote.onDelete = null;
    await restored.refreshFromBackend();
    expect(remote.serverPlans, isEmpty);
    expect(restored.pendingCount, 0);
  });

  test('stale offline deletion asks for review instead of deleting newer plan',
      () async {
    final provider = createProvider();
    await provider.deletePlan('plan-1');
    remote.serverPlans = [
      remote.serverPlans.single
          .copyWith(revision: 1, title: 'Changed elsewhere')
    ];
    await provider.refreshFromBackend();
    expect(remote.serverPlans, hasLength(1));
    expect(provider.isDeletionConflict('plan-1'), isTrue);
    await provider.resolveConflict('plan-1', keepLocal: false);
    expect(provider.plans.single.title, 'Changed elsewhere');
    expect(provider.pendingCount, 0);
  });

  test('confirming a deletion conflict uses the latest revision', () async {
    final provider = createProvider();
    await provider.deletePlan('plan-1');
    remote.serverPlans = [remote.serverPlans.single.copyWith(revision: 1)];
    await provider.refreshFromBackend();
    await provider.resolveConflict('plan-1', keepLocal: true);
    await provider.refreshFromBackend();
    expect(remote.serverPlans, isEmpty);
    expect(provider.pendingCount, 0);
  });

  test('GET in flight cannot overwrite a newly saved edit', () async {
    final fetched = Completer<void>();
    final response = Completer<List<WorkoutPlan>>();
    remote.onFetch = () {
      fetched.complete();
      return response.future;
    };
    final provider = createProvider();
    final sync = provider.refreshFromBackend();
    await fetched.future;
    await provider.togglePlanItem('plan-1', 'water');
    response.complete([testPlan()]);
    await sync;
    expect(provider.plans.single.items.single.isChecked, isTrue);
    expect(provider.pendingCount, 1);
  });

  test('edit during PATCH remains queued using acknowledged revision',
      () async {
    final started = Completer<void>();
    final response = Completer<WorkoutPlan>();
    remote.onUpdate = (_) {
      started.complete();
      return response.future;
    };
    final provider = createProvider();
    await provider.togglePlanItem('plan-1', 'water');
    final sync = provider.refreshFromBackend();
    await started.future;
    await provider.updatePlanItem('plan-1', 'water', 'Large water bottle');
    final saved = remote.updates.single.copyWith(revision: 1);
    remote.serverPlans = [saved];
    response.complete(saved);
    await sync;
    expect(provider.pendingCount, 1);
    expect(provider.plans.single.items.single.title, 'Large water bottle');
    expect(provider.plans.single.revision, 1);
    remote.onUpdate = null;
    await provider.refreshFromBackend();
    expect(provider.pendingCount, 0);
    expect(remote.serverPlans.single.items.single.title, 'Large water bottle');
  });

  test('midnight resets display but keeps the original date on queued edits',
      () async {
    final provider = createProvider();
    await provider.togglePlanItem('plan-1', 'water');
    now = DateTime.utc(2026, 10, 28, 10);
    await provider.checkDailyReset();
    expect(provider.plans.single.items.single.isChecked, isFalse);
    expect(provider.plans.single.lastChecklistResetKey, '2026-10-28');
    remote.onUpdate = (plan) async => plan.copyWith(
          items: plan.items.map((i) => i.copyWith(isChecked: false)).toList(),
          lastChecklistResetKey: '2026-10-28',
          revision: 1,
        );
    await provider.refreshFromBackend();
    expect(remote.updates.single.lastChecklistResetKey, '2026-10-27');
    expect(provider.plans.single.items.single.isChecked, isFalse);
  });

  test('account switch rejects late response and restores only its own queue',
      () async {
    final started = Completer<void>();
    final response = Completer<List<WorkoutPlan>>();
    remote.onFetch = () {
      started.complete();
      return response.future;
    };
    final provider = createProvider();
    final sync = provider.refreshFromBackend();
    await started.future;
    await provider.togglePlanItem('plan-1', 'water');
    await signInAs('user-b');
    expect(provider.plans, isEmpty);
    response.complete([testPlan()]);
    await sync;
    expect(provider.plans, isEmpty);
    expect(provider.pendingCount, 0);
    await signInAs('user-a');
    expect(provider.plans.single.items.single.isChecked, isTrue);
    expect(provider.pendingCount, 1);
  });

  test('conflicts retain local changes until explicitly resolved', () async {
    final provider = createProvider();
    await provider.updatePlanItem('plan-1', 'water', 'My bottle');
    remote.serverPlans = [
      testPlan(revision: 1).copyWith(title: 'Other device')
    ];
    await provider.refreshFromBackend();
    expect(provider.pendingCount, 1);
    expect(provider.conflicts, contains('plan-1'));
    expect(provider.plans.single.items.single.title, 'My bottle');
    await provider.resolveConflict('plan-1', keepLocal: false);
    expect(provider.pendingCount, 0);
    expect(provider.plans.single.title, 'Other device');
  });

  test('retry acknowledges an already-applied update after lost response',
      () async {
    final provider = createProvider();
    await provider.togglePlanItem('plan-1', 'water');
    remote.serverPlans = [testPlan(checked: true, revision: 1)];
    await provider.refreshFromBackend();
    expect(provider.pendingCount, 0);
    expect(provider.conflicts, isEmpty);
  });

  test('an empty server list clears clean cached plans', () async {
    remote.serverPlans = [];
    final provider = createProvider();
    await provider.refreshFromBackend();
    expect(provider.plans, isEmpty);
  });

  test('unchanged refreshes do not reschedule reminders, but edits do',
      () async {
    final calls = <List<WorkoutPlan>>[];
    final provider = createProvider(notifications: (plans) async {
      calls.add(List.of(plans));
    });
    await Future<void>.delayed(Duration.zero);
    expect(calls, hasLength(1));
    await provider.refreshFromBackend();
    await Future<void>.delayed(Duration.zero);
    expect(calls, hasLength(1));
    await provider.togglePlanItem('plan-1', 'water');
    await Future<void>.delayed(Duration.zero);
    expect(calls, hasLength(2));
    expect(calls.last.single.items.single.isChecked, isTrue);
  });

  test('failed notification scheduling is retried on refresh', () async {
    var calls = 0;
    final provider = createProvider(notifications: (_) async {
      calls++;
      if (calls == 1) throw StateError('scheduling failed');
    });
    await Future<void>.delayed(Duration.zero);
    await provider.refreshFromBackend();
    await Future<void>.delayed(Duration.zero);
    expect(calls, 2);
  });
}
