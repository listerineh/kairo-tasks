import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/kairo_tab_bar.dart';
import '../cubit/tasks_view_cubit.dart';
import '../widgets/task_feedback.dart';
import '../widgets/task_list_view.dart';

/// Buscar, opened from Hoy's search button: every task, found by title or
/// note, grouped like Planear → Lista. Reads the local list, so it works
/// offline.
class TaskSearchPage extends StatefulWidget {
  const TaskSearchPage({super.key});

  @override
  State<TaskSearchPage> createState() => _TaskSearchPageState();
}

class _TaskSearchPageState extends State<TaskSearchPage> {
  final _view = TasksViewCubit();

  @override
  void dispose() {
    unawaited(_view.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return TaskFeedbackListener(
      child: Scaffold(
        backgroundColor: colors.background,
        appBar: AppBar(
          backgroundColor: colors.background,
          scrolledUnderElevation: 0,
          title: Text(
            context.l10n.searchTitle,
            style: context.typography.headline,
          ),
        ),
        body: Padding(
          padding: const EdgeInsets.only(top: AppSpacing.spacing4),
          child: TaskListView(
            view: _view,
            searchOnly: true,
            bottomInset: KairoTabBar.contentPadding(context),
          ),
        ),
      ),
    );
  }
}
