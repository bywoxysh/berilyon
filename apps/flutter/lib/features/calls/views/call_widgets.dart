import '../../../ui/core/person_context_menu.dart';
import 'package:flutter/material.dart';

import '../../../data/models/media_participant.dart';
import '../../../data/models/person.dart';
import '../../../ui/core/avatar.dart';
import '../../../ui/core/media/video_surface.dart';
import '../../../ui/core/theme/berilyon_style.dart';

const callGreen = Color(0xFF23A559);
const callRed = Color(0xFFED4245);

/// Yuvarlak arama düğmesi (mikrofon, kamera, ekran paylaşımı, ayrıl).
class CallRoundButton extends StatelessWidget {
  const CallRoundButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.background,
    required this.foreground,
    required this.onPressed,
    this.size = 48,
  });

  final IconData icon;
  final String tooltip;
  final Color background, foreground;
  final VoidCallback? onPressed;
  final double size;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Semantics(
      button: true,
      enabled: onPressed != null,
      label: tooltip,
      excludeSemantics: true,
      child: Material(
        color: onPressed == null
            ? background.withValues(alpha: 0.45)
            : background,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox.square(
            dimension: size,
            child: Icon(icon, color: foreground, size: size * .46),
          ),
        ),
      ),
    ),
  );
}

/// Discord'daki gibi katılımcı kutusu: görüntü varsa görüntü, yoksa ortada
/// avatar; konuşanın etrafında yeşil halka; sol altta isim etiketi.
class CallTile extends StatelessWidget {
  const CallTile({
    super.key,
    required this.participant,
    required this.name,
    this.person,
    this.screen = false,
    this.compact = false,
  });

  final MediaParticipant participant;
  final String name;
  final Person? person;
  final bool screen, compact;

  @override
  Widget build(BuildContext context) {
    final style = BerilyonStyle.of(context);
    final radius = BorderRadius.circular(style.radius.clamp(8.0, 16.0));
    final handle = screen ? participant.screenHandle : participant.videoHandle;
    return PersonContextTarget(
      person: screen ? null : person,
      child: LayoutBuilder(
        builder: (context, box) {
          final shortSide = box.biggest.shortestSide.isFinite
              ? box.biggest.shortestSide
              : 120.0;
          final avatarSize = (shortSide * .42).clamp(32.0, 96.0).toDouble();
          return DecoratedBox(
            decoration: BoxDecoration(
              color: screen
                  ? Colors.black
                  : Color.lerp(style.panel, Colors.black, .2),
              borderRadius: radius,
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                ClipRRect(
                  borderRadius: radius,
                  child: handle != null
                      ? VideoSurface(handle: handle)
                      : Center(
                          child: Avatar(
                            person: person,
                            label: name,
                            size: avatarSize,
                            playNow: participant.speaking,
                          ),
                        ),
                ),
                Positioned(
                  left: 8,
                  bottom: 8,
                  right: 8,
                  child: Align(
                    alignment: Alignment.bottomLeft,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: .6),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (screen) ...[
                              const Icon(
                                Icons.screen_share,
                                size: 13,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 5),
                            ],
                            Flexible(
                              child: Text(
                                screen ? '$name • Ekran' : name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: compact ? 11 : 13,
                                ),
                              ),
                            ),
                            if (!screen && !participant.microphone) ...[
                              const SizedBox(width: 5),
                              const Icon(
                                Icons.mic_off,
                                size: 13,
                                color: Color(0xFFFF8A8A),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (participant.speaking && !screen)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: radius,
                          border: Border.all(color: callGreen, width: 3),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Katılımcı kutularını sayıya göre ızgaraya dizer.
class CallGrid extends StatelessWidget {
  const CallGrid({super.key, required this.tiles, this.gap = 8});

  final List<Widget> tiles;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final n = tiles.length;
    if (n == 0) return const SizedBox.shrink();
    final columns = n <= 1
        ? 1
        : n <= 4
        ? 2
        : n <= 9
        ? 3
        : 4;
    final rows = (n / columns).ceil();
    return Column(
      children: [
        for (var r = 0; r < rows; r++) ...[
          if (r > 0) SizedBox(height: gap),
          Expanded(
            child: Row(
              children: [
                for (var c = 0; c < columns; c++) ...[
                  if (c > 0) SizedBox(width: gap),
                  Expanded(
                    child: r * columns + c < n
                        ? tiles[r * columns + c]
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
