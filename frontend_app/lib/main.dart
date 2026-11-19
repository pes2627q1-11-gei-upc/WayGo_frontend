import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'ui/widgets/system_bars.dart';
import 'package:waygo/ui/screens/home_screen.dart';
import 'data/repositories/session_store.dart';
import 'ui/screens/session_gate.dart';
import 'ui/navigation/map_route_observer.dart';

final _navigator = GlobalKey<NavigatorState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }
  final defaultUrl = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? 'http://10.0.2.2:8080'
      : 'http://localhost:8080';

  const String envUrl = String.fromEnvironment('WAYGO_API_BASE_URL');
  final backendBaseUrl = envUrl.isNotEmpty ? envUrl : defaultUrl;

  SessionStore.instance.addListener(() {
    _navigator.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => HomeScreen(backendBaseUrl: Uri.parse(backendBaseUrl))),
      (_) => false,
    );
  });
  runApp(MyApp(backendBaseUrl: Uri.parse(backendBaseUrl)));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.backendBaseUrl});

  final Uri backendBaseUrl;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigator,
      navigatorObservers: [mapRouteObserver],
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
      home: SessionGate(baseUrl: backendBaseUrl),
    );
  }
}
