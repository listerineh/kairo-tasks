import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/network/reachability.dart';
import '../../../../core/services/logger_service.dart';
import '../../../../core/session/people_changes.dart';
import '../../domain/entities/feed_item.dart';
import '../../domain/entities/reaction.dart';
import '../../domain/repositories/feed_repository.dart';

// Events

sealed class FeedEvent extends Equatable {
  const FeedEvent();

  @override
  List<Object?> get props => [];
}

/// The Muro is on screen: read it again and listen for news. [atTop] says
/// whether the list can change without moving under the reader.
class FeedOpened extends FeedEvent {
  const FeedOpened({required this.atTop});

  final bool atTop;

  @override
  List<Object?> get props => [atTop];
}

/// The Muro left the screen.
class FeedClosed extends FeedEvent {
  const FeedClosed();
}

/// Pull to refresh, or a tap on "Hay novedades"; [done] completes when the
/// answer is in, whatever it is.
class FeedRefreshed extends FeedEvent {
  const FeedRefreshed([this.done]);

  final Completer<void>? done;
}

/// The end of the list is near, or its retry was tapped.
class FeedEndReached extends FeedEvent {
  const FeedEndReached();
}

/// Who or what I may see is different (a friend, a block, my own setting).
class FeedAudienceChanged extends FeedEvent {
  const FeedAudienceChanged();
}

class FeedShareHintAnswered extends FeedEvent {
  const FeedShareHintAnswered();
}

/// I chose a reaction for a card, or took mine back ([kind] null).
class FeedReacted extends FeedEvent {
  const FeedReacted(this.target, this.kind);

  final ReactionTarget target;
  final ReactionKind? kind;

  @override
  List<Object?> get props => [target, kind];
}

/// I chose a reaction, here or on a profile.
class _Chosen extends FeedEvent {
  const _Chosen(this.target, this.kind);

  final ReactionTarget target;
  final ReactionKind? kind;

  @override
  List<Object?> get props => [target, kind];
}

class _NewsArrived extends FeedEvent {
  const _NewsArrived();
}

class _Reconnected extends FeedEvent {
  const _Reconnected();
}

// State

/// [offline]: nothing kept on this device and the server can't be reached.
enum FeedStatus { loading, ready, failure, offline }

/// The next page.
enum FeedMore { idle, loading, failed }

class FeedState extends Equatable {
  const FeedState({
    this.status = FeedStatus.loading,
    this.items = const [],
    this.next,
    this.more = FeedMore.idle,
    this.hasNews = false,
    this.fromDevice = false,
    this.offerSharing = false,
  });

  final FeedStatus status;
  final List<FeedItem> items;

  /// Where the next page starts; null at the end.
  final FeedCursor? next;
  final FeedMore more;

  /// Something new waits; the list does not move until it is asked to.
  final bool hasNews;

  /// The items are the copy kept on this device, not yet refreshed.
  final bool fromDevice;

  /// The "share which ones" card has not been answered.
  final bool offerSharing;

  FeedState copyWith({
    FeedStatus? status,
    FeedMore? more,
    bool? hasNews,
    bool? offerSharing,
  }) => FeedState(
    status: status ?? this.status,
    items: items,
    next: next,
    more: more ?? this.more,
    hasNews: hasNews ?? this.hasNews,
    fromDevice: fromDevice,
    offerSharing: offerSharing ?? this.offerSharing,
  );

  /// The same list with other reactions on its cards.
  FeedState reacting(CardReactions Function(FeedItem) reactions) => FeedState(
    status: status,
    items: [for (final i in items) i.withReactions(reactions(i))],
    next: next,
    more: more,
    hasNews: hasNews,
    fromDevice: fromDevice,
    offerSharing: offerSharing,
  );

  /// The same screen with these pages.
  FeedState showing(
    List<FeedItem> items, {
    required FeedCursor? next,
    bool fromDevice = false,
  }) => FeedState(
    status: FeedStatus.ready,
    items: items,
    next: next,
    fromDevice: fromDevice,
    offerSharing: offerSharing,
  );

  @override
  List<Object?> get props => [
    status,
    items,
    next,
    more,
    hasNews,
    fromDevice,
    offerSharing,
  ];
}

// Bloc

/// The Muro: the stored page first, then the server's, then page by page.
@injectable
class FeedBloc extends Bloc<FeedEvent, FeedState> {
  FeedBloc(this._repository, this._people) : super(const FeedState()) {
    on<FeedOpened>(_onOpened);
    on<FeedClosed>((_, _) => _stopListening());
    on<FeedRefreshed>((event, emit) async {
      await _load(emit, replace: true);
      event.done?.complete();
    });
    on<FeedEndReached>(_onEndReached);
    on<FeedAudienceChanged>((_, emit) {
      _outdated = true;
      return _reloadAll(emit);
    });
    on<FeedShareHintAnswered>((_, emit) async {
      emit(state.copyWith(offerSharing: false));
      await _repository.answerShareHint();
    });
    on<FeedReacted>((event, _) => _repository.react(event.target, event.kind));
    on<_Chosen>(
      (event, emit) => emit(
        state.reacting(
          (i) => i.target == event.target
              ? i.reactions.withMine(event.kind)
              : i.reactions,
        ),
      ),
    );
    on<_NewsArrived>((_, emit) => emit(state.copyWith(hasNews: true)));
    on<_Reconnected>((_, emit) => _load(emit, replace: false));
    // A block or a report must take its cards away even from behind.
    _peopleChanges = _people.stream.listen(
      (_) => add(const FeedAudienceChanged()),
    );
    // Also the ones I leave on someone's profile.
    _reacted = _repository.reacted.listen((r) => add(_Chosen(r.$1, r.$2)));
  }

