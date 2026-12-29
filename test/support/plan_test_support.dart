import 'dart:io';

import 'package:dio/dio.dart';
import 'package:fit_prep/core/services/remote_plan_service.dart';
import 'package:fit_prep/data/offline/hive.dart';
import 'package:fit_prep/data/offline/credential_store.dart';
import 'package:fit_prep/model/checklist_item.dart';
import 'package:fit_prep/model/reminder_settings.dart';
import 'package:fit_prep/model/workout_plan.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:hive/hive.dart';

final storage = HiveStorage.instance;

class MemoryCredentialStore implements CredentialStore {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String value) async => this.value = value;
  @override
  Future<void> delete() async => value = null;
}

Future<Directory> openTestStorage() async {
  dotenv.loadFromString(envString: 'API_URL=https://example.test');
  final directory =
      await Directory.systemTemp.createTemp('fit-prep-sync-test-');
  Hive.init(directory.path);
  await Hive.openBox('settings_box');
  await Hive.openBox('checklist_box');
  await storage.initializeCredentials(store: MemoryCredentialStore());
  await signInAs('user-a');
  return directory;
}

Future<void> signInAs(String id) async {
  await storage.clearSession();
  await storage.saveUserProfile({'id': id, 'timezone': 'Africa/Accra'});
  await storage.setTokenPair('test-token', 'test-refresh-token');
  await storage.setUsername(id);
  await storage.setIsLoggedIn(true);
  storage.notifySessionChanged();
}

WorkoutPlan testPlan(
        {bool checked = false, String date = '2026-10-27', int revision = 0}) =>
    WorkoutPlan(
      id: 'plan-1',
      title: 'Saved plan',
      items: [
        ChecklistItem(id: 'water', title: 'Water bottle', isChecked: checked)
      ],
      reminderSettings: const ReminderSettings(),
      createdAt: DateTime.utc(2026, 10, 26),
      lastChecklistResetKey: date,
      revision: revision,
    );

Future<void> seedPlans(List<WorkoutPlan> plans) => storage.savePlanSyncState(
      storage.getPlanOwnerKey()!,
      {
        'plans': plans.map((p) => p.toMap()).toList(),
        'pending': <String, dynamic>{},
      },
    );

DioException statusError(int status) {
  final request = RequestOptions(path: '/plans/plan-1');
  return DioException(
      requestOptions: request,
      response: Response(
        requestOptions: request,
        statusCode: status,
      ));
}

class FakePlanService extends RemotePlanService {
  List<WorkoutPlan> serverPlans = [];
  Future<List<WorkoutPlan>> Function()? onFetch;
  Future<WorkoutPlan> Function(WorkoutPlan)? onUpdate;
  Future<void> Function(String)? onDelete;
  final List<WorkoutPlan> updates = [];
  int fetches = 0;

  @override
  Future<List<WorkoutPlan>> fetchPlans(
      {List<WorkoutPlan> localPlans = const []}) async {
    fetches++;
    return onFetch == null ? List.from(serverPlans) : onFetch!();
  }

  @override
  Future<WorkoutPlan> updatePlan(WorkoutPlan plan) async {
    updates.add(plan);
    if (onUpdate != null) return onUpdate!(plan);
    final server = serverPlans.firstWhere((p) => p.id == plan.id);
    if (server.revision != plan.revision) throw statusError(409);
    final updated = plan.copyWith(revision: plan.revision + 1);
    serverPlans = [updated];
    return updated;
  }

  @override
  Future<WorkoutPlan?> fetchPlan(String planId) async =>
      serverPlans.isEmpty ? null : serverPlans.first;

  @override
  Future<void> deletePlan(String planId,
      {required int expectedRevision}) async {
    if (onDelete != null) return onDelete!(planId);
    final matching = serverPlans.where((p) => p.id == planId);
    if (matching.isNotEmpty && matching.first.revision != expectedRevision) {
      throw statusError(409);
    }
    serverPlans.removeWhere((p) => p.id == planId);
  }
}
