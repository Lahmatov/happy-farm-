import { test } from 'node:test';
import assert from 'node:assert/strict';
import type { AddressInfo } from 'node:net';
import { createApp } from '../src/app.ts';
import { CHEAPEST_SEED_PRICE, CROPS, DAILY_COINS, MAX_WATERINGS, PHRASES, xpForLevel } from '../src/catalog.ts';
import { openDb } from '../src/db.ts';
import { Game, GameError } from '../src/game.ts';

const HOUR = 3600;
const CAUGHT = 0.2499;
const LUCKY = 0.25;

function setup() {
  let t = 1000;
  let roll = LUCKY;
  let rolls = 0;
  const db = openDb(':memory:');
  const game = new Game(db, () => t, () => { rolls++; return roll; });
  const token: Record<number, string> = {};
  const player = (name: string, xp = 0) => {
    const r = game.register(name);
    db.prepare('UPDATE users SET xp = ? WHERE id = ?').run(xp, r.farm.id);
    token[r.farm.id] = r.token;
    return r.farm.id;
  };
  const befriend = (a: number, b: number) => {
    game.requestFriend(a, game.farm(b).name);
    game.acceptFriend(b, a);
  };
  const anna = player('Анна', 5000); // level 11: every crop and the dog are open
  const boris = player('Борис');
  befriend(boris, anna);
  game.readEvents(boris, 1e9);
  const clearJournal = () => db.exec('DELETE FROM events');
  clearJournal();
  return {
    db, game, anna, boris, player, befriend, token, clearJournal,
    rolls: () => rolls,
    now: () => t,
    advance: (s: number) => { t += s; },
    setRoll: (r: number) => { roll = r; },
    setCoins: (id: number, coins: number) => db.prepare('UPDATE users SET coins = ? WHERE id = ?').run(coins, id),
    setXp: (id: number, xp: number) => db.prepare('UPDATE users SET xp = ? WHERE id = ?').run(xp, id),
    giveDog: (id: number) => db.prepare('UPDATE users SET dog = 1 WHERE id = ?').run(id),
    totalCoins: () => (db.prepare('SELECT SUM(coins) AS n FROM users').get() as { n: number }).n,
  };
}
const status = (code: number) => (e: unknown) => e instanceof GameError && e.status === code;

// --- journal

test('the owner sees who did what, newest first, with unused fields null', () => {
  const s = setup();
  const { game, anna, boris } = s;
  game.plant(anna, 0, 'radish');
  game.water(boris, anna, 0);
  s.advance(60);
  game.steal(boris, anna, 0);
  game.sendPhrase(boris, anna, 'sorry');
  const base = { actorId: boris, actorName: 'Борис', cropId: null, amount: null, coins: null, phraseId: null, unread: true };
  assert.deepEqual(game.events(anna).map(({ id, ...e }) => e), [
    { ...base, kind: 'phrase', phraseId: 'sorry', at: 1060 },
    { ...base, kind: 'steal', cropId: 'radish', amount: 1, coins: 1, at: 1060 },
    { ...base, kind: 'water', cropId: 'radish', at: 1000 },
  ]);
  assert.deepEqual(game.events(boris), []); // the actor's own journal stays empty
});

test('the player who asked to be friends is told once that the other agreed', () => {
  const { game, anna, player } = setup();
  const vera = player('Вера');
  game.requestFriend(vera, 'Анна');
  assert.deepEqual(game.events(vera), []);
  game.acceptFriend(anna, vera);
  game.acceptFriend(anna, vera); // a retry after a lost reply
  assert.deepEqual(game.events(vera).map((e) => [e.kind, e.actorName]), [['friend', 'Анна']]);
  assert.deepEqual(game.events(anna), []);

  const gleb = player('Глеб');
  game.requestFriend(gleb, 'Вера');
  game.requestFriend(vera, 'Глеб'); // mutual requests count as an answer too
  assert.deepEqual(game.events(gleb).map((e) => [e.kind, e.actorName]), [['friend', 'Вера']]);
});

