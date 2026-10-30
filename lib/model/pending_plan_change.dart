import 'workout_plan.dart';

/// The exact dated edit is retained until the server acknowledges it.
class PendingPlanChange {
  const PendingPlanChange({required this.sequence, this.plan});

  final int sequence;
  final WorkoutPlan? plan; // null is a durable deletion tombstone.

  Map<String, dynamic> toMap() => {
        'sequence': sequence,
        'plan': plan?.toMap(),
      };

  factory PendingPlanChange.fromMap(Map<dynamic, dynamic> map) =>
      PendingPlanChange(
        sequence: map['sequence'] as int,
        plan:
            map['plan'] is Map ? WorkoutPlan.fromMap(map['plan'] as Map) : null,
      );
}
