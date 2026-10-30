import 'dart:async';

import 'package:fit_prep/core/services/remote_preset_service.dart';
import 'package:fit_prep/model/preset_data.dart';
import 'package:fit_prep/model/workout_plan.dart';
import 'package:fit_prep/view/home_screen.dart';
import 'package:fit_prep/view_model/plan_provider.dart';
import 'package:fit_prep/view_model/preset_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:provider/provider.dart';

import '../support/plan_test_support.dart';

class EmptyPresets extends RemotePresetService {
  @override
  Future<FitnessPresetData> fetchFitnessPresets() async =>
      FitnessPresetData(gymEssentials: [], healthySnacks: []);
}

void main() {
  testWidgets('Plans opens immediately with cached data while backend waits',
      (tester) async {
    final directory = await tester.runAsync(openTestStorage);
    await tester.runAsync(() => seedPlans([testPlan()]));
    final response = Completer<List<WorkoutPlan>>();
    final remote = FakePlanService()..onFetch = () => response.future;
    final provider = PlanProvider(
      storage: storage,
      remotePlanService: remote,
      autoSync: false,
      clock: () => DateTime.utc(2026, 10, 27, 12),
      syncNotifications: (_) async {},
    );
    final presets = PresetProvider(service: EmptyPresets());
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: provider),
        ChangeNotifierProvider.value(value: presets),
      ],
      child: const MaterialApp(home: HomePage()),
    ));
    await tester.tap(find.text('Plans'));
    await tester.pump();
    expect(find.text('Saved plan'), findsOneWidget);
    expect(provider.isSyncing, isTrue);
    expect(response.isCompleted, isFalse);
    // Navigating away remains responsive while the request is pending.
    await tester.tap(find.text('Home'));
    await tester.pump();
    expect(find.text('Hello, user-a!'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    provider.dispose();
    response.complete([testPlan()]);
    await tester.pump();
    presets.dispose();
    await tester.runAsync(() async {
      await Hive.close();
      await directory!.delete(recursive: true);
    });
  });
}
