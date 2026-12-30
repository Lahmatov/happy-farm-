import { createServer, type IncomingMessage, type Server } from 'node:http';
import type { Game } from './game.ts';
import { GameError } from './game.ts';
import { RateLimiter, clientAddress } from './limits.ts';

const MAX_BODY_BYTES = 100_000;
const FORGET_EVERY_MS = 60_000;

class TooManyRequests extends GameError {
  retryAfter: number;
  constructor(retryAfter: number) {
    super(429, 'too many requests');
    this.retryAfter = retryAfter;
  }
}

async function readJson(req: IncomingMessage): Promise<any> {
  const chunks: Buffer[] = [];
  let size = 0;
  for await (const chunk of req) {
    size += chunk.length;
    if (size > MAX_BODY_BYTES) throw new GameError(413, 'body too large');
    chunks.push(chunk);
  }
  const raw = Buffer.concat(chunks).toString(); // decoded whole: a chunk may end in the middle of a letter
  let body: unknown;
  try { body = raw ? JSON.parse(raw) : {}; } catch { throw new GameError(400, 'bad json'); }
  // `null`, an array or a bare value is valid JSON, but no route takes one.
  if (typeof body !== 'object' || body === null || Array.isArray(body)) throw new GameError(400, 'body must be an object');
  return body;
}

const int = (v: unknown, name: string): number => {
  if (typeof v !== 'number' || !Number.isInteger(v)) throw new GameError(400, `${name} must be an integer`);
  return v;
};

interface AppOptions {
  /** Reverse proxies of ours in front of the server. */
  trustedProxies?: number;
  /** Milliseconds, for the request limits only. */
  now?: () => number;
}

export function createApp(game: Game, { trustedProxies = 0, now = () => performance.now() }: AppOptions = {}): Server {
  // Harvesting and replanting all 24 plots is 48 requests in a row, well within a player's burst.
  const perPlayer = new RateLimiter(120, 120, now);
  // Catalogs, bad tokens and every call of /register. Generous, because a mobile network can put many players behind one address.
  const perAddress = new RateLimiter(300, 300, now);
  // New accounts only: a taken name or a retry costs nothing here. A school class on one Wi-Fi fits in.
  const registrations = new RateLimiter(30, 1, now);
  const limit = (limiter: RateLimiter, key: string | number) => {
    const wait = limiter.take(key);
    if (wait > 0) throw new TooManyRequests(wait);
  };

  const server = createServer(async (req, res) => {
    const send = (status: number, body: unknown, headers: Record<string, string> = {}) => {
      // Answered before a large upload ended (413, 429, an unknown route): close, or Node would go on receiving it.
      // A small body is left to finish, because closing under a client that is still sending can lose the answer.
      const uploading = !req.readableEnded
        && ('transfer-encoding' in req.headers || Number(req.headers['content-length'] ?? 0) > MAX_BODY_BYTES);
      if (uploading) headers = { ...headers, connection: 'close' };
      res.writeHead(status, { 'content-type': 'application/json; charset=utf-8', ...headers });
      res.end(JSON.stringify(body));
    };
    try {
      const url = URL.parse(req.url ?? '/', 'http://x');
      if (!url) throw new GameError(400, 'bad url');
      const route = `${req.method} ${url.pathname}`;
      // Limits come before the body is read. Only a real player gets a bucket of their own, so
      // made-up tokens cannot escape the limit of the address.
      const userId = game.findByToken(req.headers.authorization?.replace(/^Bearer /, ''));
      if (userId !== undefined && route !== 'POST /register') limit(perPlayer, userId);
      else limit(perAddress, clientAddress(req, trustedProxies));
      const body = req.method === 'POST' ? await readJson(req) : {};
      const auth = () => {
        if (userId === undefined) throw new GameError(401, 'unauthorized');
        return userId;
      };

      if (route === 'POST /register') return send(201, game.register(
        String(body.name ?? ''), body.clientId === undefined ? undefined : String(body.clientId),
        () => limit(registrations, clientAddress(req, trustedProxies)),
      ));
      if (route === 'GET /catalog') return send(200, game.catalog());
      if (route === 'GET /animal-catalog') return send(200, game.animalCatalog());
      if (route === 'POST /animals/buy') return send(200, game.buyAnimal(auth(), int(body.slot, 'slot'), String(body.kind)));
      if (route === 'POST /animals/collect') return send(200, game.collectAnimal(auth(), int(body.slot, 'slot')));
      if (route === 'GET /farm') return send(200, game.farm(auth()));
      if (route === 'POST /plant') return send(200, game.plant(auth(), int(body.plot, 'plot'), String(body.cropId)));
      if (route === 'POST /harvest') return send(200, game.harvest(auth(), int(body.plot, 'plot')));
      if (route === 'POST /unlock-plot') return send(200, game.unlockPlot(auth(), body.plot === undefined ? undefined : int(body.plot, 'plot')));
      if (route === 'POST /dog/buy') return send(200, game.buyDog(auth()));
      if (route === 'POST /daily/claim') return send(200, game.claimDaily(auth()));
      if (route === 'GET /events') return send(200, game.events(auth()));
      if (route === 'POST /events/read') return send(200, game.readEvents(auth(), int(body.upTo, 'upTo')));
      if (route === 'GET /phrases') return send(200, game.phrases());
      if (route === 'GET /friends') return send(200, game.friends(auth()));
      if (route === 'POST /friends') return send(200, game.requestFriend(auth(), String(body.name ?? '')));
      if (route === 'GET /friend-requests') return send(200, game.friendRequests(auth()));
      let m = url.pathname.match(/^\/friends\/(\d+)\/farm$/);
      if (m && req.method === 'GET') return send(200, game.friendFarm(auth(), Number(m[1])));
      m = url.pathname.match(/^\/friends\/(\d+)\/steal$/);
      if (m && req.method === 'POST') return send(200, game.steal(auth(), Number(m[1]), int(body.plot, 'plot')));
      m = url.pathname.match(/^\/friends\/(\d+)\/water$/);
      if (m && req.method === 'POST') return send(200, game.water(auth(), Number(m[1]), int(body.plot, 'plot')));
      m = url.pathname.match(/^\/friends\/(\d+)\/phrase$/);
      if (m && req.method === 'POST') return send(200, game.sendPhrase(auth(), Number(m[1]), String(body.phraseId)));
      m = url.pathname.match(/^\/friends\/(\d+)\/remove$/);
      if (m && req.method === 'POST') return send(200, game.removeFriend(auth(), Number(m[1])));
      m = url.pathname.match(/^\/friend-requests\/(\d+)\/(accept|decline)$/);
      if (m && req.method === 'POST') {
        const id = Number(m[1]);
        return send(200, m[2] === 'accept' ? game.acceptFriend(auth(), id) : game.declineFriend(auth(), id));
      }
      send(404, { error: 'not found' });
    } catch (e) {
      if (e instanceof TooManyRequests) return send(429, { error: e.message }, { 'retry-after': String(e.retryAfter) });
      if (e instanceof GameError) return send(e.status, { error: e.message });
      console.error(e);
      send(500, { error: 'internal error' });
    }
  });
  // On a timer and not on the next request: an address must be forgotten even if nobody comes.
  const forget = setInterval(() => [perPlayer, perAddress, registrations].forEach((l) => l.dropExpired()), FORGET_EVERY_MS).unref();
  return server.on('close', () => clearInterval(forget));
}
