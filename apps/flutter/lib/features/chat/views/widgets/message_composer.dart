import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../data/models/person.dart';
import '../../../../ui/core/draft_edit.dart';

TextEditingValue? formatDraft(
  TextEditingValue value,
  String marker, {
  bool block = false,
}) {
  if (value.composing.isValid && !value.composing.isCollapsed) return null;
  final selection = value.selection;
  final valid = selection.isValid && selection.end <= value.text.length;
  final start = valid ? selection.start : value.text.length;
  final end = valid ? selection.end : value.text.length;
  if (!block &&
      start >= marker.length &&
      end + marker.length <= value.text.length &&
      value.text.substring(start - marker.length, start) == marker &&
      value.text.substring(end, end + marker.length) == marker) {
    return TextEditingValue(
      text: value.text
          .replaceRange(end, end + marker.length, '')
          .replaceRange(start - marker.length, start, ''),
      selection: TextSelection(
        baseOffset: start - marker.length,
        extentOffset: end - marker.length,
      ),
    );
  }
  var prefix = marker, suffix = marker;
  if (block) {
    prefix = '${start > 0 && value.text[start - 1] != '\n' ? '\n' : ''}```\n';
    suffix =
        '\n```${end < value.text.length && value.text[end] != '\n' ? '\n' : ''}';
  }
  final body = start == end
      ? (block || marker == '`' ? 'kod' : 'metin')
      : value.text.substring(start, end);
  final text = value.text.replaceRange(start, end, '$prefix$body$suffix');
  if (text.runes.length > 4000) return null;
  return TextEditingValue(
    text: text,
    selection: TextSelection(
      baseOffset: start + prefix.length,
      extentOffset: start + prefix.length + body.length,
    ),
  );
}

class MessageComposer extends StatefulWidget {
  const MessageComposer({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.members,
    required this.onSend,
    required this.onAttach,
    required this.onEmoji,
    required this.uploading,
  });
  final TextEditingController controller;
  final FocusNode focusNode;
  final List<Person> members;
  final VoidCallback onSend, onEmoji;
  final VoidCallback? onAttach;
  final bool uploading;

  @override
  State<MessageComposer> createState() => _MessageComposerState();
}

