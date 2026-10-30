import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../view_models/auth_view_model.dart';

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
  final _handle = TextEditingController();
  final _password = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _visible = false;

  @override
  void dispose() {
    _handle.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_form.currentState!.validate()) {
      await widget.model.login(_handle.text, _password.text);
      if (mounted) _password.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.model,
      builder: (context, _) => Scaffold(
        backgroundColor: const Color(0xff09090d),
        body: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              'assets/branding/login-bg.jpg',
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                decoration: const BoxDecoration(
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
            Container(
              color: Colors.black.withValues(alpha: 0.35),
            ),

            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
                          decoration: BoxDecoration(
                            color: const Color(0xff12131a),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.14),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.65),
                                blurRadius: 36,
                                spreadRadius: 4,
                              ),
                            ],
                          ),
                          child: Form(
                            key: _form,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _buildLogoHeader(),
                                const SizedBox(height: 24),
                                _buildUsernameField(context),
                                const SizedBox(height: 14),
                                _buildPasswordField(context),
                                if (widget.model.error != null)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 12),
                                    child: Text(
                                      widget.model.error!,
                                      style: TextStyle(
                                        color: Theme.of(context).colorScheme.error,
                                        fontSize: 12,
                                      ),
                                      textAlign: TextAlign.center,
                                      semanticsLabel: widget.model.error,
                                    ),
                                  ),
                                const SizedBox(height: 20),
                                _buildSubmitButton(),
                                const SizedBox(height: 18),
                                _buildOrDivider(),
                                const SizedBox(height: 18),
                                _buildGoogleButton(),
                                const SizedBox(height: 22),
                                _buildFooter(),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogoHeader() {
    return Column(
      children: [
        Container(
          width: 82,
          height: 82,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: const Color(0xffff5500).withValues(alpha: 0.4),
                blurRadius: 28,
                spreadRadius: 2,
              ),
            ],
          ),
          child: ClipOval(
            child: Image.asset(
              'assets/branding/qubecord-fox-logo.png',
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Image.asset(
                'assets/branding/qubecord-logo.png',
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        RichText(
          textAlign: TextAlign.center,
          text: const TextSpan(
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              letterSpacing: -0.5,
              fontFamily: 'Inter',
            ),
            children: [
              TextSpan(text: 'Qube', style: TextStyle(color: Colors.white)),
              TextSpan(text: 'Cord', style: TextStyle(color: Color(0xffff5500))),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildUsernameField(BuildContext context) {
    return TextFormField(
      controller: _handle,
      autocorrect: false,
      enableSuggestions: false,
      autofillHints: const [AutofillHints.username],
      style: const TextStyle(color: Colors.white, fontSize: 14),
      decoration: InputDecoration(
        hintText: 'E-posta veya telefon numarası',
        hintStyle: TextStyle(
          color: Colors.white.withValues(alpha: 0.38),
          fontSize: 13,
        ),
        filled: true,
        fillColor: const Color(0xff181a24).withValues(alpha: 0.8),
        prefixIcon: Icon(
          Icons.mail_outline_rounded,
          color: Colors.white.withValues(alpha: 0.45),
          size: 19,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xffff5500), width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Theme.of(context).colorScheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Theme.of(context).colorScheme.error, width: 1.5),
        ),
      ),
      textInputAction: TextInputAction.next,
      validator: (v) => v == null || v.trim().isEmpty ? 'Kullanıcı adını yaz.' : null,
    );
  }

  Widget _buildPasswordField(BuildContext context) {
    return TextFormField(
      controller: _password,
      autocorrect: false,
      enableSuggestions: false,
      obscureText: !_visible,
      autofillHints: const [AutofillHints.password],
      style: const TextStyle(color: Colors.white, fontSize: 14),
      decoration: InputDecoration(
        hintText: 'Şifre',
        hintStyle: TextStyle(
          color: Colors.white.withValues(alpha: 0.38),
          fontSize: 13,
        ),
        filled: true,
        fillColor: const Color(0xff181a24).withValues(alpha: 0.8),
        prefixIcon: Icon(
          Icons.lock_outline_rounded,
          color: Colors.white.withValues(alpha: 0.45),
          size: 19,
        ),
        suffixIcon: IconButton(
          tooltip: _visible ? 'Şifreyi gizle' : 'Şifreyi göster',
          onPressed: () => setState(() => _visible = !_visible),
          icon: Icon(
            _visible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
            color: Colors.white.withValues(alpha: 0.45),
            size: 19,
          ),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xffff5500), width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Theme.of(context).colorScheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Theme.of(context).colorScheme.error, width: 1.5),
        ),
      ),
      onFieldSubmitted: (_) => _login(),
      validator: (v) => v == null || v.isEmpty ? 'Parolanı yaz.' : null,
    );
  }

  Widget _buildSubmitButton() {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        gradient: const LinearGradient(
          colors: [Color(0xffff6200), Color(0xffff3700)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xffff5500).withValues(alpha: 0.4),
            blurRadius: 18,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: widget.model.busy ? null : _login,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.model.busy)
                  const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                else ...[
                  const Text(
                    'Giriş yap',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.2,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 18),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOrDivider() {
    return Row(
      children: [
        Expanded(
          child: Divider(
            color: Colors.white.withValues(alpha: 0.12),
            height: 1,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'veya',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.35),
              fontSize: 12,
            ),
          ),
        ),
        Expanded(
          child: Divider(
            color: Colors.white.withValues(alpha: 0.12),
            height: 1,
          ),
        ),
      ],
    );
  }

  Widget _buildGoogleButton() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xff181a24).withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {},
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildGoogleIcon(),
                const SizedBox(width: 10),
                const Text(
                  'Google ile devam et',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGoogleIcon() {
    return Container(
      width: 18,
      height: 18,
      decoration: const BoxDecoration(shape: BoxShape.circle),
      child: CustomPaint(
        painter: _GoogleLogoPainter(),
      ),
    );
  }

  Widget _buildFooter() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          'Hesabın yok mu? ',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.45),
            fontSize: 12,
          ),
        ),
        InkWell(
          onTap: () {},
          child: const Text(
            'Kayıt Ol',
            style: TextStyle(
              color: Color(0xffff5500),
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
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
    canvas.drawRect(Rect.fromLTWH(w * 0.45, h * 0.38, w * 0.52, h * 0.24), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
