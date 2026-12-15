import 'package:flutter/material.dart';
import 'package:waygo/l10n/localizations.dart';

import '../../data/repositories/session_store.dart';
import '../../domain/adapters/auth_login.dart';
import '../../domain/entities/user_profile.dart';
import '../../domain/usecases/get_user_profile.dart';
import '../../domain/usecases/update_user_profile.dart';
import '../controllers/app_language.dart';
import '../controllers/bike_weather_session.dart';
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
  bool _savingLanguage = false;

  Future<void> _showProfilePointsHelp() {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(context.l10n.profilePointsTitle),
        content: Text(context.l10n.profilePointsHelp),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.close),
          ),
        ],
      ),
    );
  }

  Future<void> _showGooglePasswordHelp() {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(context.l10n.security),
        content: Text(context.l10n.googleSessionPasswordHelp),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.accept),
          ),
        ],
      ),
    );
  }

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
      if (!widget.isGuest &&
          widget.accessToken?.trim().isNotEmpty == true &&
          !SessionStore.instance.isBlocked) {
        final updated = await widget.updateUserProfile.execute(
          widget.accessToken!,
          null,
          null,
          language: selected,
        );
        consultarPerfilBloc?.setProfile(updated);
        BikeWeatherSession.instance.markLanguageSynced(selected);
      }
      await language.select(selected);
      if (!widget.isGuest) {
        BikeWeatherSession.instance.invalidateWeather();
      }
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

    const accentGreen = Color.fromRGBO(71, 172, 58, 1);
    final isGoogleSession =
        SessionStore.instance.session?.loginMethod == 'google';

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
                        ],
                      ),
                      const SizedBox(height: 16),
                      ListenableBuilder(
                        listenable: profileBloc,
                        builder: (context, child) {
                          final profile =
                              widget.isGuest || profileBloc.isLoading
                              ? null
                              : profileBloc.profile;
                          final level = profile?.level;
                          final points = profile?.points;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  _profileAvatar(level),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _profileIdentity(
                                      context,
                                      profileBloc,
                                      profile,
                                    ),
                                  ),
                                ],
                              ),
                              if (level != null && points != null) ...[
                                const SizedBox(height: 12),
                                _rankProgress(context, level, points),
                              ],
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 30),
                      ListenableBuilder(
                        listenable: profileBloc,
                        builder: (context, child) {
                          final currentProfile = profileBloc.profile;
                          return _ProfileMenuButton(
                            icon: Icons.person_outline,
                            title: context.l10n.personalDetails,
                            subtitle: context.l10n.editPersonalDetails,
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
                        title: context.l10n.security,
                        subtitle: isGoogleSession
                            ? context.l10n.googleSessionPasswordHelp
                            : context.l10n.changeYourPassword,
                        onPressed: !widget.isGuest
                            ? () {
                                if (isGoogleSession) {
                                  _showGooglePasswordHelp();
                                  return;
                                }
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => PasswordResetScreen(
                                      baseUrl:
                                          widget.backendBaseUrl ??
                                          Uri.parse(
                                            const String.fromEnvironment(
                                              'WAYGO_API_BASE_URL',
                                              defaultValue:
                                                  'http://localhost:8080',
                                            ),
                                          ),
                                      initialEmail: profileBloc.profile?.email,
                                    ),
                                  ),
                                );
                              }
                            : null,
                      ),
                      const SizedBox(height: 16),
                      _ProfileMenuButton(
                        icon: Icons.language,
                        title: context.l10n.language,
                        subtitle:
                            AppLanguage.labels[AppLanguage.of(context)
                                .value
                                .languageCode]!,
                        onPressed: _savingLanguage ? null : _selectLanguage,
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
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(
                                        Icons.logout,
                                        color: Colors.red,
                                        size: 24,
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          context.l10n.signOut,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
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

  Color _rankColor(ProfileLevel level) => switch (level) {
    ProfileLevel.iron => const Color(0xFF58646E),
    ProfileLevel.bronze => const Color(0xFFAE6033),
    ProfileLevel.silver => const Color(0xFF758A9E),
    ProfileLevel.gold => const Color(0xFFAD7900),
    ProfileLevel.platinum => const Color(0xFF2C807B),
  };

  Widget _profileAvatar(ProfileLevel? level) {
    if (level == null) {
      return const Icon(Icons.account_circle, size: 80, color: _primaryGreen);
    }

    final color = _rankColor(level);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: SweepGradient(
          colors: [color, Color.lerp(color, Colors.white, 0.45)!, color],
        ),
      ),
      child: const DecoratedBox(
        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white),
        child: Padding(
          padding: EdgeInsets.all(2),
          child: CircleAvatar(
            radius: 35,
            backgroundColor: _primaryGreen,
            foregroundColor: Colors.white,
            child: Icon(Icons.person, size: 48),
          ),
        ),
      ),
    );
  }

  Widget _rankProgress(BuildContext context, ProfileLevel level, int points) {
    final next = level.next;
    final color = _rankColor(level);
    final progress = next == null
        ? 1.0
        : ((points - level.minimumPoints) /
                  (next.minimumPoints - level.minimumPoints))
              .clamp(0.0, 1.0)
              .toDouble();
    final l10n = context.l10n;
    final status = next == null
        ? l10n.profileMaxRank
        : l10n.profilePointsToNext(
            (next.minimumPoints - points).clamp(0, next.minimumPoints),
          );
    const textStyle = TextStyle(color: _grayText, fontSize: 13);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LinearProgressIndicator(
          value: progress,
          color: color,
          backgroundColor: color.withValues(alpha: 0.16),
          minHeight: 8,
          borderRadius: BorderRadius.circular(4),
          semanticsLabel: status,
        ),
        const SizedBox(height: 6),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          runSpacing: 4,
          children: [
            Text(l10n.profilePointsTotal(points), style: textStyle),
            Text(status, style: textStyle),
          ],
        ),
      ],
    );
  }

  Widget _profileIdentity(
    BuildContext context,
    ConsultarPerfilBloc profileBloc,
    UserProfile? profile,
  ) {
    if (widget.isGuest) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.guest,
            style: TextStyle(
              fontSize: 20,
              fontFamily: 'Lexend',
              fontWeight: FontWeight.bold,
              color: _primaryGreen,
            ),
          ),
          Text(
            context.l10n.guestSession,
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
      return Row(
        children: [
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          SizedBox(width: 10),
          Flexible(child: Text(context.l10n.loadingProfile)),
        ],
      );
    }

    if (profile == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.localizedMessage(profileBloc.errorMessage) ??
                context.l10n.noProfileData,
            style: const TextStyle(
              fontSize: 14,
              fontFamily: 'Inter',
              color: _grayText,
            ),
          ),
          if (widget.accessToken != null &&
              widget.accessToken!.trim().isNotEmpty)
            TextButton(
              onPressed: () => profileBloc.loadProfile(widget.accessToken),
              child: Text(context.l10n.retry),
            ),
        ],
      );
    }

    final level = profile.level;
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          profile.name.isEmpty ? profile.username : profile.name,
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
        if (level != null)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  switch (level) {
                    ProfileLevel.iron => l10n.ironLevel,
                    ProfileLevel.bronze => l10n.bronzeLevel,
                    ProfileLevel.silver => l10n.silverLevel,
                    ProfileLevel.gold => l10n.goldLevel,
                    ProfileLevel.platinum => l10n.platinumLevel,
                  },
                  style: const TextStyle(
                    fontSize: 16,
                    fontFamily: 'Inter',
                    color: _grayText,
                  ),
                ),
              ),
              IconButton(
                tooltip: l10n.profilePointsTitle,
                onPressed: _showProfilePointsHelp,
                icon: const Icon(Icons.info_outline),
                iconSize: 18,
                color: _primaryGreen,
              ),
            ],
          ),
      ],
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
          if (onPressed != null)
            const Icon(Icons.chevron_right, color: _primaryGreen),
        ],
      ),
    );
  }
}
