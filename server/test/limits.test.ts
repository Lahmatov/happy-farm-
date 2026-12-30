import { test } from 'node:test';
import assert from 'node:assert/strict';
import { Agent, request } from 'node:http';
import { connect, type AddressInfo } from 'node:net';
import { inspect } from 'node:util';
import { createApp } from '../src/app.ts';
import { openDb } from '../src/db.ts';
import { Game } from '../src/game.ts';
import { RateLimiter, clientAddress } from '../src/limits.ts';

/** A running server whose limits use a clock the test moves; `fn` gets a plain HTTP client. */
async function serve(fn: (s: Awaited<ReturnType<typeof start>>) => Promise<void>, trustedProxies = 0) {
  const s = await start(trustedProxies);
  try { await fn(s); } finally { s.server.closeAllConnections(); s.server.close(); }
}
async function start(trustedProxies: number) {
  let ms = 0;
  const game = new Game(openDb(':memory:'));
  const server = createApp(game, { trustedProxies, now: () => ms });
  await new Promise<void>((r) => server.listen(0, '127.0.0.1', r));
  const { port } = server.address() as AddressInfo;
  const call = async (method: string, path: string, body?: unknown, headers: Record<string, string> = {}) => {
    const res = await fetch(`http://127.0.0.1:${port}${path}`, { method, headers, body: body === undefined ? undefined : JSON.stringify(body) });
    return { status: res.status, retryAfter: res.headers.get('retry-after'), json: await res.json() as any };
  };
  const bearer = (token: string) => ({ authorization: `Bearer ${token}` });
  return { game, server, port, call, bearer, advance: (seconds: number) => { ms += seconds * 1000; } };
}

test('a bucket allows a burst, refills steadily, and says how long to wait', () => {
  let ms = 0;
  const limiter = new RateLimiter(3, 6, () => ms); // one more every 10 seconds
  assert.deepEqual([1, 2, 3, 4].map(() => limiter.take('a')), [0, 0, 0, 10]);
  assert.equal(limiter.take('b'), 0); // others are not affected
  ms = 9_999;
  assert.equal(limiter.take('a'), 1);
  ms = 10_000;
  assert.deepEqual([limiter.take('a'), limiter.take('a')], [0, 10]); // refusals cost nothing
  ms = 1e9;
  assert.deepEqual([1, 2, 3, 4].map(() => limiter.take('a')), [0, 0, 0, 10]); // never more than the burst
});

test('the number of remembered keys is bounded, and a busy key is not the one forgotten', () => {
  const limiter = new RateLimiter(5, 1, () => 0, 100);
  for (let i = 0; i < 5; i++) limiter.take('busy');
  for (let i = 0; i < 1000; i++) {
    limiter.take(`key${i}`);
    assert.ok(limiter.take('busy') > 0);
  }
  assert.equal(limiter.size, 100);
});

test('a key is forgotten once its bucket would be full again, and not before', () => {
  let ms = 0;
  const limiter = new RateLimiter(30, 1, () => ms); // like /register: refills in 30 minutes
  for (let i = 0; i < 30; i++) limiter.take('early');
  ms = 60_000;
  limiter.take('late');
  ms = 30 * 60_000 - 1;
  limiter.dropExpired();
  assert.equal(limiter.size, 2);
  ms = 30 * 60_000;
  limiter.dropExpired();
  assert.equal(limiter.size, 1);
  assert.equal(limiter.take('late'), 0); // seen again: the time counts from the last request
  ms = 31 * 60_000;
  limiter.dropExpired();
  assert.equal(limiter.size, 1);
  ms = 60 * 60_000;
  limiter.dropExpired();
  assert.equal(limiter.size, 0);
});

test('a running server forgets on its own every minute, without waiting for a request', async (t) => {
  t.mock.timers.enable({ apis: ['setInterval'] });
  const limiters = new Set<unknown>();
  const drop = t.mock.method(RateLimiter.prototype, 'dropExpired', function (this: unknown) { limiters.add(this); });
  const server = createApp(new Game(openDb(':memory:')));
  t.mock.timers.tick(60_000);
  assert.deepEqual([limiters.size, drop.mock.callCount()], [3, 3]);
  await new Promise<void>((r) => server.listen(0, r));
  await new Promise((r) => server.close(r));
  t.mock.timers.tick(600_000);
  assert.equal(drop.mock.callCount(), 3); // a closed server leaves no timer behind
});

