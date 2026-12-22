import type { DatabaseSync } from 'node:sqlite';
import { randomBytes } from 'node:crypto';
import {
  ANIMAL_BY_ID, ANIMAL_SLOTS, ANIMALS, CHEAPEST_SEED_PRICE, CROP_BY_ID, CROPS, PLOT_UNLOCK_PRICE, START_COINS, START_PLOTS, STEAL_MAX_SHARE,
  STEAL_SLICE, TOTAL_PLOTS, levelForXp,
} from './catalog.ts';
import { nameKey } from './db.ts';

export class GameError extends Error {
  status: number;
  constructor(status: number, message: string) {
    super(message);
    this.status = status;
  }
}

interface UserRow { id: number; name: string; token: string; coins: number; xp: number; unlocked_plots: number }
interface PlotRow { idx: number; crop_id: string | null; planted_at: number | null; stolen_share: number }

// Control and invisible characters. U+FE0F is let through because phone keyboards add it to
// emoji; like every invisible character it is ignored when names are compared.
const BAD_NAME_CHARS = /(?!\uFE0F)[\p{Cc}\p{Cf}\p{Cs}\p{Co}\p{Zl}\p{Zp}\p{DI}\u2800]/u;

export class Game {
  private db: DatabaseSync;
  private now: () => number;

  constructor(db: DatabaseSync, now: () => number = () => Math.floor(Date.now() / 1000)) {
    this.db = db;
    this.now = now;
  }

  /** Runs `fn` as one transaction: either all of its writes land or none do. Does not nest. */
  private tx<T>(fn: () => T): T {
    this.db.exec('BEGIN IMMEDIATE');
    try {
      const result = fn();
      this.db.exec('COMMIT');
      return result;
    } catch (e) {
      // On some errors (e.g. disk full) SQLite has already rolled back; keep the original error.
      try { this.db.exec('ROLLBACK'); } catch { /* no transaction left */ }
      throw e;
    }
  }

  /** An exact match wins, so players who shared a key before migration 3 stay reachable. */
  private findByName(name: string) {
    const key = nameKey(name);
    if (!key) return undefined; // an old all-invisible name also has an empty key; "" must not find it
    return this.db.prepare('SELECT id, token, client_id FROM users WHERE name = ? OR name_key = ? ORDER BY name = ? DESC LIMIT 1')
      .get(name, key, name) as { id: number; token: string; client_id: string | null } | undefined;
  }

  /**
   * `clientId` is a random secret the device generates once per sign-up attempt. If the
   * reply was lost and the device retries with the same name and clientId, it gets its own
   * account back; anyone else with that name still gets "name taken".
   */
  register(name: string, clientId?: string) {
    return this.tx(() => {
      name = name.trim().normalize('NFC');
      if (BAD_NAME_CHARS.test(name)) throw new GameError(400, 'name has invisible chars');
      if (nameKey(name).length < 2 || name.length > 20) throw new GameError(400, 'name must be 2-20 chars');
      if (clientId !== undefined && !/^[0-9a-f]{32}$/.test(clientId)) throw new GameError(400, 'bad clientId');
      const existing = this.findByName(name);
      if (existing) {
        if (clientId && existing.client_id === clientId) return { token: existing.token, farm: this.farm(existing.id) };
        throw new GameError(409, 'name taken');
      }
      const token = randomBytes(24).toString('hex');
      const { lastInsertRowid } = this.db
        .prepare('INSERT INTO users (name, token, coins, unlocked_plots, client_id, name_key) VALUES (?, ?, ?, ?, ?, ?)')
        .run(name, token, START_COINS, START_PLOTS, clientId ?? null, nameKey(name));
      const ins = this.db.prepare('INSERT INTO plots (user_id, idx) VALUES (?, ?)');
      for (let i = 0; i < TOTAL_PLOTS; i++) ins.run(lastInsertRowid, i);
      return { token, farm: this.farm(Number(lastInsertRowid)) };
    });
  }

  authenticate(token: string | undefined): number {
    const row = token && (this.db.prepare('SELECT id FROM users WHERE token = ?').get(token) as { id: number } | undefined);
    if (!row) throw new GameError(401, 'unauthorized');
    return row.id;
  }

