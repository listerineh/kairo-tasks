import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/kairo_button.dart';
import '../../../../core/widgets/kairo_card.dart';
import '../../../../core/widgets/kairo_loader.dart';
import '../../../../core/widgets/online_builder.dart';
import '../cubit/groups_cubit.dart';
import 'group_avatar.dart';
import 'group_form_sheet.dart';
import 'group_list_row.dart';
import 'join_group_sheet.dart';

/// Grupos, in Amigos: mine, a new one, and "Tengo un enlace".
class GroupsSection extends StatelessWidget {
  const GroupsSection({required this.onOpen, super.key});

  /// Opens the page of a group by its id.
  final ValueChanged<String> onOpen;

  Future<void> _create(BuildContext context) async {
    final cubit = context.read<GroupsCubit>();
    String? created;
    final saved = await showGroupForm(
      context,
      save: (name, tone) async {
        final (id, failure) = await cubit.create(name, tone);
        created = id;
        return failure;
      },
    );
    if (created case final id? when saved) onOpen(id);
  }

  Future<void> _join(BuildContext context) async {
    final id = await showJoinGroup(context);
    if (id != null) onOpen(id);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 0, 0),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Semantics(
                header: true,
                child: Text(l10n.groups, style: context.typography.title2),
              ),
              OnlineBuilder(
                builder: (context, online) => TextButton(
                  onPressed: online ? () => unawaited(_create(context)) : null,
                  style: TextButton.styleFrom(
                    minimumSize: const Size.square(AppSpacing.minTouchTarget),
                    foregroundColor: colors.tint,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.spacing8,
                    ),
                    textStyle: context.typography.subheadline.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: Text(l10n.groupNew),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.spacing4),
        BlocBuilder<GroupsCubit, GroupsState>(builder: _list),
      ],
    );
  }

  Widget _list(BuildContext context, GroupsState state) {
    final l10n = context.l10n;
    final colors = context.appColors;
    final quiet = context.typography.subheadline.copyWith(
      color: colors.labelSecondary,
    );
    if (state.status == GroupsStatus.loading) {
      return const KairoCard(child: Center(child: KairoLoader.inline()));
    }
    return GroupListCard(
      children: [
        if (state.status != GroupsStatus.ready)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.spacing16),
            child: state.status == GroupsStatus.offline
                ? Text(l10n.offlineNothingYet, style: quiet)
                : Column(
                    children: [
                      Text(
                        l10n.groupsLoadError,
                        textAlign: TextAlign.center,
                        style: quiet,
                      ),
                      KairoButton(
                        label: l10n.tryAgain,
                        variant: KairoButtonVariant.plain,
                        onPressed: () =>
                            unawaited(context.read<GroupsCubit>().load()),
                      ),
                    ],
                  ),
          )
        else if (state.mine.groups.isEmpty)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.spacing16),
            child: Text(l10n.groupsEmpty, style: quiet),
          ),
        for (final g in state.mine.groups)
          GroupListRow(
            key: ValueKey('group-${g.id}'),
            leading: GroupAvatar(name: g.name, tone: g.tone),
            title: g.name,
            subtitle: l10n.groupPeople(g.people),
            onTap: () => onOpen(g.id),
          ),
        OnlineBuilder(
          builder: (context, online) => Opacity(
            opacity: online ? 1 : 0.4,
            child: GroupListRow(
              leading: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colors.fill,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(CupertinoIcons.link, size: 20, color: colors.label),
              ),
              title: l10n.groupHaveLink,
              onTap: online ? () => unawaited(_join(context)) : null,
            ),
          ),
        ),
      ],
    );
  }
}
