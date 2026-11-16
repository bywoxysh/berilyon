import 'package:flutter/material.dart';

import '../../../ui/core/theme/berilyon_style.dart';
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
  Widget build(BuildContext context) {
    final style = BerilyonStyle.of(context);
    return HomePanel(
      child: LayoutBuilder(
        builder: (context, box) {
          final heading = Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: style.panelAlt,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: style.border),
                ),
                child: Icon(icon, size: 28, color: style.accent),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: style.text,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13,
                        color: style.text2,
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
}