  private user(id: number): UserRow {
    const u = this.db.prepare('SELECT * FROM users WHERE id = ?').get(id) as UserRow | undefined;
    if (!u) throw new GameError(404, 'user not found');
    return u;
  }

  private plot(userId: number, idx: number): PlotRow {
    const p = this.db.prepare('SELECT idx, crop_id, planted_at, stolen_share FROM plots WHERE user_id = ? AND idx = ?')
      .get(userId, idx) as PlotRow | undefined;
    if (!p) throw new GameError(400, 'bad plot');
    return p;
  }

  private ready(p: PlotRow): boolean {
    if (!p.crop_id || p.planted_at == null) return false;
    return this.now() >= p.planted_at + CROP_BY_ID.get(p.crop_id)!.growSeconds;
  }

  /**
   * No dead end: a player with nothing planted always has enough for the cheapest seed. Not
   * farmable: it tops up to that price, never adds to it, and to fall below it again the
   * player has to spend the coins.
   */
  private topUpForSeed(userId: number): void {
    this.db.prepare(`UPDATE users SET coins = ? WHERE id = ? AND coins < ?
      AND NOT EXISTS (SELECT 1 FROM plots WHERE user_id = users.id AND crop_id IS NOT NULL)`)
      .run(CHEAPEST_SEED_PRICE, userId, CHEAPEST_SEED_PRICE);
  }

  farm(userId: number) {
    this.topUpForSeed(userId); // every reply with a farm comes through here, so nobody can get stuck
    const u = this.user(userId);
    const plots = (this.db.prepare('SELECT idx, crop_id, planted_at, stolen_share FROM plots WHERE user_id = ? ORDER BY idx')
      .all(userId) as unknown as PlotRow[]).map((p) => ({
        index: p.idx,
        unlocked: p.idx < u.unlocked_plots,
        cropId: p.crop_id,
        plantedAt: p.planted_at,
        readyAt: p.crop_id ? p.planted_at! + CROP_BY_ID.get(p.crop_id)!.growSeconds : null,
        ready: this.ready(p),
        stolenShare: p.stolen_share,
      }));
    return {
      id: u.id, name: u.name, coins: u.coins, xp: u.xp, level: levelForXp(u.xp), plots,
      animals: this.animals(userId), animalSlots: ANIMAL_SLOTS,
      plotUnlockPrice: PLOT_UNLOCK_PRICE, serverTime: this.now(),
    };
  }

  private animals(userId: number) {
    const rows = this.db.prepare('SELECT slot, kind, last_collected_at FROM animals WHERE user_id = ? ORDER BY slot')
      .all(userId) as { slot: number; kind: string; last_collected_at: number }[];
    return rows.map((r) => {
      const readyAt = r.last_collected_at + ANIMAL_BY_ID.get(r.kind)!.produceSeconds;
      return { slot: r.slot, kind: r.kind, lastCollectedAt: r.last_collected_at, readyAt, ready: this.now() >= readyAt };
    });
  }

  animalCatalog() {
    return ANIMALS;
  }

  buyAnimal(userId: number, slot: number, kindId: string) {
    return this.tx(() => {
      const u = this.user(userId);
      const kind = ANIMAL_BY_ID.get(kindId);
      if (!kind) throw new GameError(400, 'unknown animal');
      if (slot < 0 || slot >= ANIMAL_SLOTS) throw new GameError(400, 'bad slot');
      if (levelForXp(u.xp) < kind.unlockLevel) throw new GameError(403, 'level too low');
      if (this.db.prepare('SELECT 1 FROM animals WHERE user_id = ? AND slot = ?').get(userId, slot)) {
        throw new GameError(409, 'slot busy');
      }
      if (u.coins < kind.price) throw new GameError(402, 'not enough coins');
      this.db.prepare('UPDATE users SET coins = coins - ? WHERE id = ?').run(kind.price, userId);
      this.db.prepare('INSERT INTO animals VALUES (?, ?, ?, ?)').run(userId, slot, kindId, this.now());
      return this.farm(userId);
    });
  }

