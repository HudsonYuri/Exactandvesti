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
