import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:injectable/injectable.dart';

import '../../core/extensions/context_extensions.dart';
import '../../core/session/current_user.dart';
import '../../features/notifications/domain/entities/app_notification.dart';
import '../../features/notifications/domain/notification_destination.dart';
import '../../features/tasks/domain/entities/task_entity.dart';
import '../../features/tasks/presentation/bloc/tasks_bloc.dart';
import '../../features/tasks/presentation/widgets/task_feedback.dart';

/// Opens the exact place a notification is about, from the inbox, the
/// banner or a tap on the phone.
@lazySingleton
class NotificationRouter {
  NotificationRouter(this._user);

  final CurrentUser _user;

  /// Set once the app's router exists (it needs the session to be created).
  late GoRouter router;

  /// How long a task may take to load when the tap launched the app.
  static const _taskWait = Duration(seconds: 8);

  Future<void> openItem(AppNotification n) => open(
    NotificationDestination.of(n.type, taskId: n.taskId, actorId: n.actor?.id),
  );

  Future<void> open(NotificationDestination destination) async {
    if (_user.id == null) return;
    switch (destination) {
      case PageDestination(:final path, over: false):
        router.go(path);
      case PageDestination(:final path):
        if (location != path) unawaited(router.push(path));
      case FriendDestination(:final friendId):
        // The time makes a second tap on the same friend a new request.
        router.go(
          '/social/friends?friend=$friendId'
          '&at=${DateTime.now().millisecondsSinceEpoch}',
        );
      case TaskDestination(:final taskId):
        await _openTask(taskId);
    }
  }

  /// The path on screen.
  String get location => router.state.uri.path;

  Future<void> _openTask(String taskId) async {
    final context = await _navigatorContext();
    if (context == null || !context.mounted) return;
    final bloc = context.read<TasksBloc>();
    final task = await findTask(bloc.stream, bloc.state, taskId, _taskWait);
    if (!context.mounted) return;
    if (task != null) return showTaskDetail(context, task);
    router.go('/social/friends');
    showTaskGone(context);
  }

  /// The app's navigator; a tap that launched the app comes before it.
  Future<BuildContext?> _navigatorContext() async {
    for (var i = 0; i < 20; i++) {
      final context = router.routerDelegate.navigatorKey.currentContext;
      if (context != null) return context;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    return null;
  }

  /// The task, now or as soon as the list brings it; null after [wait].
  @visibleForTesting
  static Future<TaskEntity?> findTask(
    Stream<TasksState> states,
    TasksState current,
    String taskId,
    Duration wait,
  ) async {
    TaskEntity? of(TasksState s) =>
        s.tasks.where((t) => t.id == taskId).firstOrNull;
    final now = of(current);
    if (now != null) return now;
    final found = states
        .map(of)
        .where((t) => t != null)
        .timeout(wait, onTimeout: (sink) => sink.close());
    await for (final task in found) {
      return task;
    }
    return null;
  }

  static void showTaskGone(BuildContext context) {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(context.l10n.notifTaskGone)));
  }
}
