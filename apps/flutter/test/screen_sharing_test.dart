import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/data/models/screen_source.dart';
import 'package:berilyon_flutter/data/models/conversation.dart';
import 'package:berilyon_flutter/data/repositories/screen_sources_repository.dart';
import 'package:berilyon_flutter/data/repositories/remote_calls_repository.dart';
import 'package:berilyon_flutter/data/services/media/screen_sources_service.dart';
import 'package:berilyon_flutter/data/services/berilyon_api_service.dart';
import 'package:berilyon_flutter/features/calls/view_models/call_view_model.dart';
import 'package:berilyon_flutter/features/calls/views/call_view.dart';
import 'support/fakes.dart';

class _Sources implements ScreenSourcesService {
  @override
  bool get supported => true;
  Future<List<ScreenSource>> Function()? load;
  @override
  Future<List<ScreenSource>> enumerate() async => load == null
      ? const [
          ScreenSource(id: 'monitor:1', name: 'Ekran 1', isScreen: true),
          ScreenSource(id: 'window:42', name: 'Not defteri', isScreen: false),
        ]
      : load!();
}

void main() {
  test('late source results after disposal do not notify', () async {
    final pending = Completer<List<ScreenSource>>();
    final repository = ScreenSourcesRepository(
      _Sources()..load = () => pending.future,
    );
    final loading = repository.refresh();
    repository.dispose();
    pending.complete(const []);
    await loading;
  });
  test('source enumeration errors recover on refresh', () async {
    final service = _Sources()
      ..load = () async => throw StateError('capture failed');
    final repository = ScreenSourcesRepository(service);
    addTearDown(repository.dispose);
    await repository.refresh();
    expect(repository.error, isNotNull);
    expect(repository.sources, isEmpty);
    service.load = null;
    await repository.refresh();
    expect(repository.error, isNull);
    expect(repository.sources.length, 2);
  });
  for (final size in [const Size(1000, 800), const Size(390, 600)]) {
    testWidgets(
      'desktop share requires selection, supports cancellation and stops at $size',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final media = FakeMedia();
        final calls = RemoteCallsRepository(
          BerilyonApiService(FakeTransport(callState: 'active')),
          () => media,
          me: 'me',
          onUnauthorized: () {},
        );
        final sources = ScreenSourcesRepository(_Sources());
        final model = CallViewModel(calls, sourceRepository: sources);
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
        await tester.tap(find.byTooltip('Ekran paylaş'));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<FilledButton>(find.widgetWithText(FilledButton, 'Paylaş'))
              .onPressed,
          isNull,
        );
        await tester.tap(find.text('Vazgeç'));
        await tester.pumpAndSettle();
        expect(media.sharing, isFalse);
        await tester.tap(find.byTooltip('Ekran paylaş'));
        await tester.pumpAndSettle();
        final windowTile = find.byKey(
          const ValueKey('screen-source-window:42'),
        );
        await tester.scrollUntilVisible(windowTile, 120);
        await tester.ensureVisible(windowTile);
        await tester.pumpAndSettle();
        await tester.tap(windowTile);
        await tester.pump();
        await tester.tap(find.widgetWithText(FilledButton, 'Paylaş'));
        await tester.pumpAndSettle();
        expect(media.sharing, isTrue);
        expect(media.sharedSourceId, 'window:42');
        await tester.tap(find.byTooltip('Ekran paylaşımını durdur'));
        await tester.pumpAndSettle();
        expect(media.sharing, isFalse);
        // A picker opened for a previous call cannot publish into another call.
        await calls.leave();
        await model.toggleSharing(
          sourceId: 'monitor:1',
          expectedCallId: 'call1',
        );
        expect(media.sharing, isFalse);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        model.dispose();
        sources.dispose();
        calls.dispose();
      },
    );
  }
}
