import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/repositories/auth_login_impl.dart';
import '../controllers/login_bloc.dart';
import '../widgets/google_logo_icon.dart';
import 'home_screen.dart';
import 'map_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.backendBaseUrl, this.initialEmail});

  final Uri? backendBaseUrl;
  final String? initialEmail;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _identifierController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _showPassword = false;
  late final LoginBloc _loginBloc;

  @override
  void initState() {
    super.initState();
    if (widget.initialEmail != null && widget.initialEmail!.isNotEmpty) {
      _identifierController.text = widget.initialEmail!;
    }
    final Uri baseUrl = widget.backendBaseUrl ??
        Uri.parse(
          !kIsWeb && defaultTargetPlatform == TargetPlatform.android
              ? 'http://10.0.2.2:8080'
              : 'http://localhost:8080',
        );
    final authLogin = AuthLoginImpl(baseUrl: baseUrl);
    _loginBloc = LoginBloc(authLogin);
  }

  @override
  void dispose() {
    _loginBloc.dispose();
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Map<String, String> _validateForm() {
    final Map<String, String> errors = {};

    final identifier = _identifierController.text.trim();
    final password = _passwordController.text;

    if (identifier.isEmpty) {
      errors['identifier'] = 'Introduce tu correo electrónico o usuario.';
    }

    if (password.isEmpty) {
      errors['password'] = 'Introduce tu contraseña.';
    }

    return errors;
  }

  Future<void> _handleLogin() async {
    final localErrors = _validateForm();
    if (localErrors.isNotEmpty) {
      _loginBloc.setFieldErrors(localErrors);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor, completa los campos requeridos.'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    final identifier = _identifierController.text.trim();
    final password = _passwordController.text;

    final Uri baseUrl = widget.backendBaseUrl ??
        Uri.parse(
          !kIsWeb && defaultTargetPlatform == TargetPlatform.android
              ? 'http://10.0.2.2:8080'
              : 'http://localhost:8080',
        );

    final session = await _loginBloc.login(
      identifier: identifier,
      password: password,
    );

    if (!mounted) return;

    if (session != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('¡Sesión iniciada con éxito!'),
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
            baseUrl: baseUrl,
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _loginBloc.errorMessage ?? 'Error al iniciar sesión.',
          ),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  Future<void> _handleGoogleLogin() async {
    final Uri baseUrl = widget.backendBaseUrl ??
        Uri.parse(
          !kIsWeb && defaultTargetPlatform == TargetPlatform.android
              ? 'http://10.0.2.2:8080'
              : 'http://localhost:8080',
        );

    final session = await _loginBloc.loginWithGoogle();
    if (!mounted) return;

    if (session != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('¡Sesión iniciada con Google con éxito!'),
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
            baseUrl: baseUrl,
          ),
        ),
      );
    } else if (_loginBloc.errorMessage != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_loginBloc.errorMessage!),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  Widget _buildField({
    required String label,
    required String hintText,
    required TextEditingController controller,
    required String fieldKey,
    TextInputType keyboardType = TextInputType.text,
    bool isPassword = false,
    String? helperText,
  }) {
    const accentGreen = Color.fromRGBO(71, 172, 58, 1);
    const grayText = Color.fromRGBO(107, 114, 128, 1);
    const inputBg = Color(0xFFECEAEF);

    final fieldError = _loginBloc.fieldErrors[fieldKey];
    final hasError = fieldError != null && fieldError.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 16,
            fontFamily: 'Inter',
            fontWeight: FontWeight.bold,
            color: Colors.black,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: inputBg,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(8),
            ),
            border: Border(
              bottom: BorderSide(
                color: hasError ? Colors.red : accentGreen,
                width: 2,
              ),
            ),
          ),
          child: TextField(
            controller: controller,
            keyboardType: keyboardType,
            obscureText: isPassword && !_showPassword,
            onChanged: (_) {
              if (hasError) {
                _loginBloc.clearFieldError(fieldKey);
              }
            },
            style: const TextStyle(
              fontFamily: 'Inter',
              fontSize: 16,
              color: Colors.black,
            ),
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: TextStyle(
                fontFamily: 'Inter',
                fontSize: 16,
                color: Colors.grey.shade400,
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
              border: InputBorder.none,
            ),
          ),
        ),
        if (hasError) ...[
          const SizedBox(height: 4),
          Text(
            fieldError,
            style: const TextStyle(
              fontSize: 13,
              fontFamily: 'Inter',
              color: Colors.red,
              fontWeight: FontWeight.w500,
            ),
          ),
        ] else if (helperText != null) ...[
          const SizedBox(height: 6),
          Text(
            helperText,
            style: const TextStyle(
              fontSize: 13,
              fontFamily: 'Inter',
              color: grayText,
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    const primaryGreen = Color.fromRGBO(23, 76, 58, 1);
    const grayText = Color.fromRGBO(107, 114, 128, 1);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              final Uri baseUrl = widget.backendBaseUrl ??
                  Uri.parse(
                    !kIsWeb && defaultTargetPlatform == TargetPlatform.android
                        ? 'http://10.0.2.2:8080'
                        : 'http://localhost:8080',
                  );
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (context) => HomeScreen(
                    backendBaseUrl: baseUrl,
                  ),
                ),
              );
            }
          },
        ),
      ),
      body: SafeArea(
        child: Center(
          child: Scrollbar(
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(
                horizontal: 24.0,
                vertical: 8.0,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: ListenableBuilder(
                  listenable: _loginBloc,
                  builder: (context, _) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 10),

                        // Title
                        const Text(
                          'Iniciar Sesión',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 26,
                            fontFamily: 'Lexend',
                            fontWeight: FontWeight.bold,
                            color: Colors.black,
                          ),
                        ),

                        const SizedBox(height: 8),

                        // Subtitle
                        const Text(
                          'Utiliza tu cuenta de WayGo',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontFamily: 'Inter',
                            color: grayText,
                          ),
                        ),
const SizedBox(height: 36),

                        // Identifier field (Email or Username)
                        _buildField(
                          label: 'Correo electrónico o usuario',
                          hintText: 'alex.martin@email.com o usuario',
                          controller: _identifierController,
                          fieldKey: 'identifier',
                          keyboardType: TextInputType.emailAddress,
                        ),

                        const SizedBox(height: 20),

                        // Password field
                        _buildField(
                          label: 'Contraseña',
                          hintText: '••••••••',
                          controller: _passwordController,
                          fieldKey: 'password',
                          isPassword: true,
                        ),

                        const SizedBox(height: 8),

                        // Checkbox Mostrar contraseña
                        Row(
                          children: [
                            SizedBox(
                              width: 24,
                              height: 24,
                              child: Checkbox(
                                value: _showPassword,
                                activeColor: primaryGreen,
                                side: const BorderSide(color: grayText, width: 1.5),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                onChanged: (value) {
                                  setState(() {
                                    _showPassword = value ?? false;
                                  });
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: () {
                                setState(() {
                                  _showPassword = !_showPassword;
                                });
                              },
                              child: const Text(
                                'Mostrar contraseña',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontFamily: 'Inter',
                                  color: grayText,
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 28),

                        // Continuar button
                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: ElevatedButton(
                            onPressed: _loginBloc.isLoading ? null : _handleLogin,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.black,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: _loginBloc.isLoading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text(
                                    'Continuar',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontFamily: 'Inter',
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                          ),
                        ),

                        const SizedBox(height: 24),

                        // Divider "o"
                        Row(
                          children: [
                            Expanded(
                              child: Container(
                                height: 1,
                                color: Colors.grey.shade300,
                              ),
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 12.0),
                              child: Text(
                                'o',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontFamily: 'Inter',
                                  color: grayText,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Container(
                                height: 1,
                                color: Colors.grey.shade300,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 24),

                        // Continuar con Google button
                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: ElevatedButton(
                            onPressed: _loginBloc.isLoading ? null : _handleGoogleLogin,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFEEEEEE),
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                GoogleLogoIcon(size: 20),
                                SizedBox(width: 10),
                                Flexible(
                                  child: Text(
                                    'Continuar con Google',
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontFamily: 'Inter',
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 24),

                        // Register prompt link
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const Text(
                              '¿No tienes cuenta? ',
                              style: TextStyle(
                                fontSize: 14,
                                fontFamily: 'Inter',
                                color: grayText,
                              ),
                            ),
                            GestureDetector(
                              onTap: () {
                                Navigator.pushReplacement(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => RegisterScreen(
                                      backendBaseUrl: widget.backendBaseUrl,
                                    ),
                                  ),
                                );
                              },
                              child: const Text(
                                'Crear cuenta',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontFamily: 'Inter',
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black,
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 16),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
