import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:injectable/injectable.dart';

import '../../../../core/errors/failures.dart';
import '../../domain/entities/feed_item.dart';
import '../../domain/repositories/feed_repository.dart';
import '../../domain/repositories/person_repository.dart';

class PersonPhotosState extends Equatable {
  const PersonPhotosState({
    this.photos = const [],
    this.next,
    this.loading = false,
    this.failure,
    this.gone = false,
  });

  final List<TaskItem> photos;

  /// Where the next page starts; null at the end.
  final FeedCursor? next;
  final bool loading;

  /// Why the last page did not come.
  final Failure? failure;

  /// There are none for me; why is not said.
  final bool gone;

  @override
  List<Object?> get props => [photos, next, loading, failure, gone];
}

/// Every photo of someone that I may see, page by page.
@injectable
class PersonPhotosCubit extends Cubit<PersonPhotosState> {
  PersonPhotosCubit(this._repository) : super(const PersonPhotosState());

  final PersonRepository _repository;

  /// The first page of [id], or the one after what is on screen.
  Future<void> load(String id) async {
    if (state.loading) return;
    final before = state;
    emit(
      PersonPhotosState(
        photos: before.photos,
        next: before.next,
        loading: true,
      ),
    );
    final result = await _repository.photos(id, after: before.next);
    if (isClosed) return;
    emit(
      result.fold(
        (failure) => PersonPhotosState(
          photos: before.photos,
          next: before.next,
          failure: failure,
        ),
        (page) => page == null
            ? const PersonPhotosState(gone: true)
            : PersonPhotosState(
                photos: [
                  ...before.photos,
                  for (final item in page.items)
                    if (item is TaskItem && item.photo != null) item,
                ],
                next: page.next,
              ),
      ),
    );
  }
}
