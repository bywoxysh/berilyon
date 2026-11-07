import '../data/models/user_presence.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

import '../core/config/service_config.dart';
import '../core/platform/files_factory.dart';
import '../core/network/transport_factory.dart';
import '../core/session/session_cookie.dart';
import '../core/session/session_store_factory.dart';
import '../core/realtime/events_client.dart';
import '../data/models/person.dart';
import '../data/repositories/preferences_repository.dart';
import '../data/repositories/media_preferences_repository.dart';
import '../data/repositories/notification_sounds.dart';
import '../data/services/notification_audio.dart';
import '../data/services/preferences_service.dart';
import '../features/settings/view_models/preferences_view_model.dart';
import '../data/repositories/remote_session_repository.dart';
import '../data/repositories/remote_workspace_repository.dart';
import '../data/repositories/remote_calls_repository.dart';
import '../data/services/qubecord_api_service.dart';
import '../data/services/profile_image_service.dart';
import '../data/services/media/livekit_media_service.dart';
import '../data/services/media/livekit_devices_service.dart';
import '../data/services/media/screen_sources_service.dart';
import '../data/repositories/screen_sources_repository.dart';
import '../data/repositories/devices_repository.dart';
import '../features/settings/view_models/devices_view_model.dart';
import '../features/auth/view_models/auth_view_model.dart';
import '../features/chat/view_models/workspace_view_model.dart';
import '../features/chat/view_models/people_search_view_model.dart';
import '../features/chat/view_models/message_search_view_model.dart';
import '../features/profile/view_models/profile_view_model.dart';
import '../features/profile/view_models/person_profile_view_model.dart';
import '../features/groups/view_models/create_group_view_model.dart';
import '../features/calls/view_models/call_view_model.dart';
import '../data/repositories/update_repository.dart';
import '../data/services/updates/update_service_factory.dart';
import '../features/settings/view_models/update_view_model.dart';
import '../data/services/tray/tray_service.dart';

class AppDependencies {
  static bool _voiceLicensesRegistered = false;
  AppDependencies(this.config) {
    if (!_voiceLicensesRegistered) {
      _voiceLicensesRegistered = true;
      LicenseRegistry.addLicense(() async* {
        yield LicenseEntryWithLineBreaks([
          'RNNoise',
        ], await rootBundle.loadString('assets/audio/LICENSE-RNNoise.txt'));
        yield LicenseEntryWithLineBreaks([
          'Jitsi RNNoise WASM',
        ], await rootBundle.loadString('assets/audio/LICENSE-Jitsi.txt'));
      });
    }
    cookie = SessionCookie(
      config.origin,
      createSessionStore(config.origin.origin),
    );
    api = QubeCordApiService(createTransport(config, cookie));
    session = RemoteSessionRepository(api, cookie);
    auth = AuthViewModel(session);
    preferencesRepository = PreferencesRepository(
      LocalPreferencesService(config.origin.origin),
    );
    preferences = PreferencesViewModel(preferencesRepository);
    sounds = NotificationSounds(
      preferencesRepository,
      PlayerNotificationAudio(),
    );
    devicesService = LiveKitDevicesService();
    mediaPreferences = MediaPreferencesRepository(
      LocalPreferencesService.media(),
    );
    devicesRepository = DevicesRepository(
      devicesService,
      preferences: mediaPreferences,
    );
    devices = DevicesViewModel(devicesRepository);
    updatesRepository = UpdateRepository(createUpdateService());
    updates = UpdateViewModel(updatesRepository);
    updatesRepository.start();
    tray = TrayService();
    tray.initialize();
    tray.onCheckUpdates = () => unawaited(updatesRepository.check());
  }
  final ServiceConfig config;
  late final SessionCookie cookie;
  late final QubeCordApiService api;
  late final RemoteSessionRepository session;
  late final AuthViewModel auth;
  late final PreferencesRepository preferencesRepository;
  late final PreferencesViewModel preferences;
  late final NotificationSounds sounds;
  late final LiveKitDevicesService devicesService;
  late final MediaPreferencesRepository mediaPreferences;
  late final DevicesRepository devicesRepository;
  late final DevicesViewModel devices;
  late final UpdateRepository updatesRepository;
  late final UpdateViewModel updates;
  late final TrayService tray;
  WorkspaceScope createWorkspace(Person me) => WorkspaceScope(this, me);
  void dispose() {
    auth.dispose();
    session.dispose();
    api.transport.close();
    preferences.dispose();
    sounds.dispose();
    preferencesRepository.dispose();
    devices.dispose();
    devicesRepository.dispose();
    updates.dispose();
    updatesRepository.dispose();
    tray.dispose();
  }
}