test('reading up to an id leaves later events unread, and never goes back or ahead', () => {
  const { game, anna, boris, player, befriend } = setup();
  for (const p of ['hello', 'nice', 'come']) game.sendPhrase(boris, anna, p);
  const [third, second] = game.events(anna).map((e) => e.id);
  assert.equal(game.farm(anna).unreadEvents, 3);
  assert.deepEqual(game.readEvents(anna, second), { unreadEvents: 1 });
  assert.deepEqual(game.events(anna).map((e) => e.unread), [true, false, false]);
  assert.deepEqual(game.readEvents(anna, 0), { unreadEvents: 1 });
  assert.deepEqual(game.readEvents(anna, -5), { unreadEvents: 1 });
  assert.deepEqual(game.readEvents(anna, 1e300), { unreadEvents: 0 }); // more than any id
  game.sendPhrase(boris, anna, 'water');
  assert.equal(game.farm(anna).unreadEvents, 1); // the made-up id did not hide the future
  assert.deepEqual(game.readEvents(anna, third), { unreadEvents: 1 });

  // Somebody else's newer event does not count as this player's own.
  const vera = player('Вера');
  befriend(vera, boris);
  game.sendPhrase(boris, vera, 'hello');
  game.readEvents(anna, game.events(vera)[0].id);
  game.sendPhrase(boris, anna, 'thanks');
  assert.equal(game.farm(anna).unreadEvents, 1);
});

test('50 events are kept per player, all are shown, and other journals are not trimmed', () => {
  const { db, game, anna, boris, advance } = setup();
  game.sendPhrase(anna, boris, 'hello'); // the oldest event of all, in the other journal
  for (let i = 0; i < 105; i++) {
    if (i % 10 === 0) advance(HOUR);
    game.sendPhrase(boris, anna, 'hello');
  }
  const stored = db.prepare('SELECT user_id, COUNT(*) AS n FROM events GROUP BY user_id ORDER BY user_id').all().map((r: any) => [r.user_id, r.n]);
  assert.deepEqual(stored, [[anna, 50], [boris, 1]]);
  const shown = game.events(anna);
  assert.equal(shown.length, 50);
  assert.equal(shown[0].id, 107); // after the friendship and Anna's own phrase
  assert.equal(game.farm(anna).unreadEvents, 50);
  assert.deepEqual(game.readEvents(anna, shown[0].id), { unreadEvents: 0 });
});

test('the journal survives the end of a friendship', () => {
  const { game, anna, boris } = setup();
  game.sendPhrase(boris, anna, 'hello');
  game.removeFriend(anna, boris);
  assert.deepEqual(game.events(anna).map((e) => [e.kind, e.actorName, e.unread]), [['phrase', 'Борис', true]]);
  assert.equal(game.farm(anna).unreadEvents, 1);
});

test('the journal shows what the owner really lost, for every crop and every thief', () => {
  for (const crop of CROPS) {
    const { game, anna, player, befriend, setCoins, advance } = setup();
    setCoins(anna, crop.seedPrice);
    game.plant(anna, 0, crop.id);
    advance(crop.growSeconds);
    let taken = 0;
    for (let i = 0; i < 5; i++) {
      const thief = player(`Вор${i}`, 5000);
      befriend(thief, anna);
      const r = game.steal(thief, anna, 0);
      assert.deepEqual([r.caught, r.fine], [false, 0]);
      assert.equal(r.earned, r.amount * crop.sellPrice);
      taken += r.earned;
    }
    const lost = game.events(anna).filter((e) => e.kind === 'steal').reduce((n, e) => n + e.coins, 0);
    const full = crop.yieldCount * crop.sellPrice;
    assert.equal(game.harvest(anna, 0).earned, full - lost, crop.id);
    assert.ok(taken <= lost, `${crop.id}: stealing must not create coins`);
  }
});

// --- dog

test('buying a dog: level, price, only once', () => {
  const { game, db, anna, boris, setCoins } = setup();
  setCoins(boris, 5000);
  assert.throws(() => game.buyDog(boris), status(403));
  db.prepare('UPDATE users SET xp = 200 WHERE id = ?').run(boris); // exactly level 3
  setCoins(boris, 999);
  assert.throws(() => game.buyDog(boris), status(402));
  assert.equal(game.farm(boris).dog, false);
  setCoins(boris, 1500);
  const farm = game.buyDog(boris);
  assert.deepEqual([farm.dog, farm.coins, farm.dogPrice, farm.dogUnlockLevel], [true, 500, 1000, 3]);
  setCoins(boris, 5000);
  assert.throws(() => game.buyDog(boris), status(409)); // a retry does not pay twice
  assert.equal(game.farm(boris).coins, 5000);
  assert.equal(game.friendFarm(anna, boris).dog, true);
});

