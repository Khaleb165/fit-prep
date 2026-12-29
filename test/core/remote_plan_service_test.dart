import 'package:fit_prep/core/services/remote_plan_service.dart';
import 'package:fit_prep/data/remote/network/dio_client.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/plan_test_support.dart';

class RecordingClient extends DioClient {
  RecordingClient() : super.internal();
  Object? result;
  Object? payload;
  @override
  Future<dynamic> planRequest(String method, String path,
      {Object? data}) async {
    payload = data;
    return result;
  }
}

void main() {
  test('an incomplete acknowledgement cannot discard a pending edit', () async {
    final client = RecordingClient()
      ..result = {
        'plan': {'id': 'plan-1'}
      };
    await expectLater(
        RemotePlanService(dioClient: client).updatePlan(testPlan()),
        throwsA(isA<FormatException>()));
  });

  test('update without schedule acknowledgement is rejected', () async {
    final plan = testPlan();
    final oldResponse = {...plan.toApiJson()}
      ..remove('workout_days')
      ..remove('skip_dates');
    final client = RecordingClient()
      ..result = {
        'plan': {...oldResponse, 'id': plan.id, 'revision': 1}
      };
    await expectLater(RemotePlanService(dioClient: client).updatePlan(plan),
        throwsA(isA<FormatException>()));
  });

  test('malformed fetch fails instead of clearing a saved list', () async {
    final client = RecordingClient()..result = {'message': 'not plans'};
    await expectLater(RemotePlanService(dioClient: client).fetchPlans(),
        throwsA(isA<FormatException>()));
  });

  test('update sends the completion date and server revision', () async {
    final plan = testPlan(checked: true, revision: 7);
    final client = RecordingClient()
      ..result = {
        'plan': {
          ...plan.toApiJson(),
          'id': plan.id,
          'revision': 8,
        }
      };
    final updated = await RemotePlanService(dioClient: client).updatePlan(plan);
    expect((client.payload as Map)['completion_date'], '2026-10-27');
    expect((client.payload as Map)['expected_revision'], 7);
    expect(updated.revision, 8);
  });
}
