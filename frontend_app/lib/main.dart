import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ui/widgets/system_bars.dart';

import 'package:waygo/ui/screens/home_screen.dart';

import 'data/repositories/session_store.dart';
import 'firebase_options.dart';
import 'domain/models/availability_alert.dart';
import 'ui/screens/session_gate.dart';
import 'ui/navigation/map_route_observer.dart';
import 'ui/navigation/password_reset_route.dart';
import 'ui/navigation/place_link.dart';

final _navigator = GlobalKey<NavigatorState>();
final _messenger = GlobalKey<ScaffoldMessengerState>();

Future<void> _listenForAvailabilityAlerts() async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    FirebaseMessaging.onMessage.listen((message) {
      if (SessionStore.instance.session == null ||
          !AvailabilityAlertEvents.instance.receive(message.data)) {
        return;
      }
      final notification = message.notification;
      if (notification == null) return;
      final text = [
        notification.title,
        notification.body,
      ].whereType<String>().where((part) => part.trim().isNotEmpty).join('\n');
      if (text.isEmpty) return;
      _messenger.currentState?.showSnackBar(
        SnackBar(
          content: Text(text),
          duration: const Duration(seconds: 8),
          showCloseIcon: true,
          action: SnackBarAction(
            label: 'Ver estación',
            onPressed: () {
              if (SessionStore.instance.session != null) {
                AvailabilityAlertEvents.instance.receive(
                  message.data,
                  open: true,
                );
              }
            },
          ),
        ),
      );
    });
    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      if (SessionStore.instance.acceptsNotificationOpen) {
        AvailabilityAlertEvents.instance.receive(message.data, open: true);
      }
    });
    final initial = await FirebaseMessaging.instance.getInitialMessage();
    if (initial != null && SessionStore.instance.acceptsNotificationOpen) {
      AvailabilityAlertEvents.instance.receive(initial.data, open: true);
    }
  } on FirebaseException catch (error) {
    debugPrint(
      'No se pudieron activar los avisos en primer plano: ${error.code}',
    );
  }
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    WidgetsBinding.instance.addObserver(placeLinks);
  }
  final defaultUrl = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? 'http://10.0.2.2:8080'
      : 'http://localhost:8080';

  const String envUrl = String.fromEnvironment('WAYGO_API_BASE_URL');
  final backendBaseUrl = envUrl.isNotEmpty ? envUrl : defaultUrl;

  SessionStore.instance.addListener(() {
    _navigator.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => HomeScreen(backendBaseUrl: Uri.parse(backendBaseUrl)),
      ),
      (_) => false,
    );
  });
  runApp(MyApp(backendBaseUrl: Uri.parse(backendBaseUrl)));
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _listenForAvailabilityAlerts();
    });
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.backendBaseUrl});

  final Uri backendBaseUrl;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigator,
      scaffoldMessengerKey: _messenger,
      navigatorObservers: [mapRouteObserver],
      onGenerateRoute: (settings) => settings.name == '/'
          ? MaterialPageRoute<void>(
              builder: (_) => SessionGate(baseUrl: backendBaseUrl),
            )
          : passwordResetRoute(settings.name, backendBaseUrl),
      onGenerateInitialRoutes: (name) {
        final reset = passwordResetRoute(name, backendBaseUrl);
        if (reset != null) return [reset];
        final uri = Uri.tryParse(name);
        if (uri != null) placeLinks.receive(uri);
        return [
          MaterialPageRoute<void>(
            settings: const RouteSettings(name: '/'),
            builder: (_) => SessionGate(baseUrl: backendBaseUrl),
          ),
        ];
      },
      title: 'WayGo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.light(),
      darkTheme: ThemeData.dark(),
      themeMode: ThemeMode.system,
      builder: (context, child) {
        // Preserve the existing light screen design independently of the bars.
        final screens = Theme(data: ThemeData.light(), child: child!);
        if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
          return screens;
        }
        return SystemBars(child: screens);
      },
    );
  }
}
