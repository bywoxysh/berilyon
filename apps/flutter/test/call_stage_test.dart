import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/data/models/conversation.dart';
import 'package:berilyon_flutter/data/models/media_participant.dart';
import 'package:berilyon_flutter/data/models/person.dart';
import 'package:berilyon_flutter/data/repositories/remote_calls_repository.dart';
import 'package:berilyon_flutter/data/services/berilyon_api_service.dart';
import 'package:berilyon_flutter/data/services/window/window_service.dart';
import 'package:berilyon_flutter/features/calls/view_models/call_view_model.dart';
import 'package:berilyon_flutter/features/calls/views/call_stream_viewer.dart';
import 'package:berilyon_flutter/features/calls/views/call_view.dart';

import 'support/fakes.dart';

MediaParticipant _p(String id, {bool local = false, bool speaking = false}) =>
    MediaParticipant(
      id: id,
      local: local,
      speaking: speaking,
      microphone: true,
      camera: false,
    );

class _FakeWindow extends WindowService {
  final calls = <bool>[];
  @override
  Future<void> setFullScreen(bool enabled) async => calls.add(enabled);
}

class _BoostMedia extends FakeMedia {
  @override
  double get maximumParticipantVolume => 2;
}

void main() {
  registerCallTests();
  for (final size in [const Size(1000, 800), const Size(390, 844)]) {
    testWidgets(
      'outgoing call at $size shows waiting and cancel before any stage',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final transport = FakeTransport();
        final media = FakeMedia()
          ..people = [_p('me', local: true), _p('other')];
        final calls = RemoteCallsRepository(
          BerilyonApiService(transport),
          () => media,
          me: 'me',
          onUnauthorized: () {},
        );
        final model = CallViewModel(calls);
        addTearDown(model.dispose);
        addTearDown(calls.dispose);
        await calls.start(Conversation.fromJson(conversationJson()));
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  CallView(
                    model: model,
                    people: const {},
                    openConversationId: 'c1',
                    stage: true,
                  ),
                  const Expanded(child: SizedBox()),
                  CallView(
                    model: model,
                    people: const {},
                    openConversationId: 'c1',
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.text('Aranıyor…'), findsOneWidget);
        expect(find.text('Aramayı iptal et'), findsOneWidget);
        expect(find.text('Sen'), findsNothing);
        expect(find.byTooltip('Mikrofonu aç'), findsNothing);
        expect(find.text('Görüşmedesin'), findsNothing);
        expect(media.connected, isFalse);
        await tester.tap(find.text('Aramayı iptal et'));
        await tester.pumpAndSettle();
        expect(calls.phase, 'idle');
        expect(find.text('Aranıyor…'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'participant list adjusts each friend locally and hides own volume',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final media = _BoostMedia()
        ..people = [_p('me', local: true), _p('alice'), _p('bob')];
      final calls = RemoteCallsRepository(
        BerilyonApiService(FakeTransport(callState: 'active')),
        () => media,
        me: 'me',
        onUnauthorized: () {},
      );
      final model = CallViewModel(calls);
      addTearDown(model.dispose);
      addTearDown(calls.dispose);
      await calls.start(Conversation.fromJson(conversationJson()));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CallView(
              model: model,
              people: const {},
              openConversationId: 'c1',
              stage: true,
            ),
          ),
        ),
      );
      await tester.tap(find.text('3 kişi'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('voice-volume-me')), findsNothing);
      expect(find.byType(Slider), findsNWidgets(2));
      final slider = tester.widget<Slider>(find.byType(Slider).first);
      expect(slider.max, 2);
      slider.onChanged!(.3);
      slider.onChangeEnd!(.3);
      await tester.pump();
      expect(media.volumes['alice'], .3);
      expect(calls.participantVolume('bob'), 1);
      await calls.toggleDeafened();
      expect(calls.participantVolume('alice'), .3);
      await calls.toggleDeafened();
      expect(calls.participantVolume('alice'), .3);
      await model.setParticipantVolume('me', .2);
      expect(media.volumes.containsKey('me'), isFalse);
      await model.setParticipantVolume('alice', .8, expectedCallId: 'old-call');
      expect(media.volumes['alice'], .3);
      expect(tester.takeException(), isNull);
      await model.setParticipantVolume('alice', 2);
      expect(media.volumes['alice'], 2);
      expect(calls.participantVolume('bob'), 1);
      await model.setParticipantVolume('alice', 2.1);
      expect(media.volumes['alice'], 2);
      await calls.leave();
      await tester.pumpAndSettle();
      expect(find.text('Görüşme sona erdi.'), findsOneWidget);
    },
  );
  for (final size in [const Size(1100, 800), const Size(390, 844)]) {
    testWidgets('stage shows tiles and controls at $size, dock hides', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final media = FakeMedia()
        ..people = [_p('me', local: true), _p('other', speaking: true)];
      final calls = RemoteCallsRepository(
        BerilyonApiService(FakeTransport(callState: 'active')),
        () => media,
        me: 'me',
        onUnauthorized: () {},
      );
      final model = CallViewModel(calls);
      addTearDown(model.dispose);
      addTearDown(calls.dispose);
      await calls.start(Conversation.fromJson(conversationJson()));
      final people = {
        'me': Person.fromJson(personJson()),
        'other': Person.fromJson(personJson('other')),
      };
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                CallView(
                  model: model,
                  people: people,
                  openConversationId: 'c1',
                  stage: true,
                ),
                const Expanded(child: SizedBox()),
                CallView(
                  model: model,
                  people: people,
                  openConversationId: 'c1',
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Sen'), findsOneWidget);
      expect(find.byTooltip('Mikrofonu kapat'), findsOneWidget);
      expect(find.byTooltip('Ayrıl'), findsOneWidget);
      // Aynı sohbet açıkken alttaki çubuk görünmez.
      expect(find.text('Ayrıl'), findsNothing);
      expect(tester.takeException(), isNull);
      await calls.leave();
    });
  }

  testWidgets('stage hidden and dock shown when another page is open', (
    tester,
  ) async {
    final media = FakeMedia()..people = [_p('me', local: true)];
    final calls = RemoteCallsRepository(
      BerilyonApiService(FakeTransport(callState: 'active')),
      () => media,
      me: 'me',
      onUnauthorized: () {},
    );
    final model = CallViewModel(calls);
    addTearDown(model.dispose);
    addTearDown(calls.dispose);
    await calls.start(Conversation.fromJson(conversationJson()));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              CallView(
                model: model,
                people: const {},
                openConversationId: 'c2',
                stage: true,
              ),
              const Expanded(child: SizedBox()),
              CallView(
                model: model,
                people: const {},
                openConversationId: 'c2',
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Ayrıl'), findsOneWidget);
    expect(find.byTooltip('Ayrıl'), findsNothing);
    expect(tester.takeException(), isNull);
    await calls.leave();
  });
}

