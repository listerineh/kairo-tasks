import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/session/people_changes.dart';
import '../features/photos/presentation/cubit/photos_cubit.dart';
import '../features/tasks/presentation/bloc/tasks_bloc.dart';

/// After a block or a report, reads tasks and photos again, so nothing of
/// that person stays on the phone. Friends and calendar listen on their own.
class PeopleChangesSync extends StatefulWidget {
  const PeopleChangesSync({
    required this.changes,
    required this.child,
    super.key,
  });

  final PeopleChanges changes;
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
