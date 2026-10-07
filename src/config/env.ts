import dotenv from 'dotenv';
import { z } from 'zod';

dotenv.config();

const schema = z.object({
  VESTI_API_URL: z.string().url(),
  VESTI_API_KEY: z.string().min(1),
  VESTI_COMPANY_ID: z.string().min(1),

  EXACT_API_URL: z.string().url(),
  EXACT_TOKEN: z.string().min(1),

  DRY_RUN: z.string().default('true').transform(v => v === 'true'),
  LOG_LEVEL: z.enum(['debug', 'info', 'warn', 'error']).default('info'),

  PAINEL_PORT: z.string().default('3000').transform(Number),
});

const parsed = schema.safeParse(process.env);

if (!parsed.success) {
  console.error('❌ Erro nas variáveis de ambiente:');
  console.error(parsed.error.format());
  process.exit(1);
}

export const env = parsed.data;
