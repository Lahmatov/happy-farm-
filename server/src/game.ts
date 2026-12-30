import type { DatabaseSync } from 'node:sqlite';
import { randomBytes } from 'node:crypto';
import {
  ANIMAL_BY_ID, ANIMAL_SLOTS, ANIMALS, CHEAPEST_SEED_PRICE, CROP_BY_ID, CROPS, DAILY_COINS, DAILY_STREAK_ENDS, DAILY_WAIT,
  DOG_CATCH_CHANCE, DOG_PRICE, DOG_UNLOCK_LEVEL, MAX_PENDING_REQUESTS, MAX_WATERINGS, PHRASES, PHRASES_PER_HOUR, PLOT_UNLOCK_PRICE, REQUEST_EXPIRES, START_COINS, START_PLOTS,
  STEAL_MAX_SHARE, STEAL_SLICE, STEAL_XP_PER_DAY, TOTAL_PLOTS, WATER_SHARE, WATER_XP_PER_DAY, levelForXp, type Crop,
} from './catalog.ts';
import { nameKey } from './db.ts';
import { Journal } from './journal.ts';

export class GameError extends Error {
  status: number;
  constructor(status: number, message: string) {
    super(message);
    this.status = status;
  }
}

interface UserRow {
  id: number; name: string; token: string; coins: number; xp: number; unlocked_plots: number;
  dog: number; daily_at: number | null; daily_day: number;
}
interface PlotRow { idx: number; crop_id: string | null; planted_at: number | null; stolen_share: number; waterings: number }

// Waterings are counted for the current planting only, so a new planting starts from zero.
const SELECT_PLOTS = `SELECT idx, crop_id, planted_at, stolen_share, (SELECT COUNT(*) FROM waterings w
  WHERE w.plot_user_id = plots.user_id AND w.plot_idx = plots.idx AND w.planted_at = plots.planted_at) AS waterings
  FROM plots WHERE user_id = ?`;

const HOUR = 3600;
const DAY = 24 * HOUR;

/** What is left of a crop for its owner once `stolenShare` of it is gone. */
const unitsLeft = (crop: Crop, stolenShare: number) => Math.floor(crop.yieldCount * (1 - stolenShare));

// Control and invisible characters. U+FE0F is let through because phone keyboards add it to
// emoji; like every invisible character it is ignored when names are compared.
const BAD_NAME_CHARS = /(?!\uFE0F)[\p{Cc}\p{Cf}\p{Cs}\p{Co}\p{Zl}\p{Zp}\p{DI}\u2800]/u;

export class Game {
  private db: DatabaseSync;
  private now: () => number;
  private random: () => number;
  private journal: Journal;

