import { createApp } from './app.ts';
import { openDb } from './db.ts';
import { Game } from './game.ts';

const port = Number(process.env.PORT ?? 3000);
// How many reverse proxies of ours stand in front (see clientAddress). 0 means X-Forwarded-For is ignored.
const trustedProxies = Number(process.env.TRUST_PROXY ?? 0);
if (!Number.isInteger(trustedProxies) || trustedProxies < 0) throw new Error('TRUST_PROXY must be the number of proxies, e.g. 1');
createApp(new Game(openDb(process.env.DB_PATH ?? 'farm.db')), { trustedProxies }).listen(port, () => {
  console.log(`Ферма 2007 server on :${port}`);
});
