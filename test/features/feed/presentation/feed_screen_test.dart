import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/app/theme/app_theme.dart';
import 'package:kairotasks/features/feed/domain/entities/feed_item.dart';
import 'package:kairotasks/features/feed/domain/entities/reaction.dart';
import 'package:kairotasks/features/feed/domain/repositories/feed_repository.dart';
import 'package:kairotasks/features/feed/presentation/bloc/feed_bloc.dart';
import 'package:kairotasks/features/feed/presentation/feed_time.dart';
import 'package:kairotasks/features/feed/presentation/pages/feed_screen.dart';
import 'package:kairotasks/features/feed/presentation/widgets/reaction_bar.dart';
import 'package:kairotasks/features/feed/presentation/widgets/reaction_tray.dart';
import 'package:kairotasks/features/profile/domain/entities/profile.dart';
import 'package:kairotasks/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:kairotasks/features/social/domain/entities/friend.dart';
import 'package:kairotasks/features/social/domain/entities/person.dart';
import 'package:kairotasks/features/social/presentation/bloc/social_bloc.dart';
import 'package:kairotasks/features/social/presentation/cubit/friends_focus_cubit.dart';
import 'package:kairotasks/features/tasks/presentation/bloc/tasks_bloc.dart';
import 'package:kairotasks/generated/app_localizations.dart';
import 'package:kairotasks/generated/app_localizations_es.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';

class _MockFeedBloc extends MockBloc<FeedEvent, FeedState>
    implements FeedBloc {}

class _MockSocialBloc extends MockBloc<SocialEvent, SocialState>
    implements SocialBloc {}

class _MockProfileCubit extends MockCubit<ProfileState>
    implements ProfileCubit {}

