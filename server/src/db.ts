import { DatabaseSync } from 'node:sqlite';

/**
 * Two names with the same key look the same to players. Computed here and not with SQLite's
 * NOCASE or lower(), which only fold ASCII and would let "Анна" and "анна" coexist.
 * Invisible characters go before NFKC, or one placed between a letter and its accent would stop
 * them from combining, and again after it in case normalizing produced one.
 */
export function nameKey(name: string): string {
  return name.replace(/\p{DI}/gu, '').normalize('NFKC').toLowerCase().replace(/\p{DI}/gu, '').replace(/\s+/g, ' ').trim();
}

export function openDb(path: string): DatabaseSync {
  const db = new DatabaseSync(path);
  db.exec(`
    PRAGMA journal_mode = WAL;
    PRAGMA foreign_keys = ON;
    CREATE TABLE IF NOT EXISTS users (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL UNIQUE,
      token TEXT NOT NULL UNIQUE,
      coins INTEGER NOT NULL,
      xp INTEGER NOT NULL DEFAULT 0,
      unlocked_plots INTEGER NOT NULL
    );
    CREATE TABLE IF NOT EXISTS plots (
      user_id INTEGER NOT NULL REFERENCES users(id),
      idx INTEGER NOT NULL,
      crop_id TEXT,
      planted_at INTEGER,
      stolen_share REAL NOT NULL DEFAULT 0,
      PRIMARY KEY (user_id, idx)
    );
    CREATE TABLE IF NOT EXISTS steals (
      plot_user_id INTEGER NOT NULL,
      plot_idx INTEGER NOT NULL,
      planted_at INTEGER NOT NULL,
      thief_id INTEGER NOT NULL,
      PRIMARY KEY (plot_user_id, plot_idx, planted_at, thief_id)
    );
    CREATE TABLE IF NOT EXISTS friends (
      user_id INTEGER NOT NULL REFERENCES users(id),
      friend_id INTEGER NOT NULL REFERENCES users(id),
      PRIMARY KEY (user_id, friend_id)
    );
  `);
  db.function('name_key', { deterministic: true }, (name) => nameKey(String(name))); // used by migration 3
  migrate(db);
  return db;
}

// Ordered, append-only. PRAGMA user_version records how many have run, so each
// runs exactly once on any existing database. Never edit a shipped migration.
const MIGRATIONS: string[] = [
  // 1: lets a retried /register (lost reply) return the same account instead of "name taken"
  'ALTER TABLE users ADD COLUMN client_id TEXT',
  // 2: animals. A row exists only once the animal is bought.
  `CREATE TABLE animals (
    user_id INTEGER NOT NULL REFERENCES users(id),
    slot INTEGER NOT NULL,
    kind TEXT NOT NULL,
    last_collected_at INTEGER NOT NULL,
    PRIMARY KEY (user_id, slot)
  )`,
  // 3: names are unique by name_key. Of the players who already share a key, the oldest
  // keeps it and the others stay NULL (still reachable by exact name): nobody is renamed.
  `ALTER TABLE users ADD COLUMN name_key TEXT;
  UPDATE users SET name_key = name_key(name);
  UPDATE users SET name_key = NULL WHERE id NOT IN (SELECT MIN(id) FROM users GROUP BY name_key);
  CREATE UNIQUE INDEX users_name_key ON users (name_key)`,
  // 4: friendship needs consent. Rows in "friends" stay as they are; new ones come from here.
  `CREATE TABLE friend_requests (
    from_id INTEGER NOT NULL REFERENCES users(id),
    to_id INTEGER NOT NULL REFERENCES users(id),
    PRIMARY KEY (from_id, to_id)
  )`,
  // 5: neighbours update. "waterings" and "steals" are keyed by planting; "recent_actions" backs
  // the hourly and daily limits, because the journal ("events") is trimmed and cannot be counted.
  `ALTER TABLE users ADD COLUMN dog INTEGER NOT NULL DEFAULT 0;
  ALTER TABLE users ADD COLUMN events_read_to INTEGER NOT NULL DEFAULT 0;
  ALTER TABLE users ADD COLUMN daily_at INTEGER;
  ALTER TABLE users ADD COLUMN daily_day INTEGER NOT NULL DEFAULT 0;
  CREATE TABLE events (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id INTEGER NOT NULL REFERENCES users(id),
    kind TEXT NOT NULL,
    actor_id INTEGER NOT NULL REFERENCES users(id),
    crop_id TEXT,
    amount INTEGER,
    coins INTEGER,
    phrase_id TEXT,
    at INTEGER NOT NULL
  );
  CREATE INDEX events_user ON events (user_id, id);
  CREATE TABLE waterings (
    plot_user_id INTEGER NOT NULL,
    plot_idx INTEGER NOT NULL,
    planted_at INTEGER NOT NULL,
    helper_id INTEGER NOT NULL,
    PRIMARY KEY (plot_user_id, plot_idx, planted_at, helper_id)
  );
  CREATE TABLE recent_actions (
    actor_id INTEGER NOT NULL,
    kind TEXT NOT NULL,
    target_id INTEGER NOT NULL,
    at INTEGER NOT NULL
  );
  CREATE INDEX recent_actions_actor ON recent_actions (actor_id, kind, at)`,
  // 6: every GET /farm counts incoming requests; the primary key only helps with outgoing ones.
  'CREATE INDEX friend_requests_to ON friend_requests (to_id)',
  // 7: requests expire. Nobody knows when the old ones were sent, so their time starts now.
  `ALTER TABLE friend_requests ADD COLUMN at INTEGER NOT NULL DEFAULT 0;
  UPDATE friend_requests SET at = unixepoch()`,
];

function migrate(db: DatabaseSync): void {
  const row = db.prepare('PRAGMA user_version').get() as { user_version: number };
  for (let v = row.user_version; v < MIGRATIONS.length; v++) {
    db.exec('BEGIN');
    try {
      db.exec(MIGRATIONS[v]);
      db.exec(`PRAGMA user_version = ${v + 1}`);
      db.exec('COMMIT');
    } catch (e) {
      db.exec('ROLLBACK');
      throw e;
    }
  }
}
