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

app.post('/api/iniciar', async (req, res) => {
  if (estado.rodando) return res.status(409).json({ erro: 'Ja esta rodando' });

  const modo: 'teste' | 'envio' = req.body?.modo === 'envio' ? 'envio' : 'teste';

  estado.rodando = true;
  estado.cancelar = false;
  estado.modo = modo === 'teste' ? 'Teste' : 'Produção';
  estado.etapa = 'iniciando';
  estado.mensagem = `Iniciando modo ${estado.modo}...`;
  estado.atual = 0;
  estado.total = 0;
  estado.resultado = null;

  res.json({ iniciado: true, modo: estado.modo });

  try {
    // Força DRY_RUN conforme o modo escolhido
    const dryRunOriginal = env.DRY_RUN;
    (env as any).DRY_RUN = modo === 'teste';

    await runMigrations();
    const service = new LeadService();
    const resultado = await service.sincronizar((p: SyncProgress) => {
      if (estado.cancelar) throw new Error('Cancelado pelo usuario');
      estado.etapa = p.etapa;
      estado.atual = p.atual;
      estado.total = p.total;
      estado.mensagem = p.mensagem ?? '';
    });

    // Restaura DRY_RUN
    (env as any).DRY_RUN = dryRunOriginal;

    estado.resultado = resultado;
    estado.rodando = false;
    estado.etapa = 'concluido';
    estado.mensagem = 'Concluído';
  } catch (e: any) {
    estado.rodando = false;
    estado.etapa = 'erro';
    estado.mensagem = e.message;
    logger.error(e.message);
  }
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
