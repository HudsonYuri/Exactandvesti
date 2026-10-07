import { runMigrations } from './db/migrations';
import { LeadService } from './services/lead-service';
import { logger } from './utils/logger';
import { env } from './config/env';

async function main() {
  logger.info('══════════════════════════════════════════');
  logger.info('  Vesti → Exact Spotter — Integrador');
  logger.info(`  Modo: ${env.DRY_RUN ? 'DRY-RUN 🧪' : 'PRODUÇÃO ⚡'}`);
  logger.info('══════════════════════════════════════════');

  await await runMigrations();
  const service = new LeadService();
  await service.sincronizar();
}

main().catch((e) => {
  logger.error(`Erro fatal: ${e.message}`);
  process.exit(1);
});