  final FeedRepository _repository;
  final PeopleChanges _people;

  late final StreamSubscription<void> _peopleChanges;
  late final StreamSubscription<(ReactionTarget, ReactionKind?)> _reacted;
  StreamSubscription<void>? _news;
  StreamSubscription<bool>? _reconnect;

  /// The latest load; the answers of earlier ones are dropped.
  int _run = 0;

  /// The list may hold cards I can no longer see: the next answer replaces
  /// it, wherever the reader is.
  bool _outdated = false;

  Future<void> _onOpened(FeedOpened event, Emitter<FeedState> emit) async {
    _news ??= _repository.news().listen(
      (_) => add(const _NewsArrived()),
      onError: (Object _) {},
    );
    _reconnect ??= Reachability.instance.changes
        .where((online) => online)
        .listen((_) => add(const _Reconnected()));

    if (state.status != FeedStatus.ready) {
      final run = _run;
      final offer = !await _repository.shareHintAnswered();
      final stored = await _repository.stored();
      emit(state.copyWith(offerSharing: offer));
      if (stored != null && run == _run) {
        emit(state.showing(stored.items, next: stored.next, fromDevice: true));
      }
    }
    await _load(emit, replace: event.atTop);
  }

  /// Lets go of both at once: opening again right away must listen anew.
  void _stopListening() {
    unawaited(_news?.cancel());
    unawaited(_reconnect?.cancel());
    _news = null;
    _reconnect = null;
  }

  /// Reads the first page. With [replace] it takes the place of the list;
  /// without it, what changed waits behind "Hay novedades".
  Future<void> _load(Emitter<FeedState> emit, {required bool replace}) async {
    final run = ++_run;
    if (state.status == FeedStatus.failure ||
        state.status == FeedStatus.offline) {
      emit(state.copyWith(status: FeedStatus.loading));
    }
    final result = await _repository.page();
    if (run != _run) return;
    result.fold((failure) => _failed(failure, emit), (page) {
      final waits =
          !replace &&
          !_outdated &&
          !state.fromDevice &&
          state.status == FeedStatus.ready &&
          state.items.isNotEmpty;
      if (!waits) {
        _outdated = false;
        emit(state.showing(page.items, next: page.next));
        return;
      }
      // What others left on the cards does not move them, so it does not wait.
      final fresh = {for (final i in page.items) i.id: i.reactions};
      emit(state.reacting((i) => fresh[i.id] ?? i.reactions));
      const none = CardReactions();
      if (page.items.firstOrNull?.withReactions(none) !=
          state.items.first.withReactions(none)) {
        emit(state.copyWith(hasNews: true));
      }
    });
  }

  /// Reads again everything on screen, so that nothing jumps and nothing I
  /// may no longer see stays.
  Future<void> _reloadAll(Emitter<FeedState> emit) async {
    if (state.items.isEmpty) return _load(emit, replace: true);
    final run = ++_run;
    final wanted = state.items.length;
    final items = <FeedItem>[];
    FeedCursor? next;
    do {
      final result = await _repository.page(after: next);
      if (run != _run) return;
      final page = result.fold((failure) {
        _failed(failure, emit);
        return null;
      }, (page) => page);
      if (page == null) return;
      items.addAll(page.items);
      next = page.next;
    } while (next != null && items.length < wanted);
    _outdated = false;
    emit(state.showing(items, next: next));
  }

  Future<void> _onEndReached(
    FeedEndReached event,
    Emitter<FeedState> emit,
  ) async {
    final next = state.next;
    if (next == null || state.more == FeedMore.loading) return;
    final run = _run;
    emit(state.copyWith(more: FeedMore.loading));
    final result = await _repository.page(after: next);
    // The list was read again meanwhile: this page may not follow it.
    if (run != _run) {
      if (state.more == FeedMore.loading) {
        emit(state.copyWith(more: FeedMore.idle));
      }
      return;
    }
    result.fold((failure) => emit(state.copyWith(more: FeedMore.failed)), (
      page,
    ) {
      final known = {for (final i in state.items) i.id};
      emit(
        state
            .showing(
              [
                ...state.items,
                for (final i in page.items)
                  if (!known.contains(i.id)) i,
              ],
              next: page.next,
              fromDevice: state.fromDevice,
            )
            .copyWith(hasNews: state.hasNews),
      );
    });
  }

  void _failed(Failure failure, Emitter<FeedState> emit) {
    if (failure is! NetworkFailure) {
      LoggerService.instance.error(
        'Failed to load the feed',
        data: {'operation': 'feed.load', 'error': failure.message},
      );
    }
    // What is on screen stays; offline is said by the pill.
    if (state.status == FeedStatus.ready) return;
    emit(
      state.copyWith(
        status: failure is NetworkFailure
            ? FeedStatus.offline
            : FeedStatus.failure,
      ),
    );
  }

  @override
  Future<void> close() async {
    await _peopleChanges.cancel();
    await _reacted.cancel();
    _stopListening();
    return super.close();
  }
}
