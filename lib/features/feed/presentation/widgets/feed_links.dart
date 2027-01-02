import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../tasks/presentation/bloc/tasks_bloc.dart';
import '../../../tasks/presentation/widgets/task_feedback.dart';
import '../../domain/entities/feed_item.dart';

/// Opens a friend's profile, over the screen I am on when it is in the Muro's
/// tab, or in that tab otherwise.
void openPerson(BuildContext context, String id) {
  final router = GoRouter.of(context);
  final path = '/social/person/$id';
  if (router.state.uri.path.startsWith('/social')) {
    unawaited(router.push(path));
  } else {
    router.go(path);
  }
}

/// Opens the task of a card, when I have it.
VoidCallback? taskOpener(BuildContext context, FeedItem item) {
  final id = item is TaskItem ? item.taskId : null;
  if (id == null) return null;
  final tasks = context.read<TasksBloc>();
  if (!tasks.state.tasks.any((t) => t.id == id)) return null;
  return () {
    final task = tasks.state.tasks.where((t) => t.id == id).firstOrNull;
    if (task != null) showTaskDetail(context, task);
  };
}
