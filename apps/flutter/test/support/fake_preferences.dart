import 'package:berilyon_flutter/data/services/preferences_service.dart';

class FakePreferences extends PreferencesService {
  String? stored;
  Future<String?> Function()? onRead;
  Future<void> Function(String)? onWrite;
  @override
  Future<String?> read() async => onRead != null ? onRead!() : stored;
  @override
  Future<void> write(String value) async {
    await onWrite?.call(value);
    stored = value;
  }
}
