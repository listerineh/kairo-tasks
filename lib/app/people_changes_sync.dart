import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/session/people_changes.dart';
import '../features/feed/domain/repositories/feed_repository.dart';
import '../features/feed/domain/repositories/person_repository.dart';
import '../features/groups/domain/repositories/groups_repository.dart';
import '../features/photos/presentation/cubit/photos_cubit.dart';
import '../features/tasks/presentation/bloc/tasks_bloc.dart';

/// After a block, a report or the end of a friendship, reads tasks and photos
/// again and drops the stored Muro, profiles and groups, so nothing of that person stays
/// on the phone. Friends, calendar and the Muro on screen listen on their own.
class PeopleChangesSync extends StatefulWidget {
  const PeopleChangesSync({
    required this.changes,
    required this.feed,
    required this.profiles,
    required this.groups,
    required this.child,
    super.key,
  });

  final PeopleChanges changes;
  final FeedRepository feed;
  final PersonRepository profiles;
  final GroupsRepository groups;
  final Widget child;

  @override
  State<PeopleChangesSync> createState() => _PeopleChangesSyncState();
}

class _PeopleChangesSyncState extends State<PeopleChangesSync> {
  late final StreamSubscription<void> _subscription;

  @override
  void initState() {
    super.initState();
    _subscription = widget.changes.stream.listen((_) {
      unawaited(widget.feed.forgetStored());
      unawaited(widget.profiles.forgetStored());
      unawaited(widget.groups.forgetStored());
      if (!mounted) return;
      context.read<TasksBloc>().add(const TasksLoadRequested());
      context.read<PhotosCubit>().load();
    });
  }

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
