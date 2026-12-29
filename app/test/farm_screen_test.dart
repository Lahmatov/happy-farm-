import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:happy_farm/src/api.dart';
import 'package:happy_farm/src/farm_screen.dart';
import 'package:happy_farm/src/models.dart';
import 'package:happy_farm/src/widgets.dart';
import 'helpers.dart';

Map<String, dynamic> plotJson(int i) =>
    {'index': i, 'unlocked': i < 6, 'cropId': null, 'plantedAt': null, 'readyAt': null, 'ready': false, 'stolenShare': 0};

void main() {
  animalTests();
  staleAfterLostReply();
  robustnessTests();
  testWidgets('tapping an empty plot opens the seed picker and plants', (tester) async {
    final farmJson = {
      'id': 1, 'name': 'Anna', 'coins': 200, 'xp': 0, 'level': 1, 'plotUnlockPrice': 500, 'serverTime': 1000,
      'plots': [for (var i = 0; i < 24; i++) plotJson(i)],
    };
    final planted = <Map<String, dynamic>>[];
    final api = ApiClient(
      baseUrl: 'http://x',
      client: MockClient((req) async {
        if (req.url.path == '/catalog') {
          return http.Response.bytes(
              utf8.encode(jsonEncode([
                {'id': 'radish', 'name': 'Редис', 'seedPrice': 10, 'growSeconds': 60, 'yieldCount': 10, 'sellPrice': 2, 'xp': 5, 'unlockLevel': 1},
              ])),
              200);
        }
        if (req.url.path == '/plant') {
          planted.add(jsonDecode(req.body) as Map<String, dynamic>);
          final plots = [for (var i = 0; i < 24; i++) plotJson(i)];
          plots[0] = {...plots[0], 'cropId': 'radish', 'plantedAt': 1000, 'readyAt': 1060};
          return http.Response(jsonEncode({...farmJson, 'coins': 190, 'plots': plots}), 200);
        }
        return http.Response(jsonEncode(farmJson), 200);
      }),
    );
    await tester.pumpWidget(MaterialApp(home: FarmScreen(api: api, initial: Farm.fromJson(farmJson))));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(gameFinder, findsWidgets);
    expect(find.text('Anna'), findsOneWidget);
    expect(find.text('200'), findsOneWidget);

    // Plot 0 is the top-left cell, just under the HUD.
    await tester.tapAt(plotTap(tester, 0));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100)); // the game loop never settles
    }
    expect(find.text('Редис'), findsOneWidget);

    await tester.tap(find.text('Редис'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100)); // the game loop never settles
    }
    expect(planted, [
      {'plot': 0, 'cropId': 'radish'}
    ]);
    expect(find.text('190'), findsOneWidget);

    // Stop the periodic ticker before the test ends.
    await tester.pumpWidget(const SizedBox());
  });
}

