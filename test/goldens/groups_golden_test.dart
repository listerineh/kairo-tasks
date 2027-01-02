import 'package:dartz/dartz.dart' show Right;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kairotasks/features/goals/domain/entities/goal.dart';
import 'package:kairotasks/features/groups/domain/entities/group.dart';
import 'package:kairotasks/features/groups/domain/services/link_sharer.dart';
import 'package:kairotasks/features/groups/presentation/cubit/join_group_cubit.dart';
import 'package:kairotasks/features/groups/presentation/pages/group_page.dart';
import 'package:kairotasks/features/groups/presentation/widgets/group_form_sheet.dart';
import 'package:kairotasks/features/groups/presentation/widgets/group_invite_sheet.dart';
import 'package:kairotasks/features/groups/presentation/widgets/group_member_sheet.dart';
import 'package:kairotasks/features/groups/presentation/widgets/join_group_sheet.dart';

import '../features/groups/fakes.dart';
import '../features/groups/pump_group.dart';
import '../helpers/golden.dart';

class _NoSharer implements LinkSharer {
  @override
  Future<void> share(String text, {Rect? origin}) async {}
}

void main() {
  FakeGroups groups(GroupRole role) =>
      FakeGroups()..detail = Right(casaFor(role));

  Widget sheet(Widget child) => Scaffold(
    body: Padding(padding: const EdgeInsets.only(top: 20), child: child),
  );

  goldenTest(
    'group_page_owner',
    size: const Size(390, 760),
    builder: (context) => withGroup(
      context,
      repo: groups(GroupRole.owner),
      child: const GroupView(),
    ),
  );

  goldenTest(
    'group_page_member',
    size: const Size(390, 760),
    builder: (context) => withGroup(
      context,
      repo: groups(GroupRole.member),
      child: const GroupView(),
    ),
  );

  goldenTest(
    'group_gone',
    size: const Size(390, 420),
    builder: (context) =>
        withGroup(context, repo: FakeGroups(), child: const GroupView()),
  );

  goldenTest(
    'group_member_sheet',
    size: const Size(390, 620),
    builder: (context) => withGroup(
      context,
      repo: groups(GroupRole.owner),
      child: sheet(
        GroupMemberSheet(
          memberId: 'luis',
          controller: ScrollController(),
          onProfile: () {},
        ),
      ),
    ),
  );

  goldenTest(
    'group_invite_sheet',
    size: const Size(390, 560),
    builder: (context) => withGroup(
      context,
      repo: groups(GroupRole.owner),
      child: sheet(
        GroupInviteSheet(controller: ScrollController(), sharer: _NoSharer()),
      ),
    ),
  );

  goldenTest(
    'group_join_sheet',
    size: const Size(390, 480),
    builder: (context) => withGroup(
      context,
      repo: FakeGroups(),
      child: BlocProvider(
        create: (_) => JoinGroupCubit(
          FakeGroups()
            ..previewed = const Right(
              GroupPreview(
                name: 'Coro',
                tone: GoalTone.iris,
                people: 7,
                friends: ['Ana', 'Luis'],
              ),
            ),
        )..look('a' * 32),
        child: sheet(JoinGroupSheet(controller: ScrollController())),
      ),
    ),
  );

  goldenTest(
    'group_form_sheet',
    size: const Size(390, 480),
    builder: (context) => withGroup(
      context,
      repo: FakeGroups(),
      child: sheet(
        GroupFormSheet(
          controller: ScrollController(),
          save: (_, _) async => null,
          group: casa,
        ),
      ),
    ),
  );
}
