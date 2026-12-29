import { createServer, type IncomingMessage, type Server } from 'node:http';
import type { Game } from './game.ts';
import { GameError } from './game.ts';

async function readJson(req: IncomingMessage): Promise<any> {
  let raw = '';
  for await (const chunk of req) {
    raw += chunk;
    if (raw.length > 1e5) throw new GameError(413, 'body too large');
  }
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

export function createApp(game: Game): Server {
  return createServer(async (req, res) => {
    const send = (status: number, body: unknown) => {
      res.writeHead(status, { 'content-type': 'application/json; charset=utf-8' });
      res.end(JSON.stringify(body));
    };
    try {
      const url = new URL(req.url ?? '/', 'http://x');
      const route = `${req.method} ${url.pathname}`;
      const body = req.method === 'POST' ? await readJson(req) : {};
      const auth = () => game.authenticate(req.headers.authorization?.replace(/^Bearer /, ''));

      if (route === 'POST /register') return send(201, game.register(String(body.name ?? ''), body.clientId === undefined ? undefined : String(body.clientId)));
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
      if (e instanceof GameError) return send(e.status, { error: e.message });
      console.error(e);
      send(500, { error: 'internal error' });
    }
  });
}