test('a caught thief takes nothing, pays the owner and has used up the attempt', () => {
  const s = setup();
  const { game, anna, boris } = s;
  s.giveDog(anna);
  s.setXp(boris, 50); // level 2, enough for carrots
  game.plant(anna, 0, 'carrot'); // a slice is 2 carrots, 10 coins
  s.advance(900);
  s.setRoll(CAUGHT);
  const before = { anna: game.farm(anna).coins, total: s.totalCoins() };
  const { farm, ...r } = game.steal(boris, anna, 0);
  assert.deepEqual(r, { amount: 0, earned: 0, xp: 0, caught: true, fine: 10 });
  assert.deepEqual([farm.id, farm.coins, farm.xp], [boris, 190, 50]);
  assert.equal(game.farm(anna).coins, before.anna + 10);
  assert.equal(s.totalCoins(), before.total);
  const [e] = game.events(anna);
  assert.deepEqual([e.kind, e.cropId, e.amount, e.coins], ['caught', 'carrot', null, 10]);
  s.setRoll(LUCKY);
  assert.throws(() => game.steal(boris, anna, 0), status(409));
  assert.equal(game.farm(anna).plots[0].stolenShare, 0);
  assert.equal(game.harvest(anna, 0).earned, 27 * 5);
});

test('the dog catches a quarter of thieves, and only where there is one', () => {
  const s = setup();
  const { game, anna, boris } = s;
  for (const i of [0, 1]) game.plant(anna, i, 'radish');
  s.advance(60);
  s.setRoll(0);
  assert.equal(game.steal(boris, anna, 0).caught, false); // no dog
  assert.throws(() => game.steal(boris, anna, 0), status(409));
  s.giveDog(anna);
  assert.throws(() => game.steal(boris, anna, 2), status(409));
  assert.equal(s.rolls(), 0); // refused attempts are not a gamble
  s.setRoll(LUCKY);
  assert.equal(game.steal(boris, anna, 1).caught, false);
});

test('a fine never takes the last seed money and never creates coins, for every crop', () => {
  for (const crop of CROPS) {
    const slice = Math.floor(crop.yieldCount / 10) * crop.sellPrice;
    for (const coins of [0, 3, CHEAPEST_SEED_PRICE, CHEAPEST_SEED_PRICE + 1, CHEAPEST_SEED_PRICE + slice, 100000]) {
      const s = setup();
      s.giveDog(s.anna);
      s.setCoins(s.anna, crop.seedPrice);
      s.game.plant(s.anna, 0, crop.id);
      s.game.plant(s.boris, 0, 'radish'); // something is growing, so no seed top-up blurs the sum
      s.advance(crop.growSeconds);
      s.setCoins(s.boris, coins);
      s.setXp(s.boris, 5000);
      s.setRoll(CAUGHT);
      const total = s.totalCoins();
      const r = s.game.steal(s.boris, s.anna, 0);
      assert.equal(r.fine, Math.min(slice, Math.max(0, coins - CHEAPEST_SEED_PRICE)), `${crop.id} ${coins}`);
      assert.equal(r.farm.coins, coins - r.fine);
      assert.equal(s.totalCoins(), total);
      assert.equal(s.game.events(s.anna)[0].coins, r.fine);
    }
  }
});

test('a thief takes only crops they could plant; a refusal costs nothing and leaves no trace', () => {
  for (const crop of CROPS.filter((c) => c.unlockLevel > 1)) {
    const s = setup();
    const { game, db, anna, boris } = s;
    s.giveDog(anna);
    s.setCoins(anna, crop.seedPrice);
    game.plant(anna, 0, crop.id);
    s.advance(crop.growSeconds);
    const needed = xpForLevel(crop.unlockLevel - 1);
    s.setXp(boris, needed - 1);
    s.setRoll(CAUGHT);
    const snapshot = () => JSON.stringify(['users', 'plots', 'steals', 'events'].map((table) => db.prepare(`SELECT * FROM ${table}`).all()));
    const before = snapshot();
    assert.throws(() => game.steal(boris, anna, 0), (e: GameError) => e.status === 403 && e.message === 'level too low', crop.id);
    assert.equal(snapshot(), before);
    assert.equal(s.rolls(), 0);
    s.setXp(boris, needed); // the attempt is still there once the level is reached
    s.setRoll(LUCKY);
    assert.ok(game.steal(boris, anna, 0).earned > 0, crop.id);
  }
});

