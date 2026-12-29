import 'workout_plan.dart';

/// The exact dated edit is retained until the server acknowledges it.
class PendingPlanChange {
  const PendingPlanChange(
      {required this.sequence, this.plan, this.deleteRevision});

  final int sequence;
  final int? deleteRevision;
  final WorkoutPlan? plan; // null is a durable deletion tombstone.

  Map<String, dynamic> toMap() => {
        'sequence': sequence,
        'plan': plan?.toMap(),
        'deleteRevision': deleteRevision,
      };

  factory PendingPlanChange.fromMap(Map<dynamic, dynamic> map) =>
      PendingPlanChange(
        sequence: map['sequence'] as int,
        deleteRevision: map['deleteRevision'] as int?,
        plan:
            map['plan'] is Map ? WorkoutPlan.fromMap(map['plan'] as Map) : null,
      );
}
