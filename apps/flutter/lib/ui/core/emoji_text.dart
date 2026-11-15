import 'package:flutter/widgets.dart';

import 'emoji_sequences.g.dart';

/// Paint only complete emoji graphemes with the color font. In particular,
/// ordinary digits, # and * must keep the user's normal text font.
TextSpan withEmojiFont(TextSpan span) {
  final children = <InlineSpan>[];
  final plain = StringBuffer();
  void flush() {
    if (plain.isEmpty) return;
    children.add(TextSpan(text: plain.toString()));
    plain.clear();
  }

  for (final grapheme in (span.text ?? '').characters) {
    if (rgiEmojiSequences.contains(grapheme)) {
      flush();
      children.add(
        TextSpan(
          text: grapheme,
          style: const TextStyle(
            fontFamily: 'BerilyonEmoji',
            fontFamilyFallback: ['Segoe UI Emoji'],
            fontWeight: FontWeight.normal,
            fontStyle: FontStyle.normal,
          ),
        ),
      );
    } else {
      plain.write(grapheme);
    }
  }
  flush();
  for (final child in span.children ?? const <InlineSpan>[]) {
    children.add(child is TextSpan ? withEmojiFont(child) : child);
  }
  return TextSpan(
    style: span.style,
    children: children,
    recognizer: span.recognizer,
    mouseCursor: span.mouseCursor,
    onEnter: span.onEnter,
    onExit: span.onExit,
    semanticsLabel: span.semanticsLabel,
    locale: span.locale,
    spellOut: span.spellOut,
  );
}

/// Delegate editing, selection and IME decoration to Flutter. Change painting
/// only; never rewrite the controller value or its UTF-16 selection offsets.
class EmojiTextEditingController extends TextEditingController {
  EmojiTextEditingController({super.text});

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) => withEmojiFont(
    super.buildTextSpan(
      context: context,
      style: style,
      withComposing: withComposing,
    ),
  );
}
