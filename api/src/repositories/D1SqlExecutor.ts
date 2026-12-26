import type { SqlExecutor, SqlParam } from '../domain/models.js';

export class D1SqlExecutor implements SqlExecutor {
  constructor(private readonly db: D1Database) {}

  public async queryAll<TRow>(sql: string, params: SqlParam[] = []): Promise<TRow[]> {
    const stmt = this.db.prepare(sql).bind(...params);
    const result = await stmt.all<TRow>();
    return result.results ?? [];
  }

  public async queryFirst<TRow>(sql: string, params: SqlParam[] = []): Promise<TRow | null> {
    const stmt = this.db.prepare(sql).bind(...params);
    const row = await stmt.first<TRow>();
    return row ?? null;
  }

  public async execute(sql: string, params: SqlParam[] = []): Promise<{ changes: number }> {
    const stmt = this.db.prepare(sql).bind(...params);
    const result = await stmt.run();
    return { changes: Number(result.meta?.changes ?? 0) };
  }
}