class WorkspaceScope {
  WorkspaceScope(AppDependencies d, Person me) {
    _sounds = d.sounds;
    _preferences = d.preferencesRepository;
    calls = RemoteCallsRepository(
      d.api,
      () => LiveKitMediaService(
        d.config,
        devices: d.devicesService,
        audioPreferences: d.preferencesRepository.value,
        initialParticipantVolumes: d.mediaPreferences.volumes(me.id),
        prepareDevices: d.devicesRepository.prepareForCall,
      ),
      me: me.id,
      preferences: d.mediaPreferences,
      onUnauthorized: () =>
          unawaited(d.session.expire().catchError((Object _) {})),
    );
    repository = RemoteWorkspaceRepository(
      d.api,
      EventsClient(d.config, d.cookie),
      onUnauthorized: () =>
          unawaited(d.session.expire().catchError((Object _) {})),
      files: createUserFilesService(),
      normalizeProfileImage: const ProfileImageService().normalize,
      normalizeBannerImage: const ProfileImageService().normalizeBanner,
      onPerson: d.session.mergePerson,
      onServiceEvent: calls.receive,
      onMessageCreated: (message) {
        if (message.authorId != me.id) _sounds.message();
      },
      onRecovered: calls.recover,
    );
    workspace = WorkspaceViewModel(repository);
    repository.addListener(_presenceSoundsChanged);
    _screenSources = ScreenSourcesRepository(DesktopScreenSourcesService());
    call = CallViewModel(calls, sourceRepository: _screenSources);
    _updates = d.updatesRepository;
    calls.addListener(_protectUpdate);
    calls.addListener(_callSoundsChanged);
    _preferences.addListener(_audioPreferencesChanged);
    _protectUpdate();
  }
  late final RemoteWorkspaceRepository repository;
  late final RemoteCallsRepository calls;
  late final WorkspaceViewModel workspace;
  late final CallViewModel call;
  late final ScreenSourcesRepository _screenSources;
  late final UpdateRepository _updates;
  late final NotificationSounds _sounds;
  late final PreferencesRepository _preferences;
  void _presenceSoundsChanged() =>
      _sounds.setDoNotDisturb(repository.preferredStatus == UserPresence.dnd);
  void _audioPreferencesChanged() =>
      unawaited(calls.updateAudioPreferences(_preferences.value));
  void _callSoundsChanged() => _sounds.updateCall(
    incomingId: calls.incoming?.id,
    connected: calls.phase == 'connected',
    deafened: calls.deafened,
  );
  void _protectUpdate() => _updates.protect(
    this,
    calls.phase != 'idle' ||
        calls.active != null ||
        calls.incoming != null ||
        calls.sharing ||
        calls.mediaClosing,
  );
  ProfileViewModel createProfile(Person me) => ProfileViewModel(repository, me);
  PersonProfileViewModel createPersonProfile(Person person) =>
      PersonProfileViewModel(repository, person);
  MessageSearchViewModel createMessageSearch(String id) =>
      MessageSearchViewModel(repository, id);
  CreateGroupViewModel createGroup(Person me) =>
      CreateGroupViewModel(repository, me.id);
  PeopleSearchViewModel createPeopleSearch() =>
      PeopleSearchViewModel(repository);
  Future<void> initialize() async {
    await workspace.initialize();
    await calls.recover();
  }

  void dispose() {
    calls.removeListener(_protectUpdate);
    _preferences.removeListener(_audioPreferencesChanged);
    calls.removeListener(_callSoundsChanged);
    _sounds.reset();
    // Keep the restart lock until local media teardown has finished on logout.
    _updates.protect(this, true);
    unawaited(calls.leave().whenComplete(() => _updates.protect(this, false)));
    repository.removeListener(_presenceSoundsChanged);
    workspace.dispose();
    call.dispose();
    _screenSources.dispose();
    repository.dispose();
    calls.dispose();
  }
}

Future<ServiceConfig> resolveServiceConfig() async {
  const configured = String.fromEnvironment('QUBECORD_API_ORIGIN');
  const allowLocal = bool.fromEnvironment('QUBECORD_ALLOW_LOCAL');
  if (configured.isNotEmpty) {
    return ServiceConfig(configured, allowLocal: kDebugMode || allowLocal);
  }
  if (kIsWeb) {
    return ServiceConfig(
      Uri.base.origin,
      allowLocal: kDebugMode || allowLocal,
      approvedPreview: true,
    );
  }
  final client = http.Client();
  try {
    final request = http.Request(
      'GET',
      Uri.parse('https://qubezone.com/qubecord-client/next/service.json'),
    )..followRedirects = false;
    final text = await (() async {
      final response = await client.send(request);
      if (response.statusCode != 200) {
        throw const FormatException('Service discovery failed');
      }
      final bytes = <int>[];
      await for (final data in response.stream) {
        if (bytes.length + data.length > 2048) {
          throw const FormatException('Service configuration too large');
        }
        bytes.addAll(data);
      }
      return utf8.decode(bytes);
    })().timeout(const Duration(seconds: 10));
    final j = jsonDecode(text) as Map<String, dynamic>;
    if (j['schemaVersion'] != 1) {
      throw const FormatException('Unsupported service configuration');
    }
    return ServiceConfig(
      j['appUrl'] as String,
      allowLocal: false,
      approvedPreview: j['testPreview'] == true,
    );
  } finally {
    client.close();
  }
}
