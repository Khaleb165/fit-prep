import 'package:dio/dio.dart';

import '../../data/remote/network/dio_client.dart';
import '../../model/workout_plan.dart';

class RemotePlanService {
  RemotePlanService({
    DioClient? dioClient,
  }) : _dioClient = dioClient ?? DioClient();

  final DioClient _dioClient;

  Future<Map<String, dynamic>> fetchUserProfile() async {
    final response = await _dioClient.planRequest('GET', '/auth/me');
    if (response is! Map || response['user'] is! Map) {
      throw const FormatException('Server did not return a profile.');
    }
    return Map<String, dynamic>.from(response['user'] as Map);
  }

  Future<List<WorkoutPlan>> fetchPlans({
    List<WorkoutPlan> localPlans = const <WorkoutPlan>[],
  }) async {
    final response = await _dioClient.planRequest('GET', '/plans');
    final data = response is Response ? response.data : response;
    if (data is! Map || data['plans'] is! List) {
      throw const FormatException('Server did not return plans.');
    }
    final rawPlans = data['plans'] as List;

    return rawPlans.map((rawPlan) {
      final json = _validatedPlanJson(rawPlan);
      final localPlan = _localPlanById(localPlans, json['id']?.toString());
      return WorkoutPlan.fromApiJson(json, localFallback: localPlan);
    }).toList();
  }

  Future<WorkoutPlan> createPlan(WorkoutPlan plan) async {
    final response =
        await _dioClient.planRequest('POST', '/plans', data: plan.toApiJson());
    final json = _planJsonFrom(response);
    _validateScheduleAcknowledgement(json);
    return WorkoutPlan.fromApiJson(json, localFallback: plan);
  }

  Future<WorkoutPlan> updatePlan(WorkoutPlan plan) async {
    final response =
        await _dioClient.planRequest('PATCH', '/plans/${plan.id}', data: {
      ...plan.toApiJson(),
      'expected_revision': plan.revision,
    });
    final json = _planJsonFrom(response);
    _validateScheduleAcknowledgement(json);
    return WorkoutPlan.fromApiJson(json, localFallback: plan);
  }

  Future<void> deletePlan(String planId,
      {required int expectedRevision}) async {
    try {
      await _dioClient.planRequest(
          'DELETE', '/plans/$planId?expected_revision=$expectedRevision');
    } on DioException catch (error) {
      if (error.response?.statusCode != 404) rethrow;
    }
  }

  Future<WorkoutPlan?> fetchPlan(String planId) async {
    try {
      return WorkoutPlan.fromApiJson(_planJsonFrom(
        await _dioClient.planRequest('GET', '/plans/$planId'),
      ));
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) return null;
      rethrow;
    }
  }

  Map<String, dynamic> _planJsonFrom(dynamic response) {
    if (response is Map<String, dynamic> && response['plan'] is Map) {
      return _validatedPlanJson(response['plan']);
    }

    throw const FormatException('Server did not return a plan.');
  }

  Map<String, dynamic> _validatedPlanJson(dynamic raw) {
    if (raw is! Map ||
        raw['id'] is! String ||
        (raw['id'] as String).isEmpty ||
        raw['items'] is! List ||
        raw['revision'] is! int ||
        (raw['revision'] as int) < 0 ||
        raw['completion_date'] is! String) {
      throw const FormatException(
          'Server did not return a versioned, dated plan.');
    }
    return Map<String, dynamic>.from(raw);
  }

  void _validateScheduleAcknowledgement(Map<String, dynamic> json) {
    final days = json['workout_days'];
    final dates = json['skip_dates'];
    if (days is! List ||
        days.any((day) => day is! int || day < 1 || day > 7) ||
        dates is! List ||
        dates.any((date) => date is! String)) {
      throw const FormatException(
          'Server did not acknowledge the reminder schedule.');
    }
  }

  WorkoutPlan? _localPlanById(List<WorkoutPlan> plans, String? id) {
    if (id == null) {
      return null;
    }

    for (final plan in plans) {
      if (plan.id == id) {
        return plan;
      }
    }

    return null;
  }
}
