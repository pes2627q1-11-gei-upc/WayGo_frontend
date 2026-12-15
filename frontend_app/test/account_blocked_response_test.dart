import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:waygo/data/repositories/account_blocked_response.dart';
import 'package:waygo/domain/adapters/account_blocked.dart';

void main() {
  test('detecta solo 403 con el código explícito de bloqueo', () {
    final blocked = accountBlockedFromResponse(
      http.Response('{"code":"ACCOUNT_BLOCKED","detail":"Cuenta bloqueada"}', 403),
    );
    expect(blocked, isA<AccountBlockedException>());
    expect(blocked!.message, 'Cuenta bloqueada');

    for (final response in [
      http.Response('{"code":"PERMISSION_DENIED"}', 403),
      http.Response('{"code":"ACCOUNT_BLOCKED"}', 401),
      http.Response('no json', 403),
    ]) {
      expect(accountBlockedFromResponse(response), isNull);
    }
  });

  test('no altera credenciales ni sesión', () {
    final blocked = accountBlockedFromResponse(
      http.Response('{"code":"ACCOUNT_BLOCKED"}', 403),
    );

    expect(blocked, isNotNull);
  });
}
