import type { IncomingMessage } from 'node:http';
import { isIP } from 'node:net';

/**
 * Token buckets: `burst` requests at once, refilled at `perMinute`. The keys include IP addresses,
 * which are personal data: they live in memory only, never in the database or logs, and
 * `dropExpired` removes each one as soon as its bucket would be full again. At most `maxKeys` are kept; the least recently used goes first, because it has
 * had the longest time to refill.
 */
export class RateLimiter {
  private buckets = new Map<string | number, { left: number; at: number }>();
  private burst: number;
  private perMs: number;
  private now: () => number;
  private maxKeys: number;

  constructor(burst: number, perMinute: number, now: () => number, maxKeys = 10_000) {
    this.burst = burst;
    this.perMs = perMinute / 60_000;
    this.now = now;
    this.maxKeys = maxKeys;
  }

  get size(): number {
    return this.buckets.size;
  }

  /** Forgets keys not used for the time a bucket takes to refill. A full bucket is the same as none. */
  dropExpired(): void {
    const expired = this.now() - this.burst / this.perMs;
    for (const [key, { at }] of this.buckets) { // least recently used first
      if (at > expired) break;
      this.buckets.delete(key);
    }
  }

  /** Takes one request. Returns 0 if it is allowed, otherwise the seconds to wait. */
  take(key: string | number): number {
    const now = this.now();
    const old = this.buckets.get(key);
    const left = old ? Math.min(this.burst, old.left + (now - old.at) * this.perMs) : this.burst;
    const allowed = left >= 1;
    this.buckets.delete(key); // re-inserted at the end: a Map keeps insertion order
    if (this.buckets.size >= this.maxKeys) this.buckets.delete(this.buckets.keys().next().value!);
    this.buckets.set(key, { left: allowed ? left - 1 : left, at: now });
    return allowed ? 0 : Math.ceil((1 - left) / this.perMs / 1000);
  }
}

/**
 * The address a request is limited by. `trustedProxies` is how many proxies of ours stand in front.
 * Each appends the address it saw to X-Forwarded-For, so only that many entries from the right are
 * ours to believe; everything to the left is whatever the client chose to send.
 */
export function clientAddress(req: IncomingMessage, trustedProxies: number): string {
  const direct = req.socket.remoteAddress ?? '';
  if (trustedProxies === 0) return addressKey(direct);
  const forwarded = String(req.headers['x-forwarded-for'] ?? '').split(',').at(-trustedProxies)?.trim() ?? '';
  return addressKey(isIP(forwarded) ? forwarded : direct);
}

/** One home or phone gets a whole IPv6 /64, so that is what counts as one address. */
function addressKey(ip: string): string {
  const v4 = ip.match(/^::ffff:(\d+\.\d+\.\d+\.\d+)$/i);
  if (v4) return v4[1];
  if (isIP(ip) !== 6) return ip;
  const [head, tail] = ip.split('%')[0].split('::');
  const groups = head ? head.split(':') : [];
  if (tail !== undefined) {
    const end = tail ? tail.split(':') : [];
    const width = end.length + (tail.includes('.') ? 1 : 0); // a dotted IPv4 ending fills two groups
    while (groups.length + width < 8) groups.push('0');
    groups.push(...end);
  }
  return groups.slice(0, 4).map((g) => parseInt(g, 16).toString(16)).join(':');
}
