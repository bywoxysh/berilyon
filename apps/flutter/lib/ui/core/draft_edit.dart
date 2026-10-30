import 'package:flutter/services.dart';

/// Text selection uses UTF-16 offsets, just like TextEditingController and v1.
TextEditingValue? insertDraftText(TextEditingValue value, String inserted) {
  final selection = value.selection;
  final valid = selection.isValid && selection.end <= value.text.length;
  final start = valid ? selection.start : value.text.length;
  final end = valid ? selection.end : value.text.length;
  final text = value.text.replaceRange(start, end, inserted);
  if (text.length > 4000) return null;
  return TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: start + inserted.length),
  );
}