void main() {
  final now = DateTime(2026, 12, 31, 18);
  const ana = FeedActor(id: 'ana', displayName: 'Ana Torres');
  const me = FeedActor(id: 'me', displayName: 'Sebas', isMe: true);
  const friends = SocialState(
    status: SocialStatus.ready,
    friends: [Friend(id: 'ana', displayName: 'Ana Torres')],
  );

  DayItem day(
    String id,
    FeedActor actor, {
    int tasks = 5,
    int goals = 0,
    CardReactions reactions = const CardReactions(),
  }) => DayItem(
    reactions: reactions,
    id: id,
    actor: actor,
    at: now,
    day: DateTime(2026, 12, 31),
    tasks: tasks,
    goals: goals,
  );

  late _MockFeedBloc feed;
  late _MockSocialBloc social;
  late _MockProfileCubit profile;

  setUpAll(() => registerFallbackValue(const FeedClosed()));

  setUp(() {
    feed = _MockFeedBloc();
    social = _MockSocialBloc();
    profile = _MockProfileCubit();
  });

  Future<void> pump(
    WidgetTester tester,
    FeedState state, {
    SocialState people = friends,
    ActivityVisibility visibility = ActivityVisibility.counts,
    bool visible = true,
  }) async {
    when(() => feed.state).thenReturn(state);
    when(() => social.state).thenReturn(people);
    when(() => profile.state).thenReturn(
      ProfileState(
        status: ProfileStatus.ready,
        profile: Profile(
          id: 'me',
          displayName: 'Sebas',
          username: 'sebas',
          color: '#3E8A62',
          activityVisibility: visibility,
        ),
      ),
    );
    final tasks = MockTasksBloc();
    when(() => tasks.state)
        .thenReturn(const TasksState(status: TasksStatus.loaded));
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MultiBlocProvider(
            providers: [
              BlocProvider<TasksBloc>.value(value: tasks),
              BlocProvider<FeedBloc>.value(value: feed),
              BlocProvider<SocialBloc>.value(value: social),
              BlocProvider<ProfileCubit>.value(value: profile),
              BlocProvider(create: (_) => FriendsFocusCubit(NoFocusPresence())),
            ],
            child: TickerMode(
              enabled: visible,
              child: FeedView(now: now),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  FeedState ready(
    List<FeedItem> items, {
    FeedCursor? next,
    FeedMore more = FeedMore.idle,
    bool news = false,
    bool offer = false,
  }) => FeedState(
    status: FeedStatus.ready,
    items: items,
    next: next,
    more: more,
    hasNews: news,
    offerSharing: offer,
  );

  testWidgets('listens while it shows, and stops when it is hidden', (
    tester,
  ) async {
    await pump(tester, ready([day('a', ana)]));
    verify(() => feed.add(const FeedOpened(atTop: true))).called(1);
    verifyNever(() => feed.add(const FeedClosed()));
    await pump(tester, ready([day('a', ana)]), visible: false);
    verify(() => feed.add(const FeedClosed())).called(1);
  });

  testWidgets('a private day says how many, never which', (tester) async {
    await pump(
      tester,
      ready([day('a', ana, goals: 1), day('b', me, tasks: 1)]),
    );
    expect(find.text('tasks completed and 1 goal'), findsOneWidget);
    expect(find.text('Only how many, not which'), findsOneWidget);
    expect(find.text('task completed'), findsOneWidget);
    expect(find.text('You'), findsOneWidget);
    // Report and block, on hers only.
    expect(find.bySemanticsLabel(RegExp('Ana Torres')), findsWidgets);
    expect(find.byTooltip('Sebas'), findsNothing);
  });

  testWidgets('news wait behind the pill', (tester) async {
    await pump(tester, ready([day('a', ana)], news: true));
    await tester.tap(find.text('New activity'));
    verify(() => feed.add(any(that: isA<FeedRefreshed>()))).called(1);
  });

  testWidgets('a next page that failed offers a retry, not a loop', (
    tester,
  ) async {
    await pump(
      tester,
      ready(
        [day('a', ana)],
        next: const FeedCursor('x', 'a'),
        more: FeedMore.failed,
      ),
    );
    verifyNever(() => feed.add(const FeedEndReached()));
    await tester.tap(find.text('Try again'));
    verify(() => feed.add(const FeedEndReached())).called(1);
  });

  testWidgets('the sharing card shows only to who shares how many', (
    tester,
  ) async {
    await pump(tester, ready([day('a', ana)], offer: true));
    await tester.tap(find.text('Leave it'));
    verify(() => feed.add(const FeedShareHintAnswered())).called(1);
  });

  testWidgets('no sharing card for who already shares which ones', (
    tester,
  ) async {
    await pump(
      tester,
      ready([day('a', ana)], offer: true),
      visibility: ActivityVisibility.details,
    );
    expect(find.text('Leave it'), findsNothing);
  });

  testWidgets('without friends it offers to add one', (tester) async {
    await pump(
      tester,
      ready(const []),
      people: const SocialState(status: SocialStatus.ready),
    );
    expect(find.text('Add someone to see what they achieve.'), findsOneWidget);
    expect(find.text('Nothing here yet'), findsNothing);
  });

  testWidgets('a waiting request shows on top and on the friends button', (
    tester,
  ) async {
    await pump(
      tester,
      ready([day('a', ana)]),
      people: friends.copyWith(
        requests: const [
          FriendRequest(
            id: 'r1',
            from: Person(id: 'mateo', displayName: 'Mateo'),
          ),
        ],
      ),
    );
    expect(find.text('Mateo wants to join'), findsOneWidget);
    // Read apart from the request under it.
    expect(tester.getSemantics(find.text('Feed')).label.trim(), 'Feed');
    expect(find.bySemanticsLabel('Friends, 1 request waiting'), findsOneWidget);
  });

  group('reactions', () {
    final target = DayTarget('ana', DateTime(2026, 12, 31));
    void expectSent(ReactionKind? kind) =>
        verify(() => feed.add(FeedReacted(target, kind))).called(1);

    testWidgets('a tap leaves a paw, and takes back whatever I left', (
      tester,
    ) async {
      await pump(tester, ready([day('a', ana)]));
      await tester.tap(find.text('Paw'));
      expectSent(ReactionKind.paw);
      await tester.pumpWidget(const SizedBox());
      await pump(
        tester,
        ready([
          day(
            'a',
            ana,
            reactions: const CardReactions(mine: ReactionKind.love),
          ),
        ]),
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Love'));
      expectSent(null);
    });

    testWidgets('holding opens the five: slide to one and let go', (
      tester,
    ) async {
      await pump(tester, ready([day('a', ana)]));
      final finger = await tester.startGesture(
        tester.getCenter(find.byType(ReactionButton)),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(ReactionTray), findsOneWidget);
      await finger.moveTo(tester.getCenter(find.text('All in')));
      await tester.pump();
      await finger.up();
      await tester.pump();
      expectSent(ReactionKind.power);
      expect(find.byType(ReactionTray), findsNothing);
    });

    testWidgets('let go without choosing: tap one, or outside to close', (
      tester,
    ) async {
      await pump(tester, ready([day('a', ana)]));
      await tester.longPress(find.byType(ReactionButton));
      await tester.pump(const Duration(seconds: 1));
      await tester.tapAt(const Offset(10, 800));
      await tester.pump();
      expect(find.byType(ReactionTray), findsNothing);
      await tester.longPress(find.byType(ReactionButton));
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Get some rest'));
      await tester.pump();
      expectSent(ReactionKind.rest);
      expect(find.byType(ReactionTray), findsNothing);
    });

    testWidgets('a screen reader has the five as actions', (tester) async {
      await pump(tester, ready([day('a', ana)]));
      final node = tester.getSemantics(find.bySemanticsLabel('React'));
      expect(
        node,
        matchesSemantics(
          label: 'React',
          hint: 'Leaves a paw',
          isButton: true,
          hasTapAction: true,
          customActions: const [
            CustomSemanticsAction(label: 'Paw'),
            CustomSemanticsAction(label: 'Well done'),
            CustomSemanticsAction(label: 'All in'),
            CustomSemanticsAction(label: 'Love'),
            CustomSemanticsAction(label: 'Get some rest'),
          ],
        ),
      );
      expect(
        tester.getSize(find.byType(ReactionButton)).height,
        greaterThanOrEqualTo(44),
      );
    });

    testWidgets('mine have no button, only what others left', (tester) async {
      await pump(tester, ready([day('a', me)]));
      expect(find.byType(ReactionBar), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await pump(
        tester,
        ready([
          day('a', me, reactions: const CardReactions(others: 1, name: 'Luis')),
        ]),
      );
      expect(find.byType(ReactionButton), findsNothing);
      expect(find.text('Luis'), findsOneWidget);
    });

    test('the line names who I know and counts the rest', () {
      final l10n = AppLocalizationsEs();
      String line(CardReactions r) => reactionLine(l10n, r);
      expect(line(const CardReactions(others: 1, name: 'Luis')), 'Luis');
      expect(
        line(const CardReactions(others: 4, name: 'Luis')),
        'Luis y 3 más',
      );
      expect(line(const CardReactions(others: 3)), '3 personas');
      expect(line(const CardReactions(mine: ReactionKind.paw)), 'Tú');
      expect(
        line(const CardReactions(mine: ReactionKind.paw, others: 2, name: 'L')),
        'Tú y 2 más',
      );
    });

    test('the tray opens under the card, or over its button at the foot of '
        'the screen', () {
      const screen = Size(390, 844);
      const safe = EdgeInsets.only(top: 59, bottom: 34);
      final under = ReactionTrayLayout.beside(
        const Rect.fromLTWH(18, 200, 354, 200),
        screen,
        safe,
      );
      expect(under.rect.top, greaterThanOrEqualTo(400));
      expect(
        under.at(under.rect.centerLeft + const Offset(12, 0)),
        ReactionKind.paw,
      );
      expect(under.at(under.rect.center), ReactionKind.power);
      expect(under.at(const Offset(195, 380)), isNull);
      final over = ReactionTrayLayout.beside(
        const Rect.fromLTWH(18, 560, 354, 220),
        screen,
        safe,
      );
      expect(over.rect.bottom, lessThanOrEqualTo(780 - 60));
    });
  });

  test('times', () {
    final l10n = AppLocalizationsEs();
    String at(DateTime at) => feedTime(
      l10n,
      GoalItem(id: 'g', actor: ana, at: at, day: at, title: 'x'),
      now,
    );
    expect(at(now.subtract(const Duration(minutes: 12))), 'hace 12 min');
    expect(at(now.subtract(const Duration(hours: 3))), 'hace 3 h');
    expect(at(DateTime(2026, 12, 30, 23)), 'ayer');
    expect(at(DateTime(2026, 12, 28, 9)), 'lunes');
    expect(at(DateTime(2026, 12, 2)), '2 dic');
    // The hour of a private day would say when they were busy.
    expect(feedTime(l10n, day('d', ana), now), 'hoy');
  });
}
