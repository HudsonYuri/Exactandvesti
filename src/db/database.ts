import * as dotenv from 'dotenv';
import path from 'path';
import fs from 'fs';

dotenv.config();

// Usa o Turso sempre que as credenciais existirem. Antes dependia de
// NODE_ENV=production: sem essa variavel, o Render usava um SQLite local que
// e apagado a cada reinicio, e o controle de leads enviados se perdia.
const isProduction =
  !!process.env.TURSO_DATABASE_URL || process.env.NODE_ENV === 'production';

export interface DbRun {
  (sql: string, params?: any[]): Promise<any>;
}
export interface DbGet {
  (sql: string, params?: any[]): Promise<any>;
}
export interface DbAll {
  (sql: string, params?: any[]): Promise<any[]>;
}

export let dbRun: DbRun;
export let dbGet: DbGet;
export let dbAll: DbAll;

if (isProduction) {
  // ═══ TURSO (nuvem) ═══
  const { createClient } = require('@libsql/client');

  const client = createClient({
    url: process.env.TURSO_DATABASE_URL!,
    authToken: process.env.TURSO_AUTH_TOKEN!,
  });

  console.log('[DB] Conectado ao Turso (nuvem)');

  dbRun = async (sql: string, params: any[] = []) => {
    return client.execute({ sql, args: params });
  };

  dbGet = async (sql: string, params: any[] = []) => {
    const result = await client.execute({ sql, args: params });
    return result.rows[0] ?? null;
  };

  dbAll = async (sql: string, params: any[] = []) => {
    const result = await client.execute({ sql, args: params });
    return result.rows;
  };
} else {
  // ═══ SQLITE LOCAL (desenvolvimento) ═══
  const Database = require('better-sqlite3');

  const DATA_DIR = path.resolve(__dirname, '../../data');
  if (!fs.existsSync(DATA_DIR)) {
    fs.mkdirSync(DATA_DIR, { recursive: true });
  }

  const DB_PATH = path.join(DATA_DIR, 'controle.db');
  const localDb = new Database(DB_PATH);
  localDb.pragma('journal_mode = WAL');
  localDb.pragma('foreign_keys = ON');

  console.log('[DB] Conectado ao SQLite local');

  dbRun = async (sql: string, params: any[] = []) => {
    return localDb.prepare(sql).run(...params);
  };

  dbGet = async (sql: string, params: any[] = []) => {
    return localDb.prepare(sql).get(...params) ?? null;
  };

  dbAll = async (sql: string, params: any[] = []) => {
    return localDb.prepare(sql).all(...params);
  };
}
