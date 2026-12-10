import { Injectable } from '@nestjs/common';
import { tooMany } from './errors';
import { KvStore } from './kv.store';

export interface Limit {
  /** Counter name, e.g. "otp:ip:1.2.3.4". */
  key: string;
  max: number;
  windowSec: number;
  message: string;
}

/** Fixed-window counters in Redis, shared by every API task. */
@Injectable()
export class RateLimiter {
  constructor(private readonly kv: KvStore) {}

  /** Counts one hit against each limit; throws 429 if any is over. */
  async hit(...limits: Limit[]): Promise<void> {
    for (const l of limits) {
      const n = await this.kv.incr(`rl:${l.key}`, l.windowSec);
      if (n > l.max)
        throw tooMany(l.message, Math.max(1, await this.kv.ttl(`rl:${l.key}`)));
    }
  }

  /** Throws 429 if a limit is already used up, without counting. */
  async check(...limits: Limit[]): Promise<void> {
    for (const l of limits) {
      const n = Number((await this.kv.get(`rl:${l.key}`)) ?? 0);
      if (n >= l.max)
        throw tooMany(l.message, Math.max(1, await this.kv.ttl(`rl:${l.key}`)));
    }
  }
}
