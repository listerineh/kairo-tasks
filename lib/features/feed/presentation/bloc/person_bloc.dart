import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/network/reachability.dart';
import '../../../../core/services/logger_service.dart';
import '../../../../core/session/people_changes.dart';
import '../../domain/entities/feed_item.dart';
import '../../domain/entities/person.dart';
import '../../domain/entities/reaction.dart';
import '../../domain/repositories/feed_repository.dart';
import '../../domain/repositories/person_repository.dart';
import 'feed_bloc.dart' show FeedMore;

// Events

sealed class PersonEvent extends Equatable {
  const PersonEvent();

  @override
  List<Object?> get props => [];
}

/// The profile of [id] is on screen: show what is stored and read it again.
class PersonOpened extends PersonEvent {
  const PersonOpened(this.id);

  final String id;

  @override
  List<Object?> get props => [id];
}

/// Pull to refresh or a retry; [done] completes when the answer is in.
class PersonRefreshed extends PersonEvent {
  const PersonRefreshed([this.done]);

  final Completer<void>? done;
}

/// The end of the list is near, or its retry was tapped.
class PersonEndReached extends PersonEvent {
  const PersonEndReached();
}

/// I chose a reaction for a card, or took mine back ([kind] null).
class PersonReacted extends PersonEvent {
  const PersonReacted(this.target, this.kind);

  final ReactionTarget target;
  final ReactionKind? kind;

  @override
  List<Object?> get props => [target, kind];
}

/// A block, a report or the end of a friendship.
class _PeopleChanged extends PersonEvent {
  const _PeopleChanged();
}

// State

enum PersonStatus {
  loading,
  ready,
  failure,

  /// Nothing stored and no connection.
  offline,

  /// There is no profile for me; why is not said.
  gone,
}

class PersonState extends Equatable {
  const PersonState({
    this.status = PersonStatus.loading,
    this.person,
    this.items = const [],
    this.unseen = const {},
    this.next,
    this.more = FeedMore.idle,
  });

  final PersonStatus status;
  final Person? person;
  final List<FeedItem> items;

  /// On my own profile, the cards that my friends do not get.
  final Set<String> unseen;

  /// Where the next page starts; null at the end.
  final FeedCursor? next;
  final FeedMore more;

  PersonState copyWith({FeedMore? more, List<FeedItem>? items}) => PersonState(
    status: status,
    person: person,
    items: items ?? this.items,
    unseen: unseen,
    next: next,
    more: more ?? this.more,
  );

  @override
  List<Object?> get props => [status, person, items, unseen, next, more];
}

// Bloc

/// Someone's profile, or mine: the stored one first, then the server's.
@injectable
class PersonBloc extends Bloc<PersonEvent, PersonState> {
  PersonBloc(this._repository, this._people) : super(const PersonState()) {
    on<PersonOpened>(_onOpened);
    on<PersonRefreshed>((event, emit) async {
      await _load(emit);
      event.done?.complete();
    });
    on<PersonEndReached>(_onEndReached);
    on<PersonReacted>(_onReacted);
    on<_PeopleChanged>((_, emit) => _load(emit, startAgain: true));
    _peopleChanges = _people.stream.listen((_) => add(const _PeopleChanged()));
    _reconnect = Reachability.instance.changes
        .where((online) => online)
        .listen((_) => add(const PersonRefreshed()));
  }

  final PersonRepository _repository;
  final PeopleChanges _people;
  late final StreamSubscription<void> _peopleChanges;
  late final StreamSubscription<bool> _reconnect;

  String? _id;

  /// The latest load; the answers of earlier ones are dropped.
  int _run = 0;

  /// What I chose while a page was on its way, which may be from before.
  final _meanwhile = <ReactionTarget, ReactionKind?>{};

