import 'package:flutter/material.dart';
import 'package:waygo/l10n/localizations.dart';

import '../../domain/adapters/auth_login.dart';
import '../../domain/usecases/get_user_profile.dart';
import '../../domain/usecases/update_user_profile.dart';
import '../controllers/app_language.dart';
import '../controllers/consultar_perfil_bloc.dart';
import '../widgets/common/waygo_bottom_navigation_bar.dart';
import 'editar_perfil.dart';
import 'home_screen.dart';
import 'map_screen.dart';
import 'vehicles_screen.dart';
import 'favorites_screen.dart';
import 'password_reset_screen.dart';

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
  bool _savingLanguage = false;

  Future<void> _selectLanguage() async {
    final language = AppLanguage.of(context);
    final selected = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(context.l10n.selectLanguage),
        children: [
          for (final option in AppLanguage.labels.entries)
            ListTile(
              title: Text(option.value),
              selected: option.key == language.value.languageCode,
              trailing: option.key == language.value.languageCode
                  ? const Icon(Icons.check)
                  : null,
              onTap: () => Navigator.pop(context, option.key),
            ),
        ],
      ),
    );
    if (!mounted ||
        selected == null ||
        selected == language.value.languageCode) {
      return;
    }

    setState(() => _savingLanguage = true);
    try {
      await language.select(selected);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.languageSaveError)));
    } finally {
      if (mounted) setState(() => _savingLanguage = false);
    }
  }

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
      SnackBar(
        content: Text(context.l10n.loggedOut),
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

    const primaryGreen = Color.fromRGBO(23, 76, 58, 1);
    const accentGreen = Color.fromRGBO(71, 172, 58, 1);
    const grayText = Color.fromRGBO(107, 114, 128, 1);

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
                              border: Border.all(
                                color: Colors.black12,
                                width: 1.5,
                              ),
                            ),
                            child: IconButton(
                              tooltip: context.l10n.notifications,
                              onPressed: () {},
                              icon: const Icon(
                                Icons.campaign_outlined,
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
                                if (widget.isGuest) {
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        context.l10n.guest,
                                        style: TextStyle(
                                          fontSize: 20,
                                          fontFamily: 'Lexend',
                                          fontWeight: FontWeight.bold,
                                          color: primaryGreen,
                                        ),
                                      ),
                                      Text(
                                        context.l10n.guestSession,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontFamily: 'Inter',
                                          color: grayText,
                                        ),
                                      ),
                                    ],
                                  );
                                }
                                if (profileBloc.isLoading) {
                                  return Row(
                                    children: [
                                      SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                      SizedBox(width: 10),
                                      Text(context.l10n.loadingProfile),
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
                                        context.localizedMessage(
                                              profileBloc.errorMessage,
                                            ) ??
                                            context.l10n.noProfileData,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontFamily: 'Inter',
                                          color: grayText,
                                        ),
                                      ),
                                      if (widget.accessToken != null &&
                                          widget.accessToken!.trim().isNotEmpty)
                                        TextButton(
                                          onPressed: () => profileBloc
                                              .loadProfile(widget.accessToken),
                                          child: Text(context.l10n.retry),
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
                                    Text(
                                      context.l10n.goldLevel,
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
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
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
                                  Expanded(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          context.l10n.personalDetails,
                                          style: TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.black,
                                          ),
                                        ),
                                        Text(
                                          context.l10n.editPersonalDetails,
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: grayText,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(
                                    Icons.chevron_right,
                                    color: primaryGreen,
                                  ),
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
                                  Icons.security,
                                  size: 30,
                                  color: primaryGreen,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      context.l10n.security,
                                      style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.black,
                                      ),
                                    ),
                                    Text(
                                      context.l10n.changeYourPassword,
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: grayText,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right,
                                color: primaryGreen,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 72,
                        child: OutlinedButton(
                          onPressed: _savingLanguage ? null : _selectLanguage,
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
                                  Icons.language,
                                  size: 30,
                                  color: primaryGreen,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      context.l10n.language,
                                      style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.black,
                                      ),
                                    ),
                                    Text(
                                      AppLanguage.labels[AppLanguage.of(context)
                                          .value
                                          .languageCode]!,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        color: grayText,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right,
                                color: primaryGreen,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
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
                                child: const Icon(
                                  Icons.help,
                                  size: 30,
                                  color: primaryGreen,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      context.l10n.help,
                                      style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.black,
                                      ),
                                    ),
                                    Text(
                                      context.l10n.wayGoSupport,
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: grayText,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right,
                                color: primaryGreen,
                              ),
                            ],
                          ),
                        ),
                      ),

                      const Spacer(),
                      const SizedBox(height: 24),

                      // Botón «Cerrar Sesión»
                      ListenableBuilder(
                        listenable: profileBloc,
                        builder: (context, child) {
                          return SizedBox(
                            height: 56,
                            child: OutlinedButton(
                              onPressed: profileBloc.isLoggingOut
                                  ? null
                                  : _handleLogout,
                              style: OutlinedButton.styleFrom(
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
                                  : Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.logout,
                                          color: Colors.red,
                                          size: 24,
                                        ),
                                        SizedBox(width: 8),
                                        Text(
                                          context.l10n.signOut,
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontFamily: 'Inter',
                                            fontWeight: FontWeight.bold,
                                            color: Colors.red,
                                          ),
                                        ),
                                      ],
                                    ),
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
