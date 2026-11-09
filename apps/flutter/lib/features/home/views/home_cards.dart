import 'package:flutter/material.dart';

const homeBackground = Color(0xff120d20);
const homePanel = Color(0xff20152f);
const homeAccent = Color(0xffa33bff);
const homeMuted = Color(0xffbcb0cf);
const homeBorder = Color(0xff392448);

class HomePanel extends StatelessWidget {
  const HomePanel({
    super.key,
    required this.child,
    this.onTap,
    this.illustrated = false,
    this.padding = const EdgeInsets.all(18),
  });
  final Widget child;
  final bool illustrated;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      boxShadow: const [
        BoxShadow(
          color: Color(0x302a073c),
          blurRadius: 22,
          offset: Offset(0, 8),
        ),
      ],
    ),
    child: Material(
      color: homePanel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xff573266)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: illustrated
                ? const [Color(0xff43205d), Color(0xff261638)]
                : const [Color(0xff2e1d3d), Color(0xff20162e)],
          ),
          image: illustrated
              ? const DecorationImage(
                  image: AssetImage('assets/branding/home-bg.jpg'),
                  fit: BoxFit.cover,
                  opacity: .18,
                )
              : null,
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    ),
  );
}

class HomeAction extends StatelessWidget {
  const HomeAction({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.primary = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final style = ButtonStyle(
      foregroundColor: const WidgetStatePropertyAll(Colors.white),
      backgroundColor: WidgetStatePropertyAll(
        primary ? const Color(0xff9225ed) : const Color(0x401b0e30),
      ),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
      ),
      side: WidgetStatePropertyAll(
        BorderSide(
          color: primary ? const Color(0xffb268ff) : const Color(0xff8664a8),
        ),
      ),
      textStyle: WidgetStatePropertyAll(
        TextStyle(
          fontFamily:
              Theme.of(context).textTheme.labelLarge?.fontFamily ?? 'QubeSans',
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    return OutlinedButton(
      style: style,
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 8)],
          Flexible(child: Text(label, textAlign: TextAlign.center)),
        ],
      ),
    );
  }
}

class HomeSectionTitle extends StatelessWidget {
  const HomeSectionTitle(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
        if (action != null)
          TextButton(
            onPressed: onAction,
            child: Text(
              action!,
              style: const TextStyle(color: Color(0xffd6b0ff), fontSize: 14),
            ),
          ),
      ],
    ),
  );
}

class HomeEmptyState extends StatelessWidget {
  const HomeEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
    this.onAction,
  });
  final IconData icon;
  final String title, message;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final wide = box.maxWidth >= 700;
      final button = action == null
          ? null
          : TextButton(
              onPressed: onAction,
              child: Text(
                action!,
                style: const TextStyle(color: Color(0xffdbb8ff), fontSize: 14),
              ),
            );
      return HomePanel(
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xff432457),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: const Color(0xffd197ff), size: 26),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    message,
                    style: const TextStyle(
                      color: homeMuted,
                      fontSize: 14,
                      height: 1.6,
                    ),
                  ),
                  if (!wide && button != null) button,
                ],
              ),
            ),
            if (wide && button != null) ...[const SizedBox(width: 16), button],
          ],
        ),
      );
    },
  );
}

class HomeWelcomeCard extends StatelessWidget {
  const HomeWelcomeCard({
    super.key,
    required this.name,
    required this.onNewConversation,
    required this.onAddFriend,
  });
  final String name;
  final VoidCallback onNewConversation, onAddFriend;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xff28103f),
          border: Border.all(color: const Color(0xff683283)),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Stack(
          children: [
            Positioned(
              top: 0,
              right: 0,
              bottom: 0,
              child: AspectRatio(
                aspectRatio: 3,
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (rect) => const LinearGradient(
                    colors: [
                      Color(0x00ffffff),
                      Color(0x04ffffff),
                      Color(0x1affffff),
                      Color(0x5cffffff),
                      Color(0xb8ffffff),
                      Color(0xf2ffffff),
                      Colors.white,
                    ],
                    stops: [0, .08, .24, .4, .56, .72, .88],
                  ).createShader(rect),
                  child: Image.asset(
                    'assets/branding/berliyon-home-hero.webp',
                    key: const Key('home-hero-art'),
                    fit: BoxFit.contain,
                    alignment: Alignment.centerRight,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color(0xaa1b0a2b),
                      Color(0x401b0a2b),
                      Colors.transparent,
                    ],
                    stops: [0, .6, 1],
                  ),
                ),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 196),
              child: Padding(
                padding: EdgeInsets.fromLTRB(24, 24, box.maxWidth * .24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Hoş geldin, $name',
                      key: const Key('home-greeting'),
                      style: TextStyle(
                        fontSize: box.maxWidth < 650 ? 24 : 30,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        height: 1.25,
                        letterSpacing: -.6,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Bir sohbet başlat, arkadaşlarınla buluş.',
                      style: TextStyle(
                        color: Color(0xffe0d0ed),
                        fontSize: 13,
                        height: 1.6,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        HomeAction(
                          label: 'Yeni sohbet',
                          icon: Icons.add_rounded,
                          primary: true,
                          onPressed: onNewConversation,
                        ),
                        HomeAction(
                          label: 'Arkadaş ekle',
                          icon: Icons.person_add_alt_rounded,
                          onPressed: onAddFriend,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
