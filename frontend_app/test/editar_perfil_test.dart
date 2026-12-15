import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:waygo/l10n/app_localizations.dart';
import 'package:waygo/domain/adapters/user_info_adp.dart';
import 'package:waygo/domain/entities/user_profile.dart';
import 'package:waygo/domain/usecases/update_user_profile.dart';
import 'package:waygo/ui/controllers/editar_perfil_bloc.dart';
import 'package:waygo/ui/screens/editar_perfil.dart';

class FakeUserInfoAdapter implements UserInfoAdp {
  FakeUserInfoAdapter({this.shouldFail = false});
  final bool shouldFail;

  @override
  Future<UserProfile> getProfile(String accessToken) async {
    return const UserProfile(
      email: 'user@example.com',
      name: 'Carlos Soler',
      username: 'csoler',
      language: 'es',
      languageDisplay: 'Español',
      isBlocked: false,
    );
  }

  @override
  Future<UserProfile> updateProfile(
    String accessToken,
    String? name,
    String? username, {
    String? language,
  }) async {
    if (shouldFail) {
      throw Exception('El nombre de usuario ya está en uso');
    }
    return UserProfile(
      email: 'user@example.com',
      name: name ?? 'Carlos Soler',
      username: username ?? 'csoler',
      language: language ?? 'es',
      languageDisplay: 'Español',
      isBlocked: false,
    );
  }
}

void main() {
  const profile = UserProfile(
    email: 'user@example.com',
    name: 'Carlos Soler',
    username: 'csoler',
    language: 'es',
    languageDisplay: 'Español',
    isBlocked: false,
  );

  group('EditarPerfilBloc', () {
    test('saveProfile requiere token válido', () async {
      final updater = UpdateUserProfile(FakeUserInfoAdapter());
      final bloc = EditarPerfilBloc(updater, profile);
      final ok = await bloc.saveProfile(null, 'Nuevo Nombre', 'csoler');
      expect(ok, isFalse);
      expect(bloc.errorMessage, contains('Inicia sesión'));
    });

    test('saveProfile detecta cuando no se han cambiado datos', () async {
      final updater = UpdateUserProfile(FakeUserInfoAdapter());
      final bloc = EditarPerfilBloc(updater, profile);
      final ok = await bloc.saveProfile('token', 'Carlos Soler', 'csoler');
      expect(ok, isFalse);
      expect(bloc.errorMessage, contains('No has cambiado ningún dato'));
    });

    test('saveProfile actualiza el perfil cuando los datos son válidos', () async {
      final updater = UpdateUserProfile(FakeUserInfoAdapter());
      final bloc = EditarPerfilBloc(updater, profile);
      final ok = await bloc.saveProfile('token', 'Carlos Modificado', 'csoler');
      expect(ok, isTrue);
      expect(bloc.updatedProfile?.name, 'Carlos Modificado');
      expect(bloc.errorMessage, isNull);
    });

    test('saveProfile maneja excepciones del caso de uso', () async {
      final updater = UpdateUserProfile(FakeUserInfoAdapter(shouldFail: true));
      final bloc = EditarPerfilBloc(updater, profile);
      final ok = await bloc.saveProfile('token', 'Carlos', 'csoler_nuevo');
      expect(ok, isFalse);
      expect(bloc.errorMessage, contains('ya está en uso'));
    });
  });

  group('EditarPerfil Widget', () {
    testWidgets('renderiza formulario y valida campos obligatorios', (tester) async {
      final updater = UpdateUserProfile(FakeUserInfoAdapter());
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('es'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: EditarPerfil(
            profile: profile,
            updateUserProfile: updater,
            accessToken: 'token_123',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Datos personales'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Carlos Soler'), findsOneWidget);

      await tester.enterText(find.widgetWithText(TextFormField, 'Carlos Soler'), '');
      await tester.tap(find.text('Guardar cambios'));
      await tester.pumpAndSettle();

      expect(find.text('Escribe tu nombre.'), findsOneWidget);
    });

    testWidgets('valida que el nombre de usuario no contenga espacios', (tester) async {
      final updater = UpdateUserProfile(FakeUserInfoAdapter());
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('es'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: EditarPerfil(
            profile: profile,
            updateUserProfile: updater,
            accessToken: 'token_123',
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.widgetWithText(TextFormField, 'csoler'), 'usuario con espacios');
      await tester.tap(find.text('Guardar cambios'));
      await tester.pumpAndSettle();

      expect(find.text('El usuario no puede contener espacios.'), findsOneWidget);
    });

    testWidgets('guarda cambios correctamente y cierra la pantalla', (tester) async {
      final updater = UpdateUserProfile(FakeUserInfoAdapter());
      var popped = false;
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('es'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Navigator(
            onPopPage: (route, result) {
              popped = true;
              return route.didPop(result);
            },
            pages: [
              MaterialPage(
                child: EditarPerfil(
                  profile: profile,
                  updateUserProfile: updater,
                  accessToken: 'token_123',
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.widgetWithText(TextFormField, 'Carlos Soler'), 'Carlos Nuevo');
      await tester.tap(find.text('Guardar cambios'));
      await tester.pumpAndSettle();

      expect(popped, isTrue);
    });
  });
}