void registerCallTests() {
  testWidgets('headphones button deafens, mutes the mic and restores it', (
    tester,
  ) async {
    final media = FakeMedia()..people = [_p('me', local: true)];
    final calls = RemoteCallsRepository(
      BerilyonApiService(FakeTransport(callState: 'active')),
      () => media,
      me: 'me',
      onUnauthorized: () {},
    );
    final model = CallViewModel(calls);
    addTearDown(model.dispose);
    addTearDown(calls.dispose);
    await calls.start(Conversation.fromJson(conversationJson()));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: CallView(model: model, people: const {}),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(media.microphone, isTrue);
    await tester.tap(find.byTooltip('Kulaklığı kapat'));
    await tester.pumpAndSettle();
    expect(media.deaf, isTrue);
    expect(media.microphone, isFalse);
    expect(find.byTooltip('Kulaklığı aç'), findsOneWidget);
    await tester.tap(find.byTooltip('Kulaklığı aç'));
    await tester.pumpAndSettle();
    expect(media.deaf, isFalse);
    expect(media.microphone, isTrue);
    // Kulaklık kapalıyken mikrofonu açmak kulaklığı da açar.
    await tester.tap(find.byTooltip('Kulaklığı kapat'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Mikrofonu aç'));
    await tester.pumpAndSettle();
    expect(media.deaf, isFalse);
    expect(media.microphone, isTrue);
    await calls.leave();
  });

  testWidgets('stream viewer takes the window full screen and gives it back', (
    tester,
  ) async {
    final media = FakeMedia()
      ..people = [
        MediaParticipant(
          id: 'me',
          local: true,
          speaking: false,
          microphone: true,
          camera: false,
        ),
      ];
    final calls = RemoteCallsRepository(
      BerilyonApiService(FakeTransport(callState: 'active')),
      () => media,
      me: 'me',
      onUnauthorized: () {},
    );
    final model = CallViewModel(calls);
    addTearDown(model.dispose);
    addTearDown(calls.dispose);
    final window = _FakeWindow();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              useSafeArea: false,
              builder: (_) => CallStreamViewer(
                model: model,
                participantId: 'me',
                title: 'Sen',
                window: window,
              ),
            ),
            child: const Text('aç'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('aç'));
    await tester.pumpAndSettle();
    expect(window.calls, [true]);
    expect(find.text('Yayın sona erdi.'), findsOneWidget);
    Offset slide() =>
        tester.widget<AnimatedSlide>(find.byType(AnimatedSlide)).offset;
    expect(slide(), Offset.zero);
    // Fare durunca alt çubuk aşağı kayarak kapanır, fare gelince geri açılır.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(slide(), const Offset(0, 1));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(10, 10));
    await mouse.moveTo(const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(slide(), Offset.zero);
    await mouse.removePointer();
    await tester.tap(find.byTooltip('Tam ekrandan çık (Esc)'));
    await tester.pumpAndSettle();
    expect(window.calls, [true, false]);
    expect(find.byType(CallStreamViewer), findsNothing);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('call dock exposes onGoToChat and routes properly', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1100, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final media = _BoostMedia()..people = [_p('me', local: true)];
    final calls = RemoteCallsRepository(
      BerilyonApiService(FakeTransport(callState: 'active')),
      () => media,
      me: 'me',
      onUnauthorized: () {},
    );
    final model = CallViewModel(calls);
    addTearDown(model.dispose);
    addTearDown(calls.dispose);
    await calls.start(Conversation.fromJson(conversationJson()));
    String? navigatedId;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CallView(
            model: model,
            people: const {},
            openConversationId: null,
            onGoToChat: (id) => navigatedId = id,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final chatBtn = find.text('Sohbete Git');
    expect(chatBtn, findsOneWidget);
    await tester.tap(chatBtn);
    await tester.pumpAndSettle();
    expect(navigatedId, 'c1');
    await calls.leave();
    await tester.pumpAndSettle();
  });
}
