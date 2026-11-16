import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:waygo/ui/screens/home_screen.dart';
import 'data/repositories/session_store.dart';
import 'ui/screens/session_gate.dart';

final _navigator = GlobalKey<NavigatorState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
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
      title: 'WayGo',
      debugShowCheckedModeBanner: false,
      home: SessionGate(baseUrl: backendBaseUrl),
    );
  }
}
