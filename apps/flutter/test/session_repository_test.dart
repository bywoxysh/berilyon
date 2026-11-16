import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/core/network/api_problem.dart';
import 'package:berilyon_flutter/core/session/session_cookie.dart';
import 'package:berilyon_flutter/core/session/session_store.dart';
import 'package:berilyon_flutter/data/repositories/remote_session_repository.dart';
import 'package:berilyon_flutter/data/services/berilyon_api_service.dart';

import 'support/fakes.dart';

class LockedStore extends MemorySessionStore {
  bool locked = false;
  @override
  Future<void> clear() async {
    if (locked) throw const SessionStoreFailure();
    await super.clear();
  }
}

class DeferredStore extends MemorySessionStore {
  final started = Completer<void>(), release = Completer<void>();
  final operations = <String>[];
  @override
  Future<void> write(String value) async {
    operations.add('write-start');
    started.complete();
    await release.future;
    await super.write(value);
    operations.add('write-end');
  }

  @override
  Future<void> clear() async {
    operations.add('clear');
    await super.clear();
  }
}

void main() {
  late FakeTransport transport;
  late SessionCookie cookie;
  late RemoteSessionRepository session;
  setUp(() {
    transport = FakeTransport();
    cookie = SessionCookie(
      Uri.parse('https://qubezone.com'),
      MemorySessionStore(),
    );
    session = RemoteSessionRepository(BerilyonApiService(transport), cookie);
  });
  tearDown(() => session.dispose());
  test('late restore 401 cannot clear a newer login', () async {
    final response = Completer<Map<String, dynamic>>();
    transport.onGet = (_) => response.future;
    final restoring = session.restore();
    await settle();
    transport.onPost = (_, _) async => {'person': personJson('newuser')};
    await cookie.capture('berilyon_session=${'c' * 64}; Secure; Max-Age=3600');
    await session.login('newuser', 'test');
    response.completeError(const ApiProblem(401, 'authentication_required'));
    await restoring;
    expect(session.person!.id, 'newuser');
    expect(cookie.header, isNotNull);
  });
  test('late login completion cannot restore an expired session', () async {
    final response = Completer<Map<String, dynamic>>();
    transport.onPost = (_, _) => response.future;
    final login = session.login('me', 'test');
    await session.expire();
    response.complete({'person': personJson()});
    await login;
    expect(session.person, isNull);
    expect(session.restoring, isFalse);
  });
  test(
    'failed server logout remains visible and never pretends server revocation succeeded',
    () async {
      transport.onPost = (_, _) async => {'person': personJson()};
      await session.login('me', 'test');
      transport.onPost = (_, _) async => throw const ApiProblem(0, 'timeout');
      await expectLater(session.logout(), throwsA(isA<ApiProblem>()));
      expect(session.person, isNotNull);
    },
  );
  test(
    'expiration clears visible user state even if OS keyring is locked',
    () async {
      final store = LockedStore();
      final c = SessionCookie(cookie.origin, store);
      final s = RemoteSessionRepository(BerilyonApiService(transport), c);
      addTearDown(s.dispose);
      transport.onPost = (_, _) async => {'person': personJson()};
      await s.login('me', 'test');
      store.locked = true;
      await expectLater(s.expire(), throwsA(isA<SessionStoreFailure>()));
      expect(s.person, isNull);
      expect(c.header, isNull);
      expect(s.restoring, isFalse);
    },
  );
  test(
    'cookie deletion serializes after an in-flight write and prevents resurrection',
    () async {
      final store = DeferredStore();
      final c = SessionCookie(cookie.origin, store);
      final capture = c.capture('berilyon_session=${'d' * 64}; Secure; Max-Age=3600');
      await store.started.future;
      final clear = c.clear();
      store.release.complete();
      await Future.wait([capture, clear]);
      expect(store.operations, ['write-start', 'write-end', 'clear']);
      expect(c.header, isNull);
      expect(await store.read(), isNull);
    },
  );
}
