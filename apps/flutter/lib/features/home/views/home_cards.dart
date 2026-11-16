import 'package:flutter/material.dart';

import '../../../ui/core/theme/berilyon_style.dart';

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
  Widget build(BuildContext context) {
    final style = BerilyonStyle.of(context);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(style.radius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: style.light ? 0.05 : 0.22),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: style.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(style.radius),
          side: BorderSide(color: style.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            color: style.panel,
            image: illustrated
                ? const DecorationImage(
                    image: AssetImage('assets/branding/home-bg.jpg'),
                    fit: BoxFit.cover,
                    opacity: .12,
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
}

class HomeAction extends StatelessWidget {
  const HomeAction({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.primary = false,
    this.compact = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool primary, compact;

  @override
  Widget build(BuildContext context) {
    final style = BerilyonStyle.of(context);
    final isAccentDark =
        ThemeData.estimateBrightnessForColor(style.accent) == Brightness.dark;
    final buttonStyle = ButtonStyle(
      foregroundColor: WidgetStatePropertyAll(
        primary ? (isAccentDark ? Colors.white : Colors.black) : style.text,
      ),
      backgroundColor: WidgetStatePropertyAll(
        primary ? style.accent : style.panelAlt,
      ),
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(
          horizontal: compact ? 14 : 16,
          vertical: compact ? 8 : 12,
        ),
      ),
      minimumSize: compact ? const WidgetStatePropertyAll(Size(0, 36)) : null,
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(compact ? 9 : 11),
        ),
      ),
      side: WidgetStatePropertyAll(
        BorderSide(
          color: primary ? style.accent : style.border,
        ),
      ),
      textStyle: WidgetStatePropertyAll(
        TextStyle(
          fontFamily:
              Theme.of(context).textTheme.labelLarge?.fontFamily ?? 'BerilyonSans',
          fontSize: compact ? 12 : 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
    return OutlinedButton(
      style: buttonStyle,
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: compact ? 16 : 18),
            const SizedBox(width: 8),
          ],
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
  Widget build(BuildContext context) {
    final style = BerilyonStyle.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: style.text,
              ),
            ),
          ),
          if (action != null)
            TextButton(
              onPressed: onAction,
              child: Text(
                action!,
                style: TextStyle(color: style.accent, fontSize: 14),
              ),
            ),
        ],
      ),
    );
  }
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
  Widget build(BuildContext context) {
    final style = BerilyonStyle.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 700;
        final button = action == null
            ? null
            : TextButton(
                onPressed: onAction,
                child: Text(
                  action!,
                  style: TextStyle(color: style.accent, fontSize: 14),
                ),
              );
        return HomePanel(
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: style.panelAlt,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: style.accent, size: 26),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: style.text,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      message,
                      style: TextStyle(
                        color: style.text2,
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
      borderRadius: BorderRadius.circular(22),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(22),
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
                    'assets/branding/berilyon-home-hero.webp',
                    key: const Key('home-hero-art'),
                    fit: BoxFit.contain,
                    alignment: Alignment.centerRight,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: box.maxWidth >= 700
                    ? (box.maxWidth / 9).clamp(140.0, 180.0)
                    : 140,
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(22, 16, box.maxWidth * .24, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Hoşgeldin, $name',
                      key: const Key('home-greeting'),
                      style: TextStyle(
                        fontSize: box.maxWidth < 650 ? 24 : 30,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        height: 1.25,
                        letterSpacing: -.6,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Bir sohbet başlat, arkadaşlarınla buluş.',
                      style: TextStyle(
                        color: Color(0xffe0d0ed),
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        HomeAction(
                          label: 'Yeni sohbet',
                          icon: Icons.add_rounded,
                          compact: true,
                          onPressed: onNewConversation,
                        ),
                        HomeAction(
                          label: 'Arkadaş ekle',
                          compact: true,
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
