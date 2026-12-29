import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/features/photos/domain/entities/task_photo.dart';
import 'package:kairotasks/features/photos/domain/repositories/photo_repository.dart';
import 'package:kairotasks/features/photos/domain/services/photo_processor.dart';
import 'package:kairotasks/features/photos/presentation/cubit/photos_cubit.dart';
import 'package:mocktail/mocktail.dart';

class MockPhotoRepository extends Mock implements PhotoRepository {}

class MockCapture extends Mock implements PhotoCapture {}

class MockProcessor extends Mock implements PhotoProcessor {}

void main() {
  late MockPhotoRepository repository;
  late MockCapture capture;
  late MockProcessor processor;
  late PhotosCubit cubit;

  const processed = ProcessedPhoto(
    full: [1],
    thumb: [2],
    width: 4,
    height: 3,
  );
  final kept = TaskPhoto(
    id: 'p1',
    taskId: 't1',
    ownerId: 'me',
    path: 'me/t1/p1.jpg',
    thumbPath: 'me/t1/p1_thumb.jpg',
    width: 4,
    height: 3,
    takenAt: DateTime(2026, 12, 29),
  );

  setUpAll(() => registerFallbackValue(processed));

  setUp(() {
    repository = MockPhotoRepository();
    capture = MockCapture();
    processor = MockProcessor();
    cubit = PhotosCubit(repository, capture, processor);
    when(() => processor.process(any())).thenAnswer((_) async => processed);
    when(
      () => repository.attach(any(), any()),
    ).thenAnswer((_) async => Right(kept));
    when(
      () => repository.remove(any()),
    ).thenAnswer((_) async => const Right(unit));
  });

  tearDown(() => cubit.close());

  test('a cancelled camera changes nothing', () async {
    when(() => capture.takePhoto()).thenAnswer((_) async => null);

    expect(await cubit.capture('t1'), PhotoCaptureResult.cancelled);
    verifyNever(() => processor.process(any()));
    expect(cubit.state.photos, isEmpty);
  });

  test('a refused camera reports denied', () async {
    when(() => capture.takePhoto()).thenThrow(const CameraDenied());

    expect(await cubit.capture('t1'), PhotoCaptureResult.denied);
    verifyNever(() => repository.attach(any(), any()));
  });

  test('a taken photo is processed, kept and shown at once', () async {
    when(() => capture.takePhoto()).thenAnswer((_) async => '/tmp/cam.jpg');

    expect(await cubit.capture('t1'), PhotoCaptureResult.saved);
    verify(() => processor.process('/tmp/cam.jpg')).called(1);
    verify(() => repository.attach('t1', processed)).called(1);
    expect(cubit.state.photoFor('t1'), kept);
    expect(cubit.state.busyTaskId, isNull);
  });

  test('a processing error reports failed and clears busy', () async {
    when(() => capture.takePhoto()).thenAnswer((_) async => '/tmp/cam.jpg');
    when(() => processor.process(any())).thenThrow(StateError('codec'));

    expect(await cubit.capture('t1'), PhotoCaptureResult.failed);
    expect(cubit.state.busyTaskId, isNull);
  });

  test('remove hides the photo and asks the repository', () async {
    when(() => capture.takePhoto()).thenAnswer((_) async => '/tmp/cam.jpg');
    await cubit.capture('t1');

    await cubit.remove('t1');

    expect(cubit.state.photoFor('t1'), isNull);
    verify(() => repository.remove('t1')).called(1);
  });
}
