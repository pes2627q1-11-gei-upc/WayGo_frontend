import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../data/repositories/auth_register_impl.dart';
import '../controllers/register_bloc.dart';
import '../widgets/google_logo_icon.dart';
import '../widgets/verification_dialog.dart';
import 'login_screen.dart';
import 'map_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, this.backendBaseUrl});

  final Uri? backendBaseUrl;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _showPassword = false;
  late final RegisterBloc _registerBloc;

  @override
  void initState() {
    super.initState();
    final Uri baseUrl = widget.backendBaseUrl ??
        Uri.parse(
          !kIsWeb && defaultTargetPlatform == TargetPlatform.android
              ? 'http://10.0.2.2:8080'
              : 'http://localhost:8080',
        );
    final authRegister = AuthRegisterImpl(baseUrl: baseUrl);
    _registerBloc = RegisterBloc(authRegister);
  }

  @override
  void dispose() {
    _registerBloc.dispose();
    _nameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Map<String, String> _validateForm() {
    final Map<String, String> errors = {};

    final name = _nameController.text.trim();
    final username = _usernameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    // 1. Nombre
    if (name.isEmpty) {
      errors['name'] = 'El nombre es obligatorio.';
    } else if (name.length > 50) {
      errors['name'] = 'El nombre no puede tener más de 50 caracteres.';
    }

    // 2. Nombre de usuario
    if (username.isEmpty) {
      errors['username'] = 'El nombre de usuario es obligatorio.';
    } else if (username.length > 50) {
      errors['username'] = 'El usuario no puede tener más de 50 caracteres.';
    } else if (username.contains(' ')) {
      errors['username'] = 'El nombre de usuario no puede contener espacios.';
    }

    // 3. Correo electrónico
    final emailRegex = RegExp(r'^[\w\.-]+@[\w\.-]+\.\w+$');
    if (email.isEmpty) {
      errors['email'] = 'El correo electrónico es obligatorio.';
    } else if (email.length > 254) {
      errors['email'] = 'El correo electrónico es demasiado largo.';
    } else if (!emailRegex.hasMatch(email)) {
      errors['email'] = 'Introduce un correo electrónico válido.';
    }

    // 4. Contraseña
    if (password.isEmpty) {
      errors['password'] = 'La contraseña es obligatoria.';
    } else if (password.length < 8) {
      errors['password'] = 'La contraseña debe tener al menos 8 caracteres.';
    } else if (password.length > 128) {
      errors['password'] = 'La contraseña no puede tener más de 128 caracteres.';
    }

    return errors;
  }

  Future<void> _handleRegister() async {
    final localErrors = _validateForm();
    if (localErrors.isNotEmpty) {
      _registerBloc.setFieldErrors(localErrors);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Por favor, corrige los errores en el formulario.'),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    final name = _nameController.text.trim();
    final username = _usernameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    final success = await _registerBloc.register(
      name: name,
      username: username,
      email: email,
      password: password,
    );

    if (!mounted) return;

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('¡Cuenta creada correctamente! Inicia sesión para continuar.'),
          backgroundColor: Color.fromRGBO(71, 172, 58, 1),
          duration: Duration(seconds: 3),
        ),
      );
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => const LoginScreen(),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _registerBloc.errorMessage ?? 'Error al registrar usuario.',
          ),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  void _showVerificationDialog(BuildContext context) {
    final String userEmail = _emailController.text.trim().isNotEmpty
        ? _emailController.text.trim()
        : 'alexmartin@gmail.com';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return VerificationDialog(
          userEmail: userEmail,
          onConfirm: (code) async {
            final token = await _registerBloc.verifyCode(
              email: userEmail,
              code: code,
            );

            if (!context.mounted) return;

            if (token != null && token.isNotEmpty) {
              Navigator.pop(dialogContext);
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (context) => const MapScreen(),
                ),
              );
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    _registerBloc.errorMessage ?? 'Código de verificación incorrecto.',
                  ),
                ),
              );
            }
          },
        );
      },
    );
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

    final fieldError = _registerBloc.fieldErrors[fieldKey];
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
                _registerBloc.clearFieldError(fieldKey);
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
              suffixIcon: isPassword
                  ? IconButton(
                      icon: Icon(
                        _showPassword
                            ? Icons.visibility
                            : Icons.visibility_off,
                        color: Colors.grey.shade600,
                      ),
                      onPressed: () {
                        setState(() {
                          _showPassword = !_showPassword;
                        });
                      },
                    )
                  : null,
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
    const grayText = Color.fromRGBO(107, 114, 128, 1);

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.maybePop(context),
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
                  listenable: _registerBloc,
                  builder: (context, _) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 10),

                        // Title
                        const Text(
                          'Crear una cuenta',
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
                          'Introduce tus datos para\nregistrarte en esta aplicación',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 16,
                            fontFamily: 'Inter',
                            color: grayText,
                            height: 1.3,
                          ),
                        ),

                        const SizedBox(height: 32),

                        // 1. Nombre
                        _buildField(
                          label: 'Nombre',
                          hintText: 'Nombre y apellidos',
                          controller: _nameController,
                          fieldKey: 'name',
                        ),

                        const SizedBox(height: 20),

                        // 2. Nombre usuario
                        _buildField(
                          label: 'Nombre usuario',
                          hintText: 'Nombre de usuario',
                          controller: _usernameController,
                          fieldKey: 'username',
                        ),

                        const SizedBox(height: 20),

                        // 3. Correo electrónico
                        _buildField(
                          label: 'Correo electrónico',
                          hintText: 'alex.martin@email.com',
                          controller: _emailController,
                          fieldKey: 'email',
                          keyboardType: TextInputType.emailAddress,
                          helperText: 'Usa un correo al que tengas acceso.',
                        ),

                        const SizedBox(height: 20),

                        // 4. Contraseña
                        _buildField(
                          label: 'Contraseña',
                          hintText: '••••••••••',
                          controller: _passwordController,
                          fieldKey: 'password',
                          isPassword: true,
                        ),

                        const SizedBox(height: 28),

                        // Crear Cuenta button
                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: ElevatedButton(
                            onPressed: _registerBloc.isLoading
                                ? null
                                : _handleRegister,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.black,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: _registerBloc.isLoading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text(
                                    'Crear Cuenta',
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
                            onPressed: () {
                              // Acción de Google Sign-In
                            },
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

                        const SizedBox(height: 20),

                        // Terms & Privacy
                        RichText(
                          textAlign: TextAlign.center,
                          text: const TextSpan(
                            style: TextStyle(
                              fontSize: 13,
                              fontFamily: 'Inter',
                              color: grayText,
                              height: 1.4,
                            ),
                            children: [
                              TextSpan(
                                text:
                                    'Al hacer clic en crear cuenta, aceptas nuestros ',
                              ),
                              TextSpan(
                                text: 'Términos de Servicio',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                              TextSpan(text: ' y nuestra '),
                              TextSpan(
                                text: 'Política de Privacidad',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 20),

                        // Login link
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const Text(
                              '¿Ya tienes cuenta? ',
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
                                    builder: (context) => const LoginScreen(),
                                  ),
                                );
                              },
                              child: const Text(
                                'Iniciar sesión',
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

