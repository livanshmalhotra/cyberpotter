import { Logger } from '@nestjs/common';
import Redis from 'ioredis';

/**
 * Short-lived data: OTP challenges, rate-limit counters and the institute
 * suggestion cache. Redis in every deployed environment; an in-memory map
 * for local development and tests.
 */
export abstract class KvStore {
  abstract get(key: string): Promise<string | null>;
  abstract set(key: string, value: string, ttlSec: number): Promise<void>;
  abstract del(key: string): Promise<void>;
  /** Increments a counter; the TTL is set when the counter is created. Returns the new value. */
  abstract incr(key: string, ttlSec: number): Promise<number>;
  /** Seconds until the key expires, or 0 if it doesn't exist. */
  abstract ttl(key: string): Promise<number>;
  async close(): Promise<void> {}

  async getJson<T>(key: string): Promise<T | null> {
    const v = await this.get(key);
    return v == null ? null : (JSON.parse(v) as T);
  }

  setJson(key: string, value: unknown, ttlSec: number): Promise<void> {
    return this.set(key, JSON.stringify(value), ttlSec);
  }
}

export class MemoryKvStore extends KvStore {
  private readonly data = new Map<
    string,
    { value: string; expiresAt: number }
  >();

  constructor(private readonly now: () => number = Date.now) {
    super();
  }

  private live(key: string) {
    const e = this.data.get(key);
    if (!e) return null;
    if (e.expiresAt <= this.now()) {
      this.data.delete(key);
      return null;
    }
    return e;
  }

  get(key: string) {
    return Promise.resolve(this.live(key)?.value ?? null);
  }

  set(key: string, value: string, ttlSec: number) {
    this.data.set(key, { value, expiresAt: this.now() + ttlSec * 1000 });
    return Promise.resolve();
  }

  del(key: string) {
    this.data.delete(key);
    return Promise.resolve();
  }

  incr(key: string, ttlSec: number) {
    const e = this.live(key);
    const value = e ? Number(e.value) + 1 : 1;
    this.data.set(key, {
      value: String(value),
      expiresAt: e?.expiresAt ?? this.now() + ttlSec * 1000,
    });
    return Promise.resolve(value);
  }

  ttl(key: string) {
    const e = this.live(key);
    return Promise.resolve(
      e ? Math.ceil((e.expiresAt - this.now()) / 1000) : 0,
    );
  }
}

export class RedisKvStore extends KvStore {
  private readonly log = new Logger('Redis');
  private readonly redis: Redis;

  constructor(url: string) {
    super();
    this.redis = new Redis(url, {
      maxRetriesPerRequest: 2,
      enableAutoPipelining: true,
    });
    this.redis.on('error', (e: Error) => this.log.error(e.message));
  }

  get(key: string) {
    return this.redis.get(key);
  }

  async set(key: string, value: string, ttlSec: number) {
    await this.redis.set(key, value, 'EX', ttlSec);
  }

  async del(key: string) {
    await this.redis.del(key);
  }

  async incr(key: string, ttlSec: number) {
    const [[, value]] = (await this.redis
      .multi()
      .incr(key)
      .expire(key, ttlSec, 'NX')
      .exec()) as [[Error | null, number]];
    return value;
  }

  async ttl(key: string) {
    return Math.max(0, await this.redis.ttl(key));
  }

  async close() {
    await this.redis.quit();
  }
}
