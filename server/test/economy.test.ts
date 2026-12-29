import { test } from 'node:test';
import assert from 'node:assert/strict';
import { CHEAPEST_SEED_PRICE, CROPS, PLOT_UNLOCK_PRICE, STEAL_MAX_SHARE } from '../src/catalog.ts';
import { openDb } from '../src/db.ts';
import { Game } from '../src/game.ts';

const perHour = (value: number, growSeconds: number) => (value * 3600) / growSeconds;
const coins = CROPS.map((c) => perHour(c.yieldCount * c.sellPrice - c.seedPrice, c.growSeconds));
const byTime = [...CROPS].sort((a, b) => a.growSeconds - b.growSeconds);
const xp = byTime.map((c) => perHour(c.xp, c.growSeconds));

test('the catalog is ordered by unlock level', () => {
  for (let i = 1; i < CROPS.length; i++) assert.ok(CROPS[i].unlockLevel >= CROPS[i - 1].unlockLevel, CROPS[i].id);
});

test('the crops of the neighbours update earn what the design says', () => {
  const profit = Object.fromEntries(CROPS.map((c, i) => [c.id, Math.floor(coins[i])]));
  assert.deepEqual([profit.tomato, profit.sunflower, profit.pumpkin, profit.watermelon], [450, 512, 531, 550]);
});

test('each later crop earns more coins per hour, but no more than twice the first', () => {
  for (let i = 1; i < CROPS.length; i++) assert.ok(coins[i] > coins[i - 1], `${CROPS[i].id}: ${coins}`);
  assert.ok(coins.at(-1)! <= 2 * coins[0], `${coins}`);
});

test('short crops give more xp per hour, but no more than five times the longest', () => {
  for (let i = 1; i < byTime.length; i++) assert.ok(xp[i] < xp[i - 1], `${byTime[i].id}: ${xp}`);
  assert.ok(xp[0] <= 5 * xp.at(-1)!, `${xp}`);
});

test('a crop robbed to the limit still pays back its seed', () => {
  for (const c of CROPS) {
    assert.ok(Math.floor(c.yieldCount * (1 - STEAL_MAX_SHARE)) * c.sellPrice >= c.seedPrice, c.id);
  }
});

function setup() {
  let t = 1000;
  const db = openDb(':memory:');
  const game = new Game(db, () => t);
  const a = game.authenticate(game.register('Anna').token);
  const setCoins = (n: number) => db.prepare('UPDATE users SET coins = ? WHERE id = ?').run(n, a);
  return { game, a, setCoins, advance: (s: number) => { t += s; } };
}

test('spending everything on a plot or an animal still leaves enough for a seed', () => {
  const { game, a, setCoins } = setup();
  setCoins(PLOT_UNLOCK_PRICE);
  assert.equal(game.unlockPlot(a).coins, CHEAPEST_SEED_PRICE);
  assert.equal(game.plant(a, 0, 'radish').coins, 0);

  const other = setup();
  other.setCoins(100);
  assert.equal(other.game.buyAnimal(other.a, 0, 'chicken').coins, CHEAPEST_SEED_PRICE);
});

test('a player who was already stuck is helped on the next load', () => {
  const { game, a, setCoins } = setup();
  setCoins(0);
  assert.equal(game.farm(a).coins, CHEAPEST_SEED_PRICE);
});

test('the seed top-up cannot be farmed', () => {
  const { game, a, setCoins, advance } = setup();
  setCoins(0);
  for (let i = 0; i < 5; i++) assert.equal(game.farm(a).coins, CHEAPEST_SEED_PRICE); // reloading adds nothing
  assert.equal(game.plant(a, 0, 'radish').coins, 0);
  assert.equal(game.farm(a).coins, 0); // something is growing: no help
  assert.throws(() => game.plant(a, 1, 'radish'), /not enough coins/);
  advance(60);
  assert.equal(game.farm(a).coins, 0); // ripe but not harvested: still no help
  assert.equal(game.harvest(a, 0).farm.coins, 10); // the harvest only, no bonus on top
});
