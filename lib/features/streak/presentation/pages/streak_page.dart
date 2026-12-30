import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/session/current_user.dart';
import '../../../../core/widgets/kairo_card.dart';
import '../../../../core/widgets/kairo_tab_bar.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../dashboard/domain/mascot/mascot_mood.dart';
import '../../../dashboard/domain/today_summary.dart';
import '../../../dashboard/presentation/widgets/mascot/kairo_mascot.dart';
import '../../../tasks/domain/streak.dart';
import '../../../tasks/presentation/bloc/tasks_bloc.dart';
import '../widgets/streak_month.dart';
import '../widgets/week_strip.dart';

/// Hoy › Racha (direction A, "Llama"): the current and best streak on ink
/// with Kairo, this week, and the month calendar. Everything comes from
/// the stored days in [TasksState.streakDays], so it works offline.
class StreakPage extends StatelessWidget {
  const StreakPage({super.key, this.now, this.userId});

  /// Fixed in goldens; otherwise the current time.
  final DateTime? now;
  final String? userId;

  String? get _userId =>
      userId ??
      (getIt.isRegistered<CurrentUser>() ? getIt<CurrentUser>().id : null);

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        bottom: false,
        child: DefaultTextStyle.merge(
          style: TextStyle(color: colors.label),
          child: BlocBuilder<TasksBloc, TasksState>(
            builder: (context, state) {
              final at = now ?? DateTime.now();
              final today = DateTime(at.year, at.month, at.day);
              final me = _userId;
              final summary = TodaySummary.from(
                state.tasks,
                now: at,
                userId: me,
                streakDays: state.streakDays,
              );
              final earned = {
                ...state.streakDays,
                if (me != null) ...Streak.completionDays(state.tasks, me, at),
              }..removeWhere((d) => d.isAfter(today));

              return ListView(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.screenMargin,
                  AppSpacing.spacing12,
                  AppSpacing.screenMargin,
                  math.max(
                    MediaQuery.paddingOf(context).bottom,
                    KairoTabBar.contentPadding(context),
                  ),
                ),
                children: [
                  _Header(onBack: () => context.pop()),
                  const SizedBox(height: AppSpacing.spacing16),
                  _Hero(
                    streak: summary.streak,
                    best: Streak.best(earned),
                    mood: summary.mood(),
                    empty: earned.isEmpty,
                  ),
                  const SizedBox(height: AppSpacing.spacing12),
                  KairoCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            context.l10n.streakThisWeek,
                            style: context.typography.headline,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.spacing12),
                        WeekStrip(
                          week: Streak.week(today),
                          earned: earned,
                          today: today,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.spacing12),
                  KairoCard(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.spacing16,
                      AppSpacing.spacing12,
                      AppSpacing.spacing16,
                      AppSpacing.spacing16,
                    ),
                    child: StreakMonth(
                      earned: earned,
                      milestones: Streak.milestoneDays(earned),
                      counts: me == null
                          ? const {}
                          : Streak.countsByDay(state.tasks, me),
                      today: today,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({
    required this.streak,
    required this.best,
    required this.mood,
    required this.empty,
  });

  final int streak;
  final int best;
  final MascotMood mood;
  final bool empty;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final type = context.typography;
    final l10n = context.l10n;

    final Widget text = empty
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.streakEmptyTitle,
                style: type.title3.copyWith(color: colors.onInk),
              ),
              const SizedBox(height: AppSpacing.spacing4),
              Text(
                l10n.streakEmptyBody,
                style: type.subheadline.copyWith(color: colors.onInkSecondary),
              ),
            ],
          )
        : MergeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ExcludeSemantics(
                      child: Icon(
                        CupertinoIcons.flame_fill,
                        size: 34,
                        color: colors.apricot,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.spacing8),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '$streak',
                          style: type.largeTitle.copyWith(
                            fontSize: 60,
                            height: 1,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -2,
                            color: colors.onInk,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.spacing4),
                Text(
                  l10n.streakDaysInARow(streak),
                  style: type.headline.copyWith(color: colors.onInkSecondary),
                ),
                const SizedBox(height: AppSpacing.spacing4),
                Text(
                  l10n.streakBest(best),
                  style: type.footnote.copyWith(
                    color: colors.lime,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          );

    return KairoCard(
      style: KairoCardStyle.ink,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.spacing20,
        AppSpacing.spacing16,
        AppSpacing.spacing12,
        AppSpacing.spacing16,
      ),
      child: Row(
        children: [
          Expanded(child: text),
          const SizedBox(width: AppSpacing.spacing8),
          ExcludeSemantics(child: KairoMascot(mood: mood, size: 104)),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Row(
      children: [
        Semantics(
          button: true,
          label: MaterialLocalizations.of(context).backButtonTooltip,
          excludeSemantics: true,
          child: Pressable(
            onPressed: onBack,
            child: Container(
              width: AppSpacing.minTouchTarget,
              height: AppSpacing.minTouchTarget,
              decoration: ShapeDecoration(
                color: colors.surface,
                shape: CircleBorder(side: BorderSide(color: colors.separator)),
              ),
              child: Icon(
                CupertinoIcons.chevron_back,
                size: 20,
                color: colors.label,
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.spacing12),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              context.l10n.streakTitle,
              style: context.typography.title1,
            ),
          ),
        ),
      ],
    );
  }
}
