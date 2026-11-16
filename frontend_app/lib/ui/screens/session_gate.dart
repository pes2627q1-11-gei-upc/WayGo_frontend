import 'package:material_ui/material_ui.dart';
import '../../data/repositories/session_store.dart';
import '../../domain/models/auth_session.dart';
import 'home_screen.dart';
import 'map_screen.dart';

class SessionGate extends StatefulWidget {
  const SessionGate({super.key, required this.baseUrl});
  final Uri baseUrl;
  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  late Future<AuthSession?> _restoration;
  @override
  void initState() {
    super.initState();
    _restoration = SessionStore.instance.restore(widget.baseUrl);
  }
  @override
  Widget build(BuildContext context) => FutureBuilder<AuthSession?>(
    future: _restoration,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (snapshot.hasError) {
        return Scaffold(body: Center(child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('No se pudo recuperar la sesión. Comprueba la conexión.'),
            TextButton(
              onPressed: () => setState(() {
                _restoration = SessionStore.instance.restore(widget.baseUrl);
              }),
              child: const Text('Reintentar'),
            ),
          ],
        )));
      }
      final session = snapshot.data;
      return session == null
          ? HomeScreen(backendBaseUrl: widget.baseUrl)
          : MapScreen(baseUrl: widget.baseUrl, accessToken: session.access,
              refreshToken: session.refresh);
    },
  );
}
