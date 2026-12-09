import 'package:flutter/material.dart';

import '../../domain/adapters/auth_login.dart';
import '../../domain/usecases/get_user_profile.dart';
import '../../domain/usecases/update_user_profile.dart';
import '../controllers/consultar_perfil_bloc.dart';
import '../widgets/common/waygo_bottom_navigation_bar.dart';
import 'editar_perfil.dart';
import 'home_screen.dart';
import 'map_screen.dart';
import 'vehicles_screen.dart';
import 'favorites_screen.dart';
import 'password_reset_screen.dart';

const _primaryGreen = Color.fromRGBO(23, 76, 58, 1);
const _grayText = Color.fromRGBO(107, 114, 128, 1);

class ConsultarPerfil extends StatefulWidget {
  const ConsultarPerfil({
    super.key,
    required this.getUserProfile,
    required this.updateUserProfile,
    this.accessToken,
    this.refreshToken,
    this.backendBaseUrl,
    this.authLogin,
    this.isGuest = false,
  });

  final GetUserProfile getUserProfile;
  final UpdateUserProfile updateUserProfile;
  final String? accessToken;
  final String? refreshToken;
  final bool isGuest;
  final Uri? backendBaseUrl;
  final AuthLogin? authLogin;

  @override
  State<ConsultarPerfil> createState() {
    return ConsultarPerfilState();
  }
}

class ConsultarPerfilState extends State<ConsultarPerfil> {
  ConsultarPerfilBloc? consultarPerfilBloc;

  @override
  void initState() {
    super.initState();
    final profileBloc = ConsultarPerfilBloc(
      widget.getUserProfile,
      widget.authLogin,
    );
    consultarPerfilBloc = profileBloc;
    if (!widget.isGuest) {
      profileBloc.loadProfile(widget.accessToken);
    }
  }

  @override
  void dispose() {
    consultarPerfilBloc?.dispose();
    super.dispose();
  }

  Future<void> _handleLogout() async {
    final bloc = consultarPerfilBloc;
    if (bloc == null || bloc.isLoggingOut) return;

    await bloc.logout(
      refreshToken: widget.refreshToken,
      accessToken: widget.accessToken,
      baseUrl: widget.backendBaseUrl,
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Sesión cerrada correctamente.'),
        backgroundColor: Color.fromRGBO(71, 172, 58, 1),
        duration: Duration(seconds: 2),
      ),
    );

