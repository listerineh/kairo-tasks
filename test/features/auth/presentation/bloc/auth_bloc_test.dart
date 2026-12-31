import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairotasks/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthState;

import '../../../../helpers/fake_notification_session.dart';
import '../../../../helpers/mocks.dart';

void main() {
  late MockSupabaseClient client;
  late MockGoTrueClient auth;

  setUp(() {
    client = MockSupabaseClient();
    auth = MockGoTrueClient();
    when(() => client.auth).thenReturn(auth);
  });

  test('initial state is unknown', () async {
    final bloc = AuthBloc(client, FakeNotificationSession());
    expect(bloc.state.status, AuthStatus.unknown);
    await bloc.close();
  });

  blocTest<AuthBloc, AuthState>(
    'AuthCheckRequested without a session emits unauthenticated',
    setUp: () => when(() => auth.currentSession).thenReturn(null),
    build: () => AuthBloc(client, FakeNotificationSession()),
    act: (bloc) => bloc.add(const AuthCheckRequested()),
    expect: () => [const AuthState(status: AuthStatus.unauthenticated)],
  );

  group('sign in errors', () {
    void signInThrows(Object error) => when(
      () => auth.signInWithPassword(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenThrow(error);

    const event = AuthSignInRequested(email: 'a@b.co', password: 'x');

    blocTest<AuthBloc, AuthState>(
      'an unreachable server is reported as offline, not as raw text',
      setUp: () => signInThrows(
        AuthRetryableFetchException(message: 'Failed host lookup'),
      ),
      build: () => AuthBloc(client, FakeNotificationSession()),
      act: (bloc) => bloc.add(event),
      expect: () => [
        const AuthState(status: AuthStatus.loading),
        isA<AuthState>()
            .having((s) => s.status, 'status', AuthStatus.error)
            .having((s) => s.offline, 'offline', isTrue),
      ],
    );

    blocTest<AuthBloc, AuthState>(
      'a refusal keeps the server message',
      setUp: () => signInThrows(const AuthException('Invalid login')),
      build: () => AuthBloc(client, FakeNotificationSession()),
      act: (bloc) => bloc.add(event),
      expect: () => [
        const AuthState(status: AuthStatus.loading),
        const AuthState(
          status: AuthStatus.error,
          errorMessage: 'Invalid login',
        ),
      ],
    );
  });
}
