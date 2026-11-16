import 'package:flutter/material.dart';

// Giriş ve kayıt ekranlarının ortak renkleri ve parçaları.
const authAccent = Color(0xffb02cf0);
const authCyan = Color(0xff19c6ff);
const authCardTop = Color(0xff1b1236);
const authCardBottom = Color(0xff0d0a22);

/// Cam görünümlü kart çerçevesi: ince parlak kenar ve mor/camgöbeği ışıma.
class AuthCardFrame extends StatelessWidget {
  const AuthCardFrame({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(48),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(32),
      boxShadow: [
        BoxShadow(
          color: authAccent.withValues(alpha: 0.22),
          blurRadius: 60,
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
            Colors.white.withValues(alpha: 0.38),
            authAccent.withValues(alpha: 0.18),
            authCyan.withValues(alpha: 0.25),
            authCyan.withValues(alpha: 0.75),
          ],
          stops: const [0, 0.36, 0.72, 1],
        ),
      ),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30.6),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              authCardTop.withValues(alpha: 0.84),
              authCardBottom.withValues(alpha: 0.9),
            ],
          ),
        ),
        child: child,
      ),
    ),
  );
}

/// Yuvarlak logo ve iki renkli "Berilyon" yazısı.
class AuthBrandHeader extends StatelessWidget {
  const AuthBrandHeader({super.key, required this.compact});

  final bool compact;

  static const _logoAsset = 'assets/branding/berilyon-fox-logo.png';
  static const _logoFallbackAsset = 'assets/branding/berilyon-logo.png';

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
                color: authAccent.withValues(alpha: 0.5),
                blurRadius: 36,
                spreadRadius: 2,
              ),
              BoxShadow(
                color: authCyan.withValues(alpha: 0.22),
                blurRadius: 52,
                spreadRadius: 4,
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
              fontFamily: 'BerilyonSans',
            ),
            children: const [
              TextSpan(
                text: 'Beri',
                style: TextStyle(color: Colors.white),
              ),
              TextSpan(
                text: 'lyon',
                style: TextStyle(color: authAccent),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class AuthField extends StatelessWidget {
  const AuthField({
    super.key,
    required this.controller,
    required this.hint,
    required this.icon,
    required this.validator,
    this.autofillHints = const [],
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
        focusedBorder: _border(authAccent, 1.5),
        errorBorder: _border(error),
        focusedErrorBorder: _border(error, 1.5),
      ),
    );
  }
}

/// Mordan camgöbeğine geçişli ana düğme.
class AuthPrimaryButton extends StatelessWidget {
  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.busy,
    required this.onPressed,
  });

  final String label;
  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      gradient: const LinearGradient(colors: [authAccent, authCyan]),
      boxShadow: [
        BoxShadow(
          color: authAccent.withValues(alpha: 0.4),
          blurRadius: 24,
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
              else ...[
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Positioned(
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

/// Ana düğmeyle uyumlu, içi cam gibi boş ikincil düğme (Kayıt Ol).
class AuthSecondaryButton extends StatelessWidget {
  const AuthSecondaryButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      gradient: LinearGradient(
        colors: [
          authAccent.withValues(alpha: 0.9),
          authCyan.withValues(alpha: 0.9),
        ],
      ),
    ),
    child: Padding(
      padding: const EdgeInsets.all(1.4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14.6),
          color: authCardBottom.withValues(alpha: 0.92),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14.6),
            onTap: onPressed,
            child: SizedBox(
              height: 50,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: Colors.white, size: 20),
                  const SizedBox(width: 10),
                  Text(
                    label,
                    style: const TextStyle(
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
    ),
  );
}
