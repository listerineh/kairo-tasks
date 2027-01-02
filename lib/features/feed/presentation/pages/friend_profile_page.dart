import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/kairo_button.dart';
import '../../../../core/widgets/kairo_loader.dart';
import '../../../../core/widgets/kairo_round_button.dart';
import '../../../../core/widgets/offline_state.dart';
import '../../../social/domain/entities/friend.dart';
import '../../../social/presentation/bloc/social_bloc.dart';
import '../../../social/presentation/widgets/social_sheets.dart';
import '../../domain/entities/feed_item.dart';
import '../bloc/person_bloc.dart';
import '../widgets/person_header.dart';
import '../widgets/person_profile.dart';

/// `/social/person/<id>`: a friend's profile. Its social bloc comes from
/// `SocialScope`.
class FriendProfilePage extends StatelessWidget {
  const FriendProfilePage({required this.id, super.key});

  final String id;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => getIt<PersonBloc>(),
    child: FriendProfileView(id: id),
  );
}

class FriendProfileView extends StatelessWidget {
  const FriendProfileView({required this.id, this.now, super.key});

  final String id;

  /// Fixed in goldens; otherwise the current time.
  final DateTime? now;

  @override
  Widget build(BuildContext context) => PersonOpener(
    id: id,
    child: BlocListener<PersonBloc, PersonState>(
      // They accepted me a moment ago, and my list does not have them yet.
      listenWhen: (a, b) => a.person == null && b.person != null,
      listener: (context, _) {
        final social = context.read<SocialBloc>();
        if (!social.state.friends.any((f) => f.id == id)) {
          social.add(const SocialRefreshed());
        }
      },
      child: BlocBuilder<SocialBloc, SocialState>(
        builder: (context, social) => BlocBuilder<PersonBloc, PersonState>(
          buildWhen: (a, b) => a.status != b.status,
          builder: (context, state) {
            final friend = social.friends.where((f) => f.id == id).firstOrNull;
            if (friend == null || state.status == PersonStatus.gone) {
              return _NotYet(status: state.status);
            }
            return _profile(context, friend, social.friends);
          },
        ),
      ),
    ),
  );

  Widget _profile(BuildContext context, Friend friend, List<Friend> friends) =>
      PersonProfile(
        who: FeedActor(
          id: friend.id,
          displayName: friend.displayName,
          username: friend.username,
          avatarUrl: friend.avatarUrl,
          color: friend.color,
        ),
        now: now,
        tones: {for (final f in friends) f.id: ?f.color},
        onBack: () => context.pop(),
        onPhotos: () =>
            context.push('/social/person/$id/photos', extra: friend.name),
        action: PersonHeaderAction(
          icon: CupertinoIcons.ellipsis,
          label: context.l10n.moreOptionsFor(friend.name),
          onPressed: () => openFriendSheet(context, friend),
        ),
      );
}

/// Without a person to show: on its way, out of reach, or not there for me.
class _NotYet extends StatelessWidget {
  const _NotYet({required this.status});

  final PersonStatus status;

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
                PersonStatus.loading ||
                PersonStatus.ready => const KairoLoader(),
                PersonStatus.offline => const OfflineState(),
                // The same words whatever the reason.
                PersonStatus.gone => EmptyState(
                  icon: CupertinoIcons.person_crop_circle,
                  title: l10n.personGone,
                ),
                PersonStatus.failure => EmptyState(
                  icon: CupertinoIcons.exclamationmark_triangle,
                  title: l10n.personLoadError,
                  action: KairoButton(
                    label: l10n.tryAgain,
                    variant: KairoButtonVariant.tinted,
                    onPressed: () =>
                        context.read<PersonBloc>().add(const PersonRefreshed()),
                  ),
                ),
              },
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenMargin,
                vertical: AppSpacing.spacing12,
              ),
              child: KairoRoundButton(
                icon: CupertinoIcons.chevron_back,
                label: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => context.pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
