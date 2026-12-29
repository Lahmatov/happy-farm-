import { test } from 'node:test';
import assert from 'node:assert/strict';
import { openDb } from '../src/db.ts';
import { Game, GameError } from '../src/game.ts';

function setup() {
  let t = 1000;
  const game = new Game(openDb(':memory:'), () => t);
  return { game, advance: (s: number) => { t += s; } };
}
const id = (g: Game, token: string) => g.authenticate(token);
const befriend = (g: Game, a: number, b: number) => {
  g.requestFriend(a, g.farm(b).name);
  g.acceptFriend(b, a);
};

test('plant, wait, harvest pays coins and xp', () => {
  const { game, advance } = setup();
  const a = id(game, game.register('Anna').token);
  game.plant(a, 0, 'radish');
  assert.throws(() => game.harvest(a, 0), /not ready/);
  advance(60);
  const r = game.harvest(a, 0);
  assert.equal(r.earned, 10);
  assert.equal(r.farm.coins, 200 - 5 + 10);
  assert.equal(r.farm.xp, 2);
});

test('cannot plant on locked plot, busy plot, or without coins', () => {
  const { game } = setup();
  const a = id(game, game.register('Anna').token);
  assert.throws(() => game.plant(a, 6, 'radish'), /locked/);
  game.plant(a, 0, 'radish');
  assert.throws(() => game.plant(a, 0, 'radish'), /busy/);
  assert.throws(() => game.plant(a, 1, 'carrot'), /level/);
});

test('stealing needs friendship, once per thief, capped at 50%', () => {
  const { game, advance } = setup();
  const a = id(game, game.register('Anna').token);
  const b = id(game, game.register('Boris').token);
  game.plant(a, 0, 'radish');
  advance(60);
  assert.throws(() => game.steal(b, a, 0), /not friends/);
  befriend(game, b, a);
  const s = game.steal(b, a, 0);
  assert.equal(s.amount, 1);
  assert.throws(() => game.steal(b, a, 0), /already stolen/);
  // owner harvests the remainder: 10 * (1 - 0.1) = 9
  assert.equal(game.harvest(a, 0).earned, 9);
});

test('cap on total stolen share', () => {
  const { game, advance } = setup();
  const a = id(game, game.register('Anna').token);
  game.plant(a, 0, 'radish');
  advance(60);
  let stolen = 0;
  for (let i = 0; i < 8; i++) {
    const t = id(game, game.register(`Thief${i}`).token);
    befriend(game, t, a);
    try { game.steal(t, a, 0); stolen++; } catch (e) { assert.ok(e instanceof GameError); }
  }
  assert.equal(stolen, 5);
});

test('unlock plot costs coins', () => {
  const { game } = setup();
  const a = id(game, game.register('Anna').token);
  assert.throws(() => game.unlockPlot(a), /not enough coins/);
});

test('unlocking a named plot can be retried; without a name the next one is bought, as before', () => {
  const db = openDb(':memory:');
  const game = new Game(db);
  const a = id(game, game.register('Anna').token);
  const owned = (f: { plots: { unlocked: boolean }[] }) => f.plots.filter((p) => p.unlocked).length;
  assert.equal(game.unlockPlot(a, 0).coins, 200); // owned: no charge, and no need to have the money
  assert.throws(() => game.unlockPlot(a, 6), /not enough coins/);
  db.prepare('UPDATE users SET coins = 20000').run();
  assert.throws(() => game.unlockPlot(a, 7), (e: GameError) => e.status === 409);
  for (let i = 0; i < 2; i++) {
    const farm = game.unlockPlot(a, 6);
    assert.deepEqual([owned(farm), farm.coins], [7, 19500]);
  }
  for (let n = 8; n <= 24; n++) assert.equal(owned(game.unlockPlot(a)), n);
  assert.equal(game.unlockPlot(a, 23).coins, 11000);
  for (const beyond of [undefined, 24, 25]) assert.throws(() => game.unlockPlot(a, beyond), (e: GameError) => e.status === 409);
});

test('farm tells the client the plot unlock price', () => {
  const { game } = setup();
  const a = id(game, game.register('Anna').token);
  assert.equal(game.farm(a).plotUnlockPrice, 500);
});

const CID = 'a'.repeat(32);

test('retrying register with the same clientId returns the same account', () => {
  const { game } = setup();
  const first = game.register('Anna', CID);
  const retry = game.register('Anna', CID);
  assert.equal(retry.token, first.token);
  assert.equal(retry.farm.id, first.farm.id);
});

test('register with another clientId, or none, is still "name taken"', () => {
  const { game } = setup();
  game.register('Anna', CID);
  assert.throws(() => game.register('Anna', 'b'.repeat(32)), /name taken/);
  assert.throws(() => game.register('Anna'), /name taken/);
});