test('a player who hits the limit gets 429 with Retry-After, others keep playing', () => serve(async ({ game, call, bearer, advance }) => {
  const [a, b] = ['Анна', 'Борис'].map((n) => bearer(game.register(n).token));
  for (let i = 0; i < 120; i++) assert.equal((await call('GET', '/farm', undefined, a)).status, 200, String(i));
  assert.deepEqual(await call('GET', '/farm', undefined, a), { status: 429, retryAfter: '1', json: { error: 'too many requests' } });
  assert.equal((await call('POST', '/friends/2/steal', { plot: 0 }, a)).status, 429); // one limit for every route
  assert.equal((await call('GET', '/farm', undefined, b)).status, 200);
  assert.equal((await call('GET', '/catalog')).status, 200);
  advance(1);
  assert.equal((await call('GET', '/farm', undefined, a)).status, 200);
}));

test('normal play never hits the limit', () => serve(async ({ game, call, bearer, advance }) => {
  const a = bearer(game.register('Анна').token);
  // An hour of polling once a minute, with all 24 plots harvested and replanted in one go every time.
  for (let minute = 0; minute < 60; minute++) {
    for (let i = 0; i < 49; i++) assert.equal((await call('GET', '/farm', undefined, a)).status, 200);
    advance(60);
  }
}));

test('30 new accounts at once per address, then one a minute', () => serve(async ({ game, call, bearer, advance }) => {
  for (let i = 0; i < 30; i++) assert.equal((await call('POST', '/register', { name: `Игрок${i}` })).status, 201);
  assert.deepEqual(await call('POST', '/register', { name: 'Лишний' }), { status: 429, retryAfter: '60', json: { error: 'too many requests' } });
  // A valid token does not open a way around it, and those already playing are not affected.
  const a = bearer(game.register('Анна').token);
  assert.equal((await call('POST', '/register', { name: 'Лишний' }, a)).status, 429);
  assert.equal((await call('GET', '/farm', undefined, a)).status, 200);
  advance(60);
  assert.equal((await call('POST', '/register', { name: 'Лишний' })).status, 201); // the refusals left nothing behind
  assert.equal((await call('POST', '/register', { name: 'Ещё' })).status, 429);
}));

test('refused names and retries do not use up new accounts, but count as ordinary requests', () => serve(async ({ call, bearer }) => {
  const clientId = 'a'.repeat(32);
  const first = await call('POST', '/register', { name: 'Анна', clientId });
  for (let i = 0; i < 40; i++) {
    assert.equal((await call('POST', '/register', { name: 'анна' })).status, 409);
    assert.equal((await call('POST', '/register', { name: 'я' })).status, 400);
    assert.equal((await call('POST', '/register', { name: 'Анна', clientId })).json.token, first.json.token);
  }
  for (let i = 1; i < 30; i++) assert.equal((await call('POST', '/register', { name: `Игрок${i}` })).status, 201);
  assert.equal((await call('POST', '/register', { name: 'Лишний' })).status, 429);
  // With no new accounts left, a lost reply can still be asked for again and a taken name is still explained.
  assert.equal((await call('POST', '/register', { name: 'Анна', clientId })).json.token, first.json.token);
  assert.equal((await call('POST', '/register', { name: 'Анна' })).status, 409);
  for (let i = 1 + 120 + 29 + 3; i < 300; i++) assert.equal((await call('POST', '/register', { name: 'Анна' })).status, 409, String(i));
  assert.equal((await call('POST', '/register', { name: 'Анна' })).status, 429);
  assert.equal((await call('POST', '/register', { name: 'Анна' }, bearer(first.json.token))).status, 429); // a token is no way around
}));

test('made-up tokens share the limit of their address', () => serve(async ({ game, call, bearer }) => {
  for (let i = 0; i < 300; i++) assert.equal((await call('GET', '/farm', undefined, bearer(`guess${i}`))).status, 401);
  assert.equal((await call('GET', '/farm', undefined, bearer('one more'))).status, 429);
  assert.equal((await call('GET', '/catalog')).status, 429);
  assert.equal((await call('GET', '/farm', undefined, bearer(game.register('Анна').token))).status, 200);
}));

const address = (remoteAddress: string, forwarded: string | undefined, proxies: number) =>
  clientAddress({ socket: { remoteAddress }, headers: { 'x-forwarded-for': forwarded } } as any, proxies);

test('X-Forwarded-For counts only behind our proxy, and only the hop it added', () => {
  assert.equal(address('9.9.9.9', '1.1.1.1', 0), '9.9.9.9');
  assert.equal(address('10.0.0.1', '6.6.6.6, 1.1.1.1', 1), '1.1.1.1'); // 6.6.6.6 was sent by the client
  assert.equal(address('10.0.0.1', '6.6.6.6, 1.1.1.1, 10.0.0.2', 2), '1.1.1.1');
  for (const bad of [undefined, '', 'unknown', '1.1.1.1, <script>']) assert.equal(address('10.0.0.1', bad, 1), '10.0.0.1');
  assert.equal(address('10.0.0.1', '1.1.1.1', 2), '10.0.0.1'); // fewer hops than expected
});