test('a newcomer gets next to nothing by watering and stealing at a rich neighbour', () => {
  const best = CROPS.map((crop) => {
    const s = setup();
    s.db.prepare('UPDATE users SET unlocked_plots = 24 WHERE id = ?').run(s.anna);
    s.setCoins(s.anna, 24 * crop.seedPrice);
    for (let i = 0; i < 24; i++) s.game.plant(s.anna, i, crop.id);
    s.advance(crop.growSeconds * 0.95);
    for (let i = 0; i < 24; i++) s.game.water(s.boris, s.anna, i); // 20 of them paid, and all beds ripen
    for (let i = 0; i < 24; i++) try { s.game.steal(s.boris, s.anna, i); } catch (e) { assert.ok(status(403)(e)); }
    const { coins, xp, level } = s.game.farm(s.boris);
    return [crop.id, coins - 200, xp, level];
  });
  assert.deepEqual(best.slice(0, 2), [['radish', 24, 40, 1], ['wheat', 96, 40, 1]]);
  for (const [id, ...got] of best.slice(2)) assert.deepEqual(got, [0, 20, 1], String(id));
});

test('20 thefts in any 24 hours give xp, over all neighbours together; coins are always paid', () => {
  const s = setup();
  const { game, anna, boris } = s;
  const vera = s.player('Вера', 5000);
  s.befriend(vera, boris);
  s.db.exec('UPDATE users SET unlocked_plots = 24');
  s.setXp(boris, 5000);
  for (const owner of [anna, vera]) for (let i = 0; i < 24; i++) game.plant(owner, i, 'radish');
  s.advance(60);
  s.giveDog(anna);
  s.setRoll(CAUGHT);
  for (const i of [22, 23]) assert.equal(game.steal(boris, anna, i).caught, true); // no xp, so not one of the 20
  s.setRoll(LUCKY);
  for (let i = 0; i < 12; i++) assert.equal(game.steal(boris, anna, i).xp, 1);
  for (let i = 0; i < 8; i++) assert.equal(game.steal(boris, vera, i).xp, 1);
  const before = game.farm(boris);
  const { earned, xp, farm } = game.steal(boris, vera, 8);
  assert.deepEqual([earned, xp, farm.coins - before.coins, farm.xp - before.xp], [1, 0, 1, 0]);
  s.clearJournal();
  game.removeFriend(boris, vera);
  s.befriend(boris, vera);
  assert.equal(game.steal(boris, vera, 9).xp, 0);
  s.advance(24 * HOUR - 1);
  assert.equal(game.steal(boris, vera, 10).xp, 0);
  s.advance(1);
  assert.equal(game.steal(boris, vera, 11).xp, 1);
});

test('stolenByMe: only my own attempts, caught ones too, and only on this planting', () => {
  const s = setup();
  const { game, anna, boris } = s;
  const vera = s.player('Вера');
  s.befriend(vera, anna);
  for (const i of [0, 1, 2]) game.plant(anna, i, 'radish');
  s.advance(60);
  s.giveDog(anna);
  const seen = (who: number) => game.friendFarm(who, anna).plots.slice(0, 3).map((p) => p.stolenByMe);
  assert.deepEqual(seen(boris), [false, false, false]);
  game.steal(boris, anna, 0);
  s.setRoll(CAUGHT);
  game.steal(boris, anna, 1);
  assert.deepEqual(seen(boris), [true, true, false]);
  assert.deepEqual(seen(vera), [false, false, false]);
  assert.ok(!('stolenByMe' in game.farm(anna).plots[0]));
  game.harvest(anna, 0);
  assert.deepEqual(seen(boris), [false, true, false]);
  game.plant(anna, 0, 'radish');
  assert.deepEqual(seen(boris), [false, true, false]);
  assert.equal(game.water(boris, anna, 0).farm.plots[1].stolenByMe, true); // the same farm in every reply
});

