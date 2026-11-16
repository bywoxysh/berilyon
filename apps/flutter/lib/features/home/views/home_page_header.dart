import 'package:flutter/material.dart';

import 'home_cards.dart';

class HomePageHeader extends StatelessWidget {
  const HomePageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.actions = const [],
  });
  final String title, subtitle;
  final IconData icon;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => HomePanel(
    child: LayoutBuilder(
      builder: (context, box) {
        final heading = Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xff4b1b73),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, size: 28, color: const Color(0xffdfbbff)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 13,
                      color: homeMuted,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
        final buttons = Wrap(spacing: 8, runSpacing: 8, children: actions);
        if (box.maxWidth >= 850) {
          return Row(
            children: [
              Expanded(child: heading),
              const SizedBox(width: 20),
              buttons,
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            heading,
            if (actions.isNotEmpty) ...[const SizedBox(height: 16), buttons],
          ],
        );
      },
    ),
  );
}
