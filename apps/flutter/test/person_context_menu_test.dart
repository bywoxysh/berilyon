import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:berilyon_flutter/data/models/person.dart';
import 'package:berilyon_flutter/ui/core/avatar.dart';
import 'package:berilyon_flutter/ui/core/person_context_menu.dart';
import 'package:berilyon_flutter/ui/core/theme/app_theme.dart';

const friend = Person(
  id: 'friend-id',
  handle: 'friend',
  username: 'friend',
  discriminator: '0001',
  tag: 'friend#0001',
  name: 'Arkadaşım',
);

Widget app({
  required Widget child,
  bool canCall = true,
  bool volume = false,
  bool developerMode = false,
  String me = 'me',
  required Future<void> Function(Person, PersonMenuAction) action,
}) => MaterialApp(
  theme: appTheme(Brightness.dark),
  home: Scaffold(
    body: PersonMenuScope(
      me: me,
      canCall: canCall,
      developerMode: developerMode,
      hasVolume: (id) => volume && id == friend.id,
      onAction: action,
      child: child,
    ),
  ),
);

void main() {
  testWidgets('ID copy is available only with developer mode, including self', (
    tester,
  ) async {
    for (final own in [false, true]) {
      for (final enabled in [false, true, false]) {
        await tester.pumpWidget(
          app(
            me: own ? friend.id : 'me',
            developerMode: enabled,
            action: (_, _) async {},
            child: const Center(child: Avatar(person: friend)),
          ),
        );
        await tester.tap(find.byType(Avatar), buttons: kSecondaryMouseButton);
        await tester.pumpAndSettle();
        expect(find.text('Profil'), findsOneWidget);
        expect(
          find.text('Kullanıcı ID’sini Kopyala'),
          enabled ? findsOneWidget : findsNothing,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
      }
    }
  });
  testWidgets(
    'right click on empty space dismisses the menu and removes its listener',
    (tester) async {
      var actions = 0;
      await tester.pumpWidget(
        app(
          action: (_, _) async {
            actions++;
          },
          child: const Align(
            alignment: Alignment.topLeft,
            child: PersonContextTarget(
              person: friend,
              child: SizedBox(width: 150, height: 50, child: Text('Hedef')),
            ),
          ),
        ),
      );
      final listeners =
          GestureBinding.instance.pointerRouter.debugGlobalRouteCount;
      await tester.tap(find.text('Hedef'), buttons: kSecondaryMouseButton);
      await tester.pumpAndSettle();
      await tester.tapAt(
        const Offset(700, 500),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      expect(find.text('Profil'), findsNothing);
      expect(actions, 0);
      expect(
        GestureBinding.instance.pointerRouter.debugGlobalRouteCount,
        listeners,
      );
    },
  );
  testWidgets('right click switches the open menu to another person', (
    tester,
  ) async {
    const other = Person(
      id: 'other',
      handle: 'other',
      name: 'İkinci kişi',
      username: 'other',
      discriminator: '0001',
      tag: 'other#0001',
    );
    final selected = <String>[];
    await tester.pumpWidget(
      app(
        action: (person, _) async {
          selected.add(person.id);
        },
        child: Column(
          children: [
            const PersonContextTarget(
              person: friend,
              child: SizedBox(
                width: 150,
                height: 50,
                child: Text('Birinci hedef'),
              ),
            ),
            const Spacer(),
            const PersonContextTarget(
              person: other,
              child: SizedBox(
                width: 150,
                height: 50,
                child: Text('İkinci hedef'),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.tap(
      find.text('Birinci hedef'),
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    expect(find.text(friend.name), findsOneWidget);
    await tester.tapAt(
      tester.getCenter(find.text('İkinci hedef')),
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    expect(find.text(friend.name), findsNothing);
    expect(find.text(other.name), findsOneWidget);
    expect(find.text('Profil'), findsOneWidget);
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    expect(selected, ['other']);
    expect(tester.takeException(), isNull);
  });
  for (final action in PersonMenuAction.values) {
    testWidgets('right click dispatches $action for the correct friend', (
      tester,
    ) async {
      final chosen = <(String, PersonMenuAction)>[];
      var normalClicks = 0;
      await tester.pumpWidget(
        app(
          volume: true,
          developerMode: true,
          action: (p, a) async {
            chosen.add((p.id, a));
          },
          child: Center(
            child: PersonContextTarget(
              person: friend,
              child: TextButton(
                onPressed: () => normalClicks++,
                child: const Text('Hedef'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Hedef'), buttons: kSecondaryMouseButton);
      await tester.pumpAndSettle();
      final item = find.byWidgetPredicate(
        (widget) =>
            widget is PopupMenuItem<PersonMenuAction> && widget.value == action,
      );
      expect(item, findsOneWidget);
      await tester.tap(item);
      await tester.pumpAndSettle();
      expect(chosen, [(friend.id, action)]);
      expect(normalClicks, 0);
    });
  }

  testWidgets(
    'normal click stays normal and a touch long press opens the menu',
    (tester) async {
      var normalClicks = 0;
      final chosen = <PersonMenuAction>[];
      await tester.pumpWidget(
        app(
          action: (_, a) async {
            chosen.add(a);
          },
          child: Center(
            child: PersonContextTarget(
              person: friend,
              child: TextButton(
                onPressed: () => normalClicks++,
                child: const Text('Hedef'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Hedef'));
      await tester.pump();
      expect(normalClicks, 1);
      expect(find.text('Mesaj Gönder'), findsNothing);
      await tester.longPress(find.text('Hedef'));
      await tester.pumpAndSettle();
      expect(find.text('Mesaj Gönder'), findsOneWidget);
      expect(find.text('Ses Seviyesi'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(chosen, isEmpty);
      expect(normalClicks, 1);
    },
  );

  testWidgets(
    'self has only profile and copy; another call disables call start',
    (tester) async {
      for (final own in [true, false]) {
        await tester.pumpWidget(
          app(
            me: own ? friend.id : 'me',
            developerMode: true,
            canCall: false,
            action: (_, _) async {},
            child: const Center(child: Avatar(person: friend)),
          ),
        );
        await tester.tap(find.byType(Avatar), buttons: kSecondaryMouseButton);
        await tester.pumpAndSettle();
        expect(find.text('Profil'), findsOneWidget);
        expect(find.text('Kullanıcı ID’sini Kopyala'), findsOneWidget);
        if (own) {
          expect(find.text('Mesaj Gönder'), findsNothing);
          expect(find.text('Arama Başlat'), findsNothing);
        } else {
          final call = tester.widget<PopupMenuItem<PersonMenuAction>>(
            find.byWidgetPredicate(
              (w) =>
                  w is PopupMenuItem<PersonMenuAction> &&
                  w.value == PersonMenuAction.call,
            ),
          );
          expect(call.enabled, isFalse);
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets(
    'nested avatar and row open one menu within small viewport edges',
    (tester) async {
      tester.view.physicalSize = const Size(320, 400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        app(
          volume: true,
          action: (_, _) async {},
          child: const Align(
            alignment: Alignment.bottomRight,
            child: PersonContextTarget(
              person: friend,
              child: Avatar(person: friend),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(Avatar), buttons: kSecondaryMouseButton);
      await tester.pumpAndSettle();
      expect(find.text('Profil'), findsOneWidget);
      final bounds = tester.getRect(find.text('Profil'));
      expect(bounds.left, greaterThanOrEqualTo(0));
      expect(bounds.right, lessThanOrEqualTo(320));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('removing the target while the menu is open cancels the action', (
    tester,
  ) async {
    var visible = true, called = false;
    late StateSetter update;
    await tester.pumpWidget(
      app(
        action: (_, _) async {
          called = true;
        },
        child: StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return visible
                ? const Center(child: Avatar(person: friend))
                : const SizedBox();
          },
        ),
      ),
    );
    await tester.tap(find.byType(Avatar), buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();
    update(() => visible = false);
    await tester.pump();
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    expect(called, isFalse);
  });
}