// --- watering

test('each watering takes 10% of the full time off, everywhere the time matters', () => {
  const s = setup();
  const { game, anna, boris } = s;
  const helpers = [boris, ...['Вера', 'Глеб', 'Дина'].map((n) => { const p = s.player(n); s.befriend(p, anna); return p; })];
  s.setXp(boris, 5000); // he also steals below
  for (const crop of CROPS) {
    s.setCoins(anna, crop.seedPrice);
    const plantedAt = s.now();
    game.plant(anna, 0, crop.id);
    helpers.slice(0, MAX_WATERINGS).forEach((h, i) => {
      const plot = game.water(h, anna, 0).farm.plots[0];
      assert.deepEqual([plot.waterings, plot.wateredByMe], [i + 1, true]);
      assert.equal(plot.readyAt, plantedAt + crop.growSeconds * (9 - i) / 10, crop.id);
    });
    assert.throws(() => game.water(helpers[3], anna, 0), /watered enough/);
    const seen = game.friendFarm(helpers[3], anna).plots[0];
    assert.deepEqual([seen.waterings, seen.wateredByMe], [3, false]);

    s.advance(crop.growSeconds * 7 / 10 - 1);
    assert.equal(game.farm(anna).plots[0].ready, false);
    assert.throws(() => game.harvest(anna, 0), /not ready/);
    assert.throws(() => game.steal(boris, anna, 0), /nothing to steal/);
    s.advance(1);
    const own = game.farm(anna).plots[0];
    assert.deepEqual([own.ready, own.readyAt, own.plantedAt], [true, s.now(), plantedAt]);
    game.steal(boris, anna, 0);
    game.harvest(anna, 0);
  }
});

test('only a growing plot of a friend, once per helper and planting', () => {
  const s = setup();
  const { game, anna, boris } = s;
  const vera = s.player('Вера');
  game.plant(anna, 0, 'radish');
  assert.throws(() => game.water(vera, anna, 0), status(403));
  assert.throws(() => game.water(anna, anna, 0), status(403));
  assert.throws(() => game.water(boris, anna, 1), status(409)); // empty
  assert.throws(() => game.water(boris, anna, 99), status(400));
  assert.throws(() => game.water(boris, anna, -1), status(400));
  game.water(boris, anna, 0);
  assert.throws(() => game.water(boris, anna, 0), /already watered/);
  game.removeFriend(boris, anna);
  s.befriend(boris, anna);
  assert.throws(() => game.water(boris, anna, 0), /already watered/);
  assert.equal(game.farm(boris).xp, 1); // paid once
  s.advance(54);
  s.befriend(vera, anna);
  assert.throws(() => game.water(vera, anna, 0), status(409)); // ripe
});

test('a new planting starts dry', () => {
  const s = setup();
  const { game, db, anna, boris } = s;
  game.plant(anna, 0, 'radish');
  game.water(boris, anna, 0);
  s.advance(54);
  game.harvest(anna, 0);
  assert.equal(db.prepare('SELECT * FROM waterings').all().length, 0);
  assert.equal(game.friendFarm(boris, anna).plots[0].waterings, 0);
  game.plant(anna, 0, 'radish'); // in the same second as the harvest
  const plot = game.friendFarm(boris, anna).plots[0];
  assert.deepEqual([plot.waterings, plot.wateredByMe, plot.readyAt], [0, false, s.now() + 60]);
  assert.equal(game.water(boris, anna, 0).xp, 1);
});

test('a helper earns a tenth of the crop xp, at least 1, and only 1 for a crop they could not plant', () => {
  for (const crop of CROPS) {
    const { game, anna, boris, setCoins, setXp, player, befriend } = setup();
    const needed = crop.unlockLevel === 1 ? 0 : xpForLevel(crop.unlockLevel - 1);
    setXp(boris, needed); // just reached the level
    setCoins(anna, crop.seedPrice);
    game.plant(anna, 0, crop.id);
    const xp = Math.max(1, Math.floor(crop.xp / 10));
    assert.equal(game.water(boris, anna, 0).xp, xp, crop.id);
    assert.equal(game.farm(boris).xp, needed + xp);
    if (needed) {
      const vera = player('Вера', needed - 1);
      befriend(vera, anna);
      assert.equal(game.water(vera, anna, 0).xp, 1, crop.id);
    }
    assert.ok(xp < crop.xp, `${crop.id}: helping pays less than growing it yourself`);
  }
});

