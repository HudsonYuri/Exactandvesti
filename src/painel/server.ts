import express from 'express';
import path from 'path';
import fs from 'fs';
import { runMigrations } from '../db/migrations';
import { LeadService, SyncProgress } from '../services/lead-service';
import { env } from '../config/env';
import { logger } from '../utils/logger';

const app = express();
app.use(express.json());
app.use(express.static(path.resolve(__dirname, '../../painel')));

let estado = {
  rodando: false,
  modo: '—' as '—' | 'Teste' | 'Produção',
  etapa: 'idle',
  atual: 0,
  total: 0,
  mensagem: 'Aguardando inicio',
  resultado: null as any,
  cancelar: false,
};

app.get('/api/status', (_req, res) => {
  res.json({ ...estado, dryRun: env.DRY_RUN });
});

type Modo = 'teste' | 'envio';

function iniciarExecucao(modo: Modo): boolean {
  if (estado.rodando) return false;

  estado.rodando = true;
  estado.cancelar = false;
  estado.modo = modo === 'teste' ? 'Teste' : 'Produção';
  estado.etapa = 'iniciando';
  estado.mensagem = `Iniciando modo ${estado.modo}...`;
  estado.atual = 0;
  estado.total = 0;
  estado.resultado = null;

  void executar(modo);
  return true;
}

async function executar(modo: Modo) {
  // Força DRY_RUN conforme o modo escolhido e restaura no fim, mesmo se der
  // erro ou o usuario clicar em Parar.
  const dryRunOriginal = env.DRY_RUN;
  (env as any).DRY_RUN = modo === 'teste';

  try {
    await runMigrations();
    const service = new LeadService();
    const resultado = await service.sincronizar((p: SyncProgress) => {
      if (estado.cancelar) throw new Error('Cancelado pelo usuario');
      estado.etapa = p.etapa;
      estado.atual = p.atual;
      estado.total = p.total;
      estado.mensagem = p.mensagem ?? '';
    });

    estado.resultado = resultado;
    estado.etapa = 'concluido';
    estado.mensagem = 'Concluído';
  } catch (e: any) {
    estado.etapa = 'erro';
    estado.mensagem = e.message;
    logger.error(e.message);
  } finally {
    (env as any).DRY_RUN = dryRunOriginal;
    estado.rodando = false;
  }
}

app.post('/api/iniciar', (req, res) => {
  const modo: Modo = req.body?.modo === 'envio' ? 'envio' : 'teste';
  if (!iniciarExecucao(modo)) return res.status(409).json({ erro: 'Ja esta rodando' });
  res.json({ iniciado: true, modo: estado.modo });
});

// Envio automatico: um agendador externo (cron-job.org ou Cron Job do Render)
// chama /api/cron?chave=<CRON_SECRET>. A chamada tambem acorda a instancia
// gratuita do Render. Sem CRON_SECRET configurado, o endereco fica desligado.
app.all('/api/cron', (req, res) => {
  const segredo = process.env.CRON_SECRET;
  if (!segredo) return res.status(404).json({ erro: 'CRON_SECRET nao configurado' });

  const chave = req.query.chave ?? req.get('x-cron-secret');
  if (chave !== segredo) return res.status(401).json({ erro: 'Chave invalida' });

  if (!iniciarExecucao('envio')) return res.json({ iniciado: false, motivo: 'Ja esta rodando' });
  res.json({ iniciado: true, modo: estado.modo });
});

app.post('/api/parar', (_req, res) => {
  if (!estado.rodando) return res.json({ ok: true });
  estado.cancelar = true;
  res.json({ ok: true });
});

app.get('/api/relatorios', (_req, res) => {
  const dir = path.resolve(__dirname, '../../relatorios');
  if (!fs.existsSync(dir)) return res.json({ arquivos: [] });
  const arquivos = fs.readdirSync(dir)
    .filter(f => f.endsWith('.csv'))
    .sort()
    .reverse();
  res.json({ arquivos });
});

app.get('/api/relatorios/:nome', (req, res) => {
  const nome = req.params.nome;
  if (!/^[\w\-.]+\.csv$/.test(nome)) return res.status(400).end();
  const arquivo = path.resolve(__dirname, '../../relatorios', nome);
  if (!fs.existsSync(arquivo)) return res.status(404).end();
  res.download(arquivo);
});

const PORT = process.env.PORT || env.PAINEL_PORT;

app.listen(PORT, () => {
  logger.info(`Painel rodando em http://localhost:${PORT}`);
});
