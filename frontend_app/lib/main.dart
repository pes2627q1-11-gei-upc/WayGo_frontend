import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:waygo/ui/screens/home_screen.dart';

void main() {
  final defaultUrl = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? 'http://10.0.2.2:8080'
      : 'http://localhost:8080';

  const String envUrl = String.fromEnvironment('WAYGO_API_BASE_URL');
  final backendBaseUrl = envUrl.isNotEmpty ? envUrl : defaultUrl;

  runApp(MyApp(backendBaseUrl: Uri.parse(backendBaseUrl)));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.backendBaseUrl});

  final Uri backendBaseUrl;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WayGo',
      debugShowCheckedModeBanner: false,
      home: HomeScreen(backendBaseUrl: backendBaseUrl),
    );
  }
}