test('20 rewarded waterings in any 24 hours, whatever happens to the journal or the friendship', () => {
  const s = setup();
  const { game, db, anna, boris } = s;
  db.prepare('UPDATE users SET unlocked_plots = 24 WHERE id = ?').run(anna);
  s.setCoins(anna, 100000);
  s.setXp(boris, 5000);
  for (let i = 0; i < 24; i++) game.plant(anna, i, 'watermelon');
  for (let i = 0; i < 20; i++) assert.equal(game.water(boris, anna, i).xp, 60);
  s.clearJournal();
  game.removeFriend(boris, anna);
  s.befriend(boris, anna);
  assert.equal(game.water(boris, anna, 20).xp, 0); // allowed, unpaid
  assert.equal(game.friendFarm(boris, anna).plots[20].waterings, 1);
  assert.equal(game.farm(boris).xp, 6200);
  s.advance(HOUR);
  game.sendPhrase(boris, anna, 'hello'); // writes to the same table, must not clear the count
  s.advance(12 * HOUR);
  assert.equal(game.water(boris, anna, 21).xp, 0);

  // The watermelons ripen after 21.6 hours, so take a fresh crop for the edge of the window.
  s.advance(11 * HOUR - 1);
  for (const i of [0, 1]) {
    game.harvest(anna, i);
    game.plant(anna, i, 'corn');
  }
  assert.equal(game.water(boris, anna, 0).xp, 0); // one second short of 24 hours
  s.advance(1);
  assert.equal(game.water(boris, anna, 1).xp, 10);
  game.plant(boris, 0, 'radish');
  assert.equal(game.water(anna, boris, 0).xp, 1); // the limit is personal
});

// --- phrases

test('phrases go to friends only, from the list only', () => {
  const { game, anna, boris, player } = setup();
  assert.deepEqual(game.phrases().map((p) => p.id), ['thanks', 'hello', 'nice', 'thief', 'revenge', 'come', 'water', 'sorry']);
  assert.throws(() => game.sendPhrase(boris, anna, 'my own text'), status(400));
  assert.throws(() => game.sendPhrase(player('Вера'), anna, 'hello'), status(403));
  assert.deepEqual(game.events(anna), []);
  for (const p of PHRASES) assert.deepEqual(game.sendPhrase(boris, anna, p.id), { ok: true });
  assert.deepEqual(game.events(anna).map((e) => e.phraseId).reverse(), PHRASES.map((p) => p.id));
});

test('10 phrases an hour to one friend, whatever happens to the journal or the friendship', () => {
  const s = setup();
  const { game, anna, boris } = s;
  const vera = s.player('Вера');
  s.befriend(vera, boris);
  for (let i = 0; i < 10; i++) game.sendPhrase(boris, anna, 'hello');
  s.clearJournal();
  game.removeFriend(boris, anna);
  s.befriend(boris, anna);
  assert.throws(() => game.sendPhrase(boris, anna, 'hello'), status(429));
  assert.deepEqual(game.sendPhrase(boris, vera, 'hello'), { ok: true }); // another friend
  assert.deepEqual(game.sendPhrase(anna, boris, 'hello'), { ok: true }); // the other direction
  s.advance(HOUR - 1);
  assert.throws(() => game.sendPhrase(boris, anna, 'hello'), status(429));
  s.advance(1);
  assert.deepEqual(game.sendPhrase(boris, anna, 'hello'), { ok: true });
});

// --- daily gift

