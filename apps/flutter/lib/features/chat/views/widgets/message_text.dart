import 'package:flutter/material.dart';

import '../../../../data/models/chat_message.dart';
import '../../../../ui/core/emoji_text.dart';

/// A deliberately small, text-only Markdown dialect. HTML, images and remote
/// content are never interpreted. Code is literal, including mention tokens.
List<InlineSpan> messageSpans(
  String text,
  TextStyle style, {
  Color accent = Colors.deepPurple,
  List<MessageMention> mentions = const [],
}) {
  final codeStyle = TextStyle(
    fontFamily: 'monospace',
    backgroundColor: accent.withValues(alpha: .12),
  );
  List<InlineSpan> inline(String source, TextStyle current, int depth) {
    if (depth > 8) return [TextSpan(text: source, style: current)];
    final result = <InlineSpan>[];
    var plain = StringBuffer();
    void flush() {
      if (plain.isNotEmpty) {
        result.add(TextSpan(text: plain.toString(), style: current));
        plain = StringBuffer();
      }
    }

    var i = 0;
    while (i < source.length) {
      if (source[i] == '\\' &&
          i + 1 < source.length &&
          r'\*_~`@'.contains(source[i + 1])) {
        plain.write(source[i + 1]);
        i += 2;
        continue;
      }
      if (source[i] == '@') {
        MessageMention? match;
        for (final mention in mentions) {
          final token = '@${mention.tag}';
          final end = i + token.length;
          if (source.startsWith(token, i) &&
              (i == 0 || !RegExp(r'[\w@]').hasMatch(source[i - 1])) &&
              (end == source.length ||
                  !RegExp(r'[\w#]').hasMatch(source[end]))) {
            match = mention;
            break;
          }
        }
        if (match != null) {
          flush();
          result.add(
            TextSpan(
              text: '@${match.tag}',
              style: current.copyWith(
                color: accent,
                backgroundColor: accent.withValues(alpha: .12),
                fontWeight: FontWeight.w600,
              ),
            ),
          );
          i += match.tag.length + 1;
          continue;
        }
      }
      var consumed = false;
      for (final marker in ['***', '**', '__', '*', '_', '~~', '`']) {
        if (!source.startsWith(marker, i)) continue;
        if (marker.contains('_') &&
            i > 0 &&
            RegExp(r'\w').hasMatch(source[i - 1])) {
          continue;
        }
        var end = source.indexOf(marker, i + marker.length);
        while (end > 0 && source[end - 1] == '\\') {
          end = source.indexOf(marker, end + marker.length);
        }
        // A bold run inside italic text belongs to the inner pair. Conversely
        // the first star in a closing triple may close nested italic text.
        if (marker == '*') {
          while (end >= 0 && source.startsWith('**', end)) {
            final innerEnd = source.indexOf('**', end + 2);
            if (innerEnd < 0) break;
            end = source.indexOf('*', innerEnd + 2);
          }
        } else if (marker == '**' &&
            end >= 0 &&
            source.startsWith('***', end)) {
          final body = source.substring(i + 2, end).replaceAll('**', '');
          if ('*'.allMatches(body).length.isOdd) end++;
        }
        if (end <= i + marker.length) continue;
        flush();
        final body = source.substring(i + marker.length, end);
        final decoration = switch (marker) {
          '***' => const TextStyle(
            fontWeight: FontWeight.bold,
            fontStyle: FontStyle.italic,
          ),
          '**' => const TextStyle(fontWeight: FontWeight.bold),
          '__' => const TextStyle(decoration: TextDecoration.underline),
          '*' || '_' => const TextStyle(fontStyle: FontStyle.italic),
          '~~' => const TextStyle(decoration: TextDecoration.lineThrough),
          _ => codeStyle,
        };
        final next = current.merge(decoration);
        if (marker == '`') {
          result.add(TextSpan(text: body, style: next));
        } else {
          result.addAll(inline(body, next, depth + 1));
        }
        i = end + marker.length;
        consumed = true;
        break;
      }
      if (!consumed) plain.write(source[i++]);
    }
    flush();
    return result;
  }

  final result = <InlineSpan>[];
  var start = 0;
  while (start < text.length) {
    final open = text.indexOf('```', start);
    final close = open < 0 ? -1 : text.indexOf('```', open + 3);
    if (open < 0 || close < 0) {
      // Incomplete fences stay literal rather than becoming inline code.
      if (open >= 0) {
        result.addAll(inline(text.substring(start, open), style, 0));
        result.add(TextSpan(text: text.substring(open), style: style));
      } else {
        result.addAll(inline(text.substring(start), style, 0));
      }
      break;
    }
    result.addAll(inline(text.substring(start, open), style, 0));
    var body = text.substring(open + 3, close);
    final firstLine = body.indexOf('\n');
    if (firstLine >= 0 &&
        RegExp(r'^[a-zA-Z0-9_+.#-]*$').hasMatch(body.substring(0, firstLine))) {
      body = body.substring(firstLine + 1);
    }
    result.add(TextSpan(text: body, style: style.merge(codeStyle)));
    start = close + 3;
  }
  return result;
}

class MessageText extends StatelessWidget {
  const MessageText({
    super.key,
    required this.text,
    required this.style,
    required this.accent,
    this.mentions = const [],
  });
  final String text;
  final TextStyle style;
  final Color accent;
  final List<MessageMention> mentions;

  @override
  Widget build(BuildContext context) {
    final span = withEmojiFont(
      TextSpan(
        children: messageSpans(text, style, accent: accent, mentions: mentions),
      ),
    );
    return Semantics(
      container: true,
      label: span.toPlainText(),
      child: ExcludeSemantics(child: SelectableText.rich(span, style: style)),
    );
  }
}
