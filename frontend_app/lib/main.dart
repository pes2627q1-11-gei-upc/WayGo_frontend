import 'package:flutter/material.dart';
import 'package:waygo/ui/screens/home_screen.dart';

void main() {
  const backendBaseUrl = String.fromEnvironment(
    'WAYGO_API_BASE_URL',
    defaultValue: 'http://localhost:8080',
  );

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