test('seven gifts in a row, then from the start; a repeated claim pays nothing', () => {
  const { game, boris, advance, now } = setup();
  assert.deepEqual(game.farm(boris).daily, { day: 1, coins: 50, available: true, nextAt: now() });
  for (let i = 0; i < 8; i++) {
    const before = game.farm(boris).coins;
    const r = game.claimDaily(boris);
    assert.deepEqual([r.day, r.coins], [(i % 7) + 1, DAILY_COINS[i % 7]]);
    assert.equal(r.farm.coins, before + r.coins);
    const next = (i + 1) % 7;
    assert.deepEqual(r.farm.daily, { day: next + 1, coins: DAILY_COINS[next], available: false, nextAt: now() + 20 * HOUR });
    assert.throws(() => game.claimDaily(boris), status(409));
    advance(20 * HOUR - 1);
    assert.throws(() => game.claimDaily(boris), status(409));
    assert.equal(game.farm(boris).coins, before + r.coins);
    advance(1);
  }
});

test('the run continues at exactly 48 hours and restarts after that', () => {
  const { game, boris, advance } = setup();
  game.claimDaily(boris);
  advance(48 * HOUR);
  assert.equal(game.claimDaily(boris).day, 2);
  advance(48 * HOUR + 1);
  assert.deepEqual([game.farm(boris).daily.day, game.farm(boris).daily.available], [1, true]);
  assert.equal(game.claimDaily(boris).day, 1);
  advance(20 * HOUR);
  assert.equal(game.claimDaily(boris).day, 2);
});

// --- privacy, transactions, HTTP

test("a neighbour's farm does not show coins, gift or unread events", () => {
  const { game, anna, boris } = setup();
  game.plant(anna, 0, 'radish');
  for (const farm of [game.friendFarm(boris, anna), game.water(boris, anna, 0).farm]) {
    assert.equal(farm.id, anna);
    assert.equal(farm.coins, 0);
    assert.equal(farm.dog, false);
    for (const key of ['daily', 'unreadEvents', 'friendRequests', 'token']) assert.ok(!(key in farm), key);
  }
  assert.equal(game.farm(anna).coins, 195); // the zero is only in the reply
});

test('a failure in the middle of a new operation leaves nothing half-done', () => {
  const s = setup();
  const { db, game, anna, boris } = s;
  for (const i of [0, 1, 2]) game.plant(anna, i, 'radish');
  s.advance(60);
  game.plant(anna, 3, 'radish');
  s.setCoins(anna, 5000);
  s.giveDog(anna);
  s.setRoll(CAUGHT);
  const vera = s.player('Вера');
  game.requestFriend(vera, 'Анна');
  const gleb = s.player('Глеб');
  game.requestFriend(gleb, 'Анна');
  const tables = ['users', 'plots', 'steals', 'friends', 'friend_requests', 'events', 'waterings', 'recent_actions'];
  const snapshot = () => JSON.stringify(tables.map((table) => db.prepare(`SELECT * FROM ${table}`).all()));
  const cases: [string, string, () => unknown][] = [
    ['caught', 'INSERT ON events', () => game.steal(boris, anna, 0)],
    ['water', 'INSERT ON events', () => game.water(boris, anna, 3)],
    ['sendPhrase', 'INSERT ON events', () => game.sendPhrase(boris, anna, 'hello')],
    ['acceptFriend', 'INSERT ON events', () => game.acceptFriend(anna, vera)],
    ['declineFriend', 'INSERT ON recent_actions', () => game.declineFriend(anna, gleb)],
    ['harvest', 'DELETE ON waterings', () => { s.advance(60); return game.harvest(anna, 3); }],
  ];
  for (const [name, when, run] of cases) {
    const before = snapshot();
    db.exec(`CREATE TRIGGER boom BEFORE ${when} BEGIN SELECT RAISE(ABORT, 'boom'); END`);
    assert.throws(run, /boom/, name);
    db.exec('DROP TRIGGER boom');
    assert.equal(snapshot(), before, name);
    run(); // and the player can simply try again
  }

  // One UPDATE each; the transaction covers the reply too: a farm that cannot be built is not paid for.
  db.prepare('UPDATE users SET dog = 0 WHERE id = ?').run(anna);
  for (const run of [() => game.unlockPlot(anna), () => game.buyDog(anna), () => game.claimDaily(anna)]) {
    const before = snapshot();
    db.exec('ALTER TABLE animals RENAME TO gone');
    assert.throws(run, /animals/);
    db.exec('ALTER TABLE gone RENAME TO animals');
    assert.equal(snapshot(), before);
    run();
  }
});

