import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:kairotasks/features/groups/domain/repositories/groups_repository.dart';
import 'package:kairotasks/features/groups/presentation/cubit/group_cubit.dart';
import 'package:kairotasks/features/social/domain/entities/friend.dart';
import 'package:kairotasks/features/social/presentation/bloc/social_bloc.dart';
import 'package:mocktail/mocktail.dart';

class MockSocialBloc extends MockBloc<SocialEvent, SocialState>
    implements SocialBloc {}

const groupFriends = [
  Friend(id: 'ana', displayName: 'Ana Ruiz', username: 'ana', color: '#C26A3D'),
  Friend(id: 'noa', displayName: 'Noa Paz', username: 'noa', color: '#6A5FB0'),
  Friend(
    id: 'ivan',
    displayName: 'Iván Soto',
    username: 'ivan',
    color: '#C26A3D',
  ),
];

MockSocialBloc socialWith([
  SocialState state = const SocialState(
    status: SocialStatus.ready,
    friends: groupFriends,
  ),
]) {
  final social = MockSocialBloc();
  when(() => social.state).thenReturn(state);
  return social;
}

/// [child] with the group Casa from [repo] and its friends around it, and no
/// motion.
Widget withGroup(
  BuildContext context, {
  required GroupsRepository repo,
  required Widget child,
  SocialBloc? social,
}) => MediaQuery(
  data: MediaQuery.of(context).copyWith(disableAnimations: true),
  child: MultiBlocProvider(
    providers: [
      BlocProvider<SocialBloc>.value(value: social ?? socialWith()),
      BlocProvider(create: (_) => GroupCubit(repo, 'casa')..load()),
    ],
    child: child,
  ),
);
