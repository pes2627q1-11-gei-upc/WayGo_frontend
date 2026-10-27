import 'package:flutter/material.dart';

import '../../domain/usecases/get_user_profile.dart';
import '../../domain/usecases/update_user_profile.dart';
import '../controllers/consultar_perfil_bloc.dart';
import 'editar_perfil.dart';

class ConsultarPerfil extends StatefulWidget {
  const ConsultarPerfil({
    super.key,
    required this.getUserProfile,
    required this.updateUserProfile,
    this.accessToken,
  });

  final GetUserProfile getUserProfile;
  final UpdateUserProfile updateUserProfile;
  final String? accessToken;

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
    final profileBloc = ConsultarPerfilBloc(widget.getUserProfile);
    consultarPerfilBloc = profileBloc;
    profileBloc.loadProfile(widget.accessToken);
  }

  @override
  void dispose() {
    consultarPerfilBloc?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profileBloc = consultarPerfilBloc;
    if (profileBloc == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    const primaryGreen = Color.fromRGBO(23, 76, 58, 1);
    const accentGreen = Color.fromRGBO(71, 172, 58, 1);
    const grayText = Color.fromRGBO(107, 114, 128, 1);

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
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
                  const Text(
                    'Way',
                    style: TextStyle(
                      fontSize: 24,
                      fontFamily: 'Lexend',
                      fontWeight: FontWeight.bold,
                      color: primaryGreen,
                    ),
                  ),
                  const Text(
                    'Go',
                    style: TextStyle(
                      fontSize: 24,
                      fontFamily: 'Lexend',
                      fontWeight: FontWeight.bold,
                      color: accentGreen,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.black12, width: 1.5),
                    ),
                    child: IconButton(
                      onPressed: () {},
                      icon: const Icon(
                        Icons.notifications_none,
                        color: primaryGreen,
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
                    color: primaryGreen,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ListenableBuilder(
                      listenable: profileBloc,
                      builder: (context, child) {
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
                              Text('Cargando perfil...'),
                            ],
                          );
                        }

                        final profile = profileBloc.profile;
                        if (profile == null) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                profileBloc.errorMessage ??
                                    'No hay datos del perfil.',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontFamily: 'Inter',
                                  color: grayText,
                                ),
                              ),
                              if (widget.accessToken != null &&
                                  widget.accessToken!.trim().isNotEmpty)
                                TextButton(
                                  onPressed: () => profileBloc.loadProfile(
                                    widget.accessToken,
                                  ),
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
                                color: primaryGreen,
                              ),
                            ),
                            Text(
                              profile.email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 16,
                                fontFamily: 'Inter',
                                color: grayText,
                              ),
                            ),
                            const Text(
                              'Nivel: Oro',
                              style: TextStyle(
                                fontSize: 16,
                                fontFamily: 'Inter',
                                color: grayText,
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
              SizedBox(
                height: 72,
                child: ListenableBuilder(
                  listenable: profileBloc,
                  builder: (context, child) {
                    final currentProfile = profileBloc.profile;

                    return OutlinedButton(
                      onPressed: currentProfile == null
                          ? null
                          : () async {
                              final saved = await Navigator.push<bool>(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => EditarPerfil(
                                    profile: currentProfile,
                                    updateUserProfile: widget.updateUserProfile,
                                    accessToken: widget.accessToken,
                                  ),
                                ),
                              );

                              if (!mounted || saved != true) return;
                              await profileBloc.loadProfile(widget.accessToken);
                            },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        side: const BorderSide(color: Colors.black26),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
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
                            child: const Icon(
                              Icons.person_outline,
                              size: 30,
                              color: primaryGreen,
                            ),
                          ),
                          const SizedBox(width: 16),
                          const Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Datos personales',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black,
                                  ),
                                ),
                                Text(
                                  'Edita tu información personal',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: grayText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right, color: primaryGreen),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 72,
                child: OutlinedButton(
                  onPressed: () {
                    // Configurar seguridad
                  },
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    side: const BorderSide(color: Colors.black26),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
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
                        child: Icon(
                          Icons.security,
                          size: 30,
                          color: primaryGreen,
                        ),
                      ),
                      SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Seguridad',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.black,
                              ),
                            ),
                            Text(
                              'Cambia tu contraseña',
                              style: TextStyle(fontSize: 14, color: grayText),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right, color: primaryGreen),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 72,
                child: OutlinedButton(
                  onPressed: () {
                    // Configurar seguridad
                  },
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    side: const BorderSide(color: Colors.black26),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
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
                        child: Icon(
                          Icons.language,
                          size: 30,
                          color: primaryGreen,
                        ),
                      ),
                      SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Idioma',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.black,
                              ),
                            ),
                            ListenableBuilder(
                              listenable: profileBloc,
                              builder: (context, child) => Text(
                                profileBloc.profile?.languageDisplay ??
                                    'Idioma de la cuenta',
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: grayText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right, color: primaryGreen),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 16),
              SizedBox(
                height: 72,
                child: OutlinedButton(
                  onPressed: () {
                    // Ayuda
                  },
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    side: const BorderSide(color: Colors.black26),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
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
                        child: Icon(Icons.help, size: 30, color: primaryGreen),
                      ),
                      SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Ayuda',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.black,
                              ),
                            ),
                            Text(
                              'Ayuda y soporte, sobre WayGo',
                              style: TextStyle(fontSize: 14, color: grayText),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right, color: primaryGreen),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
