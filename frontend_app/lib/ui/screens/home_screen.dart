import 'package:flutter/material.dart';
import 'package:waygo/l10n/localizations.dart';
import 'package:waygo/data/repositories/auth_guest_impl.dart';

import '../../data/repositories/auth_login_impl.dart';
import '../../data/repositories/session_store.dart';
import '../controllers/login_bloc.dart';
import '../widgets/google_logo_icon.dart';
import '../controllers/guest_sesion_bloc.dart';
import 'login_screen.dart';
import 'map_screen.dart';
import 'register_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.backendBaseUrl, this.accessToken});

  final Uri backendBaseUrl;
  final String? accessToken;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final GuestSessionBloc guestSessionBloc;
  late final LoginBloc _loginBloc;

  @override
  void initState() {
    super.initState();
    final authGuest = AuthGuestImpl(baseUrl: widget.backendBaseUrl);
    guestSessionBloc = GuestSessionBloc(authGuest);
    _loginBloc = LoginBloc(AuthLoginImpl(baseUrl: widget.backendBaseUrl));
  }

  @override
  void dispose() {
    guestSessionBloc.dispose();
    _loginBloc.dispose();
    super.dispose();
  }

  Future<void> _handleGoogleLogin() async {
    final session = await _loginBloc.loginWithGoogle();
    if (!mounted) return;

    if (session != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.googleSignInSuccess),
          backgroundColor: Color.fromRGBO(71, 172, 58, 1),
          duration: Duration(seconds: 2),
        ),
      );

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => MapScreen(
            accessToken: session.access,
            refreshToken: session.refresh,
            baseUrl: widget.backendBaseUrl,
          ),
        ),
      );
    } else if (_loginBloc.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.localizedMessage(_loginBloc.errorMessage)!),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  Future<void> _continueAsGuest() async {
    final String? accessToken = await guestSessionBloc.continueAsGuest();

    if (!mounted) return;

    if (accessToken == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.localizedMessage(guestSessionBloc.errorMessage) ??
                context.l10n.guestSignInError,
          ),
        ),
      );
      return;
    }

    SessionStore.instance.beginGuestSession();

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (context) => MapScreen(
          accessToken: accessToken,
          baseUrl: widget.backendBaseUrl,
          isGuest: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const primaryGreen = Color.fromRGBO(23, 76, 58, 1);
    const accentGreen = Color.fromRGBO(71, 172, 58, 1);
    const grayText = Color.fromRGBO(107, 114, 128, 1);
    final isDark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: 24.0,
              vertical: 16.0,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Image.asset(
                      'assets/images/logo.png',
                      width: 160,
                      height: 160,
                      fit: BoxFit.contain,
                    ),
                  ),

                  const SizedBox(height: 8),

                  // Logo Title WayGo
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: const [
                      Text(
                        'Way',
                        style: TextStyle(
                          fontSize: 42,
                          fontFamily: 'Lexend',
                          fontWeight: FontWeight.bold,
                          color: primaryGreen,
                        ),
                      ),
                      Text(
                        'Go',
                        style: TextStyle(
                          fontSize: 42,
                          fontFamily: 'Lexend',
                          fontWeight: FontWeight.bold,
                          color: accentGreen,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // Subtitle
                  Text(
                    context.l10n.homeTagline,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 18,
                      fontFamily: 'Inter',
                      color: grayText,
                    ),
                  ),

                  const SizedBox(height: 48),

                  // Log in Button
                  SizedBox(
                    height: 56,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => LoginScreen(
                              backendBaseUrl: widget.backendBaseUrl,
                            ),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primaryGreen,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        context.l10n.login,
                        style: TextStyle(
                          fontSize: 16,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Register Button
                  SizedBox(
                    height: 56,
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => RegisterScreen(
                              backendBaseUrl: widget.backendBaseUrl,
                            ),
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        side: const BorderSide(
                          color: Colors.black12,
                          width: 1.5,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        context.l10n.register,
                        style: TextStyle(
                          fontSize: 16,
                          fontFamily: 'Inter',
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ListenableBuilder(
                    listenable: _loginBloc,
                    builder: (context, _) => SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: OutlinedButton(
                        onPressed: _loginBloc.isLoading
                            ? null
                            : _handleGoogleLogin,
                        style: OutlinedButton.styleFrom(
                          backgroundColor: isDark
                              ? const Color(0xFF131314)
                              : Colors.white,
                          foregroundColor: isDark ? Colors.white : Colors.black,
                          side: BorderSide(
                            color: isDark
                                ? const Color(0xFF8E918F)
                                : Colors.black12,
                            width: 1.5,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: _loginBloc.isLoading
                            ? SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: isDark ? Colors.white : Colors.black,
                                ),
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  GoogleLogoIcon(size: 20),
                                  SizedBox(width: 10),
                                  Flexible(
                                    child: Text(
                                      context.l10n.continueWithGoogle,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontFamily: 'Inter',
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 8),

                  ListenableBuilder(
                    listenable: guestSessionBloc,
                    builder: (context, child) => TextButton(
                      onPressed: guestSessionBloc.isLoading
                          ? null
                          : _continueAsGuest,
                      style: TextButton.styleFrom(
                        foregroundColor: grayText,
                        overlayColor: grayText.withValues(alpha: 0.1),
                      ),
                      child: guestSessionBloc.isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              context.l10n.continueAsGuest,
                              style: TextStyle(
                                fontSize: 14,
                                fontFamily: 'Inter',
                                color: grayText,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
