import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/kairo_sheet.dart';
import '../../../tasks/presentation/widgets/task_form_sheet.dart';
import '../../domain/entities/friend.dart';
import '../bloc/social_bloc.dart';
import 'add_friend_sheet.dart';
import 'friend_sheet.dart';

// Sheets live on the root navigator, above the tab's blocs, so they are
// handed the bloc.

void openAddFriendSheet(BuildContext context) {
  final bloc = context.read<SocialBloc>();
  unawaited(
    showKairoSheet<void>(
      context: context,
      detents: const [KairoSheetDetent.large],
      builder: (context, controller) => BlocProvider.value(
        value: bloc,
        child: AddFriendSheet(controller: controller),
      ),
    ).whenComplete(() => bloc.add(const SocialSearchChanged(''))),
  );
}

void openFriendSheet(BuildContext context, Friend friend) {
  final bloc = context.read<SocialBloc>();
  final pageContext = context;
  unawaited(
    showKairoSheet<void>(
      context: context,
      detents: const [KairoSheetDetent.medium, KairoSheetDetent.large],
      builder: (context, controller) => BlocProvider.value(
        value: bloc,
        child: FriendSheet(
          friendId: friend.id,
          controller: controller,
          onCreateTask: () =>
              unawaited(showTaskForm(pageContext, initialFriendId: friend.id)),
        ),
      ),
    ),
  );
}