  Future<void> _onOpened(PersonOpened event, Emitter<PersonState> emit) async {
    _id = event.id;
    if (state.status != PersonStatus.ready) {
      final run = _run;
      final stored = await _repository.stored(event.id);
      if (stored != null && run == _run) emit(_showing(stored));
    }
    await _load(emit);
  }

  Future<void> _load(
    Emitter<PersonState> emit, {
    bool startAgain = false,
  }) async {
    final id = _id;
    if (id == null) return;
    final run = ++_run;
    _meanwhile.clear();
    if (state.status != PersonStatus.ready) emit(const PersonState());
    final result = await _repository.page(id);
    if (run != _run) return;
    result.fold(
      (failure) {
        _log(failure);
        // What is on screen stays, unless I may no longer see it.
        if (state.status == PersonStatus.ready && !startAgain) return;
        emit(
          PersonState(
            status: failure is NetworkFailure
                ? PersonStatus.offline
                : PersonStatus.failure,
          ),
        );
      },
      (page) {
        emit(
          page == null
              ? const PersonState(status: PersonStatus.gone)
              : _showing(page, before: startAgain ? null : state),
        );
      },
    );
  }

  /// [page] on screen. The pages of [before] that still follow it stay, so
  /// that nobody reading further down is moved.
  PersonState _showing(PersonPage page, {PersonState? before}) {
    final first = _withMeanwhile(page.activity.items);
    final last = first.lastOrNull;
    final at = before == null || last == null
        ? -1
        : before.items.indexWhere((i) => i.id == last.id);
    final follows = at >= 0 && at + 1 < before!.items.length;
    final ids = {for (final i in first) i.id};
    return PersonState(
      status: PersonStatus.ready,
      person: page.person,
      items: [
        ...first,
        if (follows)
          for (final i in before.items.skip(at + 1))
            if (!ids.contains(i.id)) i,
      ],
      unseen: {...page.unseen, if (follows) ...before.unseen.difference(ids)},
      next: follows ? before.next : page.activity.next,
      more: follows ? before.more : FeedMore.idle,
    );
  }

  Future<void> _onEndReached(
    PersonEndReached event,
    Emitter<PersonState> emit,
  ) async {
    final id = _id;
    final next = state.next;
    if (id == null || next == null || state.more == FeedMore.loading) return;
    emit(state.copyWith(more: FeedMore.loading));
    final result = await _repository.page(id, after: next);
    // The list started again meanwhile: this page does not follow it.
    if (state.next != next) return;
    result.fold(
      (failure) {
        _log(failure);
        emit(state.copyWith(more: FeedMore.failed));
      },
      (page) {
        if (page == null) {
          emit(const PersonState(status: PersonStatus.gone));
          return;
        }
        final known = {for (final i in state.items) i.id};
        emit(
          PersonState(
            status: PersonStatus.ready,
            person: state.person,
            items: [
              ...state.items,
              for (final i in _withMeanwhile(page.activity.items))
                if (!known.contains(i.id)) i,
            ],
            unseen: {...state.unseen, ...page.unseen},
            next: page.activity.next,
          ),
        );
      },
    );
  }

  Future<void> _onReacted(
    PersonReacted event,
    Emitter<PersonState> emit,
  ) async {
    final id = _id;
    if (id == null) return;
    _meanwhile[event.target] = event.kind;
    emit(state.copyWith(items: _withMeanwhile(state.items)));
    await _repository.react(id, event.target, event.kind);
  }

  List<FeedItem> _withMeanwhile(List<FeedItem> items) => [
    for (final i in items)
      if (_meanwhile.containsKey(i.target))
        i.withReactions(i.reactions.withMine(_meanwhile[i.target]))
      else
        i,
  ];

  void _log(Failure failure) {
    if (failure is NetworkFailure) return;
    LoggerService.instance.error(
      'Failed to load a profile',
      data: {'operation': 'person.load', 'error': failure.message},
    );
  }

  @override
  Future<void> close() async {
    await _peopleChanges.cancel();
    await _reconnect.cancel();
    return super.close();
  }
}