  collectAnimal(userId: number, slot: number) {
    return this.tx(() => {
      const u = this.user(userId);
      const row = this.db.prepare('SELECT kind, last_collected_at FROM animals WHERE user_id = ? AND slot = ?')
        .get(userId, slot) as { kind: string; last_collected_at: number } | undefined;
      if (!row) throw new GameError(409, 'no animal here');
      const kind = ANIMAL_BY_ID.get(row.kind)!;
      if (this.now() < row.last_collected_at + kind.produceSeconds) throw new GameError(409, 'not ready');
      this.db.prepare('UPDATE users SET coins = coins + ?, xp = xp + ? WHERE id = ?').run(kind.value, kind.xp, userId);
      this.db.prepare('UPDATE animals SET last_collected_at = ? WHERE user_id = ? AND slot = ?').run(this.now(), userId, slot);
      return {
        earned: kind.value, xp: kind.xp, farm: this.farm(userId),
        levelUp: levelForXp(u.xp + kind.xp) > levelForXp(u.xp),
      };
    });
  }

  catalog() {
    return CROPS;
  }

  plant(userId: number, idx: number, cropId: string) {
    return this.tx(() => {
      const u = this.user(userId);
      const crop = CROP_BY_ID.get(cropId);
      if (!crop) throw new GameError(400, 'unknown crop');
      if (levelForXp(u.xp) < crop.unlockLevel) throw new GameError(403, 'level too low');
      if (idx >= u.unlocked_plots) throw new GameError(403, 'plot locked');
      if (this.plot(userId, idx).crop_id) throw new GameError(409, 'plot busy');
      if (u.coins < crop.seedPrice) throw new GameError(402, 'not enough coins');
      this.db.prepare('UPDATE users SET coins = coins - ? WHERE id = ?').run(crop.seedPrice, userId);
      this.db.prepare('UPDATE plots SET crop_id = ?, planted_at = ?, stolen_share = 0 WHERE user_id = ? AND idx = ?')
        .run(cropId, this.now(), userId, idx);
      return this.farm(userId);
    });
  }

  harvest(userId: number, idx: number) {
    return this.tx(() => {
      const u = this.user(userId);
      const p = this.plot(userId, idx);
      if (!p.crop_id) throw new GameError(409, 'nothing planted');
      if (!this.ready(p)) throw new GameError(409, 'not ready');
      const crop = CROP_BY_ID.get(p.crop_id)!;
      const remaining = Math.floor(crop.yieldCount * (1 - p.stolen_share));
      const earned = remaining * crop.sellPrice;
      this.db.prepare('UPDATE users SET coins = coins + ?, xp = xp + ? WHERE id = ?').run(earned, crop.xp, userId);
      this.db.prepare('UPDATE plots SET crop_id = NULL, planted_at = NULL, stolen_share = 0 WHERE user_id = ? AND idx = ?')
        .run(userId, idx);
      this.db.prepare('DELETE FROM steals WHERE plot_user_id = ? AND plot_idx = ?').run(userId, idx);
      return { earned, xp: crop.xp, farm: this.farm(userId), levelUp: levelForXp(u.xp + crop.xp) > levelForXp(u.xp) };
    });
  }

  steal(thiefId: number, ownerId: number, idx: number) {
    return this.tx(() => {
      if (thiefId === ownerId) throw new GameError(400, 'cannot steal from yourself');
      if (!this.areFriends(thiefId, ownerId)) throw new GameError(403, 'not friends');
      const p = this.plot(ownerId, idx);
      if (!p.crop_id || !this.ready(p)) throw new GameError(409, 'nothing to steal');
      const already = this.db.prepare('SELECT 1 FROM steals WHERE plot_user_id = ? AND plot_idx = ? AND planted_at = ? AND thief_id = ?')
        .get(ownerId, idx, p.planted_at, thiefId);
      if (already) throw new GameError(409, 'already stolen from this plot');
      if (p.stolen_share + STEAL_SLICE > STEAL_MAX_SHARE + 1e-9) throw new GameError(409, 'plot picked clean');
      const crop = CROP_BY_ID.get(p.crop_id)!;
      const amount = Math.max(1, Math.floor(crop.yieldCount * STEAL_SLICE));
      const earned = amount * crop.sellPrice;
      this.db.prepare('UPDATE plots SET stolen_share = stolen_share + ? WHERE user_id = ? AND idx = ?').run(STEAL_SLICE, ownerId, idx);
      this.db.prepare('INSERT INTO steals VALUES (?, ?, ?, ?)').run(ownerId, idx, p.planted_at, thiefId);
      const xp = Math.max(1, Math.floor(crop.xp / 5));
      this.db.prepare('UPDATE users SET coins = coins + ?, xp = xp + ? WHERE id = ?').run(earned, xp, thiefId);
      return { amount, earned, xp, farm: this.farm(thiefId) };
    });
  }

