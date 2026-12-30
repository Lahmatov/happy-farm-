import 'dart:async';
import 'dart:convert';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:happy_farm/src/about.dart';
import 'package:happy_farm/src/api.dart';
import 'package:happy_farm/src/events_screen.dart';
import 'package:happy_farm/src/farm_game.dart';
import 'package:happy_farm/src/farm_scenery.dart';
import 'package:happy_farm/src/farm_screen.dart';
import 'package:happy_farm/src/farm_tiles.dart';
import 'package:happy_farm/src/friend_farm_screen.dart';
import 'package:happy_farm/src/friends_screen.dart';
import 'package:happy_farm/src/gift.dart';
import 'package:happy_farm/src/iso.dart';
import 'package:happy_farm/src/login_screen.dart';
import 'package:happy_farm/src/messages.dart';
import 'package:happy_farm/src/models.dart';
import 'package:happy_farm/src/widgets.dart';
import 'helpers.dart';

typedef Json = Map<String, dynamic>;

Json plot(int i, {String? crop, int? readyAt, int? waterings, bool? mine, bool? stolen}) => {
      'index': i, 'unlocked': i < 6, 'cropId': crop, 'plantedAt': crop == null ? null : 100, 'readyAt': readyAt,
      'ready': false, 'stolenShare': 0, 'waterings': ?waterings, 'wateredByMe': ?mine, 'stolenByMe': ?stolen,
    };

/// A farm as an old server sends it; [more] adds the fields of the neighbours update.
Json farm({List<Json> plots = const [], Json more = const {}}) => {
      'id': 1, 'name': 'Anna', 'coins': 2000, 'xp': 500, 'level': 4, 'plotUnlockPrice': 500, 'serverTime': 1000,
      'plots': [for (var i = 0; i < 24; i++) plots.where((p) => p['index'] == i).firstOrNull ?? plot(i)],
      ...more,
    };

const kennel = {'dog': false, 'dogPrice': 1000, 'dogUnlockLevel': 3, 'unreadEvents': 0};
const gift = {'day': 2, 'coins': 75, 'available': true, 'nextAt': 900};
const noGift = {'day': 3, 'coins': 100, 'available': false, 'nextAt': 9999999999};
const catalog = [
  {'id': 'radish', 'name': 'Редис', 'seedPrice': 5, 'growSeconds': 60, 'yieldCount': 10, 'sellPrice': 1, 'xp': 2, 'unlockLevel': 1},
  {'id': 'wheat', 'name': 'Пшеница', 'seedPrice': 20, 'growSeconds': 300, 'yieldCount': 24, 'sellPrice': 2, 'xp': 8, 'unlockLevel': 1},
  {'id': 'carrot', 'name': 'Морковь', 'seedPrice': 40, 'growSeconds': 900, 'yieldCount': 27, 'sellPrice': 5, 'xp': 20, 'unlockLevel': 2},
  {'id': 'strawberry', 'name': 'Клубника', 'seedPrice': 90, 'growSeconds': 3600, 'yieldCount': 51, 'sellPrice': 10, 'xp': 65, 'unlockLevel': 3},
  {'id': 'tomato', 'name': 'Помидор', 'seedPrice': 60, 'growSeconds': 1800, 'yieldCount': 57, 'sellPrice': 5, 'xp': 36, 'unlockLevel': 4},
  {'id': 'corn', 'name': 'Кукуруза', 'seedPrice': 200, 'growSeconds': 7200, 'yieldCount': 58, 'sellPrice': 20, 'xp': 100, 'unlockLevel': 5},
  {'id': 'sunflower', 'name': 'Подсолнух', 'seedPrice': 350, 'growSeconds': 14400, 'yieldCount': 80, 'sellPrice': 30, 'xp': 180, 'unlockLevel': 6},
  {'id': 'pumpkin', 'name': 'Тыква', 'seedPrice': 700, 'growSeconds': 28800, 'yieldCount': 99, 'sellPrice': 50, 'xp': 300, 'unlockLevel': 7},
  {'id': 'watermelon', 'name': 'Арбуз', 'seedPrice': 1800, 'growSeconds': 86400, 'yieldCount': 100, 'sellPrice': 150, 'xp': 600, 'unlockLevel': 9},
];
const phrases = [
  {'id': 'thanks', 'text': 'Спасибо!'},
  {'id': 'hello', 'text': 'Привет, сосед!'},
];

Json event(int id, String kind, {int who = 2, String? crop, int? coins, String? phrase, int at = 700, bool unread = false}) => {
      'id': id, 'kind': kind, 'actorId': who, 'actorName': who == 2 ? 'Борис' : 'Клава', 'cropId': crop, 'amount': null,
      'coins': coins, 'phraseId': phrase, 'at': at, 'unread': unread,
    };

class Refusal {
  final int status;
  final String error;
  const Refusal(this.status, this.error);
}

