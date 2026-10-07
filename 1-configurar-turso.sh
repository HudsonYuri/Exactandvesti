#!/usr/bin/env bash
set -e

GREEN='\033[0;32m'
VIOLET='\033[0;35m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${VIOLET}"
echo "=========================================================="
echo "   1/3 - Configurar Turso"
echo "=========================================================="
echo -e "${NC}"

if [ ! -f "package.json" ] || [ ! -d "src" ]; then
  echo -e "${RED}Execute dentro da pasta 'vesti-exact-integrator'${NC}"
  exit 1
fi

# ─── 1. Instalar driver do Turso ──────────────────────
echo -e "${BLUE}Instalando @libsql/client...${NC}"
npm install @libsql/client
echo -e "${GREEN}OK${NC}"

# ─── 2. Backup dos arquivos que vao mudar ────────────
echo -e "${BLUE}Fazendo backups...${NC}"
cp src/db/database.ts src/db/database.ts.bak-turso
cp src/db/migrations.ts src/db/migrations.ts.bak-turso
cp src/db/processed-leads.ts src/db/processed-leads.ts.bak-turso
cp src/painel/server.ts src/painel/server.ts.bak-render 2>/dev/null || true
cp .env .env.bak-turso
echo -e "${GREEN}OK${NC}"

# ─── 3. database.ts (usa Turso em prod, SQLite local em dev) ─
echo -e "${BLUE}Reescrevendo src/db/database.ts...${NC}"

cat > src/db/database.ts << 'DBEOF'
import * as dotenv from 'dotenv';
import path from 'path';
import fs from 'fs';

dotenv.config();

const isProduction = process.env.NODE_ENV === 'production';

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
DBEOF

echo -e "${GREEN}OK${NC}"

# ─── 4. migrations.ts ────────────────────────────────
echo -e "${BLUE}Reescrevendo src/db/migrations.ts...${NC}"

cat > src/db/migrations.ts << 'MIGEOF'
import { dbRun } from './database';

export async function runMigrations() {
  await dbRun(`
    CREATE TABLE IF NOT EXISTS processed_leads (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      vesti_customer_id TEXT NOT NULL UNIQUE,
      vesti_integration_id TEXT,
      nome TEXT,
      empresa TEXT,
      telefone TEXT,
      email TEXT,
      origem TEXT,
      suborigem TEXT,
      status TEXT NOT NULL,
      exact_lead_id TEXT,
      tentativas INTEGER DEFAULT 1,
      mensagem_erro TEXT,
      created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      updated_at DATETIME DEFAULT CURRENT_TIMESTAMP,
      processed_at DATETIME
    )
  `);

  try { await dbRun(`CREATE INDEX IF NOT EXISTS idx_status ON processed_leads(status)`); } catch {}
  try { await dbRun(`CREATE INDEX IF NOT EXISTS idx_exact_lead ON processed_leads(exact_lead_id)`); } catch {}
  try { await dbRun(`CREATE INDEX IF NOT EXISTS idx_vesti_id ON processed_leads(vesti_customer_id)`); } catch {}

  console.log('Migracoes executadas');
}

if (require.main === module) {
  runMigrations().then(() => process.exit(0));
}
MIGEOF

echo -e "${GREEN}OK${NC}"

# ─── 5. processed-leads.ts ───────────────────────────
echo -e "${BLUE}Reescrevendo src/db/processed-leads.ts...${NC}"

cat > src/db/processed-leads.ts << 'PLEOF'
import { dbRun, dbGet } from './database';

export type LeadStatus = 'PENDING' | 'SUCCESS' | 'ERROR' | 'SKIPPED';

export interface ProcessedLead {
  vesti_customer_id: string;
  vesti_integration_id?: string;
  nome?: string;
  empresa?: string;
  telefone?: string;
  email?: string;
  origem?: string;
  suborigem?: string;
  status: LeadStatus;
  exact_lead_id?: string;
  tentativas?: number;
  mensagem_erro?: string;
}

export async function jaFoiProcessado(vestiCustomerId: string): Promise<boolean> {
  const row = await dbGet(
    `SELECT 1 FROM processed_leads WHERE vesti_customer_id = ? AND status = 'SUCCESS'`,
    [vestiCustomerId]
  );
  return !!row;
}

