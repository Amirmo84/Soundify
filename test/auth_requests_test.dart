import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:soundify/core/network/dio_client.dart';
import 'package:soundify/data/models/auth_tokens.dart';
import 'package:soundify/data/repositories/auth_repository.dart';
import 'package:soundify/features/auth/auth_controller.dart';

import 'helpers/fake_server.dart';
import 'helpers/fakes.dart';

void main() {
  group('AuthRepository requests (documented bodies)', () {
    late FakeServer server;
    late AuthRepository repo;
    Object? lastBody;

    setUp(() {
      server = FakeServer((o, body) async {
        lastBody = body;
        return (200, {'message': 'ok', 'success': true});
      });
      repo = AuthRepository(
        Dio(BaseOptions(baseUrl: 'https://api.test'))
          ..httpClientAdapter = server,
      );
    });

    test('password reset confirm → {email, code, new_password}', () async {
      await repo.confirmPasswordReset(
        email: 'a@b.co',
        code: '654321',
        newPassword: 'NewStrongPass123',
      );
      expect(server.requests.single.path, '/auth/password/reset/confirm/');
      expect(lastBody, {
        'email': 'a@b.co',
        'code': '654321',
        'new_password': 'NewStrongPass123',
      });
    });

    test(
      'logout → POST /auth/logout/ {refresh} with the access token',
      () async {
        await repo.logout(
          const AuthTokens(accessToken: 'acc', refreshToken: 'ref'),
        );
        final request = server.requests.single;
        expect(request.method, 'POST');
        expect(request.path, '/auth/logout/');
        expect(request.headers['Authorization'], 'Bearer acc');
        expect(lastBody, {'refresh': 'ref'});
      },
    );
  });

  group('AuthController.logout', () {
    late FakeAuthRepository repo;
    late MemoryTokenStorage storage;
    late ProviderContainer container;

    setUp(() async {
      repo = FakeAuthRepository();
      storage = MemoryTokenStorage()..tokens = FakeAuthRepository.tokens;
      container = ProviderContainer(
        overrides: [
          authRepositoryProvider.overrideWithValue(repo),
          tokenStorageProvider.overrideWithValue(storage),
        ],
      );
      await container.read(authControllerProvider.future);
    });
    tearDown(() => container.dispose());

    test(
      'clears tokens, signs out, and blacklists the refresh token',
      () async {
        await container.read(authControllerProvider.notifier).logout();
        await Future<void>.delayed(Duration.zero); // background call

        expect(storage.tokens, isNull);
        expect(
          container.read(authControllerProvider).value!.isSignedIn,
          isFalse,
        );
        expect(repo.loggedOut.single.refreshToken, 'ref');
      },
    );

    test('offline: still signed out locally, no error', () async {
      repo.failLogout = true;
      await container.read(authControllerProvider.notifier).logout();
      await Future<void>.delayed(Duration.zero);

      expect(storage.tokens, isNull);
      expect(container.read(authControllerProvider).value!.isSignedIn, isFalse);
    });
  });
}
