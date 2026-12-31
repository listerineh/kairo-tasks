import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/grouped_section.dart';
import '../../../../core/widgets/kairo_button.dart';
import '../../../../core/widgets/kairo_large_title_scaffold.dart';
import '../../../../core/widgets/kairo_loader.dart';
import '../../../../core/widgets/offline_state.dart';
import '../../../../core/widgets/online_builder.dart';
import '../../../social/domain/entities/person.dart';
import '../../../social/presentation/widgets/person_avatar.dart';
import '../cubit/blocked_people_cubit.dart';

/// Yo › Cuenta › Personas bloqueadas: who I blocked, and undoing it.
class BlockedPeoplePage extends StatelessWidget {
  const BlockedPeoplePage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return BlocConsumer<BlockedPeopleCubit, BlockedPeopleState>(
      listenWhen: (a, b) => b.failures > a.failures,
      listener: (context, _) => ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(l10n.socialActionFailed),
            behavior: SnackBarBehavior.floating,
          ),
        ),
      builder: (context, state) => KairoLargeTitleScaffold(
        title: l10n.blockedPeople,
        slivers: [
          switch (state.status) {
            BlockedPeopleStatus.loading => const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: KairoLoader()),
            ),
            BlockedPeopleStatus.offline => const SliverFillRemaining(
              hasScrollBody: false,
              child: OfflineState(),
            ),
            BlockedPeopleStatus.failure => SliverToBoxAdapter(
              child: EmptyState(
                icon: CupertinoIcons.exclamationmark_triangle,
                title: l10n.blockedLoadError,
                action: KairoButton(
                  label: l10n.tryAgain,
                  variant: KairoButtonVariant.tinted,
                  onPressed: () =>
                      unawaited(context.read<BlockedPeopleCubit>().load()),
                ),
              ),
            ),
            BlockedPeopleStatus.ready when state.people.isEmpty =>
              SliverToBoxAdapter(
                child: EmptyState(
                  icon: CupertinoIcons.person_2,
                  title: l10n.blockedEmptyTitle,
                  message: l10n.blockedEmptyHint,
                ),
              ),
            BlockedPeopleStatus.ready => SliverToBoxAdapter(
              child: GroupedSection(
                footer: l10n.blockedFooter,
                separatorInset: 72,
                children: [
                  for (final person in state.people)
                    _BlockedRow(person: person, busyId: state.busyId),
                ],
              ),
            ),
          },
        ],
      ),
    );
  }
}

class _BlockedRow extends StatelessWidget {
  const _BlockedRow({required this.person, required this.busyId});

  final Person person;
  final String? busyId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final username = person.username;
    final who = Row(
      children: [
        PersonAvatar(
          id: person.id,
          name: person.name,
          imageUrl: person.avatarUrl,
        ),
        const SizedBox(width: AppSpacing.spacing12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                person.name,
                style: context.typography.headline.copyWith(
                  color: context.appColors.label,
                ),
              ),
              if (username != null && username.isNotEmpty)
                Text(
                  '@$username',
                  style: context.typography.footnote.copyWith(
                    color: context.appColors.labelSecondary,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
    final button = OnlineBuilder(
      builder: (context, online) => Semantics(
        label: person.name,
        child: KairoButton(
          label: online ? l10n.unblock : l10n.needsConnection,
          variant: KairoButtonVariant.tinted,
          loading: busyId == person.id,
          onPressed: online && busyId == null
              ? () => unawaited(
                  context.read<BlockedPeopleCubit>().unblock(person),
                )
              : null,
        ),
      ),
    );
    // With large text the button goes under the name instead of squeezing it.
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: large
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                who,
                const SizedBox(height: AppSpacing.spacing8),
                button,
              ],
            )
          : Row(
              children: [
                Expanded(child: who),
                const SizedBox(width: AppSpacing.spacing8),
                button,
              ],
            ),
    );
  }
}
