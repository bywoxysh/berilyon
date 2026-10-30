import 'package:flutter/material.dart';

import '../view_models/auth_view_model.dart';

const _accent = Color(0xffff5500);
const _cardColor = Color(0xff0e0f14);
const _glassTop = Color(0xff1b1c24);
const _backgroundAsset = 'assets/branding/login-bg.jpg';
const _logoAsset = 'assets/branding/qubecord-fox-logo.png';
const _logoFallbackAsset = 'assets/branding/qubecord-logo.png';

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
  bool _hidePassword = true;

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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.model,
      builder: (context, _) => Scaffold(
        backgroundColor: const Color(0xff09090d),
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
                        error: widget.model.error,
                        onToggleHidden: () =>
                            setState(() => _hidePassword = !_hidePassword),
                        onSubmit: _submit,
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
                  Color(0xff4a1a08),
                  Color(0xff180802),
                  Color(0xff08080c),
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
                Colors.black.withValues(alpha: 0.15),
                Colors.black.withValues(alpha: 0.45),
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

  @override
  Widget build(BuildContext context) {
    final problem = error;
    final errorColor = Theme.of(context).colorScheme.error;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: compact ? double.infinity : 480),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          boxShadow: [
            BoxShadow(
              color: _accent.withValues(alpha: 0.16),
              blurRadius: 56,
              spreadRadius: 2,
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.5),
              blurRadius: 40,
              offset: const Offset(0, 18),
            ),
          ],
        ),
        child: Container(
          padding: const EdgeInsets.all(1.4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(32),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withValues(alpha: 0.45),
                Colors.white.withValues(alpha: 0.08),
                _accent.withValues(alpha: 0.12),
                _accent.withValues(alpha: 0.50),
              ],
              stops: const [0, 0.36, 0.72, 1],
            ),
          ),
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 22 : 48,
              vertical: compact ? 30 : 44,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(30.6),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  _glassTop.withValues(alpha: 0.88),
                  _cardColor.withValues(alpha: 0.92),
                ],
              ),
            ),
            child: Form(
              key: form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _BrandHeader(compact: compact),
                  const SizedBox(height: 30),
                  _AuthField(
                    controller: handle,
                    hint: 'E-posta veya telefon numarası',
                    icon: Icons.mail_outline_rounded,
                    autofillHints: const [AutofillHints.username],
                    textInputAction: TextInputAction.next,
                    validator: (v) => v == null || v.trim().isEmpty
                        ? 'Kullanıcı adını yaz.'
                        : null,
                  ),
                  const SizedBox(height: 16),
                  _AuthField(
                    controller: password,
                    hint: 'Şifre',
                    icon: Icons.lock_outline_rounded,
                    obscure: hidePassword,
                    autofillHints: const [AutofillHints.password],
                    onSubmitted: (_) => onSubmit(),
                    validator: (v) =>
                        v == null || v.isEmpty ? 'Parolanı yaz.' : null,
                    suffix: IconButton(
                      tooltip: hidePassword
                          ? 'Şifreyi göster'
                          : 'Şifreyi gizle',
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
                  _PrimaryButton(busy: busy, onPressed: busy ? null : onSubmit),
                  const SizedBox(height: 18),
                  const _OrDivider(),
                  const SizedBox(height: 18),
                  const _GoogleButton(),
                  const SizedBox(height: 22),
                  const _SignupFooter(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader({required this.compact});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final size = compact ? 116.0 : 148.0;
    return Column(
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: _accent.withValues(alpha: 0.4),
                blurRadius: 34,
                spreadRadius: 2,
              ),
            ],
          ),
          child: ClipOval(
            child: Image.asset(
              _logoAsset,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  Image.asset(_logoFallbackAsset, fit: BoxFit.contain),
            ),
          ),
        ),
        const SizedBox(height: 12),
        RichText(
          textAlign: TextAlign.center,
          text: TextSpan(
            style: TextStyle(
              fontSize: compact ? 32 : 38,
              fontWeight: FontWeight.bold,
              letterSpacing: -0.5,
            ),
            children: const [
              TextSpan(
                text: 'Qube',
                style: TextStyle(color: Colors.white),
              ),
              TextSpan(
                text: 'Cord',
                style: TextStyle(color: _accent),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AuthField extends StatelessWidget {
  const _AuthField({
    required this.controller,
    required this.hint,
    required this.icon,
    required this.autofillHints,
    required this.validator,
    this.obscure = false,
    this.textInputAction,
    this.onSubmitted,
    this.suffix,
  });

  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final Iterable<String> autofillHints;
  final String? Function(String?) validator;
  final bool obscure;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final Widget? suffix;

  OutlineInputBorder _border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: color, width: width),
      );

  @override
  Widget build(BuildContext context) {
    final error = Theme.of(context).colorScheme.error;
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      autocorrect: false,
      enableSuggestions: false,
      autofillHints: autofillHints,
      textInputAction: textInputAction,
      onFieldSubmitted: onSubmitted,
      validator: validator,
      style: const TextStyle(color: Colors.white, fontSize: 15),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(
          color: Colors.white.withValues(alpha: 0.62),
          fontSize: 15,
        ),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.045),
        prefixIcon: Icon(
          icon,
          color: Colors.white.withValues(alpha: 0.85),
          size: 22,
        ),
        suffixIcon: suffix,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 19,
        ),
        enabledBorder: _border(Colors.white.withValues(alpha: 0.16)),
        focusedBorder: _border(_accent, 1.5),
        errorBorder: _border(error),
        focusedErrorBorder: _border(error, 1.5),
      ),
    );
  }
}

