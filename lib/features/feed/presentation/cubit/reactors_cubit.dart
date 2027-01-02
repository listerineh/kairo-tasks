import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/errors/failures.dart';
import '../../domain/entities/reaction.dart';
import '../../domain/repositories/feed_repository.dart';

/// Loading while it has neither.
class ReactorsState extends Equatable {
  const ReactorsState({this.reactors, this.failure});

  final Reactors? reactors;
  final Failure? failure;

  @override
  List<Object?> get props => [reactors, failure];
}

/// Who reacted to one card.
@injectable
class ReactorsCubit extends Cubit<ReactorsState> {
  ReactorsCubit(this._repository) : super(const ReactorsState());

  final FeedRepository _repository;

  Future<void> load(ReactionTarget target) async {
    emit(const ReactorsState());
    final result = await _repository.reactors(target);
    if (isClosed) return;
    emit(
      result.fold(
        (failure) => ReactorsState(failure: failure),
        (reactors) => ReactorsState(reactors: reactors),
      ),
    );
  }
}
