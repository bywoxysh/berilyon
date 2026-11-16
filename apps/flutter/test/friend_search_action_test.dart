import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/data/models/person.dart';
import 'package:berilyon_flutter/data/models/relationship.dart';
import 'package:berilyon_flutter/features/chat/views/friend_search_action.dart';
import 'support/fakes.dart';

void main() {
  final me = Person.fromJson(personJson());
  final other = Person.fromJson(personJson('other'));
  testWidgets('accepted and outgoing friends cannot be requested again', (
    tester,
  ) async {
    var requests = 0;
    for (final state in ['accepted', 'pending', 'blocked']) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FriendSearchAction(
              relationship: Relationship('r', me, other, state),
              me: me.id,
              onRequest: () async {
                requests++;
              },
              onAccept: () async {},
              onError: (_) => fail('unexpected error'),
            ),
          ),
        ),
      );
      expect(
        find.text(
          state == 'accepted'
              ? 'Arkadaşsınız'
              : state == 'blocked'
              ? 'Engelli'
              : 'İstek gönderildi',
        ),
        findsOneWidget,
      );
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
    }
    expect(requests, 0);
  });
  testWidgets('incoming request accepts once while the operation is pending', (
    tester,
  ) async {
    var accepts = 0;
    final pending = Completer<void>();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FriendSearchAction(
            relationship: Relationship('r', other, me, 'pending'),
            me: me.id,
            onRequest: () async => fail('must accept rather than request'),
            onAccept: () {
              accepts++;
              return pending.future;
            },
            onError: (_) => fail('unexpected error'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Kabul et'));
    await tester.pump();
    expect(find.text('İşleniyor…'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(accepts, 1);
    pending.complete();
    await tester.pump();
  });
  testWidgets('failed request surfaces the error and allows retry', (
    tester,
  ) async {
    Object? error;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FriendSearchAction(
            relationship: null,
            me: me.id,
            onRequest: () async => throw StateError('offline'),
            onAccept: () async {},
            onError: (e) => error = e,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Ekle'));
    await tester.pump();
    expect(error, isA<StateError>());
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );
  });
}
