import 'package:flutter/material.dart';
import 'package:waygo/l10n/localizations.dart';

class EmailVerificationDialog extends StatefulWidget {
  const EmailVerificationDialog({
    super.key,
    required this.email,
    required this.onVerify,
    required this.onResend,
  });

  final String email;
  final Future<bool> Function(String code) onVerify;
  final Future<bool> Function() onResend;

  static Future<bool?> show(
    BuildContext context, {
    required String email,
    required Future<bool> Function(String code) onVerify,
    required Future<bool> Function() onResend,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => EmailVerificationDialog(
        email: email,
        onVerify: onVerify,
        onResend: onResend,
      ),
    );
  }

  @override
  State<EmailVerificationDialog> createState() => _EmailVerificationDialogState();
}

class _EmailVerificationDialogState extends State<EmailVerificationDialog> {
  final TextEditingController _codeController = TextEditingController();
  bool _isLoading = false;
  bool _isResending = false;
  String? _errorMessage;
  String? _infoMessage;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _handleVerify() async {
    final code = _codeController.text.trim();
    if (code.isEmpty) {
      setState(() {
        _errorMessage = context.l10n.enterVerificationCode;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    final success = await widget.onVerify(code);

    if (!mounted) return;

    if (success) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _isLoading = false;
        _errorMessage = context.l10n.invalidVerificationCode;
      });
    }
  }

  Future<void> _handleResend() async {
    setState(() {
      _isResending = true;
      _errorMessage = null;
      _infoMessage = null;
    });

    final success = await widget.onResend();

    if (!mounted) return;

    setState(() {
      _isResending = false;
      if (success) {
        _infoMessage = context.l10n.verificationCodeResent;
      } else {
        _errorMessage = context.l10n.verificationResendError;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    const accentGreen = Color.fromRGBO(71, 172, 58, 1);
    const grayText = Color.fromRGBO(107, 114, 128, 1);
    const inputBg = Color(0xFFECEAEF);

    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
      ),
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header Text
            Text(
              context.l10n.codeSentTo,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontFamily: 'Inter',
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              widget.email,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontFamily: 'Inter',
                fontWeight: FontWeight.bold,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              context.l10n.codeContinueHelp,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontFamily: 'Inter',
                color: Colors.black87,
              ),
            ),

            const SizedBox(height: 20),

            // Input Field Container
            Container(
              decoration: BoxDecoration(
                color: inputBg,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(8),
                  bottom: Radius.circular(4),
                ),
                border: Border(
                  bottom: BorderSide(
                    color: _errorMessage != null ? Colors.red : accentGreen,
                    width: 2,
                  ),
                ),
              ),
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.l10n.codeAbbreviation,
                    style: TextStyle(
                      fontSize: 12,
                      fontFamily: 'Inter',
                      color: grayText,
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _codeController,
                          keyboardType: TextInputType.number,
                          autofocus: true,
                          style: const TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 16,
                            color: Colors.black,
                          ),
                          onChanged: (_) {
                            if (_errorMessage != null) {
                              setState(() {
                                _errorMessage = null;
                              });
                            } else {
                              setState(() {});
                            }
                          },
                          onSubmitted: (_) => _handleVerify(),
                          decoration: InputDecoration(
                            hintText: context.l10n.enterCode,
                            hintStyle: TextStyle(
                              fontFamily: 'Inter',
                              fontSize: 16,
                              color: Colors.grey,
                            ),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(vertical: 4),
                          ),
                        ),
                      ),
                      if (_codeController.text.isNotEmpty)
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                          icon: const Icon(
                            Icons.cancel,
                            color: Colors.grey,
                            size: 20,
                          ),
                          onPressed: () {
                            _codeController.clear();
                            setState(() {
                              _errorMessage = null;
                            });
                          },
                        ),
                    ],
                  ),
                ],
              ),
            ),

            if (_errorMessage != null) ...[
              const SizedBox(height: 6),
              Text(
                _errorMessage!,
                style: const TextStyle(
                  fontSize: 13,
                  fontFamily: 'Inter',
                  color: Colors.red,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],

            if (_infoMessage != null) ...[
              const SizedBox(height: 6),
              Text(
                _infoMessage!,
                style: const TextStyle(
                  fontSize: 13,
                  fontFamily: 'Inter',
                  color: accentGreen,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],

            const SizedBox(height: 12),

            // Resend link option
            Align(
              alignment: Alignment.centerLeft,
              child: GestureDetector(
                onTap: _isResending || _isLoading ? null : _handleResend,
                child: Text(
                  _isResending
                      ? context.l10n.sendingCode
                      : context.l10n.resendCode,
                  style: TextStyle(
                    fontSize: 13,
                    fontFamily: 'Inter',
                    color: _isResending ? grayText : accentGreen,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Actions Buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: _isLoading
                      ? null
                      : () => Navigator.of(context).pop(false),
                  style: TextButton.styleFrom(
                    foregroundColor: accentGreen,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                  ),
                  child: Text(
                    context.l10n.cancel,
                    style: TextStyle(
                      fontSize: 16,
                      fontFamily: 'Inter',
                      fontWeight: FontWeight.w600,
                      color: accentGreen,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: _isLoading ? null : _handleVerify,
                  style: TextButton.styleFrom(
                    foregroundColor: accentGreen,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: accentGreen,
                          ),
                        )
                      : Text(
                          context.l10n.accept,
                          style: TextStyle(
                            fontSize: 16,
                            fontFamily: 'Inter',
                            fontWeight: FontWeight.bold,
                            color: accentGreen,
                          ),
                        ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
