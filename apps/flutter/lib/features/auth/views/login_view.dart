import 'package:flutter/material.dart';

import '../view_models/auth_view_model.dart';
import 'auth_widgets.dart';
import 'register_dialog.dart';

const _backgroundAsset = 'assets/branding/login-bg.jpg';

/// Below this width the card fills the screen instead of floating centred.
const _compactBreakpoint = 520.0;

class LoginView extends StatefulWidget {
  const LoginView({
    super.key,
    required this.model,
    this.testEnvironment = false,
  });

  final AuthViewModel model;
  final bool testEnvironment;

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _form = GlobalKey<FormState>();
  final _handle = TextEditingController();
  final _password = TextEditingController();
  bool _hidePassword = true, _registering = false;

  @override
  void dispose() {
    _handle.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    await widget.model.login(_handle.text, _password.text);
    if (mounted) _password.clear();
  }

  Future<void> _register() async {
    // Kayıt penceresi açıkken hata yalnızca orada görünür, kartta yinelenmez.
    setState(() => _registering = true);
    await showRegisterDialog(context, widget.model);
    widget.model.clearError();
    if (mounted) setState(() => _registering = false);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.model,
      builder: (context, _) => Scaffold(
        backgroundColor: const Color(0xff09070f),
        body: _LoginBackground(
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 24,
                      ),
                      child: _LoginCard(
                        compact: box.maxWidth < _compactBreakpoint,
                        form: _form,
                        handle: _handle,
                        password: _password,
                        hidePassword: _hidePassword,
                        busy: widget.model.busy,
                        error: _registering ? null : widget.model.error,
                        onToggleHidden: () =>
                            setState(() => _hidePassword = !_hidePassword),
                        onSubmit: _submit,
                        onRegister: _register,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LoginBackground extends StatelessWidget {
  const _LoginBackground({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          _backgroundAsset,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0.6, -0.2),
                radius: 1.4,
                colors: [
                  Color(0xff3a1470),
                  Color(0xff150a30),
                  Color(0xff08060f),
                ],
              ),
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: 0.0),
                Colors.black.withValues(alpha: 0.22),
              ],
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _LoginCard extends StatelessWidget {
  const _LoginCard({
    required this.compact,
    required this.form,
    required this.handle,
    required this.password,
    required this.hidePassword,
    required this.busy,
    required this.error,
    required this.onToggleHidden,
    required this.onSubmit,
    required this.onRegister,
  });

  final bool compact;
  final GlobalKey<FormState> form;
  final TextEditingController handle;
  final TextEditingController password;
  final bool hidePassword;
  final bool busy;
  final String? error;
  final VoidCallback onToggleHidden;
  final VoidCallback onSubmit;
  final VoidCallback onRegister;

  @override
  Widget build(BuildContext context) {
    final problem = error;
    final errorColor = Theme.of(context).colorScheme.error;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: compact ? double.infinity : 480),
      child: AuthCardFrame(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 22 : 48,
          vertical: compact ? 30 : 44,
        ),
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthBrandHeader(compact: compact),
              const SizedBox(height: 30),
              AuthField(
                controller: handle,
                hint: 'Kullanıcı adı',
                icon: Icons.mail_outline_rounded,
                autofillHints: const [AutofillHints.username],
                textInputAction: TextInputAction.next,
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Kullanıcı adını yaz.'
                    : null,
              ),
              const SizedBox(height: 16),
              AuthField(
                controller: password,
                hint: 'Şifre',
                icon: Icons.lock_outline_rounded,
                obscure: hidePassword,
                autofillHints: const [AutofillHints.password],
                onSubmitted: (_) => onSubmit(),
                validator: (v) =>
                    v == null || v.isEmpty ? 'Parolanı yaz.' : null,
                suffix: IconButton(
                  tooltip: hidePassword ? 'Şifreyi göster' : 'Şifreyi gizle',
                  onPressed: onToggleHidden,
                  icon: Icon(
                    hidePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: Colors.white.withValues(alpha: 0.85),
                    size: 22,
                  ),
                ),
              ),
              if (problem != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    problem,
                    style: TextStyle(color: errorColor, fontSize: 12),
                    textAlign: TextAlign.center,
                    semanticsLabel: problem,
                  ),
                ),
              const SizedBox(height: 24),
              AuthPrimaryButton(
                label: 'Giriş Yap',
                busy: busy,
                onPressed: busy ? null : onSubmit,
              ),
              const SizedBox(height: 14),
              AuthSecondaryButton(
                label: 'Kayıt Ol',
                icon: Icons.person_add_alt_1_rounded,
                onPressed: busy ? null : onRegister,
              ),
              const SizedBox(height: 18),
              const Text(
                'Yönetilen QubeCord hesabınla giriş yap.',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
