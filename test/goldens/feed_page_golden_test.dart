import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kairotasks/core/errors/failures.dart';
import 'package:kairotasks/core/widgets/kairo_sheet.dart';
import 'package:kairotasks/features/feed/domain/entities/feed_item.dart';
import 'package:kairotasks/features/feed/domain/entities/reaction.dart';
import 'package:kairotasks/features/feed/presentation/bloc/feed_bloc.dart';
import 'package:kairotasks/features/feed/presentation/cubit/reactors_cubit.dart';
import 'package:kairotasks/features/feed/presentation/pages/feed_screen.dart';
import 'package:kairotasks/features/feed/presentation/widgets/feed_card.dart';
import 'package:kairotasks/features/feed/presentation/widgets/reaction_tray.dart';
import 'package:kairotasks/features/feed/presentation/widgets/reactors_sheet.dart';
import 'package:kairotasks/features/profile/domain/entities/profile.dart';
import 'package:kairotasks/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:kairotasks/features/social/domain/entities/friend.dart';
import 'package:kairotasks/features/social/domain/entities/person.dart';
import 'package:kairotasks/features/social/presentation/bloc/social_bloc.dart';
import 'package:kairotasks/features/social/presentation/cubit/friends_focus_cubit.dart';
import 'package:kairotasks/features/tasks/presentation/bloc/tasks_bloc.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/golden.dart';
import '../helpers/mocks.dart';

class _MockFeedBloc extends MockBloc<FeedEvent, FeedState>
    implements FeedBloc {}

class _MockReactorsCubit extends MockCubit<ReactorsState>
    implements ReactorsCubit {}

class _MockSocialBloc extends MockBloc<SocialEvent, SocialState>
    implements SocialBloc {}

class _MockProfileCubit extends MockCubit<ProfileState>
    implements ProfileCubit {}

void main() {
  final now = DateTime(2026, 12, 31, 18);
  const ana = FeedActor(id: 'ana', displayName: 'Ana Torres');
  const leo = FeedActor(id: 'leo', displayName: 'Leo');
  const me = FeedActor(id: 'me', displayName: 'Sebas', isMe: true);
  final today = DateTime(2026, 12, 31);

  final items = <FeedItem>[
    TaskItem(
      id: '1',
      actor: ana,
      at: now.subtract(const Duration(minutes: 12)),
      day: today,
      title: 'Water the plants',
      goalTitle: 'A home I like',
      reactions: const CardReactions(
        others: 4,
        kinds: [ReactionKind.paw, ReactionKind.cheer, ReactionKind.love],
        name: 'Leo',
      ),
    ),
    StreakItem(
      id: '2',
      actor: leo,
      at: now.subtract(const Duration(hours: 2)),
      day: today,
      days: 30,
      reactions: const CardReactions(
        mine: ReactionKind.power,
        others: 2,
        kinds: [ReactionKind.paw, ReactionKind.rest],
      ),
    ),
    DayItem(
      id: '3',
      actor: me,
      at: now,
      day: today,
      tasks: 5,
      goals: 1,
      reactions: const CardReactions(
        others: 1,
        kinds: [ReactionKind.love],
        name: 'Ana Torres',
      ),
    ),
    GoalItem(
      id: '4',
      actor: leo,
      at: DateTime(2026, 12, 30, 20),
      day: DateTime(2026, 12, 30),
      title: 'Run 5K',
    ),
  ];
  const friends = [
    Friend(id: 'ana', displayName: 'Ana Torres', color: '#C26A3D'),
    Friend(id: 'leo', displayName: 'Leo', color: '#3F6FA8'),
  ];
  const request = FriendRequest(
    id: 'r1',
    from: Person(id: 'mateo', displayName: 'Mateo', username: 'mateo'),
  );

  Widget page(BuildContext context, FeedState state, SocialState people) {
    final feed = _MockFeedBloc();
    when(() => feed.state).thenReturn(state);
    final social = _MockSocialBloc();
    when(() => social.state).thenReturn(people);
    final profile = _MockProfileCubit();
    when(() => profile.state).thenReturn(
      const ProfileState(
        status: ProfileStatus.ready,
        profile: Profile(
          id: 'me',
          displayName: 'Sebas',
          username: 'sebas',
          color: '#3E8A62',
        ),
      ),
    );
    final tasks = MockTasksBloc();
    when(() => tasks.state)
        .thenReturn(const TasksState(status: TasksStatus.loaded));
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: MultiBlocProvider(
        providers: [
          BlocProvider<TasksBloc>.value(value: tasks),
          BlocProvider<FeedBloc>.value(value: feed),
          BlocProvider<SocialBloc>.value(value: social),
          BlocProvider<ProfileCubit>.value(value: profile),
          BlocProvider(
            create: (_) => FriendsFocusCubit.seeded(
              NoFocusPresence(),
              now: now,
              until: {'leo': now.add(const Duration(minutes: 12))},
            ),
          ),
        ],
        child: FeedView(now: now),
      ),
    );
  }

  goldenTest(
    'feed_page',
    size: const Size(390, 1060),
    builder: (context) => page(
      context,
      FeedState(status: FeedStatus.ready, items: items, hasNews: true),
      const SocialState(status: SocialStatus.ready, friends: friends),
    ),
  );

  goldenTest(
    'feed_page_first_visit',
    size: const Size(390, 760),
    builder: (context) => page(
      context,
      const FeedState(status: FeedStatus.ready, offerSharing: true),
      const SocialState(
        status: SocialStatus.ready,
        friends: friends,
        requests: [request],
      ),
    ),
  );

  goldenTest(
    'feed_page_no_friends',
    size: const Size(390, 480),
    builder: (context) => page(
      context,
      const FeedState(status: FeedStatus.ready),
      const SocialState(status: SocialStatus.ready),
    ),
  );

  goldenTest(
    'reaction_tray',
    size: const Size(390, 420),
    builder: (context) {
      final large = MediaQuery.textScalerOf(context).scale(1) > 1;
      final card = Rect.fromLTWH(18, 20, 354, large ? 314 : 188);
      return Scaffold(
        body: Stack(
          children: [
            Positioned.fromRect(
              rect: card,
              child: FeedCard(item: items[0], now: now, onReact: (_) {}),
            ),
            Positioned.fill(
              child: ReactionTray(
                layout: ReactionTrayLayout.beside(
                  card,
                  MediaQuery.sizeOf(context),
                  EdgeInsets.zero,
                ),
                card: card,
                cardRadius: 22,
                hovered: ReactionKind.cheer,
                mine: null,
                onChosen: (_) {},
                onClose: () {},
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget sheet(ReactorsState state) {
    final cubit = _MockReactorsCubit();
    when(() => cubit.state).thenReturn(state);
    return Scaffold(
      body: KairoSheetScope(
        child: BlocProvider<ReactorsCubit>.value(
          value: cubit,
          child: const ReactorsSheet(target: ActivityTarget('1')),
        ),
      ),
    );
  }

  goldenTest(
    'reactors_sheet',
    size: const Size(390, 480),
    builder: (_) => sheet(
      const ReactorsState(
        reactors: Reactors([
          Reactor(me, ReactionKind.power),
          Reactor(leo, ReactionKind.cheer),
          Reactor(ana, ReactionKind.paw),
          Reactor(FeedActor(id: 'mateo', username: 'mateo'), ReactionKind.rest),
        ], more: 3),
      ),
    ),
  );

  goldenTest(
    'reactors_sheet_offline',
    size: const Size(390, 320),
    builder: (_) => sheet(const ReactorsState(failure: NetworkFailure())),
  );
}
