import 'package:flutter_test/flutter_test.dart';

import 'package:soundify/data/models/auth_tokens.dart';
import 'package:soundify/features/auth/validators.dart';

void main() {
  group('AuthTokens.tryParse', () {
    test('short names at top level', () {
      final t = AuthTokens.tryParse({'access': 'a', 'refresh': 'r'})!;
      expect(t.accessToken, 'a');
      expect(t.refreshToken, 'r');
    });

    test('snake_case names', () {
      final t = AuthTokens.tryParse(
        {'access_token': 'a', 'refresh_token': 'r', 'user': {}},
      )!;
      expect(t.accessToken, 'a');
      expect(t.refreshToken, 'r');
    });

    test('nested under tokens', () {
      final t = AuthTokens.tryParse({
        'user': {'id': 1},
        'tokens': {'access': 'a', 'refresh': 'r'},
      })!;
      expect(t.accessToken, 'a');
      expect(t.refreshToken, 'r');
    });

    test('no token → null', () {
      expect(AuthTokens.tryParse({'user': {'id': 1}}), isNull);
      expect(AuthTokens.tryParse('nope'), isNull);
      expect(AuthTokens.tryParse(null), isNull);
    });
  });

  group('Validators', () {
    test('email', () {
      expect(Validators.email(''), isNotNull);
      expect(Validators.email('foo'), isNotNull);
      expect(Validators.email('foo@bar'), isNotNull);
      expect(Validators.email(' user.name+x@mail.example.com '), isNull);
    });

    test('username', () {
      expect(Validators.username('ab'), isNotNull);
      expect(Validators.username('علی'), isNotNull);
      expect(Validators.username('amir_84'), isNull);
    });

    test('new password', () {
      expect(Validators.newPassword('short1'), isNotNull);
      expect(Validators.newPassword('onlyletters'), isNotNull);
      expect(Validators.newPassword('12345678'), isNotNull);
      expect(Validators.newPassword('passw0rd'), isNull);
    });

    test('confirm password', () {
      final v = Validators.confirmPassword(() => 'passw0rd');
      expect(v('different1'), isNotNull);
      expect(v('passw0rd'), isNull);
    });
  });
}
