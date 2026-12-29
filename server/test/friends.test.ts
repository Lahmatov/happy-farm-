import { test } from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync } from 'node:fs';
import type { AddressInfo } from 'node:net';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { createApp } from '../src/app.ts';
import { openDb } from '../src/db.ts';
import { Game } from '../src/game.ts';

function setup() {
  let t = 1000;
  const db = openDb(':memory:');
  const game = new Game(db, () => t);
  const player = (name: string) => game.authenticate(game.register(name).token);
  return { db, game, anna: player('Анна'), boris: player('Борис'), advance: (s: number) => { t += s; } };
}
const names = (list: { name: string }[]) => list.map((f) => f.name);

test('no visit and no stealing until the farm owner accepts', () => {
  const { game, anna, boris, advance } = setup();
  game.plant(anna, 0, 'radish');
  advance(60);
  assert.deepEqual(game.requestFriend(boris, 'Анна'), { status: 'sent', friends: [] });
  assert.throws(() => game.steal(boris, anna, 0), /not friends/);
  assert.throws(() => game.friendFarm(boris, anna), /not friends/);
  assert.throws(() => game.friendFarm(anna, boris), /not friends/);
  assert.deepEqual(names(game.friendRequests(anna)), ['Борис']);
  assert.deepEqual(game.friendRequests(boris), []); // the sender cannot accept for the owner
  assert.throws(() => game.acceptFriend(boris, anna), /no such request/);

  assert.deepEqual(names(game.acceptFriend(anna, boris)), ['Борис']);
  assert.deepEqual(names(game.friends(boris)), ['Анна']);
  assert.deepEqual(game.friendRequests(anna), []);
  assert.equal(game.steal(boris, anna, 0).amount, 1);
});

test('declining ends the request without telling anyone they are friends', () => {
  const { game, anna, boris } = setup();
  game.requestFriend(boris, 'Анна');
  assert.deepEqual(game.declineFriend(anna, boris), []);
  assert.throws(() => game.acceptFriend(anna, boris), /no such request/);
  assert.deepEqual(game.friends(boris), []);
});

test('repeated requests and repeated accepts are harmless; two mutual requests make friends', () => {
  const { game, anna, boris } = setup();
  game.requestFriend(boris, 'Анна');
  assert.equal(game.requestFriend(boris, 'Анна').status, 'sent');
  assert.equal(game.friendRequests(anna).length, 1);
  const both = game.requestFriend(anna, 'Борис');
  assert.equal(both.status, 'friends');
  assert.deepEqual(names(both.friends), ['Борис']);
  assert.deepEqual(game.friendRequests(anna), []);
  assert.deepEqual(names(game.acceptFriend(anna, boris)), ['Борис']);
  assert.equal(game.requestFriend(boris, 'Анна').status, 'friends');
  assert.deepEqual(game.friendRequests(anna), []); // friends cannot leave a stray request behind
  assert.throws(() => game.requestFriend(anna, 'анна'), /yourself/);
});

test('removing a friend ends it for both, and coming back needs a new consent', () => {
  const { game, anna, boris } = setup();
  game.requestFriend(boris, 'Анна');
  game.acceptFriend(anna, boris);
  assert.deepEqual(game.removeFriend(anna, boris), []);
  assert.deepEqual(game.friends(boris), []);
  assert.throws(() => game.friendFarm(boris, anna), /not friends/);
  assert.equal(game.requestFriend(boris, 'Анна').status, 'sent');
});

test('friendships made before requests existed survive the migration', () => {
  const path = join(mkdtempSync(join(tmpdir(), 'farm-')), 't.db');
  let db = openDb(path);
  let game = new Game(db);
  const anna = game.authenticate(game.register('Анна').token);
  const boris = game.authenticate(game.register('Борис').token);
  db.exec(`INSERT INTO friends VALUES (${anna}, ${boris}), (${boris}, ${anna});
    DROP TABLE events; DROP TABLE waterings; DROP TABLE recent_actions;
    ALTER TABLE users DROP COLUMN dog; ALTER TABLE users DROP COLUMN events_read_to;
    ALTER TABLE users DROP COLUMN daily_at; ALTER TABLE users DROP COLUMN daily_day;
    DROP TABLE friend_requests; PRAGMA user_version = 3;`); // back to schema version 3
  db.close();
  db = openDb(path);
  game = new Game(db);
  assert.deepEqual(names(game.friends(anna)), ['Борис']);
  assert.equal(game.friendFarm(boris, anna).name, 'Анна');
  assert.deepEqual(game.friendRequests(anna), []);
  db.close();
});

test('friend request routes work over HTTP and need a token', async () => {
  const { game } = setup();
  const [vera, gleb] = ['Вера', 'Глеб'].map((n) => game.register(n));
  const server = createApp(game);
  await new Promise<void>((r) => server.listen(0, r));
  try {
    const { port } = server.address() as AddressInfo;
    const call = async (method: string, path: string, token?: string, body?: unknown) => {
      const res = await fetch(`http://localhost:${port}${path}`, {
        method, body: body && JSON.stringify(body), headers: token ? { authorization: `Bearer ${token}` } : {},
      });
      return { status: res.status, json: await res.json() };
    };
    const accept = `/friend-requests/${gleb.farm.id}/accept`;
    const decline = `/friend-requests/${gleb.farm.id}/decline`;
    const remove = `/friends/${gleb.farm.id}/remove`;
    assert.equal((await call('GET', '/friend-requests')).status, 401);
    for (const path of [accept, decline, remove]) assert.equal((await call('POST', path)).status, 401);

    assert.deepEqual((await call('POST', '/friends', gleb.token, { name: 'вера' })).json, { status: 'sent', friends: [] });
    assert.deepEqual((await call('GET', '/friend-requests', vera.token)).json, [{ id: gleb.farm.id, name: 'Глеб', level: 1 }]);
    assert.deepEqual((await call('POST', decline, vera.token)).json, []);
    assert.equal((await call('POST', accept, vera.token)).status, 404);
    await call('POST', '/friends', gleb.token, { name: 'Вера' });
    assert.deepEqual(names((await call('POST', accept, vera.token)).json), ['Глеб']);
    assert.deepEqual((await call('POST', remove, vera.token)).json, []);
  } finally {
    server.close();
  }
});
