import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/extensions/context_extensions.dart';
import '../../../../core/widgets/back_header.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/kairo_button.dart';
import '../../../../core/widgets/kairo_loader.dart';
import '../../../../core/widgets/kairo_tab_bar.dart';
import '../bloc/feed_bloc.dart' show FeedMore;
import '../cubit/person_photos_cubit.dart';
import '../widgets/feed_end.dart';
import '../widgets/feed_photo.dart';

/// Every photo of someone that I may see, newest first.
class PersonPhotosPage extends StatelessWidget {
  const PersonPhotosPage({required this.id, this.name, super.key});

  final String id;

  /// Whose; null on mine.
  final String? name;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) {
      final cubit = getIt<PersonPhotosCubit>();
      unawaited(cubit.load(id));
      return cubit;
    },
    child: PersonPhotosView(id: id, name: name),
  );
}

class PersonPhotosView extends StatefulWidget {
  const PersonPhotosView({required this.id, this.name, super.key});

  final String id;
  final String? name;

  @override
  State<PersonPhotosView> createState() => _PersonPhotosViewState();
}

class _PersonPhotosViewState extends State<PersonPhotosView> {
  final _scroll = ScrollController();

  static const _endMargin = 800.0;
  static const _gap = 6.0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    final state = context.read<PersonPhotosCubit>().state;
    if (state.next == null || state.loading || state.failure != null) return;
    if (_scroll.position.extentAfter < _endMargin) _load();
  }

  void _load() => unawaited(context.read<PersonPhotosCubit>().load(widget.id));

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.appColors.background,
    body: SafeArea(
      bottom: false,
      child: DefaultTextStyle.merge(
        style: TextStyle(color: context.appColors.label),
        child: BlocConsumer<PersonPhotosCubit, PersonPhotosState>(
          // A first page shorter than the screen never scrolls.
          listener: (_, _) => WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _scroll.hasClients) _onScroll();
          }),
          builder: (context, state) => CustomScrollView(
            controller: _scroll,
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenMargin,
                  AppSpacing.spacing12,
                  AppSpacing.screenMargin,
                  AppSpacing.spacing16,
                ),
                sliver: SliverToBoxAdapter(
                  child: BackHeader(
                    over: widget.name,
                    title: context.l10n.personPhotos,
                    onBack: () => context.pop(),
                  ),
                ),
              ),
              if (state.photos.isEmpty)
                SliverToBoxAdapter(child: _placeholder(context, state)),
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screenMargin,
                ),
                sliver: SliverGrid.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 140,
                    mainAxisSpacing: _gap,
                    crossAxisSpacing: _gap,
                  ),
                  itemCount: state.photos.length,
                  itemBuilder: (context, i) => FeedPhoto(
                    photo: state.photos[i].photo!,
                    title: state.photos[i].title,
                    radius: AppSpacing.radiusMedium,
                  ),
                ),
              ),
              if (state.photos.isNotEmpty && state.next != null)
                SliverToBoxAdapter(
                  child: FeedEnd(
                    more: state.failure == null
                        ? FeedMore.loading
                        : FeedMore.failed,
                    onRetry: _load,
                  ),
                ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: math.max(
                    MediaQuery.paddingOf(context).bottom,
                    KairoTabBar.contentPadding(context),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _placeholder(BuildContext context, PersonPhotosState state) {
    final l10n = context.l10n;
    if (state.loading) {
      return const Padding(
        padding: EdgeInsets.only(top: AppSpacing.spacing64),
        child: Center(child: KairoLoader()),
      );
    }
    final failure = state.failure;
    if (failure != null) {
      return EmptyState(
        icon: failure is NetworkFailure
            ? CupertinoIcons.wifi_slash
            : CupertinoIcons.exclamationmark_triangle,
        title: l10n.personPhotosError,
        action: KairoButton(
          label: l10n.tryAgain,
          variant: KairoButtonVariant.tinted,
          onPressed: _load,
        ),
      );
    }
    return EmptyState(
      icon: state.gone
          ? CupertinoIcons.person_crop_circle
          : CupertinoIcons.photo,
      title: state.gone ? l10n.personGone : l10n.personPhotosEmpty,
    );
  }
}
