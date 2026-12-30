import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:happy_farm/src/about.dart';
import 'package:happy_farm/src/api.dart';
import 'package:happy_farm/src/events_screen.dart';
import 'package:happy_farm/src/farm_game.dart';
import 'package:happy_farm/src/farm_screen.dart';
import 'package:happy_farm/src/farm_tiles.dart';
import 'package:happy_farm/src/friend_farm_screen.dart';
import 'package:happy_farm/src/friends_screen.dart';
import 'package:happy_farm/src/iso.dart';
import 'package:happy_farm/src/login_screen.dart';
import 'package:happy_farm/src/models.dart';
import 'package:happy_farm/src/sprites.dart';
import 'package:happy_farm/src/widgets.dart';
import 'helpers.dart';

Map<String, dynamic> plotJson(int i, {String? crop, int? planted, int? ready}) => {
      'index': i, 'unlocked': i < 6, 'cropId': crop, 'plantedAt': planted, 'readyAt': ready, 'ready': false, 'stolenShare': 0,
    };

Map<String, dynamic> richFarm() => {
      'id': 1, 'name': 'Anna', 'coins': 1234, 'xp': 260, 'level': 3, 'plotUnlockPrice': 500, 'serverTime': 1000,
      'plots': [
        plotJson(0, crop: 'radish', planted: 900, ready: 960), // ripe
        plotJson(1, crop: 'wheat', planted: 700, ready: 1200), // growing
        plotJson(2, crop: 'carrot', planted: 100, ready: 900), // ripe
        plotJson(3, crop: 'strawberry', planted: 700, ready: 1300), // half grown
        plotJson(4, crop: 'corn', planted: 100, ready: 500), // ripe
        plotJson(5),
        for (var i = 6; i < 24; i++) plotJson(i),
      ],
      'animals': [
        {'slot': 0, 'kind': 'chicken', 'lastCollectedAt': 300, 'readyAt': 900, 'ready': true},
        {'slot': 1, 'kind': 'sheep', 'lastCollectedAt': 900, 'readyAt': 1700, 'ready': false},
        {'slot': 2, 'kind': 'cow', 'lastCollectedAt': 100, 'readyAt': 700, 'ready': true},
      ],
      'animalSlots': 4,
    };

