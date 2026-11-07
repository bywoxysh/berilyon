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
    this.padding = const EdgeInsets.all(18),
  });
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Material(
    color: homePanel,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: homeBorder),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: padding, child: child),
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
        EdgeInsets.symmetric(horizontal: 18, vertical: 15),
      ),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
      ),
      side: WidgetStatePropertyAll(
        BorderSide(
          color: primary ? const Color(0xffb268ff) : const Color(0xff8664a8),
        ),
      ),
      textStyle: const WidgetStatePropertyAll(
        TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
    );
    return OutlinedButton(
      style: style,
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 8)],
          Text(label),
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
              fontSize: 20,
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
              style: const TextStyle(color: Color(0xffd6b0ff), fontSize: 12),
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
  Widget build(BuildContext context) => HomePanel(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xff342047),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: const Color(0xffc78aff), size: 24),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                message,
                style: const TextStyle(
                  color: homeMuted,
                  fontSize: 12,
                  height: 1.6,
                ),
              ),
              if (action != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TextButton(
                    onPressed: onAction,
                    child: Text(
                      action!,
                      style: const TextStyle(color: Color(0xffd6b0ff)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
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

  String get greeting {
    final hour = DateTime.now().hour;
    if (hour >= 6 && hour < 12) return 'Günaydın';
    if (hour >= 12 && hour < 18) return 'İyi günler';
    return 'İyi akşamlar';
  }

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
            Positioned.fill(
              child: Image.asset(
                'assets/branding/berliyon-home-hero.webp',
                fit: BoxFit.cover,
                alignment: Alignment.centerRight,
                excludeFromSemantics: true,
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
              constraints: const BoxConstraints(minHeight: 214),
              child: Padding(
                padding: EdgeInsets.fromLTRB(24, 28, box.maxWidth * .24, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '$greeting, $name',
                      key: const Key('home-greeting'),
                      style: TextStyle(
                        fontSize: box.maxWidth < 650 ? 26 : 32,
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
                    const SizedBox(height: 22),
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