test('one address: IPv4 in IPv6 form is the same, an IPv6 network counts as one', () => {
  assert.equal(address('::ffff:1.2.3.4', undefined, 0), '1.2.3.4');
  const home = address('2001:db8:1:2::1', undefined, 0);
  for (const same of ['2001:db8:1:2:aaaa:bbbb:cccc:dddd', '2001:0DB8:0001:0002::9', '2001:db8:1:2::1.2.3.4']) assert.equal(address(same, undefined, 0), home, same);
  for (const other of ['2001:db8:1:3::1', '2001:db8::1', '::1', 'fe80::1%eth0']) assert.notEqual(address(other, undefined, 0), home, other);
  assert.notEqual(address('2001:db8::1', undefined, 0), address('::1', undefined, 0));
});

test('over HTTP a forged X-Forwarded-For does not help to register more', async () => {
  const register = (s: any, i: number, forwarded: string) => s.call('POST', '/register', { name: `Игрок${i}` }, { 'x-forwarded-for': forwarded });
  await serve(async (s) => {
    for (let i = 0; i < 30; i++) assert.equal((await register(s, i, `1.1.1.${i}`)).status, 201);
    assert.equal((await register(s, 30, '1.1.1.99')).status, 429); // no proxy: the header is ignored
  });
  await serve(async (s) => {
    for (let i = 0; i < 30; i++) assert.equal((await register(s, i, `6.6.6.${i}, 1.1.1.1`)).status, 201);
    assert.equal((await register(s, 30, '6.6.6.99, 1.1.1.1')).status, 429);
    assert.equal((await register(s, 30, '1.1.1.1, 2.2.2.2')).status, 201); // another player behind the same proxy
  }, 1);
});

test('a body over 100 KB is a 413 that reaches the client, whether or not its size is announced', () => serve(async ({ game, port, bearer }) => {
  const { token } = game.register('Анна');
  const post = (size: number, chunked: boolean) => new Promise<number>((resolve, reject) => {
    const body = JSON.stringify({ plot: 0, cropId: 'radish', pad: '' });
    const full = body.replace('"pad":""', `"pad":"${'x'.repeat(size - body.length)}"`);
    const req = request({ port, method: 'POST', path: '/plant', headers: { ...bearer(token), ...(chunked ? {} : { 'content-length': size }) } }, (res) => {
      res.resume();
      resolve(res.statusCode!);
    });
    req.on('error', reject);
    for (let i = 0; i < full.length; i += 16_384) req.write(full.slice(i, i + 16_384));
    req.end();
  });
  assert.equal(await post(100_001, false), 413);
  assert.equal(await post(100_001, true), 413);
  assert.equal(await post(3_000_000, true), 413);
  assert.equal(game.farm(1).plots[0].cropId, null);
  assert.equal(await post(100_000, true), 200); // exactly the limit is fine
  assert.equal(game.farm(1).plots[0].cropId, 'radish');
}));

test('a refusal cuts off a large upload, and the client still gets the answer', () => serve(async ({ game, port, call, bearer }) => {
  const token = game.register('Анна').token;
  for (let i = 0; i < 120; i++) await call('GET', '/farm', undefined, bearer(token));
  const upload = (method: string, path: string, headers: Record<string, string>) => new Promise<{ status?: number; retryAfter?: string; end: string }>((resolve) => {
    let status: number | undefined;
    let retryAfter: string | undefined;
    const req = request({ port, method, path, headers: { ...bearer(token), ...headers } }, (res) => {
      status = res.statusCode;
      retryAfter = res.headers['retry-after'];
      res.resume();
    });
    const writer = setInterval(() => { if (!req.destroyed) req.write(Buffer.alloc(65_536)); }, 2);
    const finish = (end: string) => { clearInterval(writer); clearTimeout(timeout); req.destroy(); resolve({ status, retryAfter, end }); };
    const timeout = setTimeout(() => finish('still receiving'), 1000);
    req.on('error', () => finish('cut')).on('close', () => finish('cut'));
  });
  const anonymous = { authorization: '' };
  for (const size of [{ 'transfer-encoding': 'chunked' }, { 'content-length': '1000000000' }] as Record<string, string>[]) {
    assert.deepEqual(await upload('POST', '/plant', size), { status: 429, retryAfter: '1', end: 'cut' });
    assert.deepEqual(await upload('POST', '/register', { ...anonymous, ...size }), { status: 413, retryAfter: undefined, end: 'cut' });
    assert.deepEqual(await upload('PUT', '/plant', { ...anonymous, ...size }), { status: 404, retryAfter: undefined, end: 'cut' }); // the body is never read here
  }
}));