  unlockPlot(userId: number) {
    const u = this.user(userId);
    if (u.unlocked_plots >= TOTAL_PLOTS) throw new GameError(409, 'all plots unlocked');
    if (u.coins < PLOT_UNLOCK_PRICE) throw new GameError(402, 'not enough coins');
    this.db.prepare('UPDATE users SET coins = coins - ?, unlocked_plots = unlocked_plots + 1 WHERE id = ?')
      .run(PLOT_UNLOCK_PRICE, userId);
    return this.farm(userId);
  }

  areFriends(a: number, b: number): boolean {
    return !!this.db.prepare('SELECT 1 FROM friends WHERE user_id = ? AND friend_id = ?').get(a, b);
  }

  /**
   * Asks `friendName` to be friends. They become friends only once the other side agrees:
   * by accepting, or because they had already sent a request of their own.
   */
  requestFriend(userId: number, friendName: string) {
    return this.tx(() => {
      const f = this.findByName(friendName.trim());
      if (!f) throw new GameError(404, 'user not found');
      if (f.id === userId) throw new GameError(400, 'cannot befriend yourself');
      if (this.hasRequest(f.id, userId)) this.befriend(userId, f.id);
      else if (!this.areFriends(userId, f.id)) {
        this.db.prepare('INSERT OR IGNORE INTO friend_requests VALUES (?, ?)').run(userId, f.id);
      }
      return { status: this.areFriends(userId, f.id) ? 'friends' : 'sent', friends: this.friends(userId) };
    });
  }

  private hasRequest(fromId: number, toId: number): boolean {
    return !!this.db.prepare('SELECT 1 FROM friend_requests WHERE from_id = ? AND to_id = ?').get(fromId, toId);
  }

  private deleteRequests(a: number, b: number): void {
    this.db.prepare('DELETE FROM friend_requests WHERE (from_id = ? AND to_id = ?) OR (from_id = ? AND to_id = ?)').run(a, b, b, a);
  }

  private befriend(a: number, b: number): void {
    const ins = this.db.prepare('INSERT OR IGNORE INTO friends VALUES (?, ?)');
    ins.run(a, b);
    ins.run(b, a);
    this.deleteRequests(a, b);
  }

  /** Requests waiting for this player's answer. */
  friendRequests(userId: number) {
    return this.players('SELECT u.id, u.name, u.xp FROM friend_requests r JOIN users u ON u.id = r.from_id WHERE r.to_id = ? ORDER BY u.name', userId);
  }

  acceptFriend(userId: number, fromId: number) {
    return this.tx(() => {
      if (this.hasRequest(fromId, userId)) this.befriend(userId, fromId);
      // Already friends: a repeated tap or a retry after a lost reply, not an error.
      else if (!this.areFriends(userId, fromId)) throw new GameError(404, 'no such request');
      return this.friends(userId);
    });
  }

  declineFriend(userId: number, fromId: number) {
    this.db.prepare('DELETE FROM friend_requests WHERE from_id = ? AND to_id = ?').run(fromId, userId);
    return this.friendRequests(userId);
  }

  removeFriend(userId: number, friendId: number) {
    return this.tx(() => {
      this.db.prepare('DELETE FROM friends WHERE (user_id = ? AND friend_id = ?) OR (user_id = ? AND friend_id = ?)')
        .run(userId, friendId, friendId, userId);
      this.deleteRequests(userId, friendId);
      return this.friends(userId);
    });
  }

  friends(userId: number) {
    return this.players('SELECT u.id, u.name, u.xp FROM friends f JOIN users u ON u.id = f.friend_id WHERE f.user_id = ? ORDER BY u.name', userId);
  }

  private players(sql: string, userId: number) {
    return this.db.prepare(sql).all(userId).map((r: any) => ({ id: r.id, name: r.name, level: levelForXp(r.xp) }));
  }

  friendFarm(userId: number, friendId: number) {
    if (!this.areFriends(userId, friendId)) throw new GameError(403, 'not friends');
    return this.farm(friendId);
  }
}