class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({required this.busy, required this.onPressed});

  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          colors: [Color(0xffff7a2a), Color(0xffff5a1c)],
        ),
        boxShadow: [
          BoxShadow(
            color: _accent.withValues(alpha: 0.38),
            blurRadius: 22,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onPressed,
          child: SizedBox(
            height: 54,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (busy)
                  const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                else ...const [
                  Text(
                    'Giriş Yap',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Positioned(
                    right: 22,
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OrDivider extends StatelessWidget {
  const _OrDivider();

  @override
  Widget build(BuildContext context) {
    final line = Divider(
      color: Colors.white.withValues(alpha: 0.16),
      height: 1,
    );
    return Row(
      children: [
        Expanded(child: line),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'veya',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.6),
              fontSize: 14,
            ),
          ),
        ),
        Expanded(child: line),
      ],
    );
  }
}

class _GoogleButton extends StatelessWidget {
  const _GoogleButton();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {},
          child: const SizedBox(
            height: 54,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox.square(
                    dimension: 22,
                    child: CustomPaint(painter: _GoogleLogoPainter()),
                  ),
                  SizedBox(width: 10),
                  Text(
                    'Google ile devam et',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SignupFooter extends StatelessWidget {
  const _SignupFooter();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          'Hesabın yok mu? ',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.75),
            fontSize: 14,
          ),
        ),
        InkWell(
          onTap: () {},
          child: const Text(
            'Kayıt Ol',
            style: TextStyle(
              color: _accent,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  const _GoogleLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;
    final paint = Paint()..style = PaintingStyle.fill;

    paint.color = const Color(0xff4285f4);
    canvas.drawArc(Rect.fromLTWH(0, 0, w, h), -0.5, 1.8, true, paint);

    paint.color = const Color(0xff34a853);
    canvas.drawArc(Rect.fromLTWH(0, 0, w, h), 1.3, 1.2, true, paint);

    paint.color = const Color(0xfffbbc05);
    canvas.drawArc(Rect.fromLTWH(0, 0, w, h), 2.5, 1.0, true, paint);

    paint.color = const Color(0xffea4335);
    canvas.drawArc(Rect.fromLTWH(0, 0, w, h), 3.5, 1.2, true, paint);

    paint.color = const Color(0xff181a24);
    canvas.drawCircle(Offset(w / 2, h / 2), w * 0.28, paint);

    paint.color = const Color(0xff4285f4);
    canvas.drawRect(
      Rect.fromLTWH(w * 0.45, h * 0.38, w * 0.52, h * 0.24),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
