import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/grouped_section.dart';
import '../../../../core/widgets/kairo_button.dart';
import '../../../../core/widgets/kairo_card.dart';
import '../../../../core/widgets/kairo_loader.dart';
import '../../../../core/widgets/kairo_round_button.dart';
import '../../../../core/widgets/offline_state.dart';
import '../../../../core/widgets/online_builder.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../dashboard/domain/today_summary.dart';
import '../../../dashboard/presentation/widgets/mascot/kairo_mascot.dart';
import '../../../feed/domain/entities/feed_item.dart';
import '../../../feed/presentation/bloc/person_bloc.dart';
import '../../../feed/presentation/widgets/person_header.dart';
import '../../../feed/presentation/widgets/person_profile.dart';
import '../../../tasks/presentation/bloc/tasks_bloc.dart';
import '../../../tasks/presentation/widgets/sync_status_pill.dart';
import '../../domain/entities/profile.dart';
import '../cubit/profile_cubit.dart';
import '../widgets/activity_visibility_sheet.dart';
import '../widgets/edit_profile_sheet.dart';
import '../widgets/kairo_lines.dart';

/// Yo (docs/engineering/design-system.md § Yo): my profile, with Kairo and
/// Metas, and the settings behind a gear.
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider(create: (_) => getIt<ProfileCubit>()..load()),
      BlocProvider(create: (_) => getIt<PersonBloc>()),
    ],
    child: const ProfileView(),
  );
}

class ProfileView extends StatelessWidget {
  const ProfileView({super.key, this.now});

  /// Fixed in goldens; otherwise the current time.
  final DateTime? now;

  static void _openSettings(BuildContext context) =>
      context.push('/profile/settings');

  @override
  Widget build(BuildContext context) => MultiBlocListener(
    listeners: [
      BlocListener<AuthBloc, AuthState>(
        listenWhen: (a, b) => b.status == AuthStatus.unauthenticated,
        listener: (context, _) => context.go('/login'),
      ),
      BlocListener<ProfileCubit, ProfileState>(
        listenWhen: (a, b) => a.updateFailed != b.updateFailed,
        listener: (context, _) => ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(context.l10n.settingSaveFailed),
              behavior: SnackBarBehavior.floating,
            ),
          ),
      ),
    ],
    child: BlocBuilder<ProfileCubit, ProfileState>(
      builder: (context, state) {
        final profile = state.profile;
        return profile == null || state.status != ProfileStatus.ready
            ? _NoProfile(status: state.status)
            : PersonOpener(
                id: profile.id,
                child: OnlineBuilder(
                  builder: (context, online) =>
                      _content(context, profile, online: online),
                ),
              );
      },
    ),
  );

  Widget _content(
    BuildContext context,
    Profile profile, {
    required bool online,
  }) => BlocBuilder<TasksBloc, TasksState>(
    builder: (context, tasks) {
      final l10n = context.l10n;
      // The same streak as in Hoy.
      final summary = TodaySummary.from(
        tasks.tasks,
        now: now ?? DateTime.now(),
        userId: profile.id,
        streakDays: tasks.streakDays,
      );
      return PersonProfile(
        who: FeedActor(
          id: profile.id,
          displayName: profile.displayName,
          username: profile.username,
          avatarUrl: profile.avatarUrl,
          color: profile.color,
          isMe: true,
        ),
        now: now,
        streak: summary.streak,
        onStreak: () => context.push('/dashboard/streak'),
        // Editing needs the network.
        onWho: online ? () => openEditProfile(context) : null,
        onPhotos: () => context.push('/profile/photos'),
        onRefresh: () => context.read<ProfileCubit>().load(),
        action: PersonHeaderAction(
          icon: CupertinoIcons.gear,
          label: l10n.settingsTitle,
          onPressed: () => _openSettings(context),
        ),
        between: [
          const SyncStatusPill(),
          _KairoRow(now: now, summary: summary),
          const SizedBox(height: AppSpacing.spacing12),
          GroupedSection(
            margin: 0,
            children: [
              GroupedRow(
                leading: const Icon(CupertinoIcons.flag),
                title: l10n.goalsTitle,
                subtitle: l10n.goalsRowSubtitle,
                showChevron: true,
                onTap: () => context.push('/dashboard/goals'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.spacing16),
        ],
        underActivity: _WhoSees(
          value: profile.activityVisibility,
          onTap: online ? () => openActivityVisibility(context) : null,
        ),
      );
    },
  );
}

/// Before my profile arrives; the settings, with the way out, stay at hand.
class _NoProfile extends StatelessWidget {
  const _NoProfile({required this.status});

  final ProfileStatus status;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      backgroundColor: context.appColors.background,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Center(
              child: switch (status) {
                ProfileStatus.failure => EmptyState(
                  icon: CupertinoIcons.exclamationmark_triangle,
                  title: l10n.profileLoadError,
                  action: KairoButton(
                    label: l10n.tryAgain,
                    variant: KairoButtonVariant.tinted,
                    onPressed: () => context.read<ProfileCubit>().load(),
                  ),
                ),
                ProfileStatus.offline => const OfflineState(),
                _ => const KairoLoader(),
              },
            ),
            Align(
              alignment: AlignmentDirectional.topEnd,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screenMargin,
                  vertical: AppSpacing.spacing12,
                ),
                child: KairoRoundButton(
                  icon: CupertinoIcons.gear,
                  label: l10n.settingsTitle,
                  onPressed: () => ProfileView._openSettings(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Tus amigos ven solo cuántas", and the way to change it.
class _WhoSees extends StatelessWidget {
  const _WhoSees({required this.value, required this.onTap});

  final ActivityVisibility value;

  /// Null while offline: it needs the network.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.appColors;
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: Pressable(
        onPressed: onTap,
        pressedScale: 0.98,
        child: Container(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.spacing4),
          child: Row(
            children: [
              Icon(CupertinoIcons.eye, size: 18, color: colors.labelSecondary),
              const SizedBox(width: AppSpacing.spacing8),
              Expanded(
                child: Text(
                  switch (value) {
                    ActivityVisibility.details => l10n.personShareDetails,
                    ActivityVisibility.counts => l10n.personShareCounts,
                    ActivityVisibility.none => l10n.personShareNone,
                  },
                  style: context.typography.subheadline.copyWith(
                    color: colors.labelSecondary,
                  ),
                ),
              ),
              if (onTap != null)
                Icon(
                  CupertinoIcons.chevron_forward,
                  size: 16,
                  color: colors.labelTertiary,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kairo's row: a small Kairo in today's mood and what he'd say, opening
/// his page.
class _KairoRow extends StatelessWidget {
  const _KairoRow({required this.summary, this.now});

  final TodaySummary summary;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final mood = summary.mood();
    return Semantics(
      button: true,
      label: 'Kairo',
      hint: kairoLine(context, mood, now: now),
      excludeSemantics: true,
      child: Pressable(
        onPressed: () => context.push('/profile/kairo'),
        child: KairoCard(
          padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
          child: Row(
            children: [
              IgnorePointer(
                child: KairoMascot(
                  mood: mood,
                  progress: summary.progress,
                  size: 72,
                ),
              ),
              const SizedBox(width: AppSpacing.spacing8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Kairo', style: context.typography.headline),
                    Text(
                      kairoLine(context, mood, now: now),
                      style: context.typography.footnote.copyWith(
                        color: colors.labelSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                CupertinoIcons.chevron_forward,
                size: 16,
                color: colors.labelTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
