import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../data/models/person.dart';
import '../../../ui/core/avatar.dart';
import '../../../ui/core/bounded_memory_image.dart';
import '../../../ui/core/data_image.dart';
import 'home_cards.dart';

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
  String? _source;
  Uint8List? _banner;

  @override
  Widget build(BuildContext context) {
    if (_source != widget.person.banner) {
      _source = widget.person.banner;
      _banner = decodeDataImage(_source);
    }
    final fallback = Image.asset(
      'assets/branding/profile-banner.jpg',
      fit: BoxFit.cover,
      excludeFromSemantics: true,
    );
    return Container(
      key: const Key('home-profile-panel'),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: homePanel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xff624079)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            children: [
              Positioned.fill(
                child: _banner == null
                    ? fallback
                    : BoundedMemoryImage(
                        key: const Key('home-user-banner'),
                        bytes: _banner!,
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
                        Colors.black.withValues(alpha: .3),
                        const Color(0xdd160d24),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 18,
                ),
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
                    const SizedBox(width: 10),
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
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          widget.status,
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Profil ayrıntıları',
                      onPressed: widget.onProfile,
                      icon: const Icon(Icons.chevron_right_rounded, size: 20),
                      color: const Color(0xffe6d2f6),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                for (var i = 0; i < widget.controls.length; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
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