class _MessageComposerState extends State<MessageComposer> {
  int _highlight = 0;
  bool _dismissed = false;
  String _lastText = '';

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
    widget.focusNode.addListener(_focusChanged);
  }

  @override
  void didUpdateWidget(MessageComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
    if (oldWidget.focusNode != widget.focusNode) {
      oldWidget.focusNode.removeListener(_focusChanged);
      widget.focusNode.addListener(_focusChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    widget.focusNode.removeListener(_focusChanged);
    super.dispose();
  }

  void _focusChanged() {
    if (mounted) setState(() {});
  }

  void _changed() {
    if (!mounted) return;
    setState(() {
      if (_lastText != widget.controller.text) {
        _dismissed = false;
        _highlight = 0;
        _lastText = widget.controller.text;
      }
    });
  }

  ({int start, int end, String query})? get _mention {
    final value = widget.controller.value;
    if (_dismissed ||
        !value.selection.isValid ||
        !value.selection.isCollapsed ||
        value.selection.extentOffset > value.text.length ||
        (value.composing.isValid && !value.composing.isCollapsed)) {
      return null;
    }
    final end = value.selection.extentOffset;
    final before = value.text.substring(0, end);
    final match = RegExp(r'(?:^|\s)@([^\s@]{0,100})$').firstMatch(before);
    if (match == null) return null;
    return (
      start: end - match.group(1)!.length - 1,
      end: end,
      query: match.group(1)!.toLowerCase(),
    );
  }

  List<Person> get _suggestions {
    final query = _mention?.query;
    if (query == null) return const [];
    final result =
        widget.members
            .where(
              (p) =>
                  p.name.toLowerCase().contains(query) ||
                  p.tag.toLowerCase().contains(query),
            )
            .toList()
          ..sort((a, b) => a.tag.compareTo(b.tag));
    return result.take(6).toList();
  }

  void _choose(Person person) {
    final mention = _mention;
    if (mention == null) return;
    final updated = insertDraftText(
      widget.controller.value.copyWith(
        selection: TextSelection(
          baseOffset: mention.start,
          extentOffset: mention.end,
        ),
      ),
      '@${person.tag} ',
    );
    if (updated != null) widget.controller.value = updated;
    widget.focusNode.requestFocus();
  }

  void _format(String marker, {bool block = false}) {
    final updated = formatDraft(widget.controller.value, marker, block: block);
    if (updated != null) widget.controller.value = updated;
    widget.focusNode.requestFocus();
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final value = widget.controller.value;
    if (value.composing.isValid && !value.composing.isCollapsed) {
      return KeyEventResult.ignored;
    }
    final keys = HardwareKeyboard.instance;
    final modifier = keys.isControlPressed || keys.isMetaPressed;
    if (modifier && !keys.isAltPressed) {
      if (event.logicalKey == LogicalKeyboardKey.keyB) {
        _format('**');
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.keyI) {
        _format('*');
        return KeyEventResult.handled;
      }
    }
    final suggestions = _suggestions;
    if (suggestions.isNotEmpty) {
      if (event.logicalKey == LogicalKeyboardKey.escape) {
        setState(() => _dismissed = true);
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.arrowDown ||
          event.logicalKey == LogicalKeyboardKey.arrowUp) {
        setState(
          () => _highlight =
              (_highlight +
                  (event.logicalKey == LogicalKeyboardKey.arrowDown ? 1 : -1)) %
              suggestions.length,
        );
        return KeyEventResult.handled;
      }
      if ((event.logicalKey == LogicalKeyboardKey.enter ||
              event.logicalKey == LogicalKeyboardKey.tab) &&
          !keys.isShiftPressed &&
          !modifier &&
          !keys.isAltPressed) {
        _choose(suggestions[_highlight.clamp(0, suggestions.length - 1)]);
        return KeyEventResult.handled;
      }
    }
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter) {
      if (modifier || keys.isAltPressed) return KeyEventResult.ignored;
      if (keys.isShiftPressed) {
        final updated = insertDraftText(value, '\n');
        if (updated != null) widget.controller.value = updated;
      } else if (!widget.uploading && event is KeyDownEvent) {
        widget.onSend();
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final suggestions = _suggestions;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (suggestions.isNotEmpty && widget.focusNode.hasFocus)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 180),
              child: Material(
                elevation: 4,
                borderRadius: BorderRadius.circular(12),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: suggestions.length,
                  itemBuilder: (context, i) => ListTile(
                    dense: true,
                    selected: i == _highlight,
                    title: Text(
                      suggestions[i].name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '@${suggestions[i].tag}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => _choose(suggestions[i]),
                  ),
                ),
              ),
            ),
          Wrap(
            children: [
              IconButton(
                tooltip: 'Kalın (Ctrl/Cmd+B)',
                onPressed: () => _format('**'),
                icon: const Icon(Icons.format_bold),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                tooltip: 'İtalik (Ctrl/Cmd+I)',
                onPressed: () => _format('*'),
                icon: const Icon(Icons.format_italic),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                tooltip: 'Satır içi kod',
                onPressed: () => _format('`'),
                icon: const Icon(Icons.code),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                tooltip: 'Kod bloğu',
                onPressed: () => _format('```', block: true),
                icon: const Icon(Icons.data_object),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              IconButton(
                tooltip: 'Resim veya dosya ekle',
                onPressed: widget.onAttach,
                icon: widget.uploading
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add_circle_outline),
              ),
              Expanded(
                child: Focus(
                  onKeyEvent: _key,
                  child: TextField(
                    controller: widget.controller,
                    focusNode: widget.focusNode,
                    minLines: 1,
                    maxLines: 5,
                    maxLength: 4000,
                    inputFormatters: [
                      TextInputFormatter.withFunction(
                        (old, next) =>
                            next.composing.isValid &&
                                    !next.composing.isCollapsed ||
                                next.text.runes.length <= 4000
                            ? next
                            : old,
                      ),
                    ],
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) {
                      final composing = widget.controller.value.composing;
                      if (!widget.uploading &&
                          !(composing.isValid && !composing.isCollapsed)) {
                        widget.onSend();
                      }
                    },
                    decoration: const InputDecoration(
                      labelText: 'Mesaj yaz',
                      counterText: '',
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Emoji seç',
                onPressed: widget.onEmoji,
                icon: const Icon(Icons.emoji_emotions_outlined),
              ),
              const SizedBox(width: 4),
              IconButton.filled(
                tooltip: 'Gönder',
                onPressed: widget.uploading ? null : widget.onSend,
                icon: const Icon(Icons.send_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
