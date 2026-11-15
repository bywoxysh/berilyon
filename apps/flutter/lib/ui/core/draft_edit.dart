import 'package:flutter/services.dart';

/// Selection offsets remain UTF-16; the API text limit counts Unicode scalars.
TextEditingValue? insertDraftText(TextEditingValue value, String inserted) {
  final selection = value.selection;
  final valid = selection.isValid && selection.end <= value.text.length;
  final start = valid ? selection.start : value.text.length;
  final end = valid ? selection.end : value.text.length;
  final text = value.text.replaceRange(start, end, inserted);
  if (text.runes.length > 4000) return null;
  return TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: start + inserted.length),
  );
}
