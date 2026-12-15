import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:waygo/domain/adapters/user_info_adp.dart';
import 'package:waygo/domain/entities/user_profile.dart';
import 'package:waygo/domain/models/map_place.dart';
import 'package:waygo/domain/usecases/get_user_profile.dart';
import 'package:waygo/domain/usecases/update_user_profile.dart';
import 'package:waygo/l10n/app_localizations.dart';
import 'package:waygo/ui/screens/consultar_perfil.dart';
import 'package:waygo/ui/screens/editar_perfil.dart';
import 'package:waygo/ui/screens/home_screen.dart';
import 'package:waygo/ui/screens/login_screen.dart';
import 'package:waygo/ui/screens/password_reset_screen.dart';
import 'package:waygo/ui/screens/place_details_screen.dart';
import 'package:waygo/ui/screens/register_screen.dart';

class FakeUserInfoAdapter implements UserInfoAdp {
  @override
  Future<UserProfile> getProfile(String accessToken) async {
    return const UserProfile(
      email: 'user@example.com',
      name: 'User Test',
      username: 'usertest',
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
    return UserProfile(
      email: 'user@example.com',
      name: name ?? 'User Test Updated',
      username: username ?? 'usertest',
      language: language ?? 'es',
      languageDisplay: 'Español',
      isBlocked: false,
    );
  }
}

void main() {
  final baseUrl = Uri.parse('http://localhost:8080');
  const profile = UserProfile(
    email: 'user@example.com',
    name: 'User Test',
    username: 'usertest',
    language: 'es',
    languageDisplay: 'Español',
    isBlocked: false,
  );

  const mapPlace = MapPlace(
    id: '1',
    name: 'Estació Prueba',
    address: 'Barcelona',
    position: LatLng(41.4, 2.1),
    kind: PlaceKind.bikeStation,
    availableBikes: 5,
    available: true,
  );

  final fakeAdp = FakeUserInfoAdapter();
  final getUserProfile = GetUserProfile(fakeAdp);
  final updateUserProfile = UpdateUserProfile(fakeAdp);

  for (final locale in [const Locale('ca'), const Locale('en')]) {
    group('Localizaciones en idioma ${locale.languageCode}', () {
      testWidgets('renderiza HomeScreen y LoginScreen', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: HomeScreen(backendBaseUrl: baseUrl),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(HomeScreen), findsOneWidget);

        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: LoginScreen(backendBaseUrl: baseUrl),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(LoginScreen), findsOneWidget);
      });

      testWidgets('renderiza RegisterScreen y PasswordResetScreen', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: RegisterScreen(backendBaseUrl: baseUrl),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(RegisterScreen), findsOneWidget);

        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: PasswordResetScreen(baseUrl: baseUrl),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(PasswordResetScreen), findsOneWidget);
      });

      testWidgets('renderiza ConsultarPerfil, EditarPerfil y PlaceDetailsScreen', (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: ConsultarPerfil(
              getUserProfile: getUserProfile,
              updateUserProfile: updateUserProfile,
              backendBaseUrl: baseUrl,
              accessToken: 'token',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(ConsultarPerfil), findsOneWidget);

        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: EditarPerfil(
              profile: profile,
              updateUserProfile: updateUserProfile,
              accessToken: 'token',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(EditarPerfil), findsOneWidget);

        await tester.pumpWidget(
          MaterialApp(
            locale: locale,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: PlaceDetailsScreen(
              place: mapPlace,
              onDirections: () {},
              onDestinationSelected: (_) {},
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(PlaceDetailsScreen), findsOneWidget);
      });
    });
  }
}
