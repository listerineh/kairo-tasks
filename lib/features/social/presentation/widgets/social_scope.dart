import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/di/injection.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../bloc/social_bloc.dart';
import '../cubit/friends_focus_cubit.dart';

/// Friends, requests and "En foco" for the whole Muro tab: the Muro and
/// Amigos share them, so each person's channel is joined once and each
/// notice shows once.
class SocialScope extends StatelessWidget {
  const SocialScope({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => MultiBlocProvider(
    providers: [
      BlocProvider(
        create: (_) => getIt<SocialBloc>()..add(const SocialStarted()),
      ),
      BlocProvider(create: (_) => getIt<FriendsFocusCubit>()),
    ],
    child: MultiBlocListener(
      listeners: [
        BlocListener<SocialBloc, SocialState>(
          // "En foco" follows whoever is a friend now.
          listenWhen: (a, b) => a.friends != b.friends,
          listener: (context, social) => context
              .read<FriendsFocusCubit>()
              .watch([for (final f in social.friends) f.id]),
        ),
        BlocListener<SocialBloc, SocialState>(
          listenWhen: (a, b) => a.noticeCount != b.noticeCount,
          listener: _showNotice,
        ),
      ],
      child: child,
    ),
  );

  static void _showNotice(BuildContext context, SocialState state) {
    final l10n = context.l10n;
    final text = switch (state.notice) {
      SocialNotice.requestSent => l10n.friendRequestSent,
      SocialNotice.requestAccepted => l10n.friendRequestAccepted,
      SocialNotice.requestDeclined => l10n.requestDeclined,
      SocialNotice.friendRemoved => l10n.friendRemoved,
      SocialNotice.nudged => l10n.nudgeSent,
      SocialNotice.nudgedRecently => l10n.nudgedRecently,
      SocialNotice.failed => l10n.socialActionFailed,
      null => null,
    };
    if (text == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
      );
  }
}
