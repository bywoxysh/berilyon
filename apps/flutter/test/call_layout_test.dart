import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/data/models/conversation.dart';
import 'package:berilyon_flutter/data/models/media_participant.dart';
import 'package:berilyon_flutter/data/repositories/remote_calls_repository.dart';
import 'package:berilyon_flutter/data/services/berilyon_api_service.dart';
import 'package:berilyon_flutter/features/calls/view_models/call_view_model.dart';
import 'package:berilyon_flutter/features/calls/views/call_view.dart';

import 'support/fakes.dart';

void main() {
  for (final size in [const Size(390, 844), const Size(640, 360)]) {
    testWidgets(
      'call controls remain available with 100 participants at $size',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final media = FakeMedia()
          ..people = List.generate(
            100,
            (i) => MediaParticipant(
              id: 'p$i',
              local: i == 0,
              speaking: false,
              microphone: true,
              camera: true,
              videoHandle: Object(),
              screenHandle: i == 1 ? Object() : null,
            ),
          );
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
                  const Expanded(child: SizedBox()),
                  CallView(model: model, people: const {}),
                ],
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.text('100 kişi'), findsOneWidget);
        expect(find.text('Ayrıl'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('100 kişi'));
        await tester.pumpAndSettle();
        expect(find.byType(ListTile), findsWidgets);
        expect(tester.takeException(), isNull);
        await calls.leave();
      },
    );
  }
}
