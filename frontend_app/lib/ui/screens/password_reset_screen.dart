import 'package:flutter/material.dart';
import 'package:waygo/l10n/localizations.dart';

import '../../data/repositories/api_password_reset_impl.dart';
import '../../data/repositories/session_store.dart';
import '../../domain/adapters/password_reset.dart';
import '../../domain/models/auth_session.dart';
import '../controllers/password_reset_bloc.dart';
import 'login_screen.dart';
import 'map_screen.dart';

class PasswordResetScreen extends StatefulWidget {
  const PasswordResetScreen({
    super.key,
    required this.baseUrl,
    this.initialEmail,
    this.link,
    this.confirmMode = false,
    this.source,
    this.restoreSession,
    this.onLogin,
    this.onContinue,
  });
  final Uri baseUrl;
  final String? initialEmail;
  final PasswordResetLink? link;
  final bool confirmMode;
  final PasswordReset? source;
  final Future<AuthSession?> Function()? restoreSession;
  final VoidCallback? onLogin;
  final ValueChanged<AuthSession>? onContinue;

  @override
  State<PasswordResetScreen> createState() => _PasswordResetScreenState();
}

class _PasswordResetScreenState extends State<PasswordResetScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  late final PasswordResetBloc _bloc;
  bool _showPassword = false;
  bool _showConfirmation = false;
  static const _forest = Color(0xFF2B4E3E);
  static const _green = Color(0xFF6BA747);

  @override
  void initState() {
    super.initState();
    _email.text = widget.initialEmail ?? '';
    _bloc = PasswordResetBloc(
      widget.source ?? ApiPasswordResetImpl(baseUrl: widget.baseUrl),
      restoreSession: widget.restoreSession ?? _restoreSession,
    );
  }

  Future<AuthSession?> _restoreSession() async {
    final store = SessionStore.instance;
    try {
      if (store.session == null) return await store.restore(widget.baseUrl);
      await store.access(widget.baseUrl);
      return store.session;
    } on SessionRejected {
      return null;
    }
  }

  void _continue() {
    final session = _bloc.retainedSession;
    if (session == null) {
      _login();
      return;
    }
    if (widget.onContinue != null) {
      widget.onContinue!(session);
      return;
    }
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => MapScreen(
          baseUrl: widget.baseUrl,
          accessToken: session.access,
          refreshToken: session.refresh,
        ),
      ),
      (_) => false,
    );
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
      final sent = await _bloc.request(_email.text);
      if (!mounted || !sent) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(Icons.mark_email_read_outlined, color: _forest),
          title: Text(context.l10n.passwordResetRequestSent),
          content: Text(context.l10n.passwordResetSentHelp),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.l10n.accept),
            ),
          ],
        ),
      );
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

  InputDecoration _decoration(
    String label,
    String field,
    IconData icon, {
    Widget? suffixIcon,
  }) => InputDecoration(
    labelText: label,
    prefixIcon: Icon(icon, color: _forest),
    suffixIcon: suffixIcon,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    errorText: context.localizedMessage(_bloc.fieldErrors[field]),
    errorMaxLines: 5,
  );

  Widget _visibilityButton(bool visible, VoidCallback toggle) => IconButton(
    tooltip: visible ? context.l10n.hidePassword : context.l10n.showPassword,
    icon: Icon(
      visible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
    ),
    color: _forest,
    onPressed: _bloc.busy ? null : toggle,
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
            title: Text(
              context.l10n.changePassword,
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
                        Text(
                          context.l10n.passwordUpdated,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 22,
                            color: _forest,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _bloc.sessionCheckFailed
                              ? context.l10n.passwordResetSessionCheckError
                              : _bloc.retainedSession == null
                              ? context.l10n.signInWithNewPassword
                              : context.l10n.passwordResetSessionRetained,
                          textAlign: TextAlign.center,
                        ),
                      ] else if (invalid) ...[
                        Text(
                          context.l10n.expiredLink,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          context.l10n.requestNewLinkToContinue,
                          textAlign: TextAlign.center,
                        ),
                      ] else if (widget.confirmMode) ...[
                        Text(
                          context.l10n.chooseNewPassword,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: _forest,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(context.l10n.newPasswordHelp),
                        const SizedBox(height: 24),
                        TextField(
                          controller: _password,
                          enabled: !_bloc.busy,
                          obscureText: !_showPassword,
                          autocorrect: false,
                          enableSuggestions: false,
                          autofillHints: const [AutofillHints.newPassword],
                          decoration: _decoration(
                            context.l10n.newPassword,
                            'new_password',
                            Icons.lock_outline,
                            suffixIcon: _visibilityButton(
                              _showPassword,
                              () => setState(
                                () => _showPassword = !_showPassword,
                              ),
                            ),
                          ),
                          textInputAction: TextInputAction.next,
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: _confirmation,
                          enabled: !_bloc.busy,
                          obscureText: !_showConfirmation,
                          autocorrect: false,
                          enableSuggestions: false,
                          decoration: _decoration(
                            context.l10n.repeatNewPassword,
                            'confirmation',
                            Icons.lock_outline,
                            suffixIcon: _visibilityButton(
                              _showConfirmation,
                              () => setState(
                                () => _showConfirmation = !_showConfirmation,
                              ),
                            ),
                          ),
                          onSubmitted: (_) {
                            if (!_bloc.busy) _submit();
                          },
                        ),
                      ] else ...[
                        Text(
                          _bloc.linkSent
                              ? context.l10n.checkEmail
                              : context.l10n.weWillSendLink,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: _forest,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _bloc.linkSent
                              ? context.l10n.passwordResetSentHelp
                              : context.l10n.passwordResetRequestHelp,
                        ),
                        const SizedBox(height: 24),
                        TextField(
                          controller: _email,
                          enabled: !_bloc.busy,
                          keyboardType: TextInputType.emailAddress,
                          autocorrect: false,
                          autofillHints: const [AutofillHints.email],
                          decoration: _decoration(
                            context.l10n.email,
                            'email',
                            Icons.mail_outline,
                          ),
                          onSubmitted: (_) {
                            if (!_bloc.busy) _submit();
                          },
                        ),
                        const SizedBox(height: 16),
                        Text(
                          context.l10n.googlePasswordHelp,
                          style: TextStyle(color: Colors.black54, fontSize: 13),
                        ),
                      ],
                      if (_bloc.error != null) ...[
                        const SizedBox(height: 16),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            context.localizedMessage(_bloc.error)!,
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
                            ? _bloc.sessionCheckFailed
                                  ? _bloc.retrySession
                                  : _continue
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
                                    ? _bloc.sessionCheckFailed
                                          ? context.l10n.retry
                                          : _bloc.retainedSession != null
                                          ? context.l10n.passwordResetContinue
                                          : context.l10n.goToSignIn
                                    : invalid
                                    ? context.l10n.requestAnotherLink
                                    : widget.confirmMode
                                    ? context.l10n.saveNewPassword
                                    : _bloc.linkSent
                                    ? context.l10n.passwordResetResendEmail
                                    : context.l10n.passwordResetSendEmail,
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
