import 'dart:io';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:waygo/data/repositories/auth_login_impl.dart';
import 'package:waygo/data/repositories/auth_register_impl.dart';
import 'package:waygo/data/repositories/user_info_impl.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));
  final baseUrl = Uri.parse('http://localhost:8080');

  test('Prueba de integración completa contra el backend local (Docker)', () async {
    // Verificar si el backend está escuchando en localhost:8080
    try {
      final res = await http.get(baseUrl.resolve('/api/auth/me/'));
      if (res.statusCode != 401 && res.statusCode != 200) {
        return; // Backend no disponible
      }
    } catch (_) {
      // Backend no encendido o inalcanzable, saltar test de integración real
      return;
    }

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final testEmail = 'e2e_user_$timestamp@example.com';
    final testUsername = 'e2e_user_$timestamp';
    const testPassword = 'Password123!';
    const testName = 'E2E User';

    final registerRepo = AuthRegisterImpl(baseUrl: baseUrl);
    final loginRepo = AuthLoginImpl(baseUrl: baseUrl);
    final userInfoRepo = UserInfoImpl(baseUrl: baseUrl);

    // 1. Registro (Crea cuenta con is_active=False)
    await registerRepo.registerUser(
      name: testName,
      username: testUsername,
      email: testEmail,
      password: testPassword,
    );

    // 2. Intentar login antes de verificar (Debe fallar con 401 Unauthorized)
    expect(
      () async => await loginRepo.login(
        identifier: testEmail,
        password: testPassword,
      ),
      throwsA(anything),
    );

    // 3. Obtener el código de verificación generado en Redis/Cache ejecutando comando docker
    final processResult = await Process.run(
      'docker',
      [
        'exec',
        'backend-backend-1',
        'python',
        'manage.py',
        'shell',
        '-c',
        "from django.core.cache import cache; print(cache.get('email_verification:code:$testEmail'))",
      ],
    );

    final rawCodeOutput = processResult.stdout.toString();
    final codeMatch = RegExp(r'\b\d{6}\b').firstMatch(rawCodeOutput);
    expect(codeMatch, isNotNull, reason: 'Código de verificación no encontrado en caché');
    final code = codeMatch!.group(0)!;

    // 4. Verificar email con /api/auth/verify-email/
    await registerRepo.verifyEmail(email: testEmail, code: code);

    // 5. Iniciar sesión tras verificar
    final session = await loginRepo.login(
      identifier: testEmail,
      password: testPassword,
    );

    expect(session.access, isNotEmpty);
    expect(session.isGuest, isFalse);

    // 6. Consultar perfil con el token de acceso obtenido
    final profile = await userInfoRepo.getProfile(session.access);
    expect(profile.email, testEmail);
    expect(profile.username, testUsername);
    expect(profile.name, testName);
  });
}
