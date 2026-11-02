import '../../models/update_release.dart';

abstract class UpdateService {
  bool get enabled;
  String get description;
  String get currentVersion;
  int get currentBuild;
  String get channel;
  Future<UpdateRelease?> check();
  Future<void> download(UpdateRelease release, void Function(double) progress);
  Future<void> install({required bool Function() mayRestart});
  void close();
}

class UpdateDeferred implements Exception {}

class UpdateInstallationFailed implements Exception {}

class UpdateLaunchFailed implements Exception {
  UpdateLaunchFailed(this.errorCode);
  final int errorCode;
}

class UnavailableUpdateService implements UpdateService {
  UnavailableUpdateService(this.description);
  @override
  final String description;
  @override
  bool get enabled => false;
  @override
  String get currentVersion => const String.fromEnvironment(
    'QUBECORD_BUILD_NAME',
    defaultValue: '0.1.0',
  );
  @override
  int get currentBuild =>
      const int.fromEnvironment('QUBECORD_BUILD_NUMBER', defaultValue: 1);
  @override
  String get channel => const String.fromEnvironment(
    'QUBECORD_UPDATE_CHANNEL',
    defaultValue: 'preview',
  );
  @override
  Future<UpdateRelease?> check() async => null;
  @override
  Future<void> download(
    UpdateRelease release,
    void Function(double) progress,
  ) => throw UnsupportedError(description);
  @override
  Future<void> install({required bool Function() mayRestart}) =>
      throw UnsupportedError(description);
  @override
  void close() {}
}
