import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/size_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/delete_background.dart';
import '../plan_detail_page.dart';
import '../../view_model/plan_provider.dart';
import '../../model/workout_plan.dart';

class PlansTab extends StatelessWidget {
  const PlansTab({super.key});

  @override
  Widget build(BuildContext context) {
    ScreenSize().init(context);
    final provider = context.watch<PlanProvider>();
    final plans = provider.plans;
    return Column(
      children: [
        if (provider.isSyncing) const LinearProgressIndicator(minHeight: 2),
        if (provider.syncError != null || provider.pendingCount > 0)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Row(children: [
              Expanded(
                  child: Text(
                provider.syncError ??
                    '${provider.pendingCount} change(s) waiting to sync.',
                style: const TextStyle(color: AppColors.textSecondary),
              )),
              TextButton(
                onPressed: provider.isSyncing
                    ? null
                    : () => provider.conflicts.isNotEmpty
                        ? _reviewConflict(context, provider)
                        : provider.refreshFromBackend(),
                child: Text(provider.conflicts.isNotEmpty ? 'Review' : 'Retry'),
              ),
            ]),
          ),
        Expanded(
            child: RefreshIndicator(
          onRefresh: provider.refreshFromBackend,
          child: _buildPlans(context, plans, provider),
        )),
      ],
    );
  }

  Widget _buildPlans(
      BuildContext context, List<WorkoutPlan> plans, PlanProvider provider) {
    if (plans.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 64),
            child: Text(
              provider.isSyncing
                  ? 'Loading your plans…'
                  : provider.syncError != null
                      ? 'No saved plans on this device yet. Pull down to retry.'
                      : 'Your workout plans will show up here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: getProportionateScreenHeight(18),
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          )
        ],
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
      itemCount: plans.length,
      separatorBuilder: (_, __) =>
          SizedBox(height: getProportionateScreenHeight(14)),
      itemBuilder: (context, index) {
        final plan = plans[index];

        return Dismissible(
          key: ValueKey(plan.id),
          direction: DismissDirection.horizontal,
          background: const DeleteBackground(
            alignment: Alignment.centerLeft,
          ),
          secondaryBackground: const DeleteBackground(
            alignment: Alignment.centerRight,
          ),
          onDismissed: (_) async {
            await context.read<PlanProvider>().deletePlan(plan.id);

            if (!context.mounted) {
              return;
            }

            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('${plan.title} deleted.'),
              ),
            );
          },
          child: SizedBox(
            width: double.infinity,
            child: Material(
              color: AppColors.cardWhite,
              elevation: 2,
              shadowColor: AppColors.textSecondary.withAlpha(20),
              borderRadius: BorderRadius.circular(24),
              child: InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => PlanDetailPage(plan: plan),
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        plan.title,
                        style: TextStyle(
                          fontSize: getProportionateScreenHeight(18),
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      SizedBox(height: getProportionateScreenHeight(8)),
                      Text(
                        '${plan.reminderSettings.periodLabel} • ${plan.reminderSettings.formatTime(context)}',
                        style: TextStyle(
                          fontSize: getProportionateScreenHeight(14),
                          color: AppColors.textSecondary,
                        ),
                      ),
                      SizedBox(height: getProportionateScreenHeight(6)),
                      Text(
                        '${plan.items.length} items • Reminder ${plan.reminderSettings.reminderLabel}',
                        style: TextStyle(
                          fontSize: getProportionateScreenHeight(13),
                          color: AppColors.deepBlue,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _reviewConflict(
      BuildContext context, PlanProvider provider) async {
    final id = provider.conflicts.keys.first;
    final server = provider.conflicts[id];
    final keepLocal = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(provider.getPlanById(id)?.title ?? 'Plan changed'),
        content: Text(provider.isDeletionConflict(id)
            ? 'This plan changed on another device after you deleted it. Keep the server version or confirm deletion.'
            : server == null
                ? 'This plan was deleted on another device. Your local copy is kept until you accept the deletion.'
                : 'This plan changed on another device. Choose which version to keep.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Later')),
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(
                  server == null ? 'Accept deletion' : 'Use server version')),
          if (server != null)
            TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(provider.isDeletionConflict(id)
                    ? 'Delete plan'
                    : 'Keep my changes')),
        ],
      ),
    );
    if (keepLocal == null || !context.mounted) return;
    try {
      await provider.resolveConflict(id, keepLocal: keepLocal);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text(
                  'Could not resolve this change. Try again when connected.')),
        );
      }
    }
  }
}