test('a small request over the limit gets its 429 even if the body comes late, and the connection goes on', () => serve(async ({ game, port, call, bearer, advance }) => {
  const auth = bearer(game.register('Анна').token);
  for (let i = 0; i < 120; i++) await call('GET', '/farm', undefined, auth);
  const agent = new Agent({ keepAlive: true, maxSockets: 1 });
  const body = JSON.stringify({ plot: 0, cropId: 'radish' });
  const plant = () => new Promise<{ status?: number; retryAfter?: string; port?: number }>((resolve, reject) => {
    const req = request({ agent, port, method: 'POST', path: '/plant', headers: { ...auth, 'content-length': body.length } }, (res) => {
      const reply = { status: res.statusCode, retryAfter: res.headers['retry-after'], port: res.socket.localPort };
      res.resume().on('end', () => resolve(reply));
    });
    req.on('error', reject);
    req.flushHeaders();
    setTimeout(() => req.end(body), 20); // the refusal is on its way before the body is
  });
  const refused = await plant();
  assert.deepEqual([refused.status, refused.retryAfter], [429, '1']);
  await new Promise((r) => setTimeout(r, 50));
  advance(1);
  assert.deepEqual(await plant(), { status: 200, retryAfter: undefined, port: refused.port });
  agent.destroy();
}));

test('the body limit counts bytes, and a letter split between two chunks survives', () => serve(async ({ port, call }) => {
  assert.equal((await call('POST', '/register', { name: 'я'.repeat(60_000) })).status, 413);
  const body = Buffer.from(JSON.stringify({ name: 'Анна' }));
  const cut = body.indexOf('А') + 1; // inside the first letter
  const reply = await new Promise<any>((resolve, reject) => {
    const req = request({ port, method: 'POST', path: '/register' }, async (res) => {
      let text = '';
      for await (const chunk of res.setEncoding('utf8')) text += chunk;
      resolve(JSON.parse(text));
    });
    req.on('error', reject);
    req.write(body.subarray(0, cut));
    setTimeout(() => req.end(body.subarray(cut)), 30);
  });
  assert.equal(reply.farm.name, 'Анна');
}));

test('a malformed address is a 400, not a server error', () => serve(async ({ port }) => {
  const reply = await new Promise<string>((resolve, reject) => {
    const socket = connect(port, '127.0.0.1', () => socket.write('GET // HTTP/1.1\r\nHost: x\r\nConnection: close\r\n\r\n'));
    let text = '';
    socket.on('data', (d) => { text += d; }).on('end', () => resolve(text)).on('error', reject);
  });
  assert.match(reply, /^HTTP\/1.1 400 /);
}));

test('tokens and IP addresses never reach the logs or an error reply, nor addresses the database', async (t) => {
  const logged: string[] = [];
  for (const method of ['log', 'info', 'warn', 'error', 'debug'] as const) {
    t.mock.method(console, method, (...args: unknown[]) => { logged.push(args.map((a) => inspect(a, { depth: 9 })).join(' ')); });
  }
  const db = openDb(':memory:');
  const game = new Game(db);
  const clientId = 'c'.repeat(32);
  const { token } = game.register('Анна', clientId);
  const ip = '203.0.113.77';
  const server = createApp(game, { trustedProxies: 1 });
  await new Promise<void>((r) => server.listen(0, '127.0.0.1', r));
  try {
    const { port } = server.address() as AddressInfo;
    const call = async (method: string, path: string, body?: unknown) => {
      const res = await fetch(`http://127.0.0.1:${port}${path}`, { method, body: body && JSON.stringify(body), headers: { authorization: `Bearer ${token}`, 'x-forwarded-for': ip } });
      return { status: res.status, text: await res.text() };
    };
    db.exec('ALTER TABLE animals RENAME TO gone'); // every reply with a farm now fails inside the server
    const replies = [
      await call('GET', '/farm'), await call('POST', '/plant', { plot: 0, cropId: 'radish' }),
      await call('POST', '/register', { name: 'Анна', clientId }), await call('POST', '/plant', { plot: 'x' }), await call('GET', '/nowhere'),
    ];
    assert.deepEqual(replies.map((r) => r.status), [500, 500, 500, 400, 404]);
    assert.equal(logged.length, 3); // only the server's own failures are logged
    for (const text of [...logged, ...replies.map((r) => r.text)]) {
      for (const secret of [token, clientId, ip, '127.0.0.1']) assert.ok(!text.includes(secret), text);
    }
    db.exec('ALTER TABLE gone RENAME TO animals');
    assert.equal((await call('POST', '/register', { name: 'Борис' })).status, 201);
    const tables = db.prepare("SELECT name FROM sqlite_master WHERE type = 'table'").all() as { name: string }[];
    const stored = JSON.stringify(tables.map(({ name }) => db.prepare(`SELECT * FROM ${name}`).all()));
    assert.ok(stored.includes('Борис') && !stored.includes(ip) && !stored.includes('127.0.0.1'));
  } finally {
    server.close();
  }
});
