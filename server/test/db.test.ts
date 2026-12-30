import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { openDb } from '../src/db.ts';
import { Game } from '../src/game.ts';

test('migrations upgrade a database created before client_id existed, and run once', () => {
  const path = join(mkdtempSync(join(tmpdir(), 'farm-')), 't.db');
  // A v0 database, as shipped before migrations were introduced.
  const old = new DatabaseSync(path);
  old.exec(`CREATE TABLE users (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL UNIQUE,
    token TEXT NOT NULL UNIQUE, coins INTEGER NOT NULL, xp INTEGER NOT NULL DEFAULT 0, unlocked_plots INTEGER NOT NULL);
    INSERT INTO users (name, token, coins, unlocked_plots) VALUES ('Old', 't', 5, 6);`);
  old.close();

  for (let i = 0; i < 2; i++) { // second open must not re-run the migration
    const db = openDb(path);
    const cols = (db.prepare('PRAGMA table_info(users)').all() as { name: string }[]).map((c) => c.name);
    assert.ok(cols.includes('client_id'));
    assert.ok(db.prepare('SELECT 1 FROM animals').all() !== undefined);
    assert.equal((db.prepare('SELECT coins FROM users').get() as { coins: number }).coins, 5);
    assert.equal((db.prepare('PRAGMA user_version').get() as { user_version: number }).user_version, 7);
    db.close();
  }
});

test('migration 3 keeps every player when names already differ only by case', () => {
  const path = join(mkdtempSync(join(tmpdir(), 'farm-')), 't.db');
  // Schema version 2, as on main before name_key existed.
  const old = new DatabaseSync(path);
  old.exec(`CREATE TABLE users (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL UNIQUE,
    token TEXT NOT NULL UNIQUE, coins INTEGER NOT NULL, xp INTEGER NOT NULL DEFAULT 0, unlocked_plots INTEGER NOT NULL, client_id TEXT);
    CREATE TABLE animals (user_id INTEGER NOT NULL REFERENCES users(id), slot INTEGER NOT NULL, kind TEXT NOT NULL,
      last_collected_at INTEGER NOT NULL, PRIMARY KEY (user_id, slot));
    INSERT INTO users (name, token, coins, unlocked_plots) VALUES
      ('анна', 't1', 101, 6), ('Анна', 't2', 102, 6), ('АННА', 't3', 103, 6), ('bob' || char(10), 't4', 104, 6), ('Вера', 't5', 105, 6);
    PRAGMA user_version = 2;`);
  old.close();

  const db = openDb(path);
  const game = new Game(db);
  const names = ['анна', 'Анна', 'АННА', 'bob\n', 'Вера'];
  names.forEach((name, i) => {
    const farm = game.farm(game.authenticate(`t${i + 1}`));
    assert.deepEqual([farm.name, farm.coins], [name, i + 101]);
  });
  // Old twins are still found by their exact name, but nobody can add one more.
  const vera = game.authenticate('t5');
  game.requestFriend(vera, 'АННА');
  assert.deepEqual(game.friendRequests(game.authenticate('t3')).map((f) => f.name), ['Вера']);
  assert.throws(() => game.register('аННа'), /name taken/);
  assert.throws(() => game.register('вера'), /name taken/);
  db.close();
});