test('the new routes work over HTTP, need a token and reject bad input', async () => {
  const s = setup();
  const { game, anna, boris } = s;
  s.setCoins(anna, 2000);
  game.plant(anna, 0, 'radish');
  const server = createApp(game);
  await new Promise<void>((r) => server.listen(0, r));
  try {
    const { port } = server.address() as AddressInfo;
    const call = async (method: string, path: string, who?: number, body?: unknown) => {
      const res = await fetch(`http://localhost:${port}${path}`, {
        method, body: body === undefined ? undefined : JSON.stringify(body), headers: who ? { authorization: `Bearer ${s.token[who]}` } : {},
      });
      return { status: res.status, json: await res.json() as any };
    };
    const water = `/friends/${anna}/water`;
    const phrase = `/friends/${anna}/phrase`;

    assert.equal((await call('GET', '/events')).status, 401);
    for (const [path, body] of [['/events/read', { upTo: 1 }], ['/dog/buy', {}], ['/daily/claim', {}], [water, { plot: 0 }], [phrase, { phraseId: 'hello' }]] as const) {
      assert.equal((await call('POST', path, undefined, body)).status, 401, path);
      assert.equal((await call('POST', path, boris, [])).status, 400, path);
    }
    for (const upTo of [undefined, '1', 1.5, null]) assert.equal((await call('POST', '/events/read', anna, { upTo })).status, 400);
    for (const plot of [undefined, '0', 0.5, 99, 1e300]) assert.equal((await call('POST', water, boris, { plot })).status, 400);
    assert.equal((await call('POST', phrase, boris, {})).status, 400);
    for (const plot of ['6', 6.5, null, -1]) assert.equal((await call('POST', '/unlock-plot', anna, { plot })).status, 400);
    assert.equal((await call('POST', '/unlock-plot', anna, { plot: 7 })).status, 409);
    for (let i = 0; i < 2; i++) { // the second one is a retry
      const { status: code, json } = await call('POST', '/unlock-plot', anna, { plot: 6 });
      assert.deepEqual([code, json.coins, json.plots[6].unlocked, json.plots[7].unlocked], [200, 1495, true, false]);
    }

    assert.deepEqual((await call('GET', '/phrases')).json[0], { id: 'thanks', text: 'Спасибо!' });
    const watered = await call('POST', water, boris, { plot: 0 });
    assert.deepEqual([watered.status, watered.json.xp, watered.json.farm.id, watered.json.farm.plots[0].wateredByMe], [200, 1, anna, true]);
    assert.equal((await call('POST', water, boris, { plot: 0 })).status, 409);
    assert.deepEqual((await call('POST', phrase, boris, { phraseId: 'hello' })).json, { ok: true });
    const events = (await call('GET', '/events', anna)).json;
    assert.deepEqual(events.map((e: any) => e.kind), ['phrase', 'water']);
    assert.deepEqual((await call('POST', '/events/read', anna, { upTo: events[0].id })).json, { unreadEvents: 0 });
    assert.equal((await call('POST', '/dog/buy', anna)).json.dog, true);
    assert.equal((await call('POST', '/dog/buy', anna)).status, 409);
    const gift = await call('POST', '/daily/claim', anna);
    assert.deepEqual([gift.json.coins, gift.json.day, gift.json.farm.daily.available], [50, 1, false]);
    assert.equal((await call('POST', '/daily/claim', anna)).status, 409);
    const visit = (await call('GET', `/friends/${anna}/farm`, boris)).json;
    assert.deepEqual([visit.dog, visit.coins, visit.daily, visit.unreadEvents], [true, 0, undefined, undefined]);
    s.advance(60);
    s.setRoll(CAUGHT);
    const caught = (await call('POST', `/friends/${anna}/steal`, boris, { plot: 0 })).json;
    assert.deepEqual([caught.caught, caught.fine, caught.amount], [true, 1, 0]);
    for (let i = 0; i < 9; i++) await call('POST', phrase, boris, { phraseId: 'hello' });
    assert.equal((await call('POST', phrase, boris, { phraseId: 'hello' })).status, 429);
  } finally {
    server.close();
  }
});
