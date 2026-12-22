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
    assert.equal((db.prepare('PRAGMA user_version').get() as { user_version: number }).user_version, 4);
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
