import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di/injection.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../cubit/inbox_cubit.dart';

/// Opens the inbox; shows how many are unread.
class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context) {
    // Where DI isn't configured (widget tests) there is no inbox to count.
    if (!getIt.isRegistered<InboxCubit>()) return const _Bell(unread: 0);
    return BlocSelector<InboxCubit, InboxState, int>(
      bloc: getIt<InboxCubit>(),
      selector: (state) => state.unread,
      builder: (context, unread) => _Bell(unread: unread),
    );
  }
}

class _Bell extends StatelessWidget {
  const _Bell({required this.unread});

  final int unread;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final l10n = context.l10n;
    return Stack(
      children: [
        IconButton(
          icon: const Icon(Icons.notifications_outlined),
          onPressed: () => context.push('/notifications'),
          tooltip: unread == 0
              ? l10n.notifInboxTitle
              : '${l10n.notifInboxTitle}, $unread',
        ),
        if (unread > 0)
          Positioned(
            right: 8,
            top: 8,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: colors.urgent,
                    shape: BoxShape.circle,
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 16,
                    minHeight: 16,
                  ),
                  child: Center(
                    child: Text(
                      unread > 9 ? '9+' : '$unread',
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        color: colors.onDestructive,
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
