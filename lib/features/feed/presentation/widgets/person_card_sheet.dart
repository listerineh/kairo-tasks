import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/widgets/kairo_sheet.dart';
import '../../domain/entities/feed_item.dart';
import '../bloc/person_bloc.dart';
import 'feed_card.dart';
import 'feed_links.dart';
import 'reactors_sheet.dart';

/// Opens the card of the Muro of one achievement of a profile. [tones] are
/// the colors I gave my friends, by id.
void showPersonCard(
  BuildContext context,
  FeedItem item, {
  DateTime? now,
  Map<String, String> tones = const {},
}) {
  final bloc = context.read<PersonBloc>();
  final openTask = taskOpener(context, item);
  unawaited(
    showKairoSheet<void>(
      context: context,
      builder: (sheet, controller) => BlocProvider.value(
        value: bloc,
        child: PersonCardSheet(
          id: item.id,
          now: now,
          tones: tones,
          controller: controller,
          onTask: openTask == null
              ? null
              : () {
                  Navigator.of(sheet).pop();
                  openTask();
                },
          onPerson: (id) {
            Navigator.of(sheet).pop();
            openPerson(context, id);
          },
        ),
      ),
    ),
  );
}

/// The card [id] of the profile on screen; it closes when it is no longer
/// there (reported, or its person blocked).
class PersonCardSheet extends StatelessWidget {
  const PersonCardSheet({
    required this.id,
    required this.controller,
    required this.onPerson,
    this.tones = const {},
    this.onTask,
    this.now,
    super.key,
  });

  final String id;
  final ScrollController controller;
  final ValueChanged<String> onPerson;
  final Map<String, String> tones;
  final VoidCallback? onTask;
  final DateTime? now;

  FeedItem? _item(PersonState state) =>
      state.items.where((i) => i.id == id).firstOrNull;

  @override
  Widget build(BuildContext context) => BlocConsumer<PersonBloc, PersonState>(
    listenWhen: (a, b) => _item(a) != null && _item(b) == null,
    listener: (context, _) {
      final route = ModalRoute.of(context);
      // Something may be open over it.
      if (route != null && route.isActive) {
        Navigator.of(context).removeRoute(route);
      }
    },
    buildWhen: (_, b) => _item(b) != null,
    builder: (context, state) {
      final item = _item(state);
      if (item == null) return const SizedBox.shrink();
      return ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenMargin,
          AppSpacing.spacing8,
          AppSpacing.screenMargin,
          AppSpacing.spacing32,
        ),
        children: [
          FeedCard(
            item: item,
            now: now ?? DateTime.now(),
            color: tones[item.actor.id],
            onOpen: onTask,
            onReact: (kind) => context.read<PersonBloc>().add(
              PersonReacted(item.target, kind),
            ),
            onReactors: () => unawaited(
              showReactorsSheet(
                context,
                item.target,
                tones: tones,
                onPerson: onPerson,
              ),
            ),
          ),
        ],
      );
    },
  );
}
