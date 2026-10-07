#!/usr/bin/env bash

set -e

GREEN='\033[0;32m'
VIOLET='\033[0;35m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${VIOLET}"
echo "=========================================================="
echo "   Adicionando relatorio CSV"
echo "=========================================================="
echo -e "${NC}"

if [ ! -f "package.json" ] || [ ! -d "src" ]; then
  echo -e "${RED}Execute dentro da pasta 'vesti-exact-integrator'${NC}"
  exit 1
fi

# ─── Cria pasta de relatorios ─────────────────────────────
mkdir -p relatorios
echo -e "${GREEN}Pasta 'relatorios/' criada${NC}"

# ─── Utilitario de relatorio ──────────────────────────────
echo -e "${BLUE}Criando src/utils/relatorio.ts...${NC}"

cat > src/utils/relatorio.ts << 'RELEOF'
import fs from 'fs';
import path from 'path';

export type StatusProcessamento =
  | 'SUCCESS'
  | 'SKIPPED'
  | 'ERROR'
  | 'PENDING';

export interface LinhaRelatorio {
  id_vesti: string;
  nome: string;
  telefone: string;
  email: string;
  documento: string;
  empresa: string;
  status: StatusProcessamento;
  motivo: string;
  exact_lead_id: string;
  data: string;
}

const RELATORIOS_DIR = path.resolve(__dirname, '../../relatorios');

if (!fs.existsSync(RELATORIOS_DIR)) {
  fs.mkdirSync(RELATORIOS_DIR, { recursive: true });
}

/**
 * Escapa um valor para CSV (separador = ";").
 */