test('migration 5 opens a version 4 database without losing anything', () => {
  const path = join(mkdtempSync(join(tmpdir(), 'farm-')), 't.db');
  // Schema version 4, as on main before the neighbours update.
  const old = new DatabaseSync(path);
  old.exec(`CREATE TABLE users (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL UNIQUE, token TEXT NOT NULL UNIQUE,
      coins INTEGER NOT NULL, xp INTEGER NOT NULL DEFAULT 0, unlocked_plots INTEGER NOT NULL, client_id TEXT, name_key TEXT);
    CREATE UNIQUE INDEX users_name_key ON users (name_key);
    CREATE TABLE plots (user_id INTEGER NOT NULL REFERENCES users(id), idx INTEGER NOT NULL, crop_id TEXT, planted_at INTEGER,
      stolen_share REAL NOT NULL DEFAULT 0, PRIMARY KEY (user_id, idx));
    CREATE TABLE steals (plot_user_id INTEGER NOT NULL, plot_idx INTEGER NOT NULL, planted_at INTEGER NOT NULL,
      thief_id INTEGER NOT NULL, PRIMARY KEY (plot_user_id, plot_idx, planted_at, thief_id));
    CREATE TABLE friends (user_id INTEGER NOT NULL REFERENCES users(id), friend_id INTEGER NOT NULL REFERENCES users(id),
      PRIMARY KEY (user_id, friend_id));
    CREATE TABLE animals (user_id INTEGER NOT NULL REFERENCES users(id), slot INTEGER NOT NULL, kind TEXT NOT NULL,
      last_collected_at INTEGER NOT NULL, PRIMARY KEY (user_id, slot));
    CREATE TABLE friend_requests (from_id INTEGER NOT NULL REFERENCES users(id), to_id INTEGER NOT NULL REFERENCES users(id),
      PRIMARY KEY (from_id, to_id));
    INSERT INTO users VALUES (1, 'Анна', 't1', 77, 60, 7, NULL, 'анна'), (2, 'Борис', 't2', 88, 0, 6, NULL, 'борис'), (3, 'Вера', 't3', 99, 0, 6, NULL, 'вера');
    INSERT INTO plots VALUES (1, 0, 'radish', 1000, 0.1), (1, 1, 'wheat', 1000, 0), (1, 2, NULL, NULL, 0);
    INSERT INTO steals VALUES (1, 0, 1000, 2);
    INSERT INTO friends VALUES (1, 2), (2, 1);
    INSERT INTO animals VALUES (1, 0, 'chicken', 1000);
    INSERT INTO friend_requests VALUES (3, 1);
    PRAGMA user_version = 4;`);
  old.close();

  for (let i = 0; i < 2; i++) { // reopening must not repeat the migration
    const db = openDb(path);
    const game = new Game(db, () => 1060);
    const farm = game.farm(game.authenticate('t1'));
    assert.deepEqual([farm.name, farm.coins, farm.xp, farm.plots.length, farm.animals.length], ['Анна', 77, 60, 3, 1]);
    assert.deepEqual([farm.dog, farm.unreadEvents], [false, i]);
    assert.deepEqual(farm.daily, { day: 1, coins: 50, available: true, nextAt: 1060 });
    assert.deepEqual([farm.plots[0].ready, farm.plots[0].stolenShare], [true, 0.1]);
    assert.throws(() => game.steal(2, 1, 0), /already stolen/);
    assert.deepEqual(game.friendRequests(1).map((f) => f.name), ['Вера']);
    if (i === 0) { // a crop planted before the update can be watered, and that survives a restart
      assert.equal(game.water(2, 1, 1).farm.plots[1].readyAt, 1270);
    } else assert.equal(farm.plots[1].readyAt, 1270);
    db.close();
  }
});

test('migration 6 indexes incoming requests and keeps those already waiting', () => {
  const path = join(mkdtempSync(join(tmpdir(), 'farm-')), 't.db');
  let db = openDb(path);
  let game = new Game(db);
  const [anna, boris] = ['Анна', 'Борис'].map((n) => game.register(n).farm.id);
  game.requestFriend(boris, 'Анна');
  db.exec('DROP INDEX friend_requests_to; ALTER TABLE friend_requests DROP COLUMN at; PRAGMA user_version = 5'); // back to schema version 5
  db.close();
  db = openDb(path);
  game = new Game(db);
  assert.equal(game.farm(anna).friendRequests, 1);
  const plan = db.prepare('EXPLAIN QUERY PLAN SELECT COUNT(*) FROM friend_requests WHERE to_id = 1').all() as { detail: string }[];
  assert.match(plan[0].detail, /friend_requests_to/);
  db.close();
});

test('migration 7 gives requests that were already waiting 14 days from the migration', () => {
  const path = join(mkdtempSync(join(tmpdir(), 'farm-')), 't.db');
  let db = openDb(path);
  let t = 1000;
  let game = new Game(db, () => t);
  const [anna, boris] = ['Анна', 'Борис'].map((n) => game.register(n).farm.id);
  game.requestFriend(boris, 'Анна');
  db.exec('ALTER TABLE friend_requests DROP COLUMN at; PRAGMA user_version = 6'); // back to schema version 6
  db.close();

  const before = Math.floor(Date.now() / 1000);
  openDb(path).close();
  const after = Math.floor(Date.now() / 1000);
  db = openDb(path); // opening again must not start the time anew
  game = new Game(db, () => t);
  const { at } = db.prepare('SELECT at FROM friend_requests').get() as { at: number };
  assert.ok(at >= before && at <= after, `${at}`);
  t = at + 14 * 24 * 3600 - 1;
  assert.deepEqual(game.friendRequests(anna).map((f) => f.name), ['Борис']);
  t += 1;
  assert.deepEqual(game.friendRequests(anna), []);
  db.close();
});
