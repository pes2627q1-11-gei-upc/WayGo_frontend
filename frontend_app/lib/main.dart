import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/repositories/session_store.dart';
import 'domain/adapters/account_blocked.dart';
import 'domain/models/availability_alert.dart';
import 'firebase_options.dart';
import 'l10n/app_localizations.dart';
import 'l10n/localizations.dart';
import 'ui/controllers/app_language.dart';
import 'ui/navigation/map_route_observer.dart';
import 'ui/navigation/password_reset_route.dart';
import 'ui/navigation/place_link.dart';
import 'ui/screens/home_screen.dart';
import 'ui/screens/session_gate.dart';
import 'ui/widgets/account_blocked_notice.dart';
import 'ui/widgets/system_bars.dart';

final _navigator = GlobalKey<NavigatorState>();
bool _blockedNoticeVisible = false;
OverlayEntry? _availabilityBanner;
Timer? _availabilityBannerTimer;

void _dismissAvailabilityBanner() {
  _availabilityBannerTimer?.cancel();
  _availabilityBannerTimer = null;
  _availabilityBanner?.remove();
  _availabilityBanner?.dispose();
  _availabilityBanner = null;
}

void _showAvailabilityBanner({
  String? title,
  String? body,
  required VoidCallback onViewStation,
}) {
  final overlay = _navigator.currentState?.overlay;
  if (overlay == null || (title == null && body == null)) return;

  _dismissAvailabilityBanner();
  final banner = OverlayEntry(
    builder: (context) => Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        minimum: const EdgeInsets.symmetric(horizontal: 16),
        child: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Material(
                color: const Color(0xFFF7F9F6),
                elevation: 6,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: const BorderSide(color: Color(0xFFBCD8AA)),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const CircleAvatar(
                            backgroundColor: Color(0xFFEAF4E8),
                            foregroundColor: Color(0xFF2B4E3E),
                            child: Icon(Icons.notifications_active_outlined),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Semantics(
                              liveRegion: true,
                              child: Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (title != null)
                                      Text(
                                        title,
                                        style: const TextStyle(
                                          color: Color(0xFF2B4E3E),
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    if (body != null) Text(body),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: context.l10n.closeAlert,
                            color: const Color(0xFF2B4E3E),
                            onPressed: _dismissAvailabilityBanner,
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFF2B4E3E),
                          ),
                          onPressed: () {
                            _dismissAvailabilityBanner();
                            onViewStation();
                          },
                          child: Text(context.l10n.viewStation),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  overlay.insert(banner);
  _availabilityBanner = banner;
  _availabilityBannerTimer = Timer(
    const Duration(seconds: 8),
    _dismissAvailabilityBanner,
  );
}

String? _notificationText(String? value) {
  final text = value?.trim();
  return text == null || text.isEmpty ? null : text;
}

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
      _showAvailabilityBanner(
        title: _notificationText(notification.title),
        body: _notificationText(notification.body),
        onViewStation: () {
          if (SessionStore.instance.session != null) {
            AvailabilityAlertEvents.instance.receive(message.data, open: true);
          }
        },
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

Future<void> main() async {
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
    final session = SessionStore.instance.session;
    if (session == null) {
      _blockedNoticeVisible = false;
      _dismissAvailabilityBanner();
      _navigator.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => HomeScreen(backendBaseUrl: Uri.parse(backendBaseUrl)),
        ),
        (_) => false,
      );
      return;
    }
    if (!session.isBlocked) {
      _blockedNoticeVisible = false;
      return;
    }
    if (_blockedNoticeVisible) return;
    _blockedNoticeVisible = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _navigator.currentContext;
      if (context == null || SessionStore.instance.session?.isBlocked != true) {
        _blockedNoticeVisible = false;
        return;
      }
      unawaited(
        showAccountBlockedNotice(
          context,
          AccountBlockedException(
            SessionStore.instance.accountBlockedMessage ?? '',
          ),
        ),
      );
    });
  });
  await AppLanguage.instance.restore();
  runApp(MyApp(backendBaseUrl: Uri.parse(backendBaseUrl)));
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _listenForAvailabilityAlerts();
    });
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.backendBaseUrl, this.language});

  final Uri backendBaseUrl;
  final AppLanguage? language;

  @override
  Widget build(BuildContext context) {
    final appLanguage = language ?? AppLanguage.instance;
    return AppLanguageScope(
      language: appLanguage,
      child: Builder(
        builder: (context) => _buildApp(AppLanguage.of(context).value),
      ),
    );
  }

  Widget _buildApp(Locale locale) {
    return MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      navigatorKey: _navigator,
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