/// Answers each path with what [replies] holds: a JSON value, a [Refusal] or a function returning either.
class FakeServer {
  final Map<String, Object?> replies;
  final sent = <(String, Object?)>[];
  FakeServer(Map<String, Object?> replies)
      : replies = {'/catalog': catalog, '/animal-catalog': <Object>[], '/phrases': phrases, '/events/read': {'unreadEvents': 0}, ...replies};

  int count(String path) => sent.where((s) => s.$1 == path).length;
  List<Object?> bodies(String path) => [for (final s in sent) if (s.$1 == path) s.$2];

  late final api = ApiClient(baseUrl: 'http://x', client: MockClient((req) async {
    final path = req.url.path;
    sent.add((path, req.body.isEmpty ? null : jsonDecode(req.body)));
    var reply = replies[path];
    if (reply is Function) reply = await (reply as FutureOr<Object?> Function())();
    if (reply == null) throw http.ClientException('no reply for $path');
    if (reply is Refusal) return http.Response(jsonEncode({'error': reply.error}), reply.status);
    return http.Response.bytes(utf8.encode(jsonEncode(reply)), 200);
  }));
}

Future<void> frames(WidgetTester tester, [int n = 6]) async {
  for (var i = 0; i < n; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

const boris = Friend(id: 2, name: 'Борис', level: 5);

void main() {
  Future<void> open(WidgetTester tester, Widget home, {Size size = const Size(393, 852), double text = 1}) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(MaterialApp(theme: farmTheme(), home: home));
    await frames(tester);
  }

  Future<void> openFarm(WidgetTester tester, FakeServer server, Json json, {Size size = const Size(393, 852), double text = 1}) =>
      open(tester, FarmScreen(api: server.api, initial: Farm.fromJson(json)), size: size, text: text);

  Widget journal(FakeServer server) => EventsScreen(api: server.api, crops: [for (final c in catalog) Crop.fromJson(c)], serverNow: () => 1000);

  Future<void> close(WidgetTester tester) => tester.pumpWidget(const SizedBox());

  group('models', () {
    test('an older server without the new fields is understood', () {
      final f = Farm.fromJson(farm());
      expect((f.dog, f.dogPrice, f.unreadEvents, f.friendRequests, f.daily), (false, null, 0, 0, null));
      expect(f.plots.first.stolenByMe, isFalse);
      expect(f.plots.first.wateredByMe, isNull);
      expect(f.plots.first.canWater, isFalse);
    });

    test('only neighbouring events that are exactly alike are grouped', () {
      final groups = groupEvents([
        for (final e in [
          event(9, 'steal', crop: 'carrot'),
          event(8, 'steal', crop: 'carrot'),
          event(7, 'steal', crop: 'corn'),
          event(6, 'steal', crop: 'corn', who: 3),
          event(5, 'water', crop: 'corn', who: 3),
          event(4, 'steal', crop: 'carrot'),
        ])
          FarmEvent.fromJson(e),
      ]);
      expect([for (final g in groups) [for (final e in g) e.id]], [[9, 8], [7], [6], [5], [4]]);
    });

    test('a gift becomes ready by the server clock', () {
      final d = Daily.fromJson(const {'day': 1, 'coins': 50, 'available': false, 'nextAt': 2000});
      expect([d.isReady(1999), d.isReady(2000)], [false, true]);
    });

    test('large sums are short and never rounded up', () {
      expect(
        [for (final c in [0, 999999, 1000000, 1299999, 25000000, 999999999, 2500000000]) formatCoins(c)],
        ['0', '999999', '1 млн', '1,2 млн', '25 млн', '999 млн', '2,5 млрд'],
      );
    });

    test('every refusal of the server is told in Russian', () {
      for (final e in ['too many requests', 'asked recently', 'too many requests pending']) {
        expect(localize(e), isNot(e));
      }
    });

    test('time that has passed', () {
      expect([for (final s in [-5, 59, 300, 7200, 200000]) formatAgo(s)], ['только что', 'только что', '5 мин назад', '2 ч назад', '2 дн. назад']);
    });
  });

  group('journal', () {
    final events = [
      event(12, 'caught', crop: 'corn', coins: 13, at: 990, unread: true),
      event(11, 'steal', crop: 'carrot', coins: 15, unread: true),
      event(10, 'steal', crop: 'carrot', coins: 10),
      event(9, 'phrase', who: 3, phrase: 'hello'),
      event(8, 'brand new kind'),
      event(7, 'water', who: 3, crop: 'watermelon'),
      event(6, 'friend', who: 3),
    ];

    testWidgets('says who did what and when, and marks up to the newest event as read', (tester) async {
      final server = FakeServer({'/events': events});
      await open(tester, journal(server), size: const Size(393, 1400));
      for (final text in ['Собака поймала вора', '+13', 'только что', 'Кража: морковь ×2', '−25', '5 мин назад', '«Привет, сосед!»', 'Полив: арбуз', 'Теперь вы соседи']) {
        expect(find.text(text), text == '5 мин назад' ? findsWidgets : findsOneWidget, reason: text);
      }
      expect(find.text('Ответить'), findsNWidgets(5));
      expect(server.bodies('/events/read'), [{'upTo': 12}]);
    });

    testWidgets('nothing new: nothing is marked; a failed mark is no error', (tester) async {
      final server = FakeServer({'/events': [event(3, 'friend')]});
      await open(tester, journal(server));
      expect(server.count('/events/read'), 0);
      server.replies.addAll({'/events': [event(4, 'friend', unread: true)], '/events/read': null});
      await open(tester, KeyedSubtree(key: UniqueKey(), child: journal(server)));
      expect(server.count('/events/read'), 1);
      expect(find.text('Теперь вы соседи'), findsOneWidget);
      expect(find.text('Нет связи с сервером'), findsNothing);
    });

    testWidgets('a failed load can be repeated; an empty journal says so', (tester) async {
      final server = FakeServer({});
      await open(tester, journal(server));
      server.replies['/events'] = <Object>[];
      await tester.tap(find.text('Повторить'));
      await frames(tester);
      expect(find.textContaining('Пока тихо'), findsOneWidget);
    });

    testWidgets('a tap visits the neighbour', (tester) async {
      final server = FakeServer({'/events': events, '/friends/3/farm': farm(), '/farm': farm()});
      await open(tester, journal(server));
      await tester.tap(find.text('«Привет, сосед!»'));
      await frames(tester);
      expect(find.text('Ферма: Клава'), findsOneWidget);
      expect(server.count('/friends/3/farm'), 1);
      await close(tester);
    });

    testWidgets('a reply sends one phrase; a refusal is told', (tester) async {
      final server = FakeServer({'/events': events, '/friends/2/phrase': {'ok': true}});
      await open(tester, journal(server));
      await tester.tap(find.text('Ответить').first);
      await tester.tap(find.text('Ответить').first, warnIfMissed: false); // a double tap opens one sheet
      await frames(tester);
      await tester.tap(find.text('Спасибо!'));
      await frames(tester);
      expect(server.bodies('/friends/2/phrase'), [{'phraseId': 'thanks'}]);
      expect(find.text('Передали: «Спасибо!»'), findsOneWidget);
      expect(find.text('Что сказать?'), findsNothing);

      server.replies['/friends/2/phrase'] = const Refusal(403, 'not friends');
      await tester.tap(find.text('Ответить').first);
      await frames(tester);
      await tester.tap(find.text('Спасибо!'));
      await frames(tester);
      expect(find.text('Вы больше не соседи'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
    });
  });

  group('gift of the day', () {
    testWidgets('opens by itself once, can be put off, and is claimed once from its icon', (tester) async {
      final server = FakeServer({'/daily/claim': {'coins': 75, 'day': 2, 'farm': farm(more: {'coins': 2075, 'daily': noGift})}});
      await openFarm(tester, server, farm(more: {'daily': gift}));
      expect(find.byType(GiftButton), findsOneWidget);
      await frames(tester, 12);
      expect(find.text('Сегодня'), findsOneWidget);
      await tester.tap(find.text('Позже'));
      await frames(tester, 30);
      expect(find.text('Забрать'), findsNothing); // it does not come back by itself
      expect(server.count('/daily/claim'), 0);

      await tester.tap(find.byType(GiftButton));
      await frames(tester);
      await tester.tap(find.text('Забрать'));
      await tester.tap(find.text('Забрать'), warnIfMissed: false);
      await frames(tester);
      expect(server.count('/daily/claim'), 1);
      expect(find.text('Подарок дня: +75 монет'), findsOneWidget);
      expect(find.byType(GiftButton), findsNothing);
      await close(tester);
    });

    testWidgets('no gift, or a server without gifts: no window and no icon', (tester) async {
      for (final more in [<String, dynamic>{}, {'daily': noGift}]) {
        await openFarm(tester, FakeServer({}), farm(more: more));
        await frames(tester, 12);
        expect(find.byType(GiftButton), findsNothing);
        expect(find.text('Забрать'), findsNothing);
        await close(tester);
      }
    });

    testWidgets('already claimed on another device: the farm is read again', (tester) async {
      final server = FakeServer({'/daily/claim': const Refusal(409, 'gift not ready'), '/farm': farm(more: {'daily': noGift})});
      await openFarm(tester, server, farm(more: {'daily': gift}));
      await frames(tester, 12);
      await tester.tap(find.text('Забрать'));
      await frames(tester);
      expect(find.text('Подарок ещё не готов'), findsOneWidget);
      expect(find.byType(GiftButton), findsNothing);
      await close(tester);
    });
  });

  group('a gift that was claimed without an answer', () {
    testWidgets('the next one still opens by itself', (tester) async {
      for (final reply in [null, const Refusal(409, 'gift not ready')]) {
        final server = FakeServer({'/daily/claim': reply, '/farm': farm(more: {'daily': noGift})});
        await openFarm(tester, server, farm(more: {'daily': gift}));
        await frames(tester, 12);
        await tester.tap(find.text('Забрать'));
        await frames(tester);
        expect(find.byType(GiftButton), findsNothing);
        server.replies['/farm'] = farm(more: {'daily': gift});
        for (var i = 0; i < 65; i++) {
          await tester.pump(const Duration(seconds: 1));
        }
        expect(find.text('Забрать'), findsOneWidget, reason: '$reply');
        await close(tester);
      }
    });

    testWidgets('while there is no connection the window does not come back again and again', (tester) async {
      final server = FakeServer({});
      await openFarm(tester, server, farm(more: {'daily': gift}));
      await frames(tester, 12);
      await tester.tap(find.text('Забрать'));
      await frames(tester, 30);
      expect(find.text('Забрать'), findsNothing);
      expect(find.byType(GiftButton), findsOneWidget);
      await close(tester);
    });
  });

  group('dog', () {
    testWidgets('is bought once from the kennel, then barks when tapped', (tester) async {
      final server = FakeServer({'/dog/buy': farm(more: {...kennel, 'dog': true, 'coins': 1000})});
      await openFarm(tester, server, farm(more: kennel));
      await tester.tapAt(kennelTap(tester));
      await frames(tester);
      expect(find.text('Цена: 1000 монет.'), findsOneWidget);
      await tester.tap(find.text('Купить'));
      await tester.tap(find.text('Купить'), warnIfMissed: false);
      await frames(tester);
      expect(server.count('/dog/buy'), 1);
      expect(gameOf(tester).tiles.whereType<DogComponent>().single.owned, isTrue);
      await frames(tester, 25);
      await tester.tapAt(kennelTap(tester));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
      expect(gameOf(tester).world.children.whereType<BarkBurst>(), hasLength(1));
      expect(find.text('Завести собаку?'), findsNothing);
      await close(tester);
    });

    testWidgets('cannot be bought below its level or without the money', (tester) async {
      for (final (more, text) in [
        ({'level': 2}, 'Откроется на уровне 3.'),
        ({'coins': 300}, 'Цена: 1000 монет. Не хватает 700.'),
      ]) {
        final server = FakeServer({});
        await openFarm(tester, server, farm(more: {...kennel, ...more}));
        await tester.tapAt(kennelTap(tester));
        await frames(tester);
        expect(find.text(text), findsOneWidget);
        await tester.tap(find.text('Купить'));
        await frames(tester);
        expect(server.count('/dog/buy'), 0);
        await close(tester);
      }
    });

    testWidgets('the kennel is absent on an old server, and at a neighbour without a dog', (tester) async {
      for (final (own, more, shown) in [(true, <String, dynamic>{}, 0), (true, kennel, 1), (false, {'dog': false}, 0), (false, {'dog': true}, 1)]) {
        final game = FarmGame(onPlotTap: (_) {}, onAnimalTap: own ? (_) {} : null)..setFarm(Farm.fromJson(farm(more: more)), 1000);
        expect(game.tiles.whereType<DogComponent>(), hasLength(shown), reason: '$own $more');
      }
    });

    testWidgets('the dog and its kennel take no taps from pens and beds', (tester) async {
      tester.view
        ..physicalSize = const Size(393, 852)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (final owned in [true, false]) {
        final taps = <String>[];
        final game = FarmGame(onPlotTap: (i) => taps.add('plot $i'), onAnimalTap: (i) => taps.add('pen $i'), onDogTap: () => taps.add('dog'));
        await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: GameWidget(key: UniqueKey(), game: game)));
        await tester.pump(const Duration(milliseconds: 50));
        game.setFarm(
          Farm.fromJson(farm(
            plots: [for (var i = 0; i < 24; i++) {...plot(i), 'unlocked': true}],
            more: {
              ...kennel,
              'dog': owned,
              'animals': [for (var s = 0; s < 4; s++) {'slot': s, 'kind': 'cow', 'lastCollectedAt': 900, 'readyAt': 5000}],
            },
          )),
          1000,
        );
        await tester.pump(const Duration(milliseconds: 50));
        Future<void> check(Offset scene, String expected) async {
          taps.clear();
          await tester.tapAt(game.toScreen(scene));
          await tester.pump(const Duration(milliseconds: 50));
          expect(taps, [expected], reason: '$scene, owned: $owned');
        }

        const corners = [Offset.zero, Offset(-48, 0), Offset(48, 0), Offset(0, 27), Offset(-27, 13), Offset(27, 13)];
        for (var s = 0; s < 4; s++) {
          for (final c in [...corners, const Offset(-30, -50), const Offset(30, -50)]) {
            await check(penScene(s) + c, 'pen $s');
          }
        }
        for (final i in [5, 8, 11, 12, 13, 14, 15]) {
          for (final c in [...corners, const Offset(0, -27)]) {
            await check(plotScene(i) + c, 'plot $i');
          }
        }
        await check(kennelScene, 'dog');
        if (owned) await check(dogScene + const Offset(0, -20), 'dog');
        await close(tester);
      }
    });
  });

  group('at a neighbour', () {
    Json theirs(List<Json> plots, {bool dog = false}) => farm(plots: plots, more: {'id': 2, 'name': 'Борис', 'coins': 0, 'dog': dog});
    final growing = plot(1, crop: 'radish', readyAt: 5000, waterings: 0, mine: false);

    Future<void> visit(WidgetTester tester, FakeServer server) => open(tester, FriendFarmScreen(api: server.api, friend: boris));
    Iterable<T> onScene<T>(WidgetTester tester) => gameOf(tester).world.children.whereType<T>();

    testWidgets('a growing bed is watered once, and the water is seen before the answer', (tester) async {
      final reply = Completer<Object?>();
      final server = FakeServer({
        '/farm': farm(),
        '/friends/2/farm': theirs([growing]),
        '/friends/2/water': () => reply.future,
      });
      await visit(tester, server);
      await tester.tapAt(plotTap(tester, 1));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(plotTap(tester, 1));
      await tester.pump(const Duration(milliseconds: 50));
      expect(onScene<WaterBurst>(tester), hasLength(1));
      expect(server.bodies('/friends/2/water'), [{'plot': 1}]);
      reply.complete({'xp': 2, 'farm': theirs([plot(1, crop: 'radish', readyAt: 4600, waterings: 1, mine: true)])});
      await frames(tester);
      expect(find.text('Полито! +2 опыта'), findsOneWidget);

      await tester.tapAt(plotTap(tester, 1));
      await frames(tester);
      expect(find.text('Вы уже полили эту грядку'), findsOneWidget);
      expect(server.count('/friends/2/water'), 1);
      await close(tester);
    });

    testWidgets('three waterings are enough; without XP the toast says why', (tester) async {
      final server = FakeServer({
        '/farm': farm(),
        '/friends/2/farm': theirs([growing, plot(0, crop: 'radish', readyAt: 5000, waterings: 3, mine: false)]),
        '/friends/2/water': {'xp': 0, 'farm': theirs([])},
      });
      await visit(tester, server);
      await tester.tapAt(plotTap(tester, 0));
      await frames(tester);
      expect(find.text('Этой грядке воды уже хватит'), findsOneWidget);
      expect(server.count('/friends/2/water'), 0);
      await tester.tapAt(plotTap(tester, 1));
      await frames(tester);
      expect(find.text('Полито! Опыт за полив на сегодня собран'), findsOneWidget);
      await close(tester);
    });

    testWidgets('a server without watering is not asked to water', (tester) async {
      final server = FakeServer({'/friends/2/farm': theirs([plot(1, crop: 'radish', readyAt: 5000)])});
      await visit(tester, server);
      await tester.tapAt(plotTap(tester, 1));
      await frames(tester);
      expect(find.text('Здесь ещё не созрело'), findsOneWidget);
      expect(server.count('/friends/2/water'), 0);
      await close(tester);
    });

    testWidgets('a caught thief hears the dog and pays', (tester) async {
      for (final (fine, text) in [(13, 'Попались! Штраф 13 монет'), (0, 'Попались! Урожай не ваш')]) {
        final server = FakeServer({
          '/farm': farm(),
          '/friends/2/farm': theirs([plot(0, crop: 'radish', readyAt: 500)], dog: true),
          '/friends/2/steal': {'amount': 0, 'earned': 0, 'xp': 0, 'caught': true, 'fine': fine, 'farm': farm()},
        });
        await visit(tester, server);
        await tester.tapAt(plotTap(tester, 0));
        await frames(tester, 3);
        expect(find.text(text), findsOneWidget);
        expect(onScene<BarkBurst>(tester), hasLength(1));
        await close(tester);
      }
    });

    testWidgets('a crop above our level neither invites theft nor is asked for', (tester) async {
      final server = FakeServer({
        '/farm': farm(), // level 4
        '/friends/2/farm': theirs([plot(0, crop: 'watermelon', readyAt: 500), plot(3, crop: 'tomato', readyAt: 500)]),
      });
      await visit(tester, server);
      expect([for (final p in gameOf(tester).tiles.whereType<PlotComponent>()) if (p.hasBubble || p.isRipe) p.plot.index], [3]);
      await tester.tapAt(plotTap(tester, 0));
      await frames(tester);
      expect(find.text('Арбуз: откроется на уровне 9'), findsOneWidget);
      expect(server.count('/friends/2/steal'), 0);
      await close(tester);
    });

    testWidgets('a ripe bed says when it is closed to us or already robbed', (tester) async {
      final server = FakeServer({
        '/farm': farm(), // level 4
        '/friends/2/farm': theirs([
          plot(0, crop: 'watermelon', readyAt: 500),
          plot(1, crop: 'radish', readyAt: 500, stolen: true),
          plot(2, crop: 'watermelon', readyAt: 500, stolen: true),
          plot(3, crop: 'radish', readyAt: 500, stolen: false),
          plot(4, crop: 'radish', readyAt: 5000, waterings: 0, mine: false),
          plot(5, crop: 'radish', readyAt: 5000, waterings: 1, mine: true),
        ]),
      });
      await visit(tester, server);
      final beds = gameOf(tester).tiles.whereType<PlotComponent>().toList();
      expect([for (final b in beds.take(7)) b.mark], [PlotMark.closed, PlotMark.robbed, PlotMark.robbed, null, PlotMark.water, PlotMark.watered, null]);
      expect([for (final b in beds) if (b.isRipe || b.hasBubble) b.plot.index], [3]);
      await tester.tapAt(plotTap(tester, 1));
      await frames(tester);
      expect(find.text('Здесь вы уже пробовали. Ждите новый урожай'), findsOneWidget);
      expect(server.count('/friends/2/steal'), 0);
      await close(tester);
    });

    testWidgets('our own beds carry no such marks', (tester) async {
      final game = FarmGame(onPlotTap: (_) {}, onAnimalTap: (_) {})
        ..setFarm(Farm.fromJson(farm(plots: [plot(0, crop: 'radish', readyAt: 500, stolen: true), plot(1, crop: 'radish', readyAt: 5000, waterings: 0, mine: false)])), 1000);
      expect([for (final b in game.tiles.whereType<PlotComponent>()) ?b.mark], isEmpty);
    });

    testWidgets('a late reply does not undo a newer one', (tester) async {
      final slow = Completer<Object?>();
      final server = FakeServer({
        '/farm': farm(),
        '/friends/2/farm': theirs([growing, plot(3, crop: 'radish', readyAt: 5000, waterings: 0, mine: false)]),
        '/friends/2/water': () => slow.future,
      });
      final both = theirs([for (final i in [1, 3]) plot(i, crop: 'radish', readyAt: 4600, waterings: 1, mine: true)]);
      final onlyFirst = theirs([plot(1, crop: 'radish', readyAt: 4600, waterings: 1, mine: true), plot(3, crop: 'radish', readyAt: 5000, waterings: 0, mine: false)]);
      await visit(tester, server);
      await tester.tapAt(plotTap(tester, 1));
      await frames(tester);
      server.replies['/friends/2/water'] = {'xp': 0, 'farm': both};
      await tester.tapAt(plotTap(tester, 3));
      await frames(tester);
      slow.complete({'xp': 0, 'farm': onlyFirst});
      await frames(tester);
      expect([for (final b in gameOf(tester).tiles.whereType<PlotComponent>()) if (b.mark == PlotMark.watered) b.plot.index], [1, 3]);
      await close(tester);
    });

    testWidgets('after a refusal the farm is loaded again', (tester) async {
      final server = FakeServer({'/farm': farm(), '/friends/2/farm': theirs([growing]), '/friends/2/water': const Refusal(409, 'watered enough')});
      await visit(tester, server);
      expect(server.count('/friends/2/farm'), 1);
      server.replies['/friends/2/farm'] = theirs([plot(1, crop: 'radish', readyAt: 4000, waterings: 3, mine: false)]);
      await tester.tapAt(plotTap(tester, 1));
      await frames(tester);
      expect(find.text('Этой грядке воды уже хватит'), findsOneWidget);
      expect(server.count('/friends/2/farm'), 2);
      expect(gameOf(tester).tiles.whereType<PlotComponent>().elementAt(1).mark, isNull);
      await close(tester);
    });

    testWidgets('a level the client did not know about: the refusal is told, the farm stays', (tester) async {
      final server = FakeServer({
        '/friends/2/farm': theirs([plot(0, crop: 'watermelon', readyAt: 500)]),
        '/friends/2/steal': const Refusal(403, 'level too low'),
      });
      await visit(tester, server);
      await tester.tapAt(plotTap(tester, 0));
      await frames(tester);
      expect(find.text('Нужен уровень выше'), findsOneWidget);
      expect(gameFinder, findsOneWidget);
      await close(tester);
    });

    testWidgets('no longer friends: watering and talking end the visit', (tester) async {
      for (final talk in [true, false]) {
        const no = Refusal(403, 'not friends');
        final server = FakeServer({'/farm': farm(), '/friends/2/farm': theirs([growing]), '/friends/2/water': no, '/friends/2/phrase': no});
        await visit(tester, server);
        if (talk) {
          await tester.tap(find.text('Сказать'));
          await frames(tester);
          await tester.tap(find.text('Спасибо!'));
        } else {
          await tester.tapAt(plotTap(tester, 1));
        }
        await frames(tester);
        expect(find.text('Вы больше не соседи'), findsOneWidget);
        expect(gameFinder, findsNothing);
        await close(tester);
      }
    });

    testWidgets('a phrase list that failed to load can be asked for again', (tester) async {
      final server = FakeServer({'/farm': farm(), '/friends/2/farm': theirs([]), '/phrases': null, '/friends/2/phrase': {'ok': true}});
      await visit(tester, server);
      await tester.tap(find.text('Сказать'));
      await frames(tester);
      server.replies['/phrases'] = phrases;
      await tester.tap(find.text('Повторить'));
      await frames(tester);
      await tester.tap(find.text('Привет, сосед!'));
      await frames(tester);
      expect(server.bodies('/friends/2/phrase'), [{'phraseId': 'hello'}]);
      await close(tester);
    });
  });

  group('news while away', () {
    testWidgets('the farm is read again once a minute, but not under another screen', (tester) async {
      final server = FakeServer({'/farm': farm(more: {'unreadEvents': 7}), '/friends': <Object>[], '/friend-requests': <Object>[]});
      await openFarm(tester, server, farm());
      await tester.pump(const Duration(seconds: 50));
      expect(server.count('/farm'), 0);
      await frames(tester, 100);
      expect(server.count('/farm'), 1);
      expect(find.text('7'), findsOneWidget);

      await tester.tap(find.text('Соседи'));
      await frames(tester);
      for (var i = 0; i < 150; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(server.count('/farm'), 1);
      await close(tester);
    });

    testWidgets('a failing server is not asked more often', (tester) async {
      final server = FakeServer({});
      await openFarm(tester, server, farm());
      for (var i = 0; i < 125; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(server.count('/farm'), 2);
      expect(find.text('Нет связи с сервером'), findsNothing); // nobody asked for it
      await close(tester);
    });

    testWidgets('coming back to the app refreshes the badge', (tester) async {
      final server = FakeServer({'/farm': farm(more: {'unreadEvents': 120})});
      await openFarm(tester, server, farm());
      for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      for (var i = 0; i < 70; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(server.count('/farm'), 0); // quiet in the background
      for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await frames(tester);
      expect(find.text('99+'), findsOneWidget);
      await close(tester);
    });

    testWidgets('a slow refresh does not undo a newer action', (tester) async {
      final slow = Completer<Object?>();
      final server = FakeServer({
        '/farm': () => slow.future,
        '/harvest': {'earned': 10, 'xp': 2, 'levelUp': false, 'farm': farm(more: {'coins': 2010})},
      });
      await openFarm(tester, server, farm(plots: [plot(0, crop: 'radish', readyAt: 500)]));
      for (var i = 0; i < 61; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(server.count('/farm'), 1);
      await tester.tapAt(plotTap(tester, 0));
      await frames(tester);
      slow.complete(farm(plots: [plot(0, crop: 'radish', readyAt: 500)]));
      await frames(tester);
      expect(find.text('2010'), findsOneWidget);
      await close(tester);
    });

    testWidgets('leaving the journal before it is marked as read still clears the badge at once', (tester) async {
      final mark = Completer<Object?>();
      final server = FakeServer({
        '/events': [event(1, 'friend', unread: true)],
        '/events/read': () => mark.future,
        '/farm': farm(more: {'unreadEvents': 3}),
      });
      await openFarm(tester, server, farm(more: {'unreadEvents': 3}));
      await tester.tap(find.text('Журнал'));
      await frames(tester);
      await tester.tap(find.byTooltip('Назад'));
      await frames(tester);
      expect(find.text('3'), findsOneWidget);
      server.replies['/farm'] = farm();
      mark.complete({'unreadEvents': 0});
      await frames(tester);
      expect(find.text('3'), findsNothing);
      await close(tester);
    });

    testWidgets('of two refreshes the later one wins, whichever answers first', (tester) async {
      for (final lateFirst in [true, false]) {
        final mark = Completer<Object?>(), old = Completer<Object?>(), fresh = Completer<Object?>();
        final farms = [old, fresh].iterator;
        final server = FakeServer({
          '/events': [event(1, 'friend', unread: true)],
          '/events/read': () => mark.future,
          '/farm': () {
            farms.moveNext();
            return farms.current.future;
          },
        });
        await openFarm(tester, server, farm(more: {'unreadEvents': 3}));
        await tester.tap(find.text('Журнал'));
        await frames(tester);
        await tester.tap(find.byTooltip('Назад'));
        await frames(tester);
        mark.complete({'unreadEvents': 0});
        await frames(tester);
        expect(server.count('/farm'), 2);
        for (final first in [lateFirst, !lateFirst]) {
          first ? fresh.complete(farm()) : old.complete(farm(more: {'unreadEvents': 3}));
          await frames(tester);
        }
        expect(find.text('3'), findsNothing, reason: 'the later one first: $lateFirst');
        await close(tester);
      }
    });

    testWidgets('waiting friend requests are counted on their button', (tester) async {
      await openFarm(tester, FakeServer({}), farm(more: {'friendRequests': 2}));
      expect(find.descendant(of: find.widgetWithText(GameButton, 'Соседи'), matching: find.text('2')), findsOneWidget);
      await close(tester);
    });

    testWidgets('the journal opens from its button, and the badge is refreshed after it', (tester) async {
      final server = FakeServer({'/events': [event(1, 'friend', unread: true)], '/farm': farm()});
      await openFarm(tester, server, farm(more: {'unreadEvents': 3}));
      expect(find.text('3'), findsOneWidget);
      await tester.tap(find.text('Журнал'));
      await frames(tester);
      expect(find.text('Теперь вы соседи'), findsOneWidget);
      await tester.tap(find.byTooltip('Назад'));
      await frames(tester);
      expect(find.text('3'), findsNothing);
      await close(tester);
    });
  });

  testWidgets('buying a plot names the plot of the dialog', (tester) async {
    final server = FakeServer({'/unlock-plot': farm()});
    await openFarm(tester, server, farm());
    await tester.tapAt(plotTap(tester, 6));
    await frames(tester);
    await tester.tap(find.text('Купить'));
    await frames(tester);
    expect(server.bodies('/unlock-plot'), [{'plot': 6}]);
    await close(tester);
  });

  testWidgets('all nine crops can be reached and bought on a small phone', (tester) async {
    final server = FakeServer({'/plant': farm()});
    await openFarm(tester, server, farm(more: {'level': 12}), size: const Size(375, 667));
    await tester.tapAt(plotTap(tester, 0));
    await frames(tester);
    expect(find.text('Редис'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await frames(tester);
    expect(find.text('24 ч'), findsOneWidget);
    await tester.tap(find.text('Арбуз'));
    await frames(tester);
    expect(server.bodies('/plant'), [{'plot': 0, 'cropId': 'watermelon'}]);
    await close(tester);
  });

  testWidgets('a friend request says what neighbours may do', (tester) async {
    final server = FakeServer({
      '/friends': <Object>[],
      '/friend-requests': [{'id': 2, 'name': 'Борис', 'level': 5}],
    });
    await open(tester, FriendsScreen(api: server.api));
    expect(find.textContaining('могут и унести часть урожая'), findsOneWidget);
  });

  testWidgets('the licence of the font can be read from the farm', (tester) async {
    registerLicenses();
    await openFarm(tester, FakeServer({}), farm());
    await tester.tap(find.text('Anna'));
    await frames(tester);
    await tester.tap(find.text('Лицензии'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500))); // the page reads real assets
    await frames(tester);
    await tester.scrollUntilVisible(find.text('Nunito'), 300, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text('Nunito'));
    await frames(tester);
    expect(find.textContaining('SIL Open Font License'), findsWidgets);
    await close(tester);
  });

  testWidgets('the licences open before signing in too', (tester) async {
    await open(tester, LoginScreen(api: FakeServer({}).api, saveToken: (_) async {}, onLoggedIn: (_) {}));
    await tester.tap(find.text('Лицензии'));
    await frames(tester);
    expect(find.byType(LicensePage), findsOneWidget);
  });

  group('largest text on the narrowest phone', () {
    const size = Size(320, 568);

    testWidgets('a million coins are written short', (tester) async {
      await openFarm(tester, FakeServer({}), farm(more: {'coins': 1234567, 'name': 'Константин'}), size: size);
      expect(find.text('1,2 млн'), findsOneWidget);
      await close(tester);
    });

    testWidgets('three buttons, each big enough, with labels on one line', (tester) async {
      await openFarm(tester, FakeServer({}), farm(more: {'unreadEvents': 100, 'friendRequests': 100, 'coins': 123456789}), size: size, text: 3.1);
      expect(tester.takeException(), isNull);
      for (final label in ['Готово', 'Соседи', 'Журнал']) {
        final button = tester.getSize(find.widgetWithText(GameButton, label));
        expect(button.height, greaterThanOrEqualTo(44));
        expect(button.width, greaterThan(85)); // a third of the screen, not the width of the label
        expect(tester.renderObject<RenderBox>(find.text(label)).size.height, lessThan(30), reason: label);
        expect(tester.getRect(find.text(label)).width, lessThanOrEqualTo(button.width));
      }
      await close(tester);
    });

    testWidgets('gift, dog, journal, phrases and a visit do not overflow', (tester) async {
      final server = FakeServer({
        '/farm': farm(),
        '/friends/2/farm': farm(more: {'dog': true}),
        '/events': [event(5, 'caught', coins: 12345), event(4, 'steal', crop: 'strawberry', coins: 100, unread: true), event(3, 'phrase', phrase: 'hello')],
      });
      await openFarm(tester, server, farm(more: {...kennel, 'daily': gift}), size: size, text: 3.1);
      await frames(tester, 12);
      expect(find.text('Забрать'), findsOneWidget);
      await tester.ensureVisible(find.text('Позже'));
      await tester.tap(find.text('Позже'));
      await frames(tester);
      await tester.tapAt(kennelTap(tester));
      await frames(tester);
      expect(find.text('Завести собаку?'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await close(tester);

      await open(tester, journal(server), size: size, text: 3.1);
      await tester.ensureVisible(find.text('Ответить').first);
      await tester.pump();
      await tester.tap(find.text('Ответить').first);
      await frames(tester);
      expect(find.text('Что сказать?'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await close(tester);

      await open(tester, FriendFarmScreen(api: server.api, friend: boris), size: size, text: 3.1);
      expect(tester.takeException(), isNull);
      await close(tester);
    });
  });
}