function escapar(valor: any): string {
  if (valor === null || valor === undefined) return '';
  const str = String(valor);
  if (str.includes(';') || str.includes('"') || str.includes('\n')) {
    return '"' + str.replace(/"/g, '""') + '"';
  }
  return str;
}

/**
 * Gera o nome do arquivo de execucao: execucao_YYYY-MM-DD_HHMMSS.csv
 */
function nomeArquivoExecucao(): string {
  const d = new Date();
  const pad = (n: number) => String(n).padStart(2, '0');
  const ts = `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}_${pad(d.getHours())}${pad(d.getMinutes())}${pad(d.getSeconds())}`;
  return `execucao_${ts}.csv`;
}

/**
 * Salva o CSV detalhado da execucao atual.
 */
export function salvarRelatorioExecucao(linhas: LinhaRelatorio[]): string {
  const arquivo = path.join(RELATORIOS_DIR, nomeArquivoExecucao());

  const cabecalho = [
    'id_vesti',
    'nome',
    'telefone',
    'email',
    'documento',
    'empresa',
    'status',
    'motivo',
    'exact_lead_id',
    'data',
  ].join(';');

  const corpo = linhas
    .map((l) =>
      [
        l.id_vesti,
        l.nome,
        l.telefone,
        l.email,
        l.documento,
        l.empresa,
        l.status,
        l.motivo,
        l.exact_lead_id,
        l.data,
      ]
        .map(escapar)
        .join(';')
    )
    .join('\n');

  // BOM UTF-8 para o Excel reconhecer acentos
  const conteudo = '\uFEFF' + cabecalho + '\n' + corpo + '\n';

  fs.writeFileSync(arquivo, conteudo, 'utf-8');
  return arquivo;
}

/**
 * Adiciona uma linha de resumo no historico.csv
 */
export function adicionarHistorico(resumo: {
  data: string;
  total: number;
  liberar: number;
  sucesso: number;
  ignorados: number;
  erros: number;
  modo: string;
  arquivo_detalhado: string;
}): void {
  const arquivo = path.join(RELATORIOS_DIR, 'historico.csv');
  const existe = fs.existsSync(arquivo);

  const cabecalho = [
    'data',
    'modo',
    'total_encontrado',
    'com_liberar',
    'sucesso',
    'ignorados',
    'erros',
    'arquivo_detalhado',
  ].join(';');

  const linha = [
    resumo.data,
    resumo.modo,
    resumo.total,
    resumo.liberar,
    resumo.sucesso,
    resumo.ignorados,
    resumo.erros,
    resumo.arquivo_detalhado,
  ]
    .map(escapar)
    .join(';');

  if (!existe) {
    fs.writeFileSync(arquivo, '\uFEFF' + cabecalho + '\n' + linha + '\n', 'utf-8');
  } else {
    fs.appendFileSync(arquivo, linha + '\n', 'utf-8');
  }
}
RELEOF

echo -e "${GREEN}relatorio.ts criado${NC}"

# ─── Reescreve lead-service.ts para usar o relatorio ──────
echo -e "${BLUE}Atualizando lead-service.ts...${NC}"

cp src/services/lead-service.ts src/services/lead-service.ts.bak-rel 2>/dev/null || true

cat > src/services/lead-service.ts << 'SERVICEEOF'
import { VestiClient } from '../api/vesti/vesti-client';
import { ExactClient } from '../api/exact/exact-client';
import { validarLead, LeadVesti } from '../validators/lead-validator';
import { mapearParaExact } from '../mappers/lead-mapper';
import {
  jaFoiProcessado,
  registrarTentativa,
  marcarSucesso,
  marcarErro,
} from '../db/processed-leads';
import { logger } from '../utils/logger';
import { env } from '../config/env';
import {
  LinhaRelatorio,
  salvarRelatorioExecucao,
  adicionarHistorico,
} from '../utils/relatorio';

export interface SyncProgress {
  etapa: string;
  atual: number;
  total: number;
  mensagem?: string;
}

function isLiberar(cliente: any): boolean {
  const perfil =
    cliente.profile?.name ??
    cliente.profile ??
    cliente.perfil?.name ??
    cliente.perfil;

  if (perfil === null || perfil === undefined) return true;
  if (typeof perfil === 'string') {
    return perfil.toUpperCase().trim() === 'LIBERAR';
  }
  return false;
}

function agora(): string {
  return new Date().toISOString().replace('T', ' ').substring(0, 19);
}

export class LeadService {
  private vesti = new VestiClient();
  private exact = new ExactClient();

  async sincronizar(onProgress?: (p: SyncProgress) => void) {
    const emit = (p: SyncProgress) => { if (onProgress) onProgress(p); };

    emit({ etapa: 'iniciando', atual: 0, total: 0, mensagem: 'Buscando cadastros na Vesti...' });
    logger.info('Iniciando sincronizacao Vesti -> Exact');

    const clientes = await this.buscarTodosClientes();
    logger.info(`Total de cadastros encontrados: ${clientes.length}`);

    const liberar = clientes.filter(isLiberar);
    logger.info(`Perfil "LIBERAR": ${liberar.length}`);
    emit({ etapa: 'filtrados', atual: liberar.length, total: liberar.length, mensagem: `${liberar.length} para processar` });

    const linhas: LinhaRelatorio[] = [];
    let sucesso = 0, ignorados = 0, erros = 0;

    for (let i = 0; i < liberar.length; i++) {
      const cliente = liberar[i];
      let resultado: 'SUCCESS' | 'SKIPPED' | 'ERROR' = 'SKIPPED';
      let motivo = '';
      let exactLeadId = '';

      try {
        const r = await this.processarCliente(cliente);
        resultado = r.resultado;
        motivo = r.motivo;
        exactLeadId = r.exactLeadId;
      } catch (e: any) {
        resultado = 'ERROR';
        motivo = e.message;
        logger.error(`Erro inesperado: ${e.message}`);
      }

      if (resultado === 'SUCCESS') sucesso++;
      else if (resultado === 'SKIPPED') ignorados++;
      else erros++;

      linhas.push({
        id_vesti: cliente.id,
        nome: cliente.name ?? '',
        telefone: cliente.phone ?? '',
        email: cliente.email ?? '',
        documento: (cliente as any).document ?? '',
        empresa: cliente.company_information?.company_name ?? '',
        status: resultado,
        motivo,
        exact_lead_id: exactLeadId,
        data: agora(),
      });

      emit({
        etapa: 'processando',
        atual: i + 1,
        total: liberar.length,
        mensagem: `[${i + 1}/${liberar.length}] ${cliente.name ?? 'sem nome'}`,
      });
    }

    // ─── Salvar relatorios ─────────────────────────────
    const arquivo = salvarRelatorioExecucao(linhas);
    logger.info(`Relatorio salvo: ${arquivo}`);

    adicionarHistorico({
      data: agora(),
      total: clientes.length,
      liberar: liberar.length,
      sucesso,
      ignorados,
      erros,
      modo: env.DRY_RUN ? 'DRY-RUN' : 'PRODUCAO',
      arquivo_detalhado: arquivo,
    });

    const resumo = `Concluido - sucesso: ${sucesso} / ignorados: ${ignorados} / erros: ${erros}`;
    logger.info(resumo);
    logger.info(`Relatorios em: relatorios/`);
    emit({ etapa: 'concluido', atual: liberar.length, total: liberar.length, mensagem: resumo });

    return { total: clientes.length, liberados: liberar.length, sucesso, ignorados, erros };
  }

  private async buscarTodosClientes(): Promise<LeadVesti[]> {
    const todos: LeadVesti[] = [];
    let page = 1;
    while (true) {
      const res = await this.vesti.listarClientes(page, 100);
      const items = res.response ?? [];
      if (items.length === 0) break;
      todos.push(...items);
      if (!res.links?.next) break;
      page++;
    }
    return todos;
  }

  private async processarCliente(cliente: LeadVesti): Promise<{
    resultado: 'SUCCESS' | 'SKIPPED' | 'ERROR';
    motivo: string;
    exactLeadId: string;
  }> {
    const id = cliente.id;

    if (jaFoiProcessado(id)) {
      return { resultado: 'SKIPPED', motivo: 'Ja processado anteriormente', exactLeadId: '' };
    }

    const validacao = validarLead(cliente);
    if (!validacao.valido) {
      registrarTentativa({ vesti_customer_id: id, status: 'SKIPPED', mensagem_erro: validacao.motivo });
      return { resultado: 'SKIPPED', motivo: validacao.motivo ?? '', exactLeadId: '' };
    }

    const { leadPayload } = mapearParaExact(cliente);

    const existente = await this.exact.buscarLeadPorTelefone(leadPayload.phone);
    if (existente) {
      registrarTentativa({ vesti_customer_id: id, status: 'SKIPPED', mensagem_erro: 'Lead ja existe no Exact' });
      return { resultado: 'SKIPPED', motivo: 'Lead ja existe no Exact', exactLeadId: String(existente.ID ?? '') };
    }

    if (env.DRY_RUN) {
      logger.info(`[DRY-RUN] [${id}] Lead SERIA criado: ${leadPayload.name}`);
      registrarTentativa({
        vesti_customer_id: id,
        status: 'PENDING',
        nome: leadPayload.name,
        telefone: leadPayload.phone,
        origem: leadPayload.source,
        suborigem: leadPayload.subSource,
      });
      return { resultado: 'SKIPPED', motivo: 'DRY-RUN (nada foi criado)', exactLeadId: '' };
    }

    try {
      const leadCriado = await this.exact.criarLead(leadPayload);
      const exactLeadId = String(leadCriado?.ID ?? leadCriado?.id ?? '');
      marcarSucesso(id, exactLeadId);
      logger.info(`[${id}] Lead criado no Exact - ID ${exactLeadId}`);
      return { resultado: 'SUCCESS', motivo: '', exactLeadId };
    } catch (e: any) {
      marcarErro(id, e.message);
      logger.error(`[${id}] erro: ${e.message}`);
      return { resultado: 'ERROR', motivo: e.message, exactLeadId: '' };
    }
  }
}
SERVICEEOF

echo -e "${GREEN}lead-service.ts atualizado${NC}"

# ─── Atualiza .gitignore ─────────────────────────────────
if ! grep -q "relatorios/" .gitignore 2>/dev/null; then
  echo "relatorios/" >> .gitignore
  echo -e "${GREEN}relatorios/ adicionado ao .gitignore${NC}"
fi

echo ""
echo -e "${VIOLET}"
echo "=========================================================="
echo "   RELATORIO INSTALADO"
echo "=========================================================="
echo -e "${NC}"
echo ""
echo "A cada execucao, o bot gera:"
echo "  relatorios/execucao_YYYY-MM-DD_HHMMSS.csv  (detalhado)"
echo "  relatorios/historico.csv                    (resumo acumulado)"
echo ""
echo -e "${YELLOW}Rodando dry-run para gerar o primeiro relatorio...${NC}"
echo ""

npm run dry-run 2>&1 | tail -10

echo ""
echo -e "${GREEN}Confere os arquivos:${NC}"
echo ""
ls -la relatorios/
