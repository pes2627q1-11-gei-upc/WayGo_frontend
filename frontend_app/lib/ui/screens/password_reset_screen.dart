import 'package:flutter/material.dart';

import '../../data/repositories/api_password_reset_impl.dart';
import '../../data/repositories/session_store.dart';
import '../../domain/adapters/password_reset.dart';
import '../controllers/password_reset_bloc.dart';
import 'login_screen.dart';

class PasswordResetScreen extends StatefulWidget {
  const PasswordResetScreen({
    super.key,
    required this.baseUrl,
    this.initialEmail,
    this.link,
    this.confirmMode = false,
    this.source,
    this.finishSession,
    this.onLogin,
  });
  final Uri baseUrl;
  final String? initialEmail;
  final PasswordResetLink? link;
  final bool confirmMode;
  final PasswordReset? source;
  final Future<void> Function()? finishSession;
  final VoidCallback? onLogin;

  @override
  State<PasswordResetScreen> createState() => _PasswordResetScreenState();
}

class _PasswordResetScreenState extends State<PasswordResetScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  late final PasswordResetBloc _bloc;
  bool _showPassword = false;
  static const _forest = Color(0xFF2B4E3E);
  static const _green = Color(0xFF6BA747);

  @override
  void initState() {
    super.initState();
    _email.text = widget.initialEmail ?? '';
    _bloc = PasswordResetBloc(
      widget.source ?? ApiPasswordResetImpl(baseUrl: widget.baseUrl),
      finishSession: widget.finishSession ?? _finishSession,
    );
  }

  Future<void> _finishSession() async {
    final store = SessionStore.instance;
    final session = store.session;
    try {
      if (session != null) {
        await store.logout(widget.baseUrl, session.refresh, session.access);
      }
    } catch (_) {
      // El backend ya ha invalidado los refresh tokens al cambiar la contraseña.
    } finally {
      await store.clear();
    }
  }

  void _login() {
    if (widget.onLogin != null) {
      widget.onLogin!();
      return;
    }
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => LoginScreen(backendBaseUrl: widget.baseUrl),
      ),
      (_) => false,
    );
  }

  void _requestNewLink() => Navigator.of(context).pushReplacement(
    MaterialPageRoute(
      builder: (_) => PasswordResetScreen(baseUrl: widget.baseUrl),
    ),
  );

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (widget.confirmMode) {
      await _bloc.confirm(widget.link, _password.text, _confirmation.text);
      if (mounted && _bloc.completed) {
        _password.clear();
        _confirmation.clear();
      }
    } else {
      await _bloc.request(_email.text);
    }
  }

  @override
  void dispose() {
    if (widget.source == null) (_bloc.source as ApiPasswordResetImpl).dispose();
    _bloc.dispose();
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  InputDecoration _decoration(String label, String field, IconData icon) =>
      InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: _forest),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        errorText: _bloc.fieldErrors[field],
        errorMaxLines: 5,
      );

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _bloc,
    builder: (context, _) {
      final invalid =
          widget.confirmMode && (widget.link == null || _bloc.invalidLink);
      return PopScope(
        canPop: !_bloc.busy && !_bloc.completed,
        child: Scaffold(
          backgroundColor: const Color(0xFFF7F9F6),
          appBar: AppBar(
            backgroundColor: const Color(0xFFF7F9F6),
            foregroundColor: _forest,
            automaticallyImplyLeading: !_bloc.busy && !_bloc.completed,
            title: const Text(
              'Cambiar contraseña',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(
                        _bloc.completed
                            ? Icons.check_circle_outline
                            : invalid
                            ? Icons.link_off
                            : Icons.lock_reset,
                        size: 64,
                        color: _forest,
                      ),
                      const SizedBox(height: 24),
                      if (_bloc.completed) ...[
                        const Text(
                          'Contraseña actualizada',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 22,
                            color: _forest,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Inicia sesión nuevamente con tu nueva contraseña.',
                          textAlign: TextAlign.center,
                        ),
                      ] else if (invalid) ...[
                        const Text(
                          'El enlace no es válido o ha caducado.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Solicita un enlace nuevo para continuar.',
                          textAlign: TextAlign.center,
                        ),
                      ] else if (widget.confirmMode) ...[
                        const Text(
                          'Elige tu nueva contraseña',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: _forest,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Utiliza al menos 8 caracteres. Evita contraseñas comunes, solo números o datos personales.',
                        ),
                        const SizedBox(height: 24),
                        TextField(
                          controller: _password,
                          enabled: !_bloc.busy,
                          obscureText: !_showPassword,
                          autocorrect: false,
                          enableSuggestions: false,
                          autofillHints: const [AutofillHints.newPassword],
                          decoration: _decoration(
                            'Nueva contraseña',
                            'new_password',
                            Icons.lock_outline,
                          ),
                          textInputAction: TextInputAction.next,
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _confirmation,
                          enabled: !_bloc.busy,
                          obscureText: !_showPassword,
                          autocorrect: false,
                          enableSuggestions: false,
                          decoration: _decoration(
                            'Repite la nueva contraseña',
                            'confirmation',
                            Icons.lock_outline,
                          ),
                          onSubmitted: (_) {
                            if (!_bloc.busy) _submit();
                          },
                        ),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Mostrar contraseña'),
                          value: _showPassword,
                          controlAffinity: ListTileControlAffinity.leading,
                          onChanged: _bloc.busy
                              ? null
                              : (value) => setState(
                                  () => _showPassword = value ?? false,
                                ),
                        ),
                      ] else ...[
                        Text(
                          _bloc.linkSent
                              ? 'Revisa tu correo'
                              : 'Te enviaremos un enlace',
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: _forest,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _bloc.linkSent
                              ? 'Si existe una cuenta asociada a ese correo, recibirás un enlace para cambiar la contraseña. Revisa también la carpeta de spam.'
                              : 'Introduce el correo de tu cuenta de WayGo. Recibirás un enlace para elegir una contraseña nueva.',
                        ),
                        const SizedBox(height: 24),
                        TextField(
                          controller: _email,
                          enabled: !_bloc.busy,
                          keyboardType: TextInputType.emailAddress,
                          autocorrect: false,
                          autofillHints: const [AutofillHints.email],
                          decoration: _decoration(
                            'Correo electrónico',
                            'email',
                            Icons.mail_outline,
                          ),
                          onSubmitted: (_) {
                            if (!_bloc.busy) _submit();
                          },
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Si accedes únicamente con Google, gestiona tu contraseña desde tu cuenta de Google.',
                          style: TextStyle(color: Colors.black54, fontSize: 13),
                        ),
                      ],
                      if (_bloc.error != null) ...[
                        const SizedBox(height: 16),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            _bloc.error!,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: _green,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(50),
                        ),
                        onPressed: _bloc.busy
                            ? null
                            : _bloc.completed
                            ? _login
                            : invalid
                            ? _requestNewLink
                            : _submit,
                        child: _bloc.busy
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                _bloc.completed
                                    ? 'Ir a iniciar sesión'
                                    : invalid
                                    ? 'Solicitar otro enlace'
                                    : widget.confirmMode
                                    ? 'Guardar nueva contraseña'
                                    : _bloc.linkSent
                                    ? 'Reenviar enlace'
                                    : 'Enviar enlace',
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