void staleAfterLostReply() {
  testWidgets('after a lost reply the farm is re-read from the server', (tester) async {
    final farm = {
      'id': 1, 'name': 'Anna', 'coins': 200, 'xp': 0, 'level': 1, 'plotUnlockPrice': 500, 'serverTime': 1000,
      'plots': [for (var i = 0; i < 24; i++) plotJson(i)],
    };
    var farmGets = 0;
    final api = ApiClient(
      baseUrl: 'http://x',
      client: MockClient((req) async {
        if (req.url.path == '/catalog') {
          return http.Response.bytes(
              utf8.encode(jsonEncode([
                {'id': 'radish', 'name': 'Редис', 'seedPrice': 10, 'growSeconds': 60, 'yieldCount': 10, 'sellPrice': 2, 'xp': 5, 'unlockLevel': 1},
              ])),
              200);
        }
        if (req.url.path == '/animal-catalog') return http.Response('[]', 200);
        if (req.url.path == '/plant') throw http.ClientException('reply lost');
        farmGets++;
        return http.Response(jsonEncode({...farm, 'coins': 190}), 200); // the plant did succeed server-side
      }),
    );
    await tester.pumpWidget(MaterialApp(home: FarmScreen(api: api, initial: Farm.fromJson(farm))));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tapAt(plotTap(tester, 0));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.text('Редис'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(farmGets, 1);
    expect(find.text('190'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}

void animalTests() {
  Map<String, dynamic> farmWith(List<Map<String, dynamic>> animals, {int coins = 200, int serverTime = 1000}) => {
        'id': 1, 'name': 'Anna', 'coins': coins, 'xp': 0, 'level': 1, 'plotUnlockPrice': 500, 'serverTime': serverTime,
        'plots': [for (var i = 0; i < 24; i++) plotJson(i)],
        'animals': animals, 'animalSlots': 4,
      };

  http.Response bytes(Object o) => http.Response.bytes(utf8.encode(jsonEncode(o)), 200);

  Future<void> frames(WidgetTester tester, [int n = 5]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  const kinds = [
    {'id': 'chicken', 'name': 'Курица', 'price': 100, 'produceSeconds': 600, 'product': 'Яйца', 'value': 40, 'xp': 8, 'unlockLevel': 1},
    {'id': 'cow', 'name': 'Корова', 'price': 900, 'produceSeconds': 3600, 'product': 'Молоко', 'value': 300, 'xp': 50, 'unlockLevel': 5},
  ];

  testWidgets('tap an empty pen: pick an animal and buy it; locked ones are disabled', (tester) async {
    final bought = <Map<String, dynamic>>[];
    final api = ApiClient(
      baseUrl: 'http://x',
      client: MockClient((req) async {
        if (req.url.path == '/animal-catalog') return bytes(kinds);
        if (req.url.path == '/catalog') return bytes([]);
        if (req.url.path == '/animals/buy') {
          bought.add(jsonDecode(req.body) as Map<String, dynamic>);
          return bytes(farmWith([
            {'slot': 0, 'kind': 'chicken', 'lastCollectedAt': 1000, 'readyAt': 1600, 'ready': false}
          ], coins: 100));
        }
        return bytes(farmWith([]));
      }),
    );
    await tester.pumpWidget(MaterialApp(home: FarmScreen(api: api, initial: Farm.fromJson(farmWith([])))));
    await frames(tester, 3);
    await tester.tapAt(penTap(tester, 0));
    await frames(tester);
    expect(find.text('Курица'), findsOneWidget);
    expect(find.text('Откроется на уровне 5'), findsOneWidget); // the cow is locked at level 1
    await tester.tap(find.text('Корова'), warnIfMissed: false); // disabled tile: nothing happens
    await frames(tester);
    expect(bought, isEmpty);
    await tester.tap(find.text('Курица'));
    await frames(tester);
    expect(bought, [
      {'slot': 0, 'kind': 'chicken'}
    ]);
    expect(find.text('100'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tap a ready animal collects; a producing one only shows its time', (tester) async {
    final collected = <Map<String, dynamic>>[];
    // Slot 0 is ready (readyAt 900 < serverTime 1000); slot 1 is still producing.
    final animals = [
      {'slot': 0, 'kind': 'chicken', 'lastCollectedAt': 300, 'readyAt': 900, 'ready': true},
      {'slot': 1, 'kind': 'chicken', 'lastCollectedAt': 1000, 'readyAt': 1600, 'ready': false},
    ];
    final api = ApiClient(
      baseUrl: 'http://x',
      client: MockClient((req) async {
        if (req.url.path == '/animal-catalog') return bytes(kinds);
        if (req.url.path == '/catalog') return bytes([]);
        if (req.url.path == '/animals/collect') {
          collected.add(jsonDecode(req.body) as Map<String, dynamic>);
          return bytes({'earned': 40, 'xp': 8, 'levelUp': false, 'farm': farmWith(animals, coins: 240)});
        }
        return bytes(farmWith(animals));
      }),
    );
    await tester.pumpWidget(MaterialApp(home: FarmScreen(api: api, initial: Farm.fromJson(farmWith(animals)))));
    await frames(tester, 3);

    await tester.tapAt(penTap(tester, 1));
    await frames(tester);
    expect(collected, isEmpty);
    expect(find.textContaining('Будет готово через'), findsOneWidget);

    await tester.tapAt(penTap(tester, 0));
    await frames(tester);
    expect(collected, [
      {'slot': 0}
    ]);
    expect(find.text('240'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}

void robustnessTests() {
  http.Response json(Object o) => http.Response.bytes(utf8.encode(jsonEncode(o)), 200);
  const radish = [
    {'id': 'radish', 'name': 'Редис', 'seedPrice': 10, 'growSeconds': 60, 'yieldCount': 10, 'sellPrice': 2, 'xp': 5, 'unlockLevel': 1},
  ];
  Map<String, dynamic> farm({bool ripe = false}) => {
        'id': 1, 'name': 'Anna', 'coins': 200, 'xp': 0, 'level': 1, 'plotUnlockPrice': 500, 'serverTime': 1000,
        'plots': [
          for (var i = 0; i < 24; i++)
            i == 0 && ripe ? {...plotJson(0), 'cropId': 'radish', 'plantedAt': 900, 'readyAt': 960} : plotJson(i),
        ],
      };
  Future<void> frames(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('a double tap on a ripe plot harvests once', (tester) async {
    var harvests = 0;
    final reply = Completer<http.Response>();
    final api = ApiClient(
      baseUrl: 'http://x',
      client: MockClient((req) async {
        if (req.url.path.endsWith('catalog')) return json([]);
        harvests++;
        return reply.future;
      }),
    );
    await tester.pumpWidget(MaterialApp(home: FarmScreen(api: api, initial: Farm.fromJson(farm(ripe: true)))));
    await frames(tester);
    await tester.tapAt(plotTap(tester, 0));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(plotTap(tester, 0));
    await tester.pump(const Duration(milliseconds: 50));
    expect(harvests, 1);
    reply.complete(json({'farm': farm(), 'earned': 20, 'xp': 5, 'levelUp': false}));
    await frames(tester);
    expect(find.text('+20 монет, +5 опыта'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tapping a harvest bubble harvests its own plot, not the one behind', (tester) async {
    final harvested = <Object?>[];
    final f = farm();
    for (final i in [0, 4]) {
      (f['plots'] as List)[i] = {...plotJson(i), 'cropId': 'radish', 'plantedAt': 900, 'readyAt': 960};
    }
    final api = ApiClient(
      baseUrl: 'http://x',
      client: MockClient((req) async {
        if (req.url.path.endsWith('catalog')) return json([]);
        harvested.add((jsonDecode(req.body) as Map)['plot']);
        return json({'farm': farm(), 'earned': 20, 'xp': 5, 'levelUp': false});
      }),
    );
    await tester.pumpWidget(MaterialApp(home: FarmScreen(api: api, initial: Farm.fromJson(f))));
    await frames(tester);
    // The bubble centre is 47 above the tile centre, in sprite units.
    await tester.tapAt(plotTap(tester, 4) + const Offset(0, -47) * gameOf(tester).zoom);
    await frames(tester);
    expect(harvested, [4]);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a growing plot shows its time beside the tile; dragging hides it', (tester) async {
    final f = farm();
    (f['plots'] as List)[1] = {...plotJson(1), 'cropId': 'radish', 'plantedAt': 970, 'readyAt': 1090};
    final api = ApiClient(baseUrl: 'http://x', client: MockClient((req) async => json(req.url.path == '/catalog' ? radish : [])));
    await tester.pumpWidget(MaterialApp(home: FarmScreen(api: api, initial: Farm.fromJson(f))));
    await frames(tester);
    await tester.tapAt(plotTap(tester, 1));
    await frames(tester);
    expect(find.textContaining('Созреет через 1 мин'), findsOneWidget);
    expect(find.text('Редис'), findsOneWidget);
    await tester.dragFrom(plotTap(tester, 1), const Offset(0, 90));
    await frames(tester);
    expect(find.byType(TileInfo), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('opening a time card stops the camera, so its tail stays on the bed', (tester) async {
    final f = farm(ripe: true);
    (f['plots'] as List)[1] = {...plotJson(1), 'cropId': 'radish', 'plantedAt': 970, 'readyAt': 1090};
    final api = ApiClient(baseUrl: 'http://x', client: MockClient((req) async => json([])));
    await tester.pumpWidget(MaterialApp(home: FarmScreen(api: api, initial: Farm.fromJson(f))));
    await frames(tester);
    final start = plotTap(tester, 1);
    await tester.tap(find.text('Готово'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 50));
    final bed = plotTap(tester, 1);
    expect((bed - start).distance, greaterThan(5)); // in flight
    await tester.tapAt(bed);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(TileInfo), findsOneWidget);
    final stopped = plotTap(tester, 1);
    await frames(tester);
    expect(plotTap(tester, 1), stopped);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the ready button counts what is ready and flies to it', (tester) async {
    tester.view
      ..physicalSize = const Size(393, 852)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final f = farm(ripe: true);
    f['animals'] = [
      {'slot': 3, 'kind': 'cow', 'lastCollectedAt': 100, 'readyAt': 700, 'ready': true},
    ];
    final api = ApiClient(baseUrl: 'http://x', client: MockClient((req) async => json([])));
    await tester.pumpWidget(MaterialApp(home: FarmScreen(api: api, initial: Farm.fromJson(f))));
    await frames(tester);
    expect(find.text('2'), findsOneWidget);
    for (final at in [plotTap, penTap]) {
      await tester.tap(find.text('Готово'));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final screen = tester.getSize(gameFinder);
      expect((at(tester, at == plotTap ? 0 : 3) - screen.center(Offset.zero)).distance, lessThan(2));
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tapping the lock or the price between ripe neighbours asks to buy the plot', (tester) async {
    tester.view
      ..physicalSize = const Size(393, 852)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final f = farm();
    for (var i = 0; i < 6; i++) {
      (f['plots'] as List)[i] = {...plotJson(i), 'cropId': 'corn', 'plantedAt': 900, 'readyAt': 960};
    }
    final api = ApiClient(baseUrl: 'http://x', client: MockClient((req) async => json([])));
    await tester.pumpWidget(MaterialApp(home: FarmScreen(api: api, initial: Farm.fromJson(f))));
    await frames(tester);
    for (final at in const [Offset(6, -40), Offset(6, 28)]) {
      await tester.tapAt(plotTap(tester, 6) + at);
      await frames(tester);
      expect(find.text('Купить грядку?'), findsOneWidget);
      await tester.tap(find.text('Нет'));
      await frames(tester);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('two plots tapped while the catalog is loading open one shop', (tester) async {
    var calls = 0;
    final slow = Completer<http.Response>();
    final api = ApiClient(
      baseUrl: 'http://x',
      client: MockClient((req) async {
        if (req.url.path != '/catalog') return json([]);
        if (calls++ == 0) throw http.ClientException('offline');
        return slow.future;
      }),
    );
    await tester.pumpWidget(MaterialApp(home: FarmScreen(api: api, initial: Farm.fromJson(farm()))));
    await frames(tester);
    await tester.tapAt(plotTap(tester, 0));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(plotTap(tester, 1));
    await tester.pump(const Duration(milliseconds: 50));
    slow.complete(json(radish));
    await frames(tester);
    expect(calls, 2);
    expect(find.text('Что посадим?'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a seed catalog that failed at start is loaded again when needed', (tester) async {
    var calls = 0;
    final api = ApiClient(
      baseUrl: 'http://x',
      client: MockClient((req) async {
        if (req.url.path == '/catalog') {
          if (calls++ == 0) throw http.ClientException('offline');
          return json(radish);
        }
        return json([]);
      }),
    );
    await tester.pumpWidget(MaterialApp(home: FarmScreen(api: api, initial: Farm.fromJson(farm()))));
    await frames(tester);
    await tester.tapAt(plotTap(tester, 0));
    await frames(tester);
    expect(find.text('Редис'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('large system text does not break the farm or the shop on a small phone', (tester) async {
    tester.view
      ..physicalSize = const Size(320, 568)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = ApiClient(baseUrl: 'http://x', client: MockClient((req) async => json(req.url.path == '/catalog' ? radish : [])));
    await tester.pumpWidget(MaterialApp(
      theme: farmTheme(),
      builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(2)), child: child!),
      home: FarmScreen(api: api, initial: Farm.fromJson({...farm(), 'coins': 1234567})),
    ));
    await frames(tester);
    await tester.tapAt(plotTap(tester, 0));
    await frames(tester);
    expect(find.text('Редис'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