export async function registrarTentativa(lead: ProcessedLead) {
  const existing: any = await dbGet(
    `SELECT id FROM processed_leads WHERE vesti_customer_id = ?`,
    [lead.vesti_customer_id]
  );

  if (existing) {
    await dbRun(
      `UPDATE processed_leads SET
        status = ?,
        tentativas = tentativas + 1,
        mensagem_erro = ?,
        updated_at = CURRENT_TIMESTAMP
       WHERE id = ?`,
      [lead.status, lead.mensagem_erro ?? null, existing.id]
    );
    return;
  }

  await dbRun(
    `INSERT INTO processed_leads (
      vesti_customer_id, vesti_integration_id,
      nome, empresa, telefone, email, origem, suborigem,
      status, exact_lead_id, mensagem_erro
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    [
      lead.vesti_customer_id,
      lead.vesti_integration_id ?? null,
      lead.nome ?? null,
      lead.empresa ?? null,
      lead.telefone ?? null,
      lead.email ?? null,
      lead.origem ?? null,
      lead.suborigem ?? null,
      lead.status,
      lead.exact_lead_id ?? null,
      lead.mensagem_erro ?? null,
    ]
  );
}

export async function marcarSucesso(vestiCustomerId: string, exactLeadId: string) {
  await dbRun(
    `UPDATE processed_leads SET
      status = 'SUCCESS',
      exact_lead_id = ?,
      processed_at = CURRENT_TIMESTAMP,
      updated_at = CURRENT_TIMESTAMP,
      mensagem_erro = NULL
     WHERE vesti_customer_id = ?`,
    [exactLeadId, vestiCustomerId]
  );
}

export async function marcarErro(vestiCustomerId: string, mensagem: string) {
  await dbRun(
    `UPDATE processed_leads SET
      status = 'ERROR',
      mensagem_erro = ?,
      updated_at = CURRENT_TIMESTAMP
     WHERE vesti_customer_id = ?`,
    [mensagem, vestiCustomerId]
  );
}
PLEOF

echo -e "${GREEN}OK${NC}"

# ─── 6. Atualizar lead-service para usar await nas funcoes do DB ─
echo -e "${BLUE}Atualizando lead-service.ts (await no banco)...${NC}"
sed -i 's/if (jaFoiProcessado(id))/if (await jaFoiProcessado(id))/g' src/services/lead-service.ts
sed -i 's/registrarTentativa({/await registrarTentativa({/g' src/services/lead-service.ts
sed -i 's/  marcarSucesso(id/  await marcarSucesso(id/g' src/services/lead-service.ts
sed -i 's/  marcarErro(id/  await marcarErro(id/g' src/services/lead-service.ts
sed -i 's/runMigrations();/await runMigrations();/g' src/index.ts
echo -e "${GREEN}OK${NC}"

# ─── 7. Adicionar variaveis do Turso no .env ────────
if ! grep -q "TURSO_DATABASE_URL" .env; then
  echo "" >> .env
  echo "# ═══ TURSO (banco na nuvem) ═══" >> .env
  echo "TURSO_DATABASE_URL=" >> .env
  echo "TURSO_AUTH_TOKEN=" >> .env
fi

if ! grep -q "NODE_ENV" .env; then
  echo "" >> .env
  echo "NODE_ENV=development" >> .env
fi

echo -e "${GREEN}OK${NC}"

echo ""
echo -e "${VIOLET}"
echo "=========================================================="
echo "   1/3 - CONCLUIDO"
echo "=========================================================="
echo -e "${NC}"
echo ""
echo -e "${YELLOW}PROXIMO PASSO: preencher o .env com os dados do Turso${NC}"
echo ""
echo "Rodar agora:"
echo ""
echo "  nano .env"
echo ""
echo "E preencher:"
echo ""
echo "  TURSO_DATABASE_URL=libsql://seu-banco.turso.io"
echo "  TURSO_AUTH_TOKEN=seu_token_do_turso"
echo "  NODE_ENV=development"
echo ""
