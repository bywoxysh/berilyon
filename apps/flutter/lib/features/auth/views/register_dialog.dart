import 'package:flutter/material.dart';

import '../view_models/auth_view_model.dart';
import 'auth_widgets.dart';

/// Giriş ekranındaki "Kayıt Ol" penceresi. Kayıt başarılı olursa oturum açılır
/// ve pencere kapanır.
Future<void> showRegisterDialog(BuildContext context, AuthViewModel model) =>
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.6),
      builder: (_) => RegisterDialog(model: model),
    );

class RegisterDialog extends StatefulWidget {
  const RegisterDialog({super.key, required this.model});

  final AuthViewModel model;

  @override
  State<RegisterDialog> createState() => _RegisterDialogState();
}

class _RegisterDialogState extends State<RegisterDialog> {
  final _form = GlobalKey<FormState>();
  final _handle = TextEditingController();
  final _name = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _hide = true;

  @override
  void initState() {
    super.initState();
    // Önceki bir giriş hatası pencerede yanlış yere görünmesin.
    widget.model.clearError();
  }

  @override
  void dispose() {
    _handle.dispose();
    _name.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    await widget.model.register(_handle.text, _password.text, name: _name.text);
    if (!mounted) return;
    if (widget.model.person != null) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.transparent,
    insetPadding: const EdgeInsets.all(16),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 460),
      child: AuthCardFrame(
        padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
        child: ListenableBuilder(
          listenable: widget.model,
          builder: (context, _) {
            final busy = widget.model.busy;
            final problem = widget.model.error;
            return SingleChildScrollView(
              child: Form(
                key: _form,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Hesap oluştur',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Kapat',
                          onPressed: busy
                              ? null
                              : () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close, color: Colors.white70),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    AuthField(
                      controller: _handle,
                      hint: 'Kullanıcı adı',
                      icon: Icons.alternate_email_rounded,
                      autofillHints: const [AutofillHints.newUsername],
                      textInputAction: TextInputAction.next,
                      validator: (v) => (v?.trim().length ?? 0) < 3
                          ? 'Kullanıcı adı en az 3 karakter olmalı.'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    AuthField(
                      controller: _name,
                      hint: 'Görünen ad (isteğe bağlı)',
                      icon: Icons.badge_outlined,
                      textInputAction: TextInputAction.next,
                      validator: (_) => null,
                    ),
                    const SizedBox(height: 14),
                    AuthField(
                      controller: _password,
                      hint: 'Şifre',
                      icon: Icons.lock_outline_rounded,
                      obscure: _hide,
                      autofillHints: const [AutofillHints.newPassword],
                      textInputAction: TextInputAction.next,
                      validator: (v) => (v?.length ?? 0) < 8
                          ? 'Şifre en az 8 karakter olmalı.'
                          : null,
                      suffix: IconButton(
                        tooltip: _hide ? 'Şifreyi göster' : 'Şifreyi gizle',
                        onPressed: () => setState(() => _hide = !_hide),
                        icon: Icon(
                          _hide
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          color: Colors.white.withValues(alpha: 0.85),
                          size: 22,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    AuthField(
                      controller: _confirm,
                      hint: 'Şifre (tekrar)',
                      icon: Icons.lock_reset_rounded,
                      obscure: _hide,
                      onSubmitted: (_) => _submit(),
                      validator: (v) =>
                          v != _password.text ? 'Şifreler aynı değil.' : null,
                    ),
                    if (problem != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          problem,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                            fontSize: 12,
                          ),
                          textAlign: TextAlign.center,
                          semanticsLabel: problem,
                        ),
                      ),
                    const SizedBox(height: 22),
                    AuthPrimaryButton(
                      label: 'Kayıt Ol',
                      busy: busy,
                      onPressed: busy ? null : _submit,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}
