import type { SqlExecutor } from '../domain/models.js';

export interface RateLimitResult {
  allowed: boolean;
  remaining: number;
  resetAtUtc: string;
}

interface CounterRow {
  ticket_count: number;
}

export class SqlRateLimiter {
  constructor(private readonly sql: SqlExecutor) {}

  public async consumeTicket(clientKey: string, dailyLimit: number): Promise<RateLimitResult> {
    const now = new Date();
    const dayUtc = now.toISOString().slice(0, 10);
    const tomorrowUtc = new Date(
      Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate() + 1, 0, 0, 0),
    ).toISOString();

    const current = await this.sql.queryFirst<CounterRow>(
      `SELECT ticket_count FROM daily_rate_limits WHERE client_key = ? AND day_utc = ?`,
      [clientKey, dayUtc],
    );

    const used = Number(current?.ticket_count ?? 0);
    if (used >= dailyLimit) {
      return {
        allowed: false,
        remaining: 0,
        resetAtUtc: tomorrowUtc,
      };
    }

    await this.sql.execute(
      `INSERT INTO daily_rate_limits (client_key, day_utc, ticket_count, updated_at)
       VALUES (?, ?, 1, ?)
       ON CONFLICT(client_key, day_utc) DO UPDATE SET
         ticket_count = daily_rate_limits.ticket_count + 1,
         updated_at = excluded.updated_at`,
      [clientKey, dayUtc, now.toISOString()],
    );

    return {
      allowed: true,
      remaining: Math.max(0, dailyLimit - (used + 1)),
      resetAtUtc: tomorrowUtc,
    };
  }
}
