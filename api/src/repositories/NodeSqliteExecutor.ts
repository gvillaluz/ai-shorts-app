import { DatabaseSync } from 'node:sqlite';
import type { SqlExecutor, SqlParam } from '../domain/models.js';

export class NodeSqliteExecutor implements SqlExecutor {
  constructor(private readonly db: DatabaseSync) {}

  public execSchema(schemaSql: string): void {
    this.db.exec('PRAGMA foreign_keys = ON;');
    this.db.exec(schemaSql);
  }

  public async queryAll<TRow>(sql: string, params: SqlParam[] = []): Promise<TRow[]> {
    const stmt = this.db.prepare(sql);
    return stmt.all(...params) as TRow[];
  }

  public async queryFirst<TRow>(sql: string, params: SqlParam[] = []): Promise<TRow | null> {
    const stmt = this.db.prepare(sql);
    const row = stmt.get(...params) as TRow | undefined;
    return row ?? null;
  }

  public async execute(sql: string, params: SqlParam[] = []): Promise<{ changes: number }> {
    const stmt = this.db.prepare(sql);
    const result = stmt.run(...params);
    return { changes: Number(result.changes ?? 0) };
  }
}
