import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:waygo/l10n/localizations.dart';

import '../../data/repositories/auth_login_impl.dart';
import '../../data/repositories/auth_register_impl.dart';
import '../controllers/login_bloc.dart';
import '../controllers/register_bloc.dart';
import '../widgets/email_verification_dialog.dart';
import 'home_screen.dart';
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
  late final LoginBloc _loginBloc;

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

    final authLogin = AuthLoginImpl(baseUrl: baseUrl);
    _loginBloc = LoginBloc(authLogin);
  }

  @override
  void dispose() {
    _registerBloc.dispose();
    _loginBloc.dispose();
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
      errors['name'] = context.l10n.nameRequired;
    } else if (name.length > 50) {
      errors['name'] = context.l10n.nameTooLong;
    }

    // 2. Nombre de usuario
    if (username.isEmpty) {
      errors['username'] = context.l10n.usernameRequired;
    } else if (username.length > 50) {
      errors['username'] = context.l10n.usernameTooLong;
    } else if (username.contains(' ')) {
      errors['username'] = context.l10n.usernameNoSpacesRegistration;
    }

    // 3. Correo electrónico
    final emailRegex = RegExp(r'^[\w\.-]+@[\w\.-]+\.\w+$');
    if (email.isEmpty) {
      errors['email'] = context.l10n.emailRequired;
    } else if (email.length > 254) {
      errors['email'] = context.l10n.emailTooLong;
    } else if (!emailRegex.hasMatch(email)) {
      errors['email'] = context.l10n.validEmailRequired;
    }

    // 4. Contraseña
    if (password.isEmpty) {
      errors['password'] = context.l10n.passwordRequired;
    } else if (password.length < 8) {
      errors['password'] = context.l10n.passwordTooShort;
    } else if (password.length > 128) {
      errors['password'] = context.l10n.passwordTooLong;
    }

    return errors;
  }

  Future<void> _handleRegister() async {
    final localErrors = _validateForm();
    if (localErrors.isNotEmpty) {
      _registerBloc.setFieldErrors(localErrors);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.correctFormErrors),
          duration: Duration(seconds: 2),
        ),
      );
      return;
    }

    final name = _nameController.text.trim();
    final username = _usernameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    final baseUrl = widget.backendBaseUrl ??
        Uri.parse(
          !kIsWeb && defaultTargetPlatform == TargetPlatform.android
              ? 'http://10.0.2.2:8080'
              : 'http://localhost:8080',
        );

    final success = await _registerBloc.register(
      name: name,
      username: username,
      email: email,
      password: password,
    );

    if (!mounted) return;

    if (success) {
      final verified = await EmailVerificationDialog.show(
        context,
        email: email,
        onVerify: (code) => _registerBloc.verifyEmail(
          email: email,
          code: code,
        ),
        onResend: () => _registerBloc.resendCode(email: email),
      );

      if (!mounted) return;

      if (verified == true) {
        final session = await _loginBloc.login(
          identifier: email,
          password: password,
        );

        if (!mounted) return;

        if (session != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(context.l10n.emailVerifiedAndSignedIn),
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
          return;
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.emailVerified),
            backgroundColor: Color.fromRGBO(71, 172, 58, 1),
            duration: Duration(seconds: 3),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.accountRequiresVerification),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 3),
          ),
        );
      }

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => LoginScreen(
            backendBaseUrl: baseUrl,
            initialEmail: email,
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.localizedMessage(_registerBloc.errorMessage) ??
                context.l10n.registrationError,
          ),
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

    final fieldError = context.localizedMessage(
      _registerBloc.fieldErrors[fieldKey],
    );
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
                  listenable: _registerBloc,
                  builder: (context, _) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 10),

                        // Title
                        Text(
                          context.l10n.createAccountHeading,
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
                        Text(
                          context.l10n.registrationHelp,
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
                          label: context.l10n.name,
                          hintText: context.l10n.fullName,
                          controller: _nameController,
                          fieldKey: 'name',
                        ),

                        const SizedBox(height: 20),

                        // 2. Nombre usuario
                        _buildField(
                          label: context.l10n.usernameLabel,
                          hintText: context.l10n.username,
                          controller: _usernameController,
                          fieldKey: 'username',
                        ),

                        const SizedBox(height: 20),

                        // 3. Correo electrónico
                        _buildField(
                          label: context.l10n.email,
                          hintText: 'alex.martin@email.com',
                          controller: _emailController,
                          fieldKey: 'email',
                          keyboardType: TextInputType.emailAddress,
                          helperText: context.l10n.emailAccessHelp,
                        ),

                        const SizedBox(height: 20),

                        // 4. Contraseña
                        _buildField(
                          label: context.l10n.password,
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
                                : Text(
                                    context.l10n.createAccountButton,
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

                        // Terms & Privacy
                        RichText(
                          textAlign: TextAlign.center,
                          text: TextSpan(
                            style: TextStyle(
                              fontSize: 13,
                              fontFamily: 'Inter',
                              color: grayText,
                              height: 1.4,
                            ),
                            children: [
                              TextSpan(text: context.l10n.termsIntro),
                              TextSpan(
                                text: context.l10n.termsOfService,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                              TextSpan(text: context.l10n.termsAndPrivacy),
                              TextSpan(
                                text: context.l10n.privacyPolicy,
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
                            Text(
                              context.l10n.alreadyHaveAccount,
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
                                    builder: (context) => LoginScreen(
                                      backendBaseUrl: widget.backendBaseUrl,
                                    ),
                                  ),
                                );
                              },
                              child: Text(
                                context.l10n.signIn,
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