  /** `random` returns [0, 1), like Math.random; tests pass their own. */
  constructor(db: DatabaseSync, now: () => number = () => Math.floor(Date.now() / 1000), random: () => number = Math.random) {
    this.db = db;
    this.now = now;
    this.random = random;
    this.journal = new Journal(db);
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
   * `beforeCreate` runs only when a new account is about to be made, and may refuse it by throwing.
   */
  register(name: string, clientId?: string, beforeCreate = () => {}) {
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
      beforeCreate();
      const token = randomBytes(24).toString('hex');
      const { lastInsertRowid } = this.db
        .prepare('INSERT INTO users (name, token, coins, unlocked_plots, client_id, name_key) VALUES (?, ?, ?, ?, ?, ?)')
        .run(name, token, START_COINS, START_PLOTS, clientId ?? null, nameKey(name));
      const ins = this.db.prepare('INSERT INTO plots (user_id, idx) VALUES (?, ?)');
      for (let i = 0; i < TOTAL_PLOTS; i++) ins.run(lastInsertRowid, i);
      return { token, farm: this.farm(Number(lastInsertRowid)) };
    });
  }

  findByToken(token: string | undefined): number | undefined {
    if (!token) return undefined;
    return (this.db.prepare('SELECT id FROM users WHERE token = ?').get(token) as { id: number } | undefined)?.id;
  }

  authenticate(token: string | undefined): number {
    const id = this.findByToken(token);
    if (id === undefined) throw new GameError(401, 'unauthorized');
    return id;
  }

  private user(id: number): UserRow {
    const u = this.db.prepare('SELECT * FROM users WHERE id = ?').get(id) as UserRow | undefined;
    if (!u) throw new GameError(404, 'user not found');
    return u;
  }

  private plot(userId: number, idx: number): PlotRow {
    const p = this.db.prepare(`${SELECT_PLOTS} AND idx = ?`).get(userId, idx) as PlotRow | undefined;
    if (!p) throw new GameError(400, 'bad plot');
    return p;
  }

  /** When the crop is ripe, waterings included; null on an empty plot. */
  private readyAt(p: PlotRow): number | null {
    if (!p.crop_id || p.planted_at == null) return null;
    return p.planted_at + Math.round(CROP_BY_ID.get(p.crop_id)!.growSeconds * (1 - WATER_SHARE * p.waterings));
  }

  private ready(p: PlotRow): boolean {
    const readyAt = this.readyAt(p);
    return readyAt !== null && this.now() >= readyAt;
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
    this.topUpForSeed(userId); // every reply with the player's own farm comes through here, so nobody can get stuck
    const u = this.user(userId);
    return {
      ...this.publicFarm(u), plots: this.plots(u).map((p) => this.plotView(u, p)), coins: u.coins,
      dogPrice: DOG_PRICE, dogUnlockLevel: DOG_UNLOCK_LEVEL, unreadEvents: this.journal.unread(userId), daily: this.daily(u),
      friendRequests: this.countRequests('to_id', userId),
    };
  }

  /** The part of a farm that neighbours may see too. Anything private belongs in `farm`. */
  private publicFarm(u: UserRow) {
    return {
      id: u.id, name: u.name, xp: u.xp, level: levelForXp(u.xp), dog: !!u.dog,
      animals: this.animals(u.id), animalSlots: ANIMAL_SLOTS, plotUnlockPrice: PLOT_UNLOCK_PRICE, serverTime: this.now(),
    };
  }

  private plots(u: UserRow): PlotRow[] {
    return this.db.prepare(`${SELECT_PLOTS} ORDER BY idx`).all(u.id) as unknown as PlotRow[];
  }

  private plotView(u: UserRow, p: PlotRow) {
    return {
      index: p.idx, unlocked: p.idx < u.unlocked_plots, cropId: p.crop_id, plantedAt: p.planted_at,
      readyAt: this.readyAt(p), ready: this.ready(p), stolenShare: p.stolen_share,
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
      const earned = unitsLeft(crop, p.stolen_share) * crop.sellPrice;
      this.db.prepare('UPDATE users SET coins = coins + ?, xp = xp + ? WHERE id = ?').run(earned, crop.xp, userId);
      this.db.prepare('UPDATE plots SET crop_id = NULL, planted_at = NULL, stolen_share = 0 WHERE user_id = ? AND idx = ?')
        .run(userId, idx);
      this.db.prepare('DELETE FROM steals WHERE plot_user_id = ? AND plot_idx = ?').run(userId, idx);
      this.db.prepare('DELETE FROM waterings WHERE plot_user_id = ? AND plot_idx = ?').run(userId, idx);
      return { earned, xp: crop.xp, farm: this.farm(userId), levelUp: levelForXp(u.xp + crop.xp) > levelForXp(u.xp) };
    });
  }

  steal(thiefId: number, ownerId: number, idx: number) {
    return this.tx(() => {
      if (thiefId === ownerId) throw new GameError(400, 'cannot steal from yourself');
      if (!this.areFriends(thiefId, ownerId)) throw new GameError(403, 'not friends');
      const p = this.plot(ownerId, idx);
      if (!p.crop_id || !this.ready(p)) throw new GameError(409, 'nothing to steal');
      const crop = CROP_BY_ID.get(p.crop_id)!;
      // Otherwise a newcomer with a rich friend would skip the whole early game in one visit.
      if (levelForXp(this.user(thiefId).xp) < crop.unlockLevel) throw new GameError(403, 'level too low');
      const already = this.db.prepare('SELECT 1 FROM steals WHERE plot_user_id = ? AND plot_idx = ? AND planted_at = ? AND thief_id = ?')
        .get(ownerId, idx, p.planted_at, thiefId);
      if (already) throw new GameError(409, 'already stolen from this plot');
      if (p.stolen_share + STEAL_SLICE > STEAL_MAX_SHARE + 1e-9) throw new GameError(409, 'plot picked clean');
      const amount = Math.max(1, Math.floor(crop.yieldCount * STEAL_SLICE));
      const earned = amount * crop.sellPrice;
      this.db.prepare('INSERT INTO steals VALUES (?, ?, ?, ?)').run(ownerId, idx, p.planted_at, thiefId);
      if (this.user(ownerId).dog && this.random() < DOG_CATCH_CHANCE) {
        const fine = Math.min(earned, Math.max(0, this.user(thiefId).coins - CHEAPEST_SEED_PRICE));
        this.db.prepare('UPDATE users SET coins = coins - ? WHERE id = ?').run(fine, thiefId);
        this.db.prepare('UPDATE users SET coins = coins + ? WHERE id = ?').run(fine, ownerId);
        this.journal.add(ownerId, 'caught', thiefId, this.now(), { cropId: crop.id, coins: fine });
        return { amount: 0, earned: 0, xp: 0, caught: true, fine, farm: this.farm(thiefId) };
      }
      this.db.prepare('UPDATE plots SET stolen_share = stolen_share + ? WHERE user_id = ? AND idx = ?').run(STEAL_SLICE, ownerId, idx);
      // Rounding down can cost the owner one unit more than the thief gets; the journal tells the owner's side.
      const lost = unitsLeft(crop, p.stolen_share) - unitsLeft(crop, p.stolen_share + STEAL_SLICE);
      this.journal.add(ownerId, 'steal', thiefId, this.now(), { cropId: crop.id, amount: lost, coins: lost * crop.sellPrice });
      let xp = 0;
      if (this.countRecent(thiefId, 'steal_xp', DAY) < STEAL_XP_PER_DAY) {
        xp = Math.max(1, Math.floor(crop.xp / 5));
        this.addRecent(thiefId, 'steal_xp', ownerId);
      }
      this.db.prepare('UPDATE users SET coins = coins + ?, xp = xp + ? WHERE id = ?').run(earned, xp, thiefId);
      return { amount, earned, xp, caught: false, fine: 0, farm: this.farm(thiefId) };
    });
  }

  water(helperId: number, ownerId: number, idx: number) {
    return this.tx(() => {
      if (!this.areFriends(helperId, ownerId)) throw new GameError(403, 'not friends');
      const p = this.plot(ownerId, idx);
      if (!p.crop_id || this.ready(p)) throw new GameError(409, 'nothing to water');
      if (this.plotsTouched('waterings', helperId, ownerId).has(idx)) throw new GameError(409, 'already watered');
      if (p.waterings >= MAX_WATERINGS) throw new GameError(409, 'watered enough');
      this.db.prepare('INSERT INTO waterings VALUES (?, ?, ?, ?)').run(ownerId, idx, p.planted_at, helperId);
      let xp = 0;
      if (this.countRecent(helperId, 'water_xp', DAY) < WATER_XP_PER_DAY) {
        const crop = CROP_BY_ID.get(p.crop_id)!;
        // Any crop may be watered, but one the helper could not plant pays the minimum, as with stealing.
        const known = levelForXp(this.user(helperId).xp) >= crop.unlockLevel;
        xp = known ? Math.max(1, Math.floor(crop.xp / 10)) : 1;
        this.db.prepare('UPDATE users SET xp = xp + ? WHERE id = ?').run(xp, helperId);
        this.addRecent(helperId, 'water_xp', ownerId);
      }
      this.journal.add(ownerId, 'water', helperId, this.now(), { cropId: p.crop_id });
      return { xp, farm: this.friendFarm(helperId, ownerId) };
    });
  }

  /** Plots of `ownerId` whose current planting this visitor has watered, or tried to steal from. */
  private plotsTouched(table: 'waterings' | 'steals', visitorId: number, ownerId: number): Set<number> {
    const visitor = table === 'waterings' ? 'helper_id' : 'thief_id';
    const rows = this.db.prepare(`SELECT idx FROM plots JOIN ${table} t ON t.plot_user_id = user_id AND t.plot_idx = idx
      AND t.planted_at = plots.planted_at WHERE user_id = ? AND t.${visitor} = ?`).all(ownerId, visitorId) as { idx: number }[];
    return new Set(rows.map((r) => r.idx));
  }

  /** How often the player did this within the last `seconds` (a day at most), to one player or to anyone. */
  private countRecent(actorId: number, kind: string, seconds: number, targetId: number | null = null): number {
    const row = this.db.prepare('SELECT COUNT(*) AS n FROM recent_actions WHERE actor_id = ? AND kind = ? AND at > ? AND target_id = COALESCE(?, target_id)')
      .get(actorId, kind, this.now() - seconds, targetId) as { n: number };
    return row.n;
  }

  private addRecent(actorId: number, kind: string, targetId: number): void {
    this.db.prepare('DELETE FROM recent_actions WHERE actor_id = ? AND at <= ?').run(actorId, this.now() - DAY); // no limit looks further back
    this.db.prepare('INSERT INTO recent_actions VALUES (?, ?, ?, ?)').run(actorId, kind, targetId, this.now());
  }

  phrases() {
    return PHRASES;
  }

  sendPhrase(userId: number, friendId: number, phraseId: string) {
    return this.tx(() => {
      if (!this.areFriends(userId, friendId)) throw new GameError(403, 'not friends');
      if (!PHRASES.some((p) => p.id === phraseId)) throw new GameError(400, 'unknown phrase');
      if (this.countRecent(userId, 'phrase', HOUR, friendId) >= PHRASES_PER_HOUR) throw new GameError(429, 'too many phrases');
      this.addRecent(userId, 'phrase', friendId);
      this.journal.add(friendId, 'phrase', userId, this.now(), { phraseId });
      return { ok: true };
    });
  }

  events(userId: number) {
    return this.journal.list(userId);
  }

  readEvents(userId: number, upTo: number) {
    return this.tx(() => {
      this.journal.markRead(userId, upTo);
      return { unreadEvents: this.journal.unread(userId) };
    });
  }

  buyDog(userId: number) {
    return this.tx(() => {
      const u = this.user(userId);
      if (u.dog) throw new GameError(409, 'already have a dog');
      if (levelForXp(u.xp) < DOG_UNLOCK_LEVEL) throw new GameError(403, 'level too low');
      if (u.coins < DOG_PRICE) throw new GameError(402, 'not enough coins');
      this.db.prepare('UPDATE users SET coins = coins - ?, dog = 1 WHERE id = ?').run(DOG_PRICE, userId);
      return this.farm(userId);
    });
  }

  /** The next gift: which day of the week-long run it is, and from when it can be taken. */
  private daily(u: UserRow) {
    const now = this.now();
    const nextAt = u.daily_at === null ? now : u.daily_at + DAILY_WAIT;
    const missed = u.daily_at !== null && now - u.daily_at > DAILY_STREAK_ENDS;
    const day = missed ? 1 : (u.daily_day % DAILY_COINS.length) + 1;
    return { day, coins: DAILY_COINS[day - 1], available: now >= nextAt, nextAt };
  }

  claimDaily(userId: number) {
    return this.tx(() => {
      const { day, coins, available } = this.daily(this.user(userId));
      if (!available) throw new GameError(409, 'gift not ready');
      this.db.prepare('UPDATE users SET coins = coins + ?, daily_at = ?, daily_day = ? WHERE id = ?').run(coins, this.now(), day, userId);
      return { coins, day, farm: this.farm(userId) };
    });
  }

  /** `idx` says which plot is meant, so a retry after a lost reply does not buy one more. Old clients omit it. */
  unlockPlot(userId: number, idx?: number) {
    return this.tx(() => {
      const u = this.user(userId);
      if (idx !== undefined) {
        if (idx < 0) throw new GameError(400, 'bad plot');
        if (idx < u.unlocked_plots) return this.farm(userId);
        if (idx > u.unlocked_plots) throw new GameError(409, 'not the next plot');
      }
      if (u.unlocked_plots >= TOTAL_PLOTS) throw new GameError(409, 'all plots unlocked');
      if (u.coins < PLOT_UNLOCK_PRICE) throw new GameError(402, 'not enough coins');
      this.db.prepare('UPDATE users SET coins = coins - ?, unlocked_plots = unlocked_plots + 1 WHERE id = ?')
        .run(PLOT_UNLOCK_PRICE, userId);
      return this.farm(userId);
    });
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
      else if (!this.areFriends(userId, f.id) && !this.hasRequest(userId, f.id)) {
        if (this.countRecent(userId, 'declined', DAY, f.id) > 0) throw new GameError(409, 'asked recently');
        if (this.countRequests('from_id', userId) >= MAX_PENDING_REQUESTS) throw new GameError(409, 'too many requests pending');
        this.db.prepare('DELETE FROM friend_requests WHERE from_id = ? AND at <= ?').run(userId, this.requestsSince());
        this.db.prepare('INSERT INTO friend_requests VALUES (?, ?, ?)').run(userId, f.id, this.now());
      }
      return { status: this.areFriends(userId, f.id) ? 'friends' : 'sent', friends: this.friends(userId) };
    });
  }

  /** Requests sent at this moment or earlier have expired: everywhere they count as absent. */
  private requestsSince(): number {
    return this.now() - REQUEST_EXPIRES;
  }

  private hasRequest(fromId: number, toId: number): boolean {
    return !!this.db.prepare('SELECT 1 FROM friend_requests WHERE from_id = ? AND to_id = ? AND at > ?').get(fromId, toId, this.requestsSince());
  }

  private countRequests(side: 'from_id' | 'to_id', userId: number): number {
    return (this.db.prepare(`SELECT COUNT(*) AS n FROM friend_requests WHERE ${side} = ? AND at > ?`).get(userId, this.requestsSince()) as { n: number }).n;
  }

  private deleteRequests(a: number, b: number): void {
    this.db.prepare('DELETE FROM friend_requests WHERE (from_id = ? AND to_id = ?) OR (from_id = ? AND to_id = ?)').run(a, b, b, a);
  }

  /** `userId` has just agreed to the request of `askerId`, who learns about it from the journal. */
  private befriend(userId: number, askerId: number): void {
    const ins = this.db.prepare('INSERT OR IGNORE INTO friends VALUES (?, ?)');
    ins.run(userId, askerId);
    ins.run(askerId, userId);
    this.deleteRequests(userId, askerId);
    this.journal.add(askerId, 'friend', userId, this.now());
  }

  /** Requests waiting for this player's answer. */
  friendRequests(userId: number) {
    return this.players('SELECT u.id, u.name, u.xp FROM friend_requests r JOIN users u ON u.id = r.from_id WHERE r.to_id = ? AND r.at > ? ORDER BY u.name',
      userId, this.requestsSince());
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
    return this.tx(() => {
      const waiting = this.hasRequest(fromId, userId);
      this.db.prepare('DELETE FROM friend_requests WHERE from_id = ? AND to_id = ?').run(fromId, userId);
      // Kept against the asker only: the player who declined may still invite them. A repeated decline changes nothing.
      if (waiting) this.addRecent(fromId, 'declined', userId);
      return this.friendRequests(userId);
    });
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

  private players(sql: string, ...params: number[]) {
    return this.db.prepare(sql).all(...params).map((r: any) => ({ id: r.id, name: r.name, level: levelForXp(r.xp) }));
  }

  friendFarm(userId: number, friendId: number) {
    if (!this.areFriends(userId, friendId)) throw new GameError(403, 'not friends');
    const u = this.user(friendId);
    const watered = this.plotsTouched('waterings', userId, friendId);
    const stolen = this.plotsTouched('steals', userId, friendId);
    return {
      ...this.publicFarm(u),
      coins: 0, // private, but released clients need the field
      plots: this.plots(u).map((p) => ({
        ...this.plotView(u, p), waterings: p.waterings, wateredByMe: watered.has(p.idx), stolenByMe: stolen.has(p.idx),
      })),
    };
  }
}