    final effectiveBaseUrl =
        widget.backendBaseUrl ??
        Uri.parse(
          const String.fromEnvironment(
            'WAYGO_API_BASE_URL',
            defaultValue: 'http://localhost:8080',
          ),
        );

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (context) => HomeScreen(backendBaseUrl: effectiveBaseUrl),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final profileBloc = consultarPerfilBloc;
    if (profileBloc == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    const accentGreen = Color.fromRGBO(71, 172, 58, 1);

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - 16,
                ),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(left: 20, top: 10),
                            child: Image.asset(
                              'assets/images/logo.png',
                              width: 38,
                              height: 57,
                            ),
                          ),
                          const Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerStart,
                              child: Text.rich(
                                TextSpan(
                                  text: 'Way',
                                  children: [
                                    TextSpan(
                                      text: 'Go',
                                      style: TextStyle(color: accentGreen),
                                    ),
                                  ],
                                ),
                                style: TextStyle(
                                  fontSize: 24,
                                  fontFamily: 'Lexend',
                                  fontWeight: FontWeight.bold,
                                  color: _primaryGreen,
                                ),
                              ),
                            ),
                          ),
                          Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: Colors.black12,
                                width: 1.5,
                              ),
                            ),
                            child: IconButton(
                              onPressed: () {},
                              icon: const Icon(
                                Icons.notifications_none,
                                color: _primaryGreen,
                                size: 28,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          const Icon(
                            Icons.account_circle,
                            size: 80,
                            color: _primaryGreen,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ListenableBuilder(
                              listenable: profileBloc,
                              builder: (context, child) {
                                if (widget.isGuest) {
                                  return const Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Invitado',
                                        style: TextStyle(
                                          fontSize: 20,
                                          fontFamily: 'Lexend',
                                          fontWeight: FontWeight.bold,
                                          color: _primaryGreen,
                                        ),
                                      ),
                                      Text(
                                        'Estás usando una sesión de invitado.',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontFamily: 'Inter',
                                          color: _grayText,
                                        ),
                                      ),
                                    ],
                                  );
                                }
                                if (profileBloc.isLoading) {
                                  return const Row(
                                    children: [
                                      SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                      SizedBox(width: 10),
                                      Flexible(
                                        child: Text('Cargando perfil...'),
                                      ),
                                    ],
                                  );
                                }

                                final profile = profileBloc.profile;
                                if (profile == null) {
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        profileBloc.errorMessage ??
                                            'No hay datos del perfil.',
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontFamily: 'Inter',
                                          color: _grayText,
                                        ),
                                      ),
                                      if (widget.accessToken != null &&
                                          widget.accessToken!.trim().isNotEmpty)
                                        TextButton(
                                          onPressed: () => profileBloc
                                              .loadProfile(widget.accessToken),
                                          child: const Text('Reintentar'),
                                        ),
                                    ],
                                  );
                                }

                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      profile.name.isEmpty
                                          ? profile.username
                                          : profile.name,
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontFamily: 'Lexend',
                                        fontWeight: FontWeight.bold,
                                        color: _primaryGreen,
                                      ),
                                    ),
                                    Text(
                                      profile.email,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontFamily: 'Inter',
                                        color: _grayText,
                                      ),
                                    ),
                                    const Text(
                                      'Nivel: Oro',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontFamily: 'Inter',
                                        color: _grayText,
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 30),
                      ListenableBuilder(
                        listenable: profileBloc,
                        builder: (context, child) {
                          final currentProfile = profileBloc.profile;
                          return _ProfileMenuButton(
                            icon: Icons.person_outline,
                            title: 'Datos personales',
                            subtitle: 'Edita tu información personal',
                            onPressed: currentProfile == null
                                ? null
                                : () async {
                                    final saved = await Navigator.push<bool>(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => EditarPerfil(
                                          profile: currentProfile,
                                          updateUserProfile:
                                              widget.updateUserProfile,
                                          accessToken: widget.accessToken,
                                        ),
                                      ),
                                    );

                                    if (!mounted || saved != true) return;
                                    await profileBloc.loadProfile(
                                      widget.accessToken,
                                    );
                                  },
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      _ProfileMenuButton(
                        icon: Icons.security,
                        title: 'Seguridad',
                        subtitle: 'Cambia tu contraseña',
                        onPressed: () {
                          if (widget.isGuest) return;
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => PasswordResetScreen(
                                baseUrl:
                                    widget.backendBaseUrl ??
                                    Uri.parse(
                                      const String.fromEnvironment(
                                        'WAYGO_API_BASE_URL',
                                        defaultValue: 'http://localhost:8080',
                                      ),
                                    ),
                                initialEmail: profileBloc.profile?.email,
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      ListenableBuilder(
                        listenable: profileBloc,
                        builder: (context, child) => _ProfileMenuButton(
                          icon: Icons.language,
                          title: 'Idioma',
                          subtitle:
                              profileBloc.profile?.languageDisplay ??
                              'Idioma de la cuenta',
                          onPressed: () {
                            // Configurar idioma
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                      _ProfileMenuButton(
                        icon: Icons.help,
                        title: 'Ayuda',
                        subtitle: 'Ayuda y soporte, sobre WayGo',
                        onPressed: () {
                          // Ayuda
                        },
                      ),

                      const Spacer(),
                      const SizedBox(height: 24),

                      // Botón «Cerrar Sesión»
                      ListenableBuilder(
                        listenable: profileBloc,
                        builder: (context, child) {
                          return OutlinedButton(
                            onPressed: profileBloc.isLoggingOut
                                ? null
                                : _handleLogout,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 56),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              backgroundColor: Colors.white,
                              side: const BorderSide(
                                color: Colors.red,
                                width: 1.5,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: profileBloc.isLoggingOut
                                ? const SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      color: Colors.red,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.logout,
                                        color: Colors.red,
                                        size: 24,
                                      ),
                                      SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          'Cerrar Sesión',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontFamily: 'Inter',
                                            fontWeight: FontWeight.bold,
                                            color: Colors.red,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: WayGoBottomNavigationBar(
        selectedIndex: 3,
        onDestinationSelected: _navigateFromProfile,
      ),
    );
  }

  void _navigateFromProfile(int index) {
    if (index == 2) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => FavoritesScreen(
            baseUrl:
                widget.backendBaseUrl ?? Uri.parse('http://localhost:8080'),
            accessToken: widget.accessToken,
            isGuest: widget.isGuest,
            onDestinationSelected: (destination) {
              Navigator.pop(context);
              _navigateFromProfile(destination);
            },
          ),
        ),
      );
      return;
    }

    if (index == 1) {
      final baseUrl =
          widget.backendBaseUrl ??
          Uri.parse(
            const String.fromEnvironment(
              'WAYGO_API_BASE_URL',
              defaultValue: 'http://localhost:8080',
            ),
          );
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => VehiclesScreen(
            baseUrl: baseUrl,
            accessToken: widget.accessToken,
            refreshToken: widget.refreshToken,
            isGuest: widget.isGuest,
          ),
        ),
      );
    }
    if (index == 0) {
      final effectiveBaseUrl =
          widget.backendBaseUrl ??
          Uri.parse(
            const String.fromEnvironment(
              'WAYGO_API_BASE_URL',
              defaultValue: 'http://localhost:8080',
            ),
          );
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => MapScreen(
            accessToken: widget.accessToken,
            refreshToken: widget.refreshToken,
            baseUrl: effectiveBaseUrl,
            isGuest: widget.isGuest,
          ),
        ),
      );
    }
  }
}

class _ProfileMenuButton extends StatelessWidget {
  const _ProfileMenuButton({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onPressed,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 72),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        side: const BorderSide(color: Colors.black26),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              border: Border.all(color: Colors.black26),
            ),
            child: Icon(icon, size: 30, color: _primaryGreen),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 14, color: _grayText),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: _primaryGreen),
        ],
      ),
    );
  }
}
