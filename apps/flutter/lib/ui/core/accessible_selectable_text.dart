import 'package:flutter/material.dart';

/// Keep copyable text exposed to accessibility even when a platform's selection
/// renderer does not emit its own text semantics.
class AccessibleSelectableText extends StatelessWidget {
  const AccessibleSelectableText(
    this.data, {
    super.key,
    this.textAlign,
    this.style,
  });
  final String data;
  final TextAlign? textAlign;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: data,
    child: ExcludeSemantics(
      child: SelectableText(data, textAlign: textAlign, style: style),
    ),
  );
}
