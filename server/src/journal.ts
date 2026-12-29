import type { DatabaseSync } from 'node:sqlite';

export type EventKind = 'steal' | 'caught' | 'water' | 'phrase' | 'friend';
interface EventDetails { cropId?: string; amount?: number; coins?: number; phraseId?: string }

const KEEP = 50; // events stored per player; all of them are shown, so the unread count matches the list

/** What neighbours did on a player's farm. Has no transactions of its own: `Game` wraps every write. */
export class Journal {
  private db: DatabaseSync;

  constructor(db: DatabaseSync) {
    this.db = db;
  }

  add(ownerId: number, kind: EventKind, actorId: number, at: number, d: EventDetails = {}): void {
    this.db.prepare('INSERT INTO events (user_id, kind, actor_id, crop_id, amount, coins, phrase_id, at) VALUES (?, ?, ?, ?, ?, ?, ?, ?)')
      .run(ownerId, kind, actorId, d.cropId ?? null, d.amount ?? null, d.coins ?? null, d.phraseId ?? null, at);
    this.db.prepare(`DELETE FROM events WHERE user_id = ?
      AND id <= (SELECT id FROM events WHERE user_id = ? ORDER BY id DESC LIMIT 1 OFFSET ?)`).run(ownerId, ownerId, KEEP);
  }

  /** Newest first. Names come from `users`, so an event outlives the friendship. */
  list(ownerId: number) {
    return this.db.prepare(`SELECT e.*, a.name AS actor_name, e.id > o.events_read_to AS unread
      FROM events e JOIN users a ON a.id = e.actor_id JOIN users o ON o.id = e.user_id
      WHERE e.user_id = ? ORDER BY e.id DESC LIMIT ?`).all(ownerId, KEEP).map((e: any) => ({
      id: e.id, kind: e.kind, actorId: e.actor_id, actorName: e.actor_name, cropId: e.crop_id,
      amount: e.amount, coins: e.coins, phraseId: e.phrase_id, at: e.at, unread: !!e.unread,
    }));
  }

  unread(ownerId: number): number {
    const row = this.db.prepare('SELECT COUNT(*) AS n FROM events WHERE user_id = ? AND id > (SELECT events_read_to FROM users WHERE id = ?)')
      .get(ownerId, ownerId) as { n: number };
    return row.n;
  }

  /** Never moves back, and never past the newest event: a made-up id must not hide future ones. */
  markRead(ownerId: number, upTo: number): void {
    this.db.prepare(`UPDATE users SET events_read_to =
      MAX(events_read_to, MIN(?, (SELECT COALESCE(MAX(id), 0) FROM events WHERE user_id = users.id))) WHERE id = ?`).run(upTo, ownerId);
  }
}
