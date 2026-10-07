#!/usr/bin/env bash
set -e

GREEN='\033[0;32m'
VIOLET='\033[0;35m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${VIOLET}"
echo "=========================================================="
echo "   Atualizando painel (2 botoes: Teste + Enviar)"
echo "=========================================================="
echo -e "${NC}"

# ─── Backup ──────────────────────────────────────────
mkdir -p .backups
cp painel/index.html .backups/index.html.bak 2>/dev/null || true
cp src/painel/server.ts .backups/server.ts.bak 2>/dev/null || true

# ═══════════════════════════════════════════════════════
# 1. PAINEL HTML
# ═══════════════════════════════════════════════════════
echo -e "${BLUE}Atualizando painel/index.html...${NC}"

cat > painel/index.html << 'HTMLEOF'
<!DOCTYPE html>
<html lang="pt-BR">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>Vesti → Exact Spotter</title>
<style>
  * { margin: 0; padding: 0; box-sizing: border-box; }
  :root {
    --bg: #0a0a0b; --surface: #111113; --surface-2: #18181b;
    --border: #1f1f23; --border-light: #27272a;
    --text: #e4e4e7; --text-dim: #a1a1aa; --text-muted: #71717a;
    --violet: #a78bfa; --green: #4ade80; --amber: #fbbf24; --red: #f87171;
  }
  body {
    font-family: -apple-system, BlinkMacSystemFont, 'Inter', 'Segoe UI', sans-serif;
    background: var(--bg);
    background-image:
      radial-gradient(at 20% 0%, rgba(167, 139, 250, 0.08) 0px, transparent 50%),
      radial-gradient(at 80% 100%, rgba(74, 222, 128, 0.05) 0px, transparent 50%);
    color: var(--text); min-height: 100vh; line-height: 1.5;
  }
  .header {
    position: sticky; top: 0; z-index: 50;
    background: rgba(17, 17, 19, 0.7);
    backdrop-filter: blur(12px);
    border-bottom: 1px solid var(--border);
  }
  .header-inner {
    max-width: 1280px; margin: 0 auto;
    padding: 16px 24px;
    display: flex; align-items: center; justify-content: space-between;
  }
  .logo { display: flex; align-items: center; gap: 14px; }
  .logo-icon {
    width: 40px; height: 40px; border-radius: 12px;
    background: linear-gradient(135deg, #8b5cf6 0%, #d946ef 100%);
    display: flex; align-items: center; justify-content: center;
    box-shadow: 0 0 40px rgba(167, 139, 250, 0.25);
    font-size: 20px;
  }
  .logo-text h1 { font-size: 15px; font-weight: 600; color: #fff; }
  .logo-text .arrow { color: var(--text-muted); margin: 0 4px; }
  .logo-text p { font-size: 11px; color: var(--text-muted); margin-top: 1px; }
  .header-actions { display: flex; align-items: center; gap: 12px; }
  .status-pill {
    display: flex; align-items: center; gap: 8px;
    padding: 6px 14px; border-radius: 100px;
    background: rgba(74, 222, 128, 0.1);
    border: 1px solid rgba(74, 222, 128, 0.2);
    font-size: 12px; font-weight: 500; color: var(--green);
  }
  .status-dot {
    width: 6px; height: 6px; border-radius: 50%;
    background: var(--green);
    animation: pulse 2s ease-in-out infinite;
  }
  .status-dot.busy { background: var(--amber); animation: pulse 1s infinite; }
  @keyframes pulse {
    0%, 100% { opacity: 1; }
    50% { opacity: 0.4; }
  }
  .container {
    max-width: 1280px; margin: 0 auto;
    padding: 32px 24px;
    display: flex; flex-direction: column; gap: 20px;
  }
  .card {
    background: rgba(17, 17, 19, 0.7);
    backdrop-filter: blur(12px);
    border: 1px solid var(--border);
    border-radius: 16px;
  }
  .hero { padding: 32px; position: relative; overflow: hidden; }
  .hero::before {
    content: '';
    position: absolute; inset: 0;
    background: linear-gradient(135deg, rgba(167, 139, 250, 0.06) 0%, transparent 60%);
    pointer-events: none;
  }
  .hero-content { position: relative; }
  .badge {
    display: inline-flex; align-items: center; gap: 6px;
    padding: 4px 10px; border-radius: 100px;
    background: rgba(167, 139, 250, 0.1);
    border: 1px solid rgba(167, 139, 250, 0.2);
    font-size: 10px; font-weight: 600; color: var(--violet);
    text-transform: uppercase; letter-spacing: 0.06em;
    margin-bottom: 12px;
  }
  .hero h2 {
    font-size: 26px; font-weight: 700; color: #fff;
    letter-spacing: -0.02em; margin-bottom: 8px;
  }
  .hero p {
    font-size: 14px; color: var(--text-dim);
    max-width: 640px; line-height: 1.6;
    margin-bottom: 24px;
  }
  .hero p strong { color: var(--violet); font-weight: 600; }
  
  /* BOTOES DE ACAO */
  .action-row {
    display: flex; gap: 12px; flex-wrap: wrap;
    position: relative;
  }
  .btn {
    padding: 14px 24px; border-radius: 12px; border: none;
    font-size: 14px; font-weight: 600; font-family: inherit;
    cursor: pointer; display: inline-flex; align-items: center; gap: 10px;
    transition: all 0.2s; white-space: nowrap;
  }
  .btn:disabled { opacity: 0.4; cursor: not-allowed; transform: none !important; }
  
  .btn-teste {
    background: rgba(167, 139, 250, 0.15);
    color: var(--violet);
    border: 1px solid rgba(167, 139, 250, 0.3);
  }
  .btn-teste:hover:not(:disabled) {
    background: rgba(167, 139, 250, 0.25);
    transform: translateY(-1px);
  }
  
  .btn-enviar {
    background: linear-gradient(90deg, #4ade80 0%, #22c55e 50%, #4ade80 100%);
    background-size: 200% 100%;
    color: #0a0a0b;
    box-shadow: 0 8px 32px rgba(74, 222, 128, 0.25);
    animation: shimmer 3s linear infinite;
  }
  @keyframes shimmer {
    0% { background-position: 200% 0; }
    100% { background-position: -200% 0; }
  }
  .btn-enviar:hover:not(:disabled) {
    transform: translateY(-1px);
    box-shadow: 0 12px 40px rgba(74, 222, 128, 0.4);
  }
  
  .btn-parar {
    background: rgba(248, 113, 113, 0.15);
    color: var(--red);
    border: 1px solid rgba(248, 113, 113, 0.3);
  }
  .btn-parar:hover:not(:disabled) { background: rgba(248, 113, 113, 0.25); }
  
  .aviso {
    margin-top: 16px;
    padding: 12px 16px;
    border-radius: 10px;
    background: rgba(251, 191, 36, 0.08);
    border: 1px solid rgba(251, 191, 36, 0.2);
    font-size: 12px;
    color: #fbbf24;
    display: flex;
    align-items: flex-start;
    gap: 10px;
    line-height: 1.5;
  }
  .aviso strong { color: #fbbf24; }
  
  /* METRICAS */
  .metrics {
    display: grid; grid-template-columns: repeat(4, 1fr); gap: 16px;
  }
  .metric {
    padding: 20px; border-radius: 14px;
    background: rgba(17, 17, 19, 0.7);
    border: 1px solid var(--border);
    transition: all 0.2s;
  }
  .metric:hover { border-color: var(--border-light); transform: translateY(-2px); }
  .metric-header {
    display: flex; align-items: center; justify-content: space-between;
    margin-bottom: 16px;
  }
  .metric-icon {
    width: 36px; height: 36px; border-radius: 10px;
    display: flex; align-items: center; justify-content: center;
    font-size: 16px;
  }
  .metric-icon.violet { background: rgba(167, 139, 250, 0.1); color: var(--violet); }
  .metric-icon.amber { background: rgba(251, 191, 36, 0.1); color: var(--amber); }
  .metric-icon.green { background: rgba(74, 222, 128, 0.1); color: var(--green); }
  .metric-icon.red { background: rgba(248, 113, 113, 0.1); color: var(--red); }
  .metric-value {
    font-size: 32px; font-weight: 700; color: #fff;
    letter-spacing: -0.03em; line-height: 1; margin-bottom: 6px;
  }
  .metric-label { font-size: 12px; color: var(--text-muted); font-weight: 500; }
  
  /* PROGRESSO */
  .progress-card {
    padding: 24px; border-radius: 14px;
    background: rgba(17, 17, 19, 0.7);
    border: 1px solid var(--border);
  }
  .progress-header {
    display: flex; align-items: center; justify-content: space-between;
    margin-bottom: 20px;
  }
  .progress-title {
    font-size: 14px; font-weight: 600; color: #fff;
    display: flex; align-items: center; gap: 10px;
  }
  .progress-count { font-size: 13px; color: var(--text-muted); }
  .progress-count strong { color: var(--text); font-weight: 600; }
  .progress-bar {
    height: 8px; background: var(--surface-2);
    border-radius: 4px; overflow: hidden; margin-bottom: 20px;
  }
  .progress-fill {
    height: 100%; width: 0%;
    background: linear-gradient(90deg, #7c3aed, #a78bfa, #c4b5fd);
    border-radius: 4px; transition: width 0.4s ease;
    position: relative;
  }
  .progress-fill.prod {
    background: linear-gradient(90deg, #22c55e, #4ade80, #86efac);
  }
  .progress-fill::after {
    content: '';
    position: absolute; inset: 0;
    background: linear-gradient(90deg, transparent, rgba(255,255,255,0.3), transparent);
    animation: shimmerMove 2s ease-in-out infinite;
  }
  @keyframes shimmerMove {
    0% { transform: translateX(-100%); }
    100% { transform: translateX(100%); }
  }
  .progress-status {
    display: grid; grid-template-columns: repeat(4, 1fr); gap: 12px;
  }
  .stat-item {
    padding: 14px; border-radius: 10px;
    background: var(--surface-2);
    border: 1px solid var(--border);
  }
  .stat-label {
    font-size: 11px; color: var(--text-muted);
    font-weight: 500; text-transform: uppercase;
    letter-spacing: 0.04em; margin-bottom: 6px;
  }
  .stat-value {
    font-size: 20px; font-weight: 700;
    font-variant-numeric: tabular-nums; line-height: 1;
  }
  .stat-value.green { color: var(--green); }
  .stat-value.amber { color: var(--amber); }
  .stat-value.red { color: var(--red); }
  .stat-value.white { color: #fff; }
  
  /* LOG */
  .log-card {
    border-radius: 14px;
    background: rgba(17, 17, 19, 0.7);
    border: 1px solid var(--border);
    overflow: hidden;
  }
  .log-header {
    padding: 14px 20px; border-bottom: 1px solid var(--border);
    display: flex; align-items: center; justify-content: space-between;
  }
  .log-title {
    display: flex; align-items: center; gap: 8px;
    font-size: 13px; font-weight: 600; color: #fff;
  }
  .log-title .icon { color: var(--violet); }
  .traffic-lights { display: flex; gap: 6px; }
  .traffic-lights span { width: 10px; height: 10px; border-radius: 50%; }
  .traffic-lights span:nth-child(1) { background: rgba(248, 113, 113, 0.7); }
  .traffic-lights span:nth-child(2) { background: rgba(251, 191, 36, 0.7); }
  .traffic-lights span:nth-child(3) { background: rgba(74, 222, 128, 0.7); }
  .log-body {
    padding: 20px;
    font-family: 'SF Mono', 'Consolas', 'Monaco', monospace;
    font-size: 12px; line-height: 1.9;
    max-height: 320px; overflow-y: auto;
  }
  .log-line { display: flex; gap: 16px; }
  .log-time { color: var(--text-muted); flex-shrink: 0; }
  .log-msg { color: var(--text); }
  .log-msg.info { color: var(--violet); }
  .log-msg.success { color: var(--green); }
  .log-msg.warn { color: var(--amber); }
  .log-msg.error { color: var(--red); }
  .log-msg.dim { color: var(--text-dim); }
  .log-msg.bold { font-weight: 600; }
  
  /* RELATORIOS */
  .relatorios {
    padding: 20px; border-radius: 14px;
    background: rgba(17, 17, 19, 0.7);
    border: 1px solid var(--border);
  }
  .relatorios h3 {
    font-size: 14px; font-weight: 600; color: #fff;
    margin-bottom: 14px;
  }
  .relatorios-list {
    display: flex; flex-direction: column; gap: 8px;
  }
  .relatorio-item {
    display: flex; align-items: center; justify-content: space-between;
    padding: 10px 14px; border-radius: 8px;
    background: var(--surface-2);
    border: 1px solid var(--border);
    font-size: 13px;
  }
  .relatorio-item .nome {
    font-family: 'SF Mono', 'Consolas', monospace;
    color: var(--text-dim);
  }
  .relatorio-item a {
    color: var(--violet);
    text-decoration: none;
    font-weight: 500;
    font-size: 12px;
  }
  .relatorio-item a:hover { text-decoration: underline; }
  
  .footer {
    text-align: center; font-size: 11px;
    color: var(--text-muted); padding: 20px 0;
  }
  
  @media (max-width: 900px) {
    .metrics { grid-template-columns: repeat(2, 1fr); }
    .progress-status { grid-template-columns: repeat(2, 1fr); }
  }
  @media (max-width: 600px) {
    .metrics { grid-template-columns: 1fr; }
    .action-row { flex-direction: column; }
    .btn { width: 100%; justify-content: center; }
  }
</style>
</head>
<body>

<header class="header">
  <div class="header-inner">
    <div class="logo">
      <div class="logo-icon">⚡</div>
      <div class="logo-text">
        <h1>Vesti <span class="arrow">→</span> Exact</h1>
        <p>Integrador de Leads</p>
      </div>
    </div>
    <div class="header-actions">
      <div class="status-pill">
        <div class="status-dot" id="statusDot"></div>
        <span id="statusText">Sistema pronto</span>
      </div>
    </div>
  </div>
</header>

<main class="container">

  <!-- HERO COM OS 2 BOTOES -->
  <section class="card hero">
    <div class="hero-content">
      <div class="badge">✦ Pronto para iniciar</div>
      <h2>Sincronizar leads da Vesti</h2>
      <p>
        Escolha entre <strong>teste (não cria nada)</strong> ou
        <strong>envio real (cria leads no Exact)</strong>.
        Ambos os modos mostram o progresso em tempo real.
      </p>
      
      <div class="action-row">
        <button class="btn btn-teste" id="btnTeste">
          🧪 <span>Testar (Dry-Run)</span>
        </button>
        <button class="btn btn-enviar" id="btnEnviar">
          ⚡ <span>Enviar para o Exact</span>
        </button>
        <button class="btn btn-parar" id="btnParar" style="display:none;">
          ⏹ <span>Parar</span>
        </button>
      </div>
      
      <div class="aviso">
        <span>⚠</span>
        <div>
          <strong>Botão "Enviar" cria leads reais no Exact.</strong>
          Use o botão "Testar" primeiro para conferir o que será enviado.
          O bot nunca cria o mesmo lead duas vezes (controle via banco Turso).
        </div>
      </div>
    </div>
  </section>

  <!-- METRICAS -->
  <section class="metrics">
    <div class="metric">
      <div class="metric-header"><div class="metric-icon violet">▤</div></div>
      <div class="metric-value" id="mTotal">0</div>
      <div class="metric-label">Cadastros na Vesti</div>
    </div>
    <div class="metric">
      <div class="metric-header"><div class="metric-icon amber">✓</div></div>
      <div class="metric-value" id="mLiberados">0</div>
      <div class="metric-label">Para processar</div>
    </div>
    <div class="metric">
      <div class="metric-header"><div class="metric-icon green">+</div></div>
      <div class="metric-value" id="mCriados">0</div>
      <div class="metric-label">Leads criados</div>
    </div>
    <div class="metric">
      <div class="metric-header"><div class="metric-icon red">!</div></div>
      <div class="metric-value" id="mErros">0</div>
      <div class="metric-label">Erros</div>
    </div>
  </section>

  <!-- PROGRESSO -->
  <section class="progress-card">
    <div class="progress-header">
      <div class="progress-title">
        <span style="color: var(--violet);" id="progressIcon">◉</span>
        <span id="progressTitle">Aguardando início</span>
      </div>
      <div class="progress-count">
        <strong id="progressAtual">0</strong> de <strong id="progressTotal">0</strong>
      </div>
    </div>
    <div class="progress-bar">
      <div class="progress-fill" id="progressFill"></div>
    </div>
    <div class="progress-status">
      <div class="stat-item">
        <div class="stat-label">Sucesso</div>
        <div class="stat-value green" id="statSucesso">0</div>
      </div>
      <div class="stat-item">
        <div class="stat-label">Ignorados</div>
        <div class="stat-value amber" id="statIgnorados">0</div>
      </div>
      <div class="stat-item">
        <div class="stat-label">Erros</div>
        <div class="stat-value red" id="statErros">0</div>
      </div>
      <div class="stat-item">
        <div class="stat-label">Modo</div>
        <div class="stat-value white" id="statModo">—</div>
      </div>
    </div>
  </section>

  <!-- LOG -->
  <section class="log-card">
    <div class="log-header">
      <div class="log-title"><span class="icon">▶_</span><span>Log de execução</span></div>
      <div class="traffic-lights"><span></span><span></span><span></span></div>
    </div>
    <div class="log-body" id="logBody">
      <div class="log-line">
        <span class="log-time">--:--:--</span>
        <span class="log-msg dim">Aguardando início...</span>
      </div>
    </div>
  </section>

  <!-- RELATORIOS -->
  <section class="relatorios">
    <h3>📥 Relatórios gerados</h3>
    <div class="relatorios-list" id="relatoriosList">
      <div style="color: var(--text-muted); font-size: 13px;">Nenhum relatório ainda.</div>
    </div>
  </section>

  <footer class="footer">
    <strong>Vesti → Exact Spotter</strong> · v1.0.0
  </footer>

</main>

<script>
  const $ = (id) => document.getElementById(id);

  function log(msg, tipo = '') {
    const agora = new Date().toLocaleTimeString('pt-BR');
    const linha = document.createElement('div');
    linha.className = 'log-line';
    linha.innerHTML = `<span class="log-time">${agora}</span><span class="log-msg ${tipo}">${msg}</span>`;
    $('logBody').appendChild(linha);
    $('logBody').scrollTop = $('logBody').scrollHeight;
  }

  function setModo(modo) {
    $('statModo').textContent = modo;
    const fill = $('progressFill');
    if (modo === 'Produção') {
      fill.classList.add('prod');
    } else {
      fill.classList.remove('prod');
    }
  }

  async function atualizarStatus() {
    try {
      const res = await fetch('/api/status');
      const s = await res.json();

      // Status header
      if (s.rodando) {
        $('statusText').textContent = 'Executando...';
        $('statusDot').classList.add('busy');
        $('btnTeste').disabled = true;
        $('btnEnviar').disabled = true;
        $('btnParar').style.display = 'inline-flex';
      } else {
        $('statusText').textContent = 'Sistema pronto';
        $('statusDot').classList.remove('busy');
        $('btnTeste').disabled = false;
        $('btnEnviar').disabled = false;
        $('btnParar').style.display = 'none';
      }

      // Progresso
      $('progressTitle').textContent = s.mensagem || 'Aguardando início';
      $('progressAtual').textContent = s.atual || 0;
      $('progressTotal').textContent = s.total || 0;
      const pct = s.total > 0 ? (s.atual / s.total) * 100 : 0;
      $('progressFill').style.width = pct + '%';

      // Resultado
      if (s.resultado) {
        $('mTotal').textContent = s.resultado.total || 0;
        $('mLiberados').textContent = s.resultado.liberados || 0;
        $('mCriados').textContent = s.resultado.sucesso || 0;
        $('mErros').textContent = s.resultado.erros || 0;
        $('statSucesso').textContent = s.resultado.sucesso || 0;
        $('statIgnorados').textContent = s.resultado.ignorados || 0;
        $('statErros').textContent = s.resultado.erros || 0;
      }

      // Modo
      if (s.modo) setModo(s.modo);
    } catch (e) {}
  }

  async function atualizarRelatorios() {
    try {
      const res = await fetch('/api/relatorios');
      const data = await res.json();
      const lista = $('relatoriosList');
      if (!data.arquivos || data.arquivos.length === 0) {
        lista.innerHTML = '<div style="color: var(--text-muted); font-size: 13px;">Nenhum relatório ainda.</div>';
        return;
      }
      lista.innerHTML = data.arquivos.slice(0, 5).map(nome =>
        `<div class="relatorio-item">
          <span class="nome">${nome}</span>
          <a href="/api/relatorios/${nome}" download>📥 Baixar</a>
        </div>`
      ).join('');
    } catch (e) {}
  }

  async function iniciar(modo) {
    const modoTexto = modo === 'teste' ? 'TESTE (Dry-Run)' : 'ENVIO REAL';
    
    if (modo === 'envio') {
      if (!confirm(`⚠ ATENÇÃO\\n\\nIsso vai CRIAR leads REAIS no Exact Spotter.\\n\\nContinuar?`)) {
        return;
      }
    }

    log(`▶ Iniciando modo ${modoTexto}...`, 'info');
    
    try {
      const res = await fetch('/api/iniciar', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ modo })
      });
      const data = await res.json();
      if (!res.ok) {
        log(`Erro: ${data.erro || 'falha ao iniciar'}`, 'error');
      }
    } catch (e) {
      log('Erro: ' + e.message, 'error');
    }
  }

  $('btnTeste').addEventListener('click', () => iniciar('teste'));
  $('btnEnviar').addEventListener('click', () => iniciar('envio'));
  $('btnParar').addEventListener('click', async () => {
    log('⏹ Solicitando parada...', 'warn');
    await fetch('/api/parar', { method: 'POST' });
  });

  // Polling
  setInterval(atualizarStatus, 1000);
  setInterval(atualizarRelatorios, 3000);

  atualizarStatus();
  atualizarRelatorios();
</script>
</body>
</html>
HTMLEOF

echo -e "${GREEN}OK${NC}"

# ═══════════════════════════════════════════════════════
# 2. SERVIDOR EXPRESS
# ═══════════════════════════════════════════════════════
echo -e "${BLUE}Atualizando src/painel/server.ts...${NC}"

cat > src/painel/server.ts << 'SERVEREOF'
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
SERVEREOF

echo -e "${GREEN}OK${NC}"

echo ""
echo -e "${VIOLET}"
echo "=========================================================="
echo "   PAINEL ATUALIZADO"
echo "=========================================================="
echo -e "${NC}"
echo ""
echo "Novo painel com:"
echo "  - Botao 'Testar (Dry-Run)' — nao cria nada"
echo "  - Botao 'Enviar para o Exact' — cria leads reais"
echo "  - Botao 'Parar' — cancela execucao"
echo "  - Botao 'Baixar' em cada relatorio"
echo ""
echo "Rodando o painel localmente para testar..."
echo ""

npm run painel
