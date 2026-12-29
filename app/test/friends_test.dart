import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:happy_farm/src/api.dart';
import 'package:happy_farm/src/friend_farm_screen.dart';
import 'package:happy_farm/src/friends_screen.dart';
import 'package:happy_farm/src/messages.dart';
import 'package:happy_farm/src/models.dart';
import 'package:happy_farm/src/widgets.dart';
import 'helpers.dart';

Map<String, dynamic> farmJson({bool ripe = false, int coins = 200}) => {
      'id': 2, 'name': 'Boris', 'coins': coins, 'xp': 0, 'level': 1, 'plotUnlockPrice': 500, 'serverTime': 1000,
      'plots': [
        for (var i = 0; i < 24; i++)
          {
            'index': i, 'unlocked': i < 6,
            'cropId': i == 0 && ripe ? 'radish' : null,
            'plantedAt': i == 0 && ripe ? 900 : null,
            'readyAt': i == 0 && ripe ? 960 : null,
            'ready': i == 0 && ripe,
            'stolenShare': 0,
          },
      ],
    };

http.Response json(Object body, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), status, headers: {'content-type': 'application/json; charset=utf-8'});

Future<void> pumpFrames(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// A tiny in-memory friends server. Ids are derived from the name's position in [_ids].
class FakeFriends {
  final List<String> friends;
  final List<String> requests;
  final sent = <String>[];
  late final List<String> _ids = [...friends, ...requests];

  FakeFriends({List<String> friends = const [], List<String> requests = const []})
      : friends = [...friends],
        requests = [...requests] {
    _ids; // fix the ids before anything changes
  }

  List<Object> _list(List<String> names) => [for (final n in names) {'id': _ids.indexOf(n) + 2, 'name': n, 'level': 1}];

  late final api = ApiClient(baseUrl: 'http://x', client: MockClient((req) async {
    final path = req.url.path;
    if (path == '/friends' && req.method == 'POST') {
      sent.add((jsonDecode(req.body) as Map)['name'] as String);
      return json({'status': 'sent', 'friends': _list(friends)});
    }
    if (path == '/friends') return json(_list(friends));
    if (path == '/friend-requests') return json(_list(requests));
    final name = _ids[int.parse(req.url.pathSegments[1]) - 2];
    if (path.endsWith('/remove')) {
      friends.remove(name);
      return json(_list(friends));
    }
    final known = requests.remove(name);
    if (path.endsWith('/decline')) return json(_list(requests));
    if (!known) return json({'error': 'no such request'}, 404);
    friends.add(name);
    return json(_list(friends));
  }));
}

void main() {
  resilienceTests();
  test('friend endpoints parse', () async {
    final api = ApiClient(
      baseUrl: 'http://x',
      client: MockClient((req) async {
        if (req.url.path == '/friends/2/steal') {
          return json({'amount': 1, 'earned': 2, 'xp': 1, 'farm': farmJson()});
        }
        const boris = {'id': 2, 'name': 'Boris', 'level': 3};
        if (req.method == 'POST' && req.url.path == '/friends') return json({'status': 'friends', 'friends': [boris]});
        return json([boris]);
      }),
    );
    expect((await api.friends()).single.name, 'Boris');
    final added = await api.requestFriend('Boris');
    expect(added.accepted, isTrue);
    expect(added.friends.single.level, 3);
    expect((await api.friendRequests()).single.id, 2);
    expect((await api.steal(2, 0)).earned, 2);
  });

  test('known server errors are translated, unknown ones pass through', () {
    expect(localize('not enough coins'), 'Не хватает монет');
    expect(localize('something new'), 'something new');
  });

  testWidgets('sending a request says so and does not add a neighbour yet', (tester) async {
    final server = FakeFriends(friends: ['Boris']);
    await tester.pumpWidget(MaterialApp(home: FriendsScreen(api: server.api)));
    await pumpFrames(tester);
    expect(find.text('Boris'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Clara');
    await tester.tap(find.text('Добавить'));
    await pumpFrames(tester);
    expect(find.text('Заявка отправлена'), findsOneWidget);
    expect(server.sent, ['Clara']);
    expect(find.text('Clara'), findsNothing); // the field is cleared and she has not agreed yet
    await tester.pump(const Duration(seconds: 3)); // let the toast go
  });

  testWidgets('accepting a request turns it into a neighbour', (tester) async {
    final server = FakeFriends(requests: ['Clara', 'Dora']);
    await tester.pumpWidget(MaterialApp(home: FriendsScreen(api: server.api)));
    await pumpFrames(tester);
    expect(find.text('Принять'), findsNWidgets(2));

    await tester.tap(find.text('Принять').first);
    await pumpFrames(tester);
    expect(server.friends, ['Clara']);
    expect(find.text('Clara'), findsOneWidget);
    expect(find.text('Уровень 1'), findsOneWidget); // now an ordinary neighbour row
    expect(find.text('Принять'), findsOneWidget); // Dora is still waiting
  });

  testWidgets('declining a request removes it', (tester) async {
    final server = FakeFriends(requests: ['Clara']);
    await tester.pumpWidget(MaterialApp(home: FriendsScreen(api: server.api)));
    await pumpFrames(tester);
    await tester.tap(find.text('Отклонить'));
    await pumpFrames(tester);
    expect(server.friends, isEmpty);
    expect(find.text('Clara'), findsNothing);
    expect(find.textContaining('Пока нет соседей'), findsOneWidget);
  });

  testWidgets('a request already answered elsewhere just disappears', (tester) async {
    final server = FakeFriends(requests: ['Clara']);
    await tester.pumpWidget(MaterialApp(home: FriendsScreen(api: server.api)));
    await pumpFrames(tester);
    server.requests.clear();
    await tester.tap(find.text('Принять'));
    await pumpFrames(tester);
    expect(find.text('Clara'), findsNothing);
    expect(find.text('no such request'), findsNothing);
  });

  testWidgets('a long name fits a narrow phone with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final server = FakeFriends(friends: ['Щ' * 20], requests: ['Ж' * 20]);
    await tester.pumpWidget(MaterialApp(home: FriendsScreen(api: server.api)));
    await pumpFrames(tester);
    expect(tester.takeException(), isNull); // no overflow
    expect(tester.getSize(find.widgetWithText(FilledButton, 'Принять')).height, greaterThanOrEqualTo(44));

    await tester.scrollUntilVisible(find.byTooltip('Удалить соседа'), 100, scrollable: find.byType(Scrollable).last);
    await pumpFrames(tester); // the scroll lands on the next frame
    await tester.tap(find.byTooltip('Удалить соседа'));
    await pumpFrames(tester);
    expect(find.text('Удалить соседа?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('at the largest text the name field has a line of its own', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 3.1;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(MaterialApp(theme: farmTheme(), home: FriendsScreen(api: FakeFriends(friends: ['Boris']).api)));
    await pumpFrames(tester);
    expect(tester.takeException(), isNull); // no overflow
    expect(tester.getSize(find.byType(TextField)).width, greaterThan(250));
    expect(tester.getTopLeft(find.widgetWithText(FilledButton, 'Добавить')).dy, greaterThanOrEqualTo(tester.getBottomLeft(find.byType(TextField)).dy));
  });

  testWidgets('removing a neighbour asks first, and only then removes', (tester) async {
    final server = FakeFriends(friends: ['Boris', 'Clara']);
    await tester.pumpWidget(MaterialApp(home: FriendsScreen(api: server.api)));
    await pumpFrames(tester);

    await tester.tap(find.byTooltip('Удалить соседа').first);
    await pumpFrames(tester);
    await tester.tap(find.text('Отмена'));
    await pumpFrames(tester);
    expect(server.friends, ['Boris', 'Clara']);

    await tester.tap(find.byTooltip('Удалить соседа').first);
    await pumpFrames(tester);
    await tester.tap(find.text('Удалить'));
    await pumpFrames(tester);
    expect(server.friends, ['Clara']);
    expect(find.text('Boris'), findsNothing);
    expect(find.text('Clara'), findsOneWidget);
  });

  testWidgets('friends screen shows a translated error for an unknown player', (tester) async {
    final api = ApiClient(
      baseUrl: 'http://x',
      client: MockClient((req) async =>
          req.method == 'POST' ? json({'error': 'user not found'}, 404) : json(<Object>[])),
    );
    await tester.pumpWidget(MaterialApp(home: FriendsScreen(api: api)));
    await pumpFrames(tester);
    await tester.enterText(find.byType(TextField), 'Nobody');
    await tester.tap(find.text('Добавить'));
    await pumpFrames(tester);
    expect(find.text('Игрок не найден'), findsOneWidget);
  });

  testWidgets('tapping a ripe plot on a friend farm steals; unripe plots do not', (tester) async {
    final stolen = <Map<String, dynamic>>[];
    final api = ApiClient(
      baseUrl: 'http://x',
      client: MockClient((req) async {
        if (req.url.path == '/friends/2/steal') {
          stolen.add(jsonDecode(req.body) as Map<String, dynamic>);
          await Future<void>.delayed(const Duration(milliseconds: 150)); // a real network takes time
          return json({'amount': 1, 'earned': 2, 'xp': 1, 'farm': farmJson(coins: 202)});
        }
        return json(farmJson(ripe: true)); // GET /friends/2/farm
      }),
    );
    await tester.pumpWidget(MaterialApp(
      home: FriendFarmScreen(api: api, friend: const Friend(id: 2, name: 'Boris', level: 1)),
    ));
    await pumpFrames(tester);

    // Plot 1 is empty: no steal request.
    await tester.tapAt(plotTap(tester, 1));
    await pumpFrames(tester);
    expect(stolen, isEmpty);
    expect(find.text('Здесь ещё не созрело'), findsOneWidget);
    expect(tester.getSize(find.text('Здесь ещё не созрело')).height, lessThan(30)); // one line

    // Plot 0 is ripe: steal. A double tap still steals once.
    await tester.tapAt(plotTap(tester, 0));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(plotTap(tester, 0));
    await pumpFrames(tester);
    expect(stolen, [
      {'plot': 0}
    ]);

    await tester.pumpWidget(const SizedBox()); // stop the ticker
  });
}

void resilienceTests() {
  testWidgets('friends screen: failed first load offers a retry that recovers', (tester) async {
    var calls = 0;
    final api = ApiClient(
      baseUrl: 'http://x',
      client: MockClient((req) async {
        calls++;
        if (calls == 1) throw http.ClientException('down');
        if (req.url.path == '/friend-requests') return json(<Object>[]);
        return json([
          {'id': 2, 'name': 'Boris', 'level': 1}
        ]);
      }),
    );
    await tester.pumpWidget(MaterialApp(home: FriendsScreen(api: api)));
    await pumpFrames(tester);
    expect(find.text('Повторить'), findsOneWidget);
    await tester.tap(find.text('Повторить'));
    await pumpFrames(tester);
    expect(find.text('Boris'), findsOneWidget);
  });

  testWidgets('friends screen keeps the typed name when adding fails', (tester) async {
    final api = ApiClient(
      baseUrl: 'http://x',
      client: MockClient((req) async =>
          req.method == 'POST' ? json({'error': 'user not found'}, 404) : json(<Object>[])),
    );
    await tester.pumpWidget(MaterialApp(home: FriendsScreen(api: api)));
    await pumpFrames(tester);
    await tester.enterText(find.byType(TextField), 'Borsi');
    await tester.tap(find.text('Добавить'));
    await pumpFrames(tester);
    expect(find.text('Borsi'), findsOneWidget); // still in the field
  });

  testWidgets('friend farm: failed load offers a retry that recovers', (tester) async {
    var calls = 0;
    final api = ApiClient(
      baseUrl: 'http://x',
      client: MockClient((req) async {
        calls++;
        if (calls == 1) throw http.ClientException('down');
        return json(farmJson());
      }),
    );
    await tester.pumpWidget(MaterialApp(
      home: FriendFarmScreen(api: api, friend: const Friend(id: 2, name: 'Boris', level: 1)),
    ));
    await pumpFrames(tester);
    await tester.tap(find.text('Повторить'));
    await pumpFrames(tester);
    expect(gameFinder, findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
