import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../data/models/person.dart';
import '../../../ui/core/avatar.dart';
import '../../../ui/core/bounded_memory_image.dart';
import '../../../ui/core/profile_image_bytes.dart';

class HomeProfilePanel extends StatefulWidget {
  const HomeProfilePanel({
    super.key,
    required this.person,
    required this.onProfile,
    required this.status,
    required this.controls,
  });
  final Person person;
  final VoidCallback onProfile;
  final Widget status;
  final List<Widget> controls;

  @override
  State<HomeProfilePanel> createState() => _HomeProfilePanelState();
}

class _HomeProfilePanelState extends State<HomeProfilePanel> {
  @override
  Widget build(BuildContext context) => ProfileImageBytes(
    value: widget.person.banner,
    banner: true,
    builder: (context, banner) => _build(context, banner),
  );
  Widget _build(BuildContext context, Uint8List? banner) {
    final fallback = Image.asset(
      'assets/branding/profile-banner.jpg',
      fit: BoxFit.cover,
      excludeFromSemantics: true,
    );
    return Container(
      key: const Key('home-profile-panel'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff572178), Color(0xff1c102b)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xff76518b)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(20),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 68),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: banner == null
                        ? fallback
                        : BoundedMemoryImage(
                            key: const Key('home-user-banner'),
                            bytes: banner,
                            fit: BoxFit.cover,
                            cacheWidth: 700,
                            fallback: fallback,
                          ),
                  ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: .04),
                            Colors.black.withValues(alpha: .16),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(15, 10, 20, 10),
                    child: Row(
                      children: [
                        Tooltip(
                          message: 'Profilini aç',
                          child: InkWell(
                            onTap: widget.onProfile,
                            borderRadius: BorderRadius.circular(22),
                            child: Avatar(person: widget.person, size: 40),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              InkWell(
                                onTap: widget.onProfile,
                                child: Text(
                                  widget.person.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              widget.status,
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          tooltip: 'Profil ayrıntıları',
                          onPressed: widget.onProfile,
                          icon: const Icon(
                            Icons.chevron_right_rounded,
                            size: 27,
                          ),
                          style: IconButton.styleFrom(
                            backgroundColor: const Color(0xcc291438),
                            foregroundColor: const Color(0xffe2cef1),
                            fixedSize: const Size(32, 32),
                            minimumSize: const Size(32, 32),
                            padding: EdgeInsets.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 7, 14, 10),
            child: Row(
              children: [
                for (var i = 0; i < widget.controls.length; i++) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(child: widget.controls[i]),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
