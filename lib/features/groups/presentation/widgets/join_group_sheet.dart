import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/kairo_button.dart';
import '../../../../core/widgets/kairo_loader.dart';
import '../../../../core/widgets/kairo_sheet.dart';
import '../../../../core/widgets/online_builder.dart';
import '../../../../generated/app_localizations.dart';
import '../../domain/entities/group.dart';
import '../../domain/repositories/groups_repository.dart';
import '../cubit/join_group_cubit.dart';
import '../group_copy.dart';
import 'group_avatar.dart';

/// Opens the group behind [code], or asks for a link when there is none.
/// The id of the group when the person is in it at the end.
Future<String?> showJoinGroup(BuildContext context, {String? code}) =>
    showKairoSheet<String>(
      context: context,
      detents: const [KairoSheetDetent.large],
      builder: (context, controller) => BlocProvider(
        create: (_) {
          final cubit = JoinGroupCubit(getIt<GroupsRepository>());
          if (code != null) unawaited(cubit.look(code));
          return cubit;
        },
        child: JoinGroupSheet(controller: controller),
      ),
    );

/// A pasted link, and then the group it leads to with "Unirme".
class JoinGroupSheet extends StatelessWidget {
  const JoinGroupSheet({required this.controller, super.key});

  final ScrollController controller;

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<JoinGroupCubit, JoinGroupState>(
        listenWhen: (a, b) => b.status == JoinGroupStatus.joined,
        listener: (context, state) => Navigator.of(context).pop(state.groupId),
        builder: (context, state) => ListView(
          controller: controller,
          padding: EdgeInsets.fromLTRB(
            AppSpacing.screenMargin,
            AppSpacing.spacing8,
            AppSpacing.screenMargin,
            AppSpacing.spacing32 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          children: [
            switch (state) {
              JoinGroupState(
                status: JoinGroupStatus.ready || JoinGroupStatus.joining,
                :final preview?,
              ) =>
                _Preview(preview: preview, state: state),
              JoinGroupState(status: JoinGroupStatus.asking) => _Ask(
                state: state,
              ),
              _ => const Padding(
                padding: EdgeInsets.all(AppSpacing.spacing48),
                child: Center(child: KairoLoader()),
              ),
            },
          ],
        ),
      );
}

class _Ask extends StatefulWidget {
  const _Ask({required this.state});

  final JoinGroupState state;

  @override
  State<_Ask> createState() => _AskState();
}

class _AskState extends State<_Ask> {
  // Without a connection the link is still good: it stays to try again.
  late final _link = TextEditingController(
    text: widget.state.failure is NetworkFailure ? widget.state.code : null,
  );

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  void _look() => unawaited(context.read<JoinGroupCubit>().look(_link.text));

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.appColors;
    final type = context.typography;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.groupHaveLink,
            style: type.title1.copyWith(color: colors.label),
          ),
        ),
        const SizedBox(height: AppSpacing.spacing4),
        Text(
          l10n.groupPasteHint,
          style: type.subheadline.copyWith(color: colors.labelSecondary),
        ),
        const SizedBox(height: AppSpacing.spacing16),
        TextField(
          controller: _link,
          autocorrect: false,
          enableSuggestions: false,
          keyboardType: TextInputType.url,
          textInputAction: TextInputAction.go,
          style: type.body.copyWith(color: colors.label),
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _look(),
          decoration: InputDecoration(
            hintText: l10n.groupLinkField,
            prefixIcon: Icon(CupertinoIcons.link, color: colors.labelSecondary),
            filled: true,
            fillColor: colors.surfaceRaised,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppSpacing.radiusTile),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        if (widget.state.failure case final failure?) _Failed(failure: failure),
        const SizedBox(height: AppSpacing.spacing16),
        OnlineBuilder(
          builder: (context, online) => KairoButton(
            label: online ? l10n.groupSeeIt : l10n.needsConnection,
            expand: true,
            onPressed: online && _link.text.trim().isNotEmpty ? _look : null,
          ),
        ),
      ],
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview({required this.preview, required this.state});

  final GroupPreview preview;
  final JoinGroupState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.appColors;
    final type = context.typography;
    final quiet = type.subheadline.copyWith(color: colors.labelSecondary);
    final people = l10n.groupPeople(preview.people);
    final friends = preview.friends;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.spacing8),
        Center(
          child: GroupAvatar(name: preview.name, tone: preview.tone, size: 84),
        ),
        const SizedBox(height: AppSpacing.spacing12),
        Semantics(
          header: true,
          child: Text(
            preview.name,
            textAlign: TextAlign.center,
            style: type.title1.copyWith(color: colors.label),
          ),
        ),
        const SizedBox(height: AppSpacing.spacing4),
        Text(
          friends.isEmpty
              ? people
              : l10n.groupPeopleWith(people, _names(l10n, friends)),
          textAlign: TextAlign.center,
          style: quiet,
        ),
        const SizedBox(height: AppSpacing.spacing20),
        Text(l10n.groupJoinShares, textAlign: TextAlign.center, style: quiet),
        if (state.failure case final failure?) _Failed(failure: failure),
        const SizedBox(height: AppSpacing.spacing20),
        OnlineBuilder(
          builder: (context, online) => KairoButton(
            label: online ? l10n.groupJoin : l10n.needsConnection,
            expand: true,
            loading: state.status == JoinGroupStatus.joining,
            onPressed: online
                ? () => unawaited(context.read<JoinGroupCubit>().join())
                : null,
          ),
        ),
        const SizedBox(height: AppSpacing.spacing4),
        KairoButton(
          label: l10n.notNow,
          variant: KairoButtonVariant.plain,
          expand: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  /// "Ana", "Ana y Luis", "Ana, Luis y 3 más".
  static String _names(AppLocalizations l10n, List<String> names) =>
      switch (names) {
        [final one] => one,
        [final one, final two] => l10n.groupNamesTwo(one, two),
        _ => l10n.groupNamesMore('${names[0]}, ${names[1]}', names.length - 2),
      };
}

class _Failed extends StatelessWidget {
  const _Failed({required this.failure});

  final Failure failure;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.spacing12),
    child: Semantics(
      liveRegion: true,
      child: Text(
        groupFailureText(context.l10n, failure),
        textAlign: TextAlign.center,
        style: context.typography.subheadline.copyWith(
          color: context.appColors.destructive,
        ),
      ),
    ),
  );
}
