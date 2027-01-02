import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/grouped_section.dart';
import '../../../../core/widgets/kairo_button.dart';
import '../../../../core/widgets/kairo_loader.dart';
import '../../../../core/widgets/kairo_sheet.dart';
import '../../../../core/widgets/pressable.dart';
import '../../../social/presentation/widgets/person_avatar.dart';
import '../../domain/entities/reaction.dart';
import '../cubit/reactors_cubit.dart';
import 'reaction_face.dart';

/// Opens who reacted to a card. [tones] are the colors I gave my friends, by
/// id, so each looks as on their cards. [onPerson] opens one of them, once the
/// sheet is closed.
Future<void> showReactorsSheet(
  BuildContext context,
  ReactionTarget target, {
  required ValueChanged<String> onPerson,
  Map<String, String> tones = const {},
}) => showKairoSheet<void>(
  context: context,
  builder: (context, controller) => BlocProvider(
    create: (_) {
      final cubit = getIt<ReactorsCubit>();
      unawaited(cubit.load(target));
      return cubit;
    },
    child: ReactorsSheet(
      target: target,
      tones: tones,
      controller: controller,
      onPerson: (id) {
        Navigator.of(context).pop();
        onPerson(id);
      },
    ),
  ),
);

/// The people I know, each with their reaction, and how many more.
class ReactorsSheet extends StatelessWidget {
  const ReactorsSheet({
    required this.target,
    this.tones = const {},
    this.controller,
    this.onPerson,
    super.key,
  });

  final ReactionTarget target;
  final Map<String, String> tones;
  final ScrollController? controller;
  final ValueChanged<String>? onPerson;

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<ReactorsCubit, ReactorsState>(
        builder: (context, state) => ListView(
          controller: controller,
          padding: const EdgeInsets.only(
            top: AppSpacing.spacing8,
            bottom: AppSpacing.spacing32,
          ),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenMargin,
              ),
              child: Semantics(
                header: true,
                child: Text(
                  context.l10n.reactions,
                  style: context.typography.title1.copyWith(
                    color: context.appColors.label,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.spacing12),
            ..._content(context, state),
          ],
        ),
      );

  List<Widget> _content(BuildContext context, ReactorsState state) {
    final l10n = context.l10n;
    final reactors = state.reactors;
    if (reactors == null) {
      return [
        switch (state.failure) {
          null => const Padding(
            padding: EdgeInsets.all(AppSpacing.spacing32),
            child: Center(child: KairoLoader()),
          ),
          NetworkFailure() => EmptyState(
            icon: CupertinoIcons.wifi_slash,
            title: l10n.reactorsOffline,
            action: _retry(context),
          ),
          _ => EmptyState(
            icon: CupertinoIcons.exclamationmark_triangle,
            title: l10n.reactorsError,
            action: _retry(context),
          ),
        },
      ];
    }
    return [
      if (reactors.people.isNotEmpty)
        GroupedSection(
          separatorInset: AppSpacing.spacing16 + 44 + AppSpacing.spacing12,
          children: [
            for (final r in reactors.people)
              _Row(
                reactor: r,
                tone: tones[r.person.id],
                onTap: r.person.isMe || onPerson == null
                    ? null
                    : () => onPerson!(r.person.id),
              ),
          ],
        ),
      if (reactors.more > 0)
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screenMargin,
            AppSpacing.spacing16,
            AppSpacing.screenMargin,
            0,
          ),
          child: Text(
            reactors.people.isEmpty
                ? l10n.reactPeople(reactors.more)
                : l10n.reactorsMore(reactors.more),
            textAlign: TextAlign.center,
            style: context.typography.subheadline.copyWith(
              color: context.appColors.labelSecondary,
            ),
          ),
        ),
      if (reactors.people.isEmpty && reactors.more == 0)
        EmptyState(icon: CupertinoIcons.paw, title: l10n.reactorsNone),
    ];
  }

  Widget _retry(BuildContext context) => KairoButton(
    label: context.l10n.tryAgain,
    variant: KairoButtonVariant.tinted,
    onPressed: () => unawaited(context.read<ReactorsCubit>().load(target)),
  );
}

class _Row extends StatelessWidget {
  const _Row({required this.reactor, this.tone, this.onTap});

  final Reactor reactor;
  final String? tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final type = context.typography;
    final person = reactor.person;
    final row = MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.spacing16,
          vertical: AppSpacing.spacing12,
        ),
        child: Row(
          children: [
            ExcludeSemantics(
              child: PersonAvatar(
                id: person.id,
                name: person.name,
                imageUrl: person.avatarUrl,
                color: tone ?? person.color,
              ),
            ),
            const SizedBox(width: AppSpacing.spacing12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    person.isMe ? context.l10n.feedYou : person.name,
                    style: type.headline.copyWith(color: colors.label),
                  ),
                  Text(
                    reactionLabel(context.l10n, reactor.kind),
                    style: type.footnote.copyWith(color: colors.labelSecondary),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.spacing12),
            ReactionFace(reactor.kind, size: 36),
          ],
        ),
      ),
    );
    if (onTap == null) return row;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Pressable(onPressed: onTap, pressedScale: 0.98, child: row),
      ),
    );
  }
}
