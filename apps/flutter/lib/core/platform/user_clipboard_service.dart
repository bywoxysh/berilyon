import 'package:flutter/services.dart';

abstract class UserClipboardService {
  Future<void> copy(String value);
}

class SystemClipboardService implements UserClipboardService {
  const SystemClipboardService();
  @override
  Future<void> copy(String value) =>
      Clipboard.setData(ClipboardData(text: value));
}
