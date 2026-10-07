#!/usr/bin/env bash

set -e

GREEN='\033[0;32m'
VIOLET='\033[0;35m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${VIOLET}"
echo "=========================================================="
echo "   Mapeamento final Vesti -> Exact Spotter"
echo "=========================================================="
echo -e "${NC}"

if [ ! -f "package.json" ] || [ ! -d "src" ]; then
  echo -e "${RED}Execute dentro da pasta 'vesti-exact-integrator'${NC}"
  exit 1
fi

echo -e "${BLUE}Fazendo backup...${NC}"
cp src/mappers/lead-mapper.ts src/mappers/lead-mapper.ts.bak6 2>/dev/null || true
cp src/api/exact/exact-client.ts src/api/exact/exact-client.ts.bak 2>/dev/null || true
echo -e "${GREEN}Backups criados${NC}"

# ─── MAPPER ────────────────────────────────────────────
echo -e "${BLUE}Atualizando lead-mapper.ts...${NC}"

cat > src/mappers/lead-mapper.ts << 'MAPPEREOF'
import { normalizarNome } from '../utils/name';
import { normalizarTelefone } from '../utils/phone';
import { LeadVesti } from '../validators/lead-validator';

export interface ExactLeadPayload {
  name: string;
  phone: string;
  ddiPhone: string;
  document?: string;
  marker: string;
  source: string;
  subSource: string;
  market: string;
  duplicityValidation: boolean;
}

/**
 * Mapeamento fixo Vesti -> Exact Spotter.
 * Origem, Sub-origem e Mercado sao valores fixos definidos pelo usuario.
 */
const MARCADOR_PADRAO = 'Comercial';
const ORIGEM_PADRAO = 'Inbound Marketing';
const SUBORIGEM_PADRAO = 'Em análise';
const MERCADO_PADRAO = 'Em Análise';

export function mapearParaExact(lead: LeadVesti) {
  const tel = normalizarTelefone(lead.phone || '');
  if (!tel) {
    throw new Error('Telefone invalido apos normalizacao');
  }

  const nomeLead = normalizarNome(lead.name ?? '');

  const payload: ExactLeadPayload = {
    name: nomeLead,
    phone: tel.phone,
    ddiPhone: tel.ddi,
    document: lead.document?.trim() || undefined,
    marker: MARCADOR_PADRAO,
    source: ORIGEM_PADRAO,
    subSource: SUBORIGEM_PADRAO,
    market: MERCADO_PADRAO,
    duplicityValidation: true,
  };

  return { leadPayload: payload };
}
MAPPEREOF

echo -e "${GREEN}lead-mapper.ts atualizado${NC}"

# ─── VALIDATOR (adicionar campo document) ──────────────
echo -e "${BLUE}Atualizando lead-validator.ts (campo document)...${NC}"

cat > src/validators/lead-validator.ts << 'VALIDATOREOF'
export interface LeadVesti {
  id: string;
  integration_id?: string;
  name?: string;
  phone?: string;
  email?: string;
  document?: string;
  company_information?: {
    company_name?: string;
    social_name?: string;
  };
  origin?: string;
  utm_source?: string | null;
  profile?: { id: string; name: string } | null;
}

export interface ValidationResult {
  valido: boolean;
  motivo?: string;
}

export function validarLead(lead: LeadVesti): ValidationResult {
  if (!lead.name || lead.name.trim() === '') {
    return { valido: false, motivo: 'Nome ausente' };
  }
  if (!lead.phone || lead.phone.trim() === '') {
    return { valido: false, motivo: 'Telefone ausente' };
  }
  return { valido: true };
}
VALIDATOREOF

echo -e "${GREEN}lead-validator.ts atualizado${NC}"

# ─── LEAD SERVICE (ajustar uso do mapper) ──────────────
echo -e "${BLUE}Atualizando lead-service.ts (novo mapper)...${NC}"

# Substitui as linhas que usam personPayload (que nao existe mais)
# por uma versao que so usa leadPayload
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

    let sucesso = 0, ignorados = 0, erros = 0;

    for (let i = 0; i < liberar.length; i++) {
      try {
        const resultado = await this.processarCliente(liberar[i]);
        if (resultado === 'SUCCESS') sucesso++;
        else if (resultado === 'SKIPPED') ignorados++;
        else erros++;

        emit({
          etapa: 'processando',
          atual: i + 1,
          total: liberar.length,
          mensagem: `[${i + 1}/${liberar.length}] ${liberar[i].name ?? 'sem nome'}`,
        });
      } catch (e: any) {
        erros++;
        logger.error(`Erro inesperado: ${e.message}`);
      }
    }

    const resumo = `Concluido - sucesso: ${sucesso} / ignorados: ${ignorados} / erros: ${erros}`;
    logger.info(resumo);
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

  private async processarCliente(cliente: LeadVesti): Promise<string> {
    const id = cliente.id;

    if (jaFoiProcessado(id)) {
      logger.debug(`[${id}] ja processado - pulando`);
      return 'SKIPPED';
    }

    const validacao = validarLead(cliente);
    if (!validacao.valido) {
      registrarTentativa({ vesti_customer_id: id, status: 'SKIPPED', mensagem_erro: validacao.motivo });
      logger.warn(`[${id}] ${validacao.motivo}`);
      return 'SKIPPED';
    }

    const { leadPayload } = mapearParaExact(cliente);

    const existente = await this.exact.buscarLeadPorTelefone(leadPayload.phone);
    if (existente) {
      registrarTentativa({ vesti_customer_id: id, status: 'SKIPPED', mensagem_erro: 'Lead ja existe no Exact' });
      logger.info(`[${id}] ja existe no Exact (ID ${existente.ID})`);
      return 'SKIPPED';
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
      return 'SKIPPED';
    }

    try {
      const leadCriado = await this.exact.criarLead(leadPayload);
      const exactLeadId = leadCriado?.ID ?? leadCriado?.id;
      marcarSucesso(id, String(exactLeadId));
      logger.info(`[${id}] Lead criado no Exact - ID ${exactLeadId}`);
      return 'SUCCESS';
    } catch (e: any) {
      marcarErro(id, e.message);
      logger.error(`[${id}] erro: ${e.message}`);
      return 'ERROR';
    }
  }
}
SERVICEEOF

echo -e "${GREEN}lead-service.ts atualizado${NC}"

echo ""
echo -e "${VIOLET}"
echo "=========================================================="
echo "   MAPEAMENTO FINAL APLICADO"
echo "=========================================================="
echo -e "${NC}"
echo ""
echo "Lead no Exact recebera:"
echo "  name        <- lead.name (nome da pessoa)"
echo "  phone       <- lead.phone normalizado"
echo "  ddiPhone    <- 55"
echo "  document    <- lead.document (CPF/CNPJ)"
echo "  marker      <- Comercial (fixo)"
echo "  source      <- Inbound Marketing (fixo)"
echo "  subSource   <- Em analise (fixo)"
echo "  market      <- Em Analise (fixo)"
echo ""
echo -e "${YELLOW}Rodando dry-run para conferir...${NC}"
echo ""

npm run dry-run 2>&1 | head -40