void main() {
  testWidgets('taps on both sides of the gap between two beds go to the nearer bed', (tester) async {
    final taps = <int>[];
    final game = FarmGame(onPlotTap: taps.add);
    await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: SizedBox(width: 390, height: 640, child: GameWidget(game: game))));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    // Bare plots: a harvest bubble would take the taps that hit it.
    game.setFarm(Farm.fromJson({...richFarm(), 'plots': [for (var i = 0; i < 24; i++) plotJson(i)]}), 1000);
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final origin = tester.getTopLeft(find.byType(GameWidget<FarmGame>));
    // Plots 0 and 1 are neighbours along the first row; plot 1 is nearer to the viewer.
    final c0 = game.plotCenter(0), c1 = game.plotCenter(1);
    Offset at(double t) => origin + Offset.lerp(c0, c1, t)!;

    for (final (t, expected) in [(0.2, 0), (0.45, 0), (0.48, 0), (0.52, 1), (0.55, 1), (0.8, 1)]) {
      taps.clear();
      await tester.tapAt(at(t));
      await tester.pump(const Duration(milliseconds: 50));
      expect(taps, [expected], reason: 'tap at t=$t between plot 0 and plot 1');
    }
    await tester.pumpWidget(const SizedBox());
  });

  group('camera', () {
    const phones = [Size(375, 667), Size(393, 852), Size(430, 932)];
    // The panels plus the safe area; only the small phone has no notch.
    EdgeInsets insetsOf(Size s) => s.height > 700 ? const EdgeInsets.only(top: 124, bottom: 118) : const EdgeInsets.only(top: 90, bottom: 84);

    test('plots, pens, the kennel and the dog occupy distinct cells', () {
      final cells = {for (final c in tileCenters) c};
      expect(cells.length, plotCount + animalSlots + 2);
    });

    test('the opening view shows everything owned between the panels, with tiles big enough to tap', () {
      for (final screen in phones) {
        final insets = insetsOf(screen);
        for (var plots = 7; plots <= plotCount; plots++) {
          final v = startView(tilesRect(Iterable.generate(plots), animalSlots), screen, insets);
          Offset at(Offset scene) => (scene - v.center) * v.zoom + screen.center(Offset.zero);
          expect(2 * tileHalfH * tapGrow * v.zoom, greaterThanOrEqualTo(44), reason: '$screen, $plots plots');
          for (final c in [for (var i = 0; i < plots; i++) plotScene(i), for (var s = 0; s < animalSlots; s++) penScene(s)]) {
            final p = at(c);
            expect(p.dx, inInclusiveRange(0, screen.width), reason: '$screen, $plots plots');
            expect(p.dy, inInclusiveRange(insets.top, screen.height - insets.bottom), reason: '$screen, $plots plots');
          }
          if (plots == 7) expect(2 * tileHalfW * v.zoom, greaterThanOrEqualTo(110), reason: '$screen');
          if (plots == 7 && screen.width == 393) expect(2 * tileHalfW * v.zoom, greaterThanOrEqualTo(120));
        }
      }
    });

    test('the start view widens as the farm grows', () {
      double zoom(int plots) => startView(tilesRect(Iterable.generate(plots), animalSlots), phones[1], insetsOf(phones[1])).zoom;
      expect(zoom(13), lessThan(zoom(7)));
      expect(zoom(24), lessThanOrEqualTo(zoom(13)));
    });

    test('the camera never shows anything outside the world', () {
      for (final screen in [...phones, const Size(1024, 768), Size.zero]) {
        for (final wanted in [0.0, 0.6, 1.0, 99.0]) {
          final z = clampZoom(wanted, screen);
          expect(z, greaterThan(0));
          for (final far in const [Offset(-9999, -9999), Offset(9999, 9999)]) {
            final view = Rect.fromCenter(center: clampCenter(far, z, screen), width: screen.width / z, height: screen.height / z);
            expect(worldBounds.inflate(0.01).expandToInclude(view), worldBounds.inflate(0.01), reason: '$screen at $z');
          }
        }
      }
    });

    late List<int> taps;
    late FarmGame game;
    Future<void> start(WidgetTester tester, {void Function(int)? onAnimal}) async {
      taps = [];
      game = FarmGame(onPlotTap: taps.add, onAnimalTap: onAnimal ?? (_) {});
      tester.view
        ..physicalSize = phones[1]
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: GameWidget(game: game)));
      await tester.pump(const Duration(milliseconds: 50));
      game.setFarm(Farm.fromJson(richFarm()), 1000);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 50));
    }

    testWidgets('a drag moves the farm and never acts, a tap acts', (tester) async {
      await start(tester);
      final before = game.plotCenter(1);
      final finger = await tester.startGesture(before);
      for (var i = 0; i < 6; i++) {
        await finger.moveBy(const Offset(-6, -12));
        await tester.pump(const Duration(milliseconds: 40));
      }
      await tester.pump(const Duration(milliseconds: 200)); // rest, so that the farm does not glide on
      await finger.up();
      await tester.pump(const Duration(milliseconds: 50));
      expect(taps, isEmpty);
      final moved = game.plotCenter(1) - before;
      expect(moved.dx, lessThan(-15));
      expect(moved.dy, lessThan(-30));

      await tester.tapAt(game.plotCenter(1));
      await tester.pump(const Duration(milliseconds: 50));
      expect(taps, [1]);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a pinch zooms within limits and does not act', (tester) async {
      await start(tester);
      Future<void> pinch(double from, double to) async {
        final c = phones[1].center(Offset.zero);
        final a = await tester.startGesture(c - Offset(from, 0), pointer: 7);
        final b = await tester.startGesture(c + Offset(from, 0), pointer: 8);
        for (var i = 1; i <= 10; i++) {
          await a.moveTo(c - Offset(from + (to - from) * i / 10, 0));
          await b.moveTo(c + Offset(from + (to - from) * i / 10, 0));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await a.up();
        await b.up();
        await tester.pump(const Duration(milliseconds: 50));
      }

      await pinch(15, 150);
      expect(game.zoom, closeTo(maxZoom, 0.001));
      await pinch(170, 10);
      expect(game.zoom, closeTo(minZoom(phones[1]), 0.001));
      expect(taps, isEmpty);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a new farm state keeps the camera where the player left it', (tester) async {
      await start(tester);
      await tester.dragFrom(game.plotCenter(1), const Offset(-60, -120));
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50)); // let the glide end
      }
      final view = game.sceneOnScreen;
      final farm = richFarm();
      (farm['plots'] as List)[6] = {...plotJson(6), 'unlocked': true};
      game
        ..setFarm(Farm.fromJson(farm), 1001)
        ..insets = const EdgeInsets.only(top: 50);
      await tester.pump(const Duration(milliseconds: 50));
      expect(game.sceneOnScreen, view);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the sign and the price of the next plot sell it, with ripe crops all around', (tester) async {
      await start(tester);
      for (var next = 6; next < plotCount; next++) {
        final farm = richFarm();
        farm['plots'] = [for (var i = 0; i < 24; i++) {...plotJson(i, crop: i < next ? 'corn' : null, planted: 100, ready: 900), 'unlocked': i < next}];
        game.setFarm(Farm.fromJson(farm), 1000);
        await tester.pump(const Duration(milliseconds: 16));
        game.flyTo(plotScene(next));
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        for (final at in const [Offset(0, -45), Offset(0, -25), Offset(-24, 1), Offset(24, 1), Offset(6, 28)]) {
          taps.clear();
          await tester.tapAt(game.plotCenter(next) + at * game.zoom);
          await tester.pump(const Duration(milliseconds: 50));
          expect(taps, [next], reason: '$at of plot $next');
        }
      }
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a tap on any part of an animal goes to that animal', (tester) async {
      final pens = <int>[];
      await start(tester, onAnimal: pens.add);
      for (var slot = 0; slot < 3; slot++) {
        for (final at in const [Offset(-22, -48), Offset(0, -40), Offset(-20, -20), Offset(20, -15), Offset(0, 0)]) {
          pens.clear();
          await tester.tapAt(game.penCenter(slot) + at * game.zoom);
          await tester.pump(const Duration(milliseconds: 50));
          expect(pens, [slot], reason: '$at of pen $slot');
        }
      }
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('touching beds with the same ripe crop share one bubble', (tester) async {
      await start(tester);
      final farm = richFarm();
      const crops = {0: 'corn', 1: 'corn', 2: 'radish', 3: 'corn', 5: 'corn'}; // 0-1-3-5 touch each other in a chain
      farm['plots'] = [for (var i = 0; i < 24; i++) plotJson(i, crop: crops[i], planted: 100, ready: 900)];
      game.setFarm(Farm.fromJson(farm), 1000);
      expect([for (final t in game.tiles.whereType<PlotComponent>()) if (t.hasBubble) t.plot.index], [0, 2]);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('only the next plot is for sale; wild meadow and a neighbour\'s land do nothing', (tester) async {
      await start(tester);
      for (final i in [6, 7]) {
        await tester.tapAt(game.plotCenter(i));
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(taps, [6]);

      final visits = <int>[];
      final neighbour = FarmGame(onPlotTap: visits.add); // no onAnimalTap: a neighbour's farm
      await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: GameWidget(key: UniqueKey(), game: neighbour)));
      await tester.pump(const Duration(milliseconds: 50));
      neighbour.setFarm(Farm.fromJson(richFarm()), 1000);
      await tester.pump(const Duration(milliseconds: 50));
      for (final i in [0, 6]) {
        await tester.tapAt(neighbour.plotCenter(i));
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(visits, [0]);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a long drag stops at the edge of the world', (tester) async {
      await start(tester);
      for (var i = 0; i < 6; i++) {
        await tester.dragFrom(phones[1].center(Offset.zero), const Offset(180, 400));
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(worldBounds.inflate(0.01).expandToInclude(game.sceneOnScreen), worldBounds.inflate(0.01));
      await tester.pumpWidget(const SizedBox());
    });
  });

  test('scenery never stands on a tile or hides one', () {
    expect(decor.length, greaterThan(20));
    for (final d in decor) {
      expect(hidesTile(d), isFalse, reason: '${d.sprite} at ${d.x},${d.y}');
    }
  });

  testWidgets('every sprite decodes, and the farm scene really draws them', (tester) async {
    final sprites = await tester.runAsync(Sprites.load);
    expect(sprites, isNotNull);
    for (final n in Sprites.names) {
      expect(sprites![n].width, greaterThan(0), reason: n);
    }
    // All plot/pen layers share one square canvas so they stack exactly.
    for (final n in ['soil_dry', 'soil_wet', 'soil_locked', 'soil_locked_b', 'soil_locked_c', 'soil_next', 'pen', 'crop_corn_3', 'animal_cow']) {
      expect(sprites![n].width, sprites[n].height, reason: n);
      expect(sprites[n].width, sprites['soil_dry'].width, reason: n);
    }

    tester.view.physicalSize = const Size(1179, 2556); // iPhone 15 Pro at 3x
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final api = ApiClient(
      baseUrl: 'http://x',
      client: MockClient((req) async => http.Response.bytes(utf8.encode(req.url.path.endsWith('catalog') ? '[]' : jsonEncode(richFarm())), 200)),
    );
    final key = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: farmTheme(),
      home: RepaintBoundary(key: key, child: FarmScreen(api: api, initial: Farm.fromJson(richFarm()), sprites: sprites)),
    ));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }

    final bytes = await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1);
      return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    });
    // Count distinct colours: a blank or flat scene has a handful, real art has thousands.
    final colours = <int>{};
    for (var i = 0; i < bytes!.lengthInBytes; i += 4 * 7) {
      colours.add(bytes.getUint32(i));
    }
    expect(colours.length, greaterThan(500), reason: 'the scene looks blank');

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the bubble over a pen collects on one\'s own farm and is only a picture at a neighbour\'s', (tester) async {
    for (final own in [true, false]) {
      final plots = <int>[], pens = <int>[];
      final game = FarmGame(onPlotTap: plots.add, onAnimalTap: own ? pens.add : null);
      await tester.pumpWidget(MaterialApp(home: GameWidget(key: ValueKey(own), game: game)));
      await tester.pump(const Duration(milliseconds: 50));
      game.setFarm(Farm.fromJson(richFarm()), 1000);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(game.penCenter(2) + const Offset(36, -70) * game.zoom);
      await tester.pump(const Duration(milliseconds: 50));
      expect((plots, pens).toString(), own ? '([], [2])' : '([], [])');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the coin animation runs to its end without errors', (tester) async {
    final sprites = (await tester.runAsync(Sprites.load))!; // without sprites the coins draw nothing
    final game = FarmGame(onPlotTap: (_) {})..sprites = sprites;
    await tester.pumpWidget(MaterialApp(home: GameWidget(game: game)));
    await tester.pump();
    game
      ..setFarm(Farm.fromJson(richFarm()), 1000)
      ..celebratePlot(0, 20);
    for (var i = 0; i < 90; i++) {
      await tester.pump(const Duration(milliseconds: 17));
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  // SCREENSHOT_DIR=/some/dir flutter test test/scene_test.dart: real screens to look at.
  final dir = Platform.environment['SCREENSHOT_DIR'];
  testWidgets('screenshots', skip: dir == null, (tester) async {
    final sprites = (await tester.runAsync(Sprites.load))!;
    await tester.runAsync(() async {
      final nunito = FontLoader('Nunito');
      for (final w in [700, 900]) {
        nunito.addFont(rootBundle.load('assets/fonts/Nunito-$w.ttf'));
      }
      await nunito.load();
      await (FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    });
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final key = GlobalKey();

    Future<void> shoot(String name, Size size, Widget home, {Future<void> Function()? act, int after = 13, double text = 1}) async {
      tester.view
        ..physicalSize = size * 3
        ..devicePixelRatio = 3
        ..padding = FakeViewPadding(top: (size.height > 700 ? 54 : 20) * 3, bottom: (size.height > 700 ? 34 : 0) * 3);
      tester.platformDispatcher.textScaleFactorTestValue = text;
      await tester.pumpWidget(RepaintBoundary(key: key, child: MaterialApp(debugShowCheckedModeBanner: false, theme: farmTheme(), home: home)));
      Future<void> settle([int frames = 13]) async {
        await tester.pump(Duration(milliseconds: frames < 13 ? 100 : 400)); // let a sheet open first
        await tester.pump();
        await tester.runAsync(() => precacheImage(const AssetImage('assets/sprites/ground_grass.png'), tester.element(find.byType(Scaffold).first)));
        for (final e in find.byType(Image).evaluate().toList()) {
          await tester.runAsync(() => precacheImage((e.widget as Image).image, e));
        }
        for (var i = 4; i < frames; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      await settle();
      if (act != null) {
        await act();
        await settle(after);
      }
      await tester.runAsync(() async {
        final image = await (key.currentContext!.findRenderObject() as RenderRepaintBoundary).toImage(pixelRatio: 3);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('$dir/$name.png').writeAsBytes(png!.buffer.asUint8List());
      });
      await tester.pumpWidget(const SizedBox());
    }

    const crops = [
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
    const kinds = [
      {'id': 'chicken', 'name': 'Курица', 'price': 100, 'produceSeconds': 600, 'product': 'Яйца', 'value': 40, 'xp': 8, 'unlockLevel': 1},
      {'id': 'sheep', 'name': 'Овца', 'price': 400, 'produceSeconds': 1800, 'product': 'Шерсть', 'value': 140, 'xp': 25, 'unlockLevel': 3},
      {'id': 'cow', 'name': 'Корова', 'price': 900, 'produceSeconds': 3600, 'product': 'Молоко', 'value': 300, 'xp': 50, 'unlockLevel': 5},
    ];
    Map<String, dynamic> grown(int plots) {
      const stages = [(900, 960), (700, 1200), (400, 1150), (100, 900)];
      return {
        ...richFarm(),
        'level': 12,
        'xp': 6400,
        'plots': [
          for (var i = 0; i < 24; i++)
            {...plotJson(i, crop: i < plots ? Sprites.cropIds[i * 2 % 9] : null, planted: stages[i * 3 % 4].$1, ready: stages[i * 3 % 4].$2), 'unlocked': i < plots},
        ],
      };
    }

    const social = {
      'dog': false, 'dogPrice': 1000, 'dogUnlockLevel': 3, 'unreadEvents': 4, 'friendRequests': 2,
      'daily': {'day': 3, 'coins': 100, 'available': false, 'nextAt': 9000},
    };
    const gift = {'daily': {'day': 3, 'coins': 100, 'available': true, 'nextAt': 900}};
    const phrases = [
      {'id': 'thanks', 'text': 'Спасибо!'}, {'id': 'hello', 'text': 'Привет, сосед!'}, {'id': 'nice', 'text': 'Красивая ферма!'},
      {'id': 'thief', 'text': 'Ах ты вор!'}, {'id': 'revenge', 'text': 'Я ещё вернусь!'}, {'id': 'come', 'text': 'Заходи в гости!'},
      {'id': 'water', 'text': 'Полей мои грядки!'}, {'id': 'sorry', 'text': 'Прости, не удержался!'},
    ];
    final events = [
      for (final (i, kind, who, name, crop, coins, phrase, at, unread) in const [
        (9, 'caught', 2, 'Борис', 'carrot', 13, null, 940, true),
        (8, 'steal', 2, 'Борис', 'carrot', 15, null, 700, true),
        (7, 'steal', 2, 'Борис', 'carrot', 15, null, 690, true),
        (6, 'phrase', 3, 'Тётя Клава', null, null, 'come', 600, true),
        (5, 'water', 3, 'Тётя Клава', 'watermelon', null, null, -3000, false),
        (4, 'steal', 4, 'Дима', 'corn', 100, null, -9000, false),
        (3, 'friend', 4, 'Дима', null, null, null, -200000, false),
      ])
        {'id': i, 'kind': kind, 'actorId': who, 'actorName': name, 'cropId': crop, 'amount': null, 'coins': coins, 'phraseId': phrase, 'at': at, 'unread': unread},
    ];
    final neighbour = {...grown(9), 'name': 'Борис', 'dog': true, 'coins': 0};
    for (final p in neighbour['plots'] as List) {
      (p as Map).addAll(<String, dynamic>{'wateredByMe': p['index'] == 3, 'waterings': p['index'] == 3 ? 1 : 0});
    }
    (neighbour['plots'] as List)[8]['cropId'] = 'watermelon'; // closed below level 9
    (neighbour['plots'] as List)[1]['stolenByMe'] = true;
    final api = ApiClient(
      baseUrl: 'http://x',
      client: MockClient((req) async => http.Response.bytes(
          utf8.encode(jsonEncode(switch (req.url.path) {
            '/catalog' => crops,
            '/animal-catalog' => kinds,
            '/friends' => [
                {'id': 2, 'name': 'Борис', 'level': 7},
                {'id': 3, 'name': 'Тётя Клава', 'level': 12},
                {'id': 4, 'name': 'Дима', 'level': 2},
                {'id': 5, 'name': 'Соня', 'level': 5},
              ],
            '/friend-requests' => [
                {'id': 6, 'name': 'Марина', 'level': 3},
              ],
            '/farm' => {...richFarm(), ...social, 'level': 6},
            '/phrases' => phrases,
            '/events' => events,
            '/friends/2/steal' => {'amount': 0, 'earned': 0, 'xp': 0, 'caught': true, 'fine': 13, 'farm': richFarm()},
            '/friends/2/water' => {'xp': 2, 'farm': neighbour},
            _ => neighbour,
          })),
          200)),
    );
    Widget farm([Map<String, dynamic>? json]) => FarmScreen(api: api, initial: Farm.fromJson({...social, ...(json ?? richFarm())}), sprites: sprites);
    Future<void> pinchOut() async {
      final c = tester.getCenter(gameFinder);
      final a = await tester.startGesture(c - const Offset(170, 0), pointer: 7), b = await tester.startGesture(c + const Offset(170, 0), pointer: 8);
      for (var x = 160.0; x > 40; x -= 10) {
        await a.moveTo(c - Offset(x, 0));
        await b.moveTo(c + Offset(x, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await a.up();
      await b.up();
    }

    const pro = Size(393, 852), se = Size(375, 667), max = Size(430, 932);
    const boris = Friend(id: 2, name: 'Борис', level: 7);
    await shoot('scene', pro, farm());
    await shoot('scene_se', se, farm());
    await shoot('scene_max', max, farm());
    Map<String, dynamic> ripe(int plots) => {
          ...grown(plots),
          'plots': [for (var i = 0; i < 24; i++) {...plotJson(i, crop: i < plots ? Sprites.cropIds[i % 5] : null, planted: 100, ready: 900), 'unlocked': i < plots}],
        };
    await shoot('all_ripe', pro, farm(ripe(6)));
    await shoot('all_ripe_10', pro, farm(ripe(10)));
    for (final (suffix, size) in [('', pro), ('_se', se), ('_max', max)]) {
      await shoot('journal$suffix', size, EventsScreen(api: api, crops: [for (final c in crops) Crop.fromJson(c)], serverNow: () => 1000));
      await shoot('reply$suffix', size, EventsScreen(api: api, crops: const [], serverNow: () => 1000), act: () => tester.tap(find.text('Ответить').first));
      await shoot('gift$suffix', size, farm({...richFarm(), ...gift}));
      await shoot('gift_icon$suffix', size, farm({...richFarm(), ...gift, 'dog': true}), act: () => tester.tap(find.text('Позже')));
      await shoot('dog_buy$suffix', size, farm(), act: () => tester.tapAt(kennelTap(tester)));
      await shoot('bark$suffix', size, farm({...richFarm(), 'dog': true}), act: () => tester.tapAt(kennelTap(tester)));
      for (final (name, plot) in [('friend', null), ('water', 2), ('caught', 0)]) {
        await shoot('$name$suffix', size, FriendFarmScreen(api: api, friend: boris), act: () async {
          gameOf(tester).sprites = sprites;
          await tester.pump(const Duration(milliseconds: 600));
          if (plot != null) await tester.tapAt(plotTap(tester, plot));
        }, after: 5);
      }
    }
    const tiny = Size(320, 568);
    final rich = {...richFarm(), ...social, 'coins': 1234567, 'name': 'Константин'};
    for (final (suffix, size, text) in [('', pro, 1.0), ('_se', se, 1.0), ('_tiny', tiny, 1.0), ('_tiny_large', tiny, 2.0)]) {
      await shoot('million$suffix', size, farm(rich), text: text);
      await shoot('about$suffix', size, farm(rich), text: text, act: () => tester.tap(find.text('Константин')));
      await shoot('requests$suffix', size, FriendsScreen(api: api), text: text);
      await shoot('marks$suffix', size, FriendFarmScreen(api: api, friend: boris), text: text, act: () async => gameOf(tester).sprites = sprites);
    }
    for (final (suffix, size, text) in [('', pro, 1.0), ('_tiny_large', tiny, 2.0)]) {
      await shoot('login$suffix', size, LoginScreen(api: api, saveToken: (_) async {}, onLoggedIn: (_) {}), text: text);
    }
    final json = jsonEncode({'token': 't', 'farm': richFarm()});
    final register = ApiClient(baseUrl: 'http://x', client: MockClient((_) async => http.Response.bytes(utf8.encode(json), 201)));
    for (final (suffix, size, text) in [('', pro, 1.0), ('_tiny_large', tiny, 2.0)]) {
      await shoot('not_saved$suffix', size, LoginScreen(api: register, saveToken: (_) async => throw Exception(), onLoggedIn: (_) {}), text: text,
          act: () => tester.tap(find.text('Начать играть')));
    }
    registerLicenses();
    await shoot('licenses', pro, Builder(builder: (c) => Scaffold(body: TextButton(onPressed: () => showLicenses(c), child: const Text('x')))), act: () async {
      await tester.tap(find.text('x'));
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 1)));
    });
    await shoot('shop_se', se, farm(), act: () => tester.tapAt(plotTap(tester, 5)));
    await shoot('shop_end_se', se, farm({...richFarm(), 'level': 12, 'xp': 6400, 'coins': 99999}), act: () async {
      await tester.tapAt(plotTap(tester, 5));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.drag(find.byType(ListView), const Offset(0, -900));
    });
    await shoot('info', pro, farm(), act: () => tester.tapAt(plotTap(tester, 1)));
    await shoot('info_pen_se', se, farm(), act: () => tester.tapAt(penTap(tester, 1)));
    await shoot('info_top', pro, farm(grown(24)), act: () => tester.tapAt(plotTap(tester, 2)));
    await shoot('zoomed_out', pro, farm(), act: pinchOut);
    await shoot('full', pro, farm(grown(24)));
    await shoot('full_se', se, farm(grown(24)));
    await shoot('shop', pro, farm(), act: () => tester.tapAt(plotTap(tester, 5)));
    await shoot('shop_animals_se', se, farm(), act: () => tester.tapAt(penTap(tester, 3)));
    await shoot('unlock', pro, farm(), act: () => tester.tapAt(plotTap(tester, 6)));
    await shoot('friends', pro, FriendsScreen(api: api));
    await shoot('friends_se', se, FriendsScreen(api: api));
    await shoot('toast', pro, FriendFarmScreen(api: api, friend: boris), act: () async {
      gameOf(tester).sprites = sprites;
      await tester.tapAt(plotTap(tester, 8));
    });
    await shoot('login', pro, LoginScreen(api: api, saveToken: (_) async {}, onLoggedIn: (_) {}));
    await shoot('login_se', se, LoginScreen(api: api, saveToken: (_) async {}, onLoggedIn: (_) {}));
  });
}