test('a malformed clientId is rejected', () => {
  const { game } = setup();
  assert.throws(() => game.register('Anna', 'short'), /bad clientId/);
});

test('names that differ only by case, width, Unicode form or spacing are the same name', () => {
  const { game } = setup();
  for (const [taken, twin] of [
    ['alice', 'Alice'], ['Анна', 'аННА'], ['Чай', 'Чаи\u0306'], ['Bob', 'Ｂｏｂ'], ['Дед Мороз', 'дед  мороз'], ['Лиса❤', 'лиса❤\uFE0F'],
    ['Май', 'Маи\uFE0F\u0306'], ['Фёдор', 'Фе\uFE0F\u0308дор'],
  ]) {
    game.register(taken);
    assert.throws(() => game.register(twin), /name taken/, twin);
  }
  assert.equal(game.register('Алиса').farm.name, 'Алиса'); // the case the player typed is kept
});

test('control and invisible characters in a name are rejected, emoji are fine', () => {
  const { game } = setup();
  for (const bad of ['a\nb', 'a\tb', 'a\0b', 'ab\u200B', 'a\u200Db', '\u202Eabc', 'a\u00ADb', 'a\u2028b', '\u3164\u3164', '\u2800\u2800', 'a\uD800b']) {
    assert.throws(() => game.register(bad), /invisible chars/, JSON.stringify(bad));
  }
  assert.throws(() => game.register('\uFE0F\uFE0F'), /2-20 chars/); // nothing visible in it
  assert.equal(game.register('Лиса ❤\uFE0F🦊').farm.name, 'Лиса ❤\uFE0F🦊');
});

test('a friend is found whatever the case of the typed name', () => {
  const { game } = setup();
  game.register('Анна');
  const b = id(game, game.register('Борис').token);
  assert.equal(game.requestFriend(b, ' анна ').status, 'sent');
});

test('an empty or invisible name finds nobody, not even an old player with an invisible name', () => {
  const db = openDb(':memory:');
  const game = new Game(db);
  const b = id(game, game.register('Борис').token);
  // As migration 3 leaves a player who registered such a name before it was forbidden.
  db.exec("INSERT INTO users (name, token, coins, unlocked_plots, name_key) VALUES (char(8203, 8203), 't', 5, 6, '')");
  for (const name of ['', '  ', '\u200B', '\u200B\u200B']) {
    assert.throws(() => game.requestFriend(b, name), (e: GameError) => e.status === 404, JSON.stringify(name));
  }
});

test('a failure in the middle of an operation leaves nothing half-done', () => {
  let t = 1000;
  const db = openDb(':memory:');
  const game = new Game(db, () => t);
  const a = id(game, game.register('Anna').token);
  const b = id(game, game.register('Boris').token);
  const c = id(game, game.register('Clara').token);
  befriend(game, b, a);
  game.requestFriend(c, 'Anna');
  game.plant(a, 0, 'radish');
  game.buyAnimal(a, 0, 'chicken');
  t += 600;
  const snapshot = () => JSON.stringify(['users', 'plots', 'animals', 'steals', 'friends', 'friend_requests'].map((table) => db.prepare(`SELECT * FROM ${table}`).all()));

  // Each trigger breaks a later write of the operation, after an earlier one has succeeded.
  const cases: [string, string, () => unknown][] = [
    ['register', 'INSERT ON plots WHEN NEW.idx = 23', () => game.register('Dora')],
    ['plant', 'UPDATE ON plots', () => game.plant(a, 1, 'radish')],
    ['steal', 'UPDATE ON users', () => game.steal(b, a, 0)],
    ['harvest', 'UPDATE ON plots', () => game.harvest(a, 0)],
    ['buyAnimal', 'INSERT ON animals', () => game.buyAnimal(b, 0, 'chicken')],
    ['collectAnimal', 'UPDATE ON animals', () => game.collectAnimal(a, 0)],
    ['acceptFriend', 'DELETE ON friend_requests', () => game.acceptFriend(a, c)],
    ['removeFriend', `DELETE ON friends WHEN OLD.user_id = ${b}`, () => game.removeFriend(a, b)],
  ];
  for (const [name, when, run] of cases) {
    const before = snapshot();
    db.exec(`CREATE TRIGGER boom BEFORE ${when} BEGIN SELECT RAISE(ABORT, 'boom'); END`);
    assert.throws(run, /boom/, name);
    db.exec('DROP TRIGGER boom');
    assert.equal(snapshot(), before, name);
    run(); // and the player can simply try again
  }
});
