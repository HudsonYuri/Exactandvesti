#!/usr/bin/env bash

set -e

GREEN='\033[0;32m'
VIOLET='\033[0;35m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${VIOLET}"
echo "=========================================================="
echo "   Correcao: header token_exact + payload aninhado"
echo "=========================================================="
echo -e "${NC}"

if [ ! -f "package.json" ] || [ ! -d "src" ]; then
  echo -e "${RED}Execute dentro da pasta 'vesti-exact-integrator'${NC}"
  exit 1
fi

# ─── 1. Atualiza .env ─────────────────────────────────
echo -e "${BLUE}Atualizando .env com novo token...${NC}"
sed -i 's|^EXACT_TOKEN=.*|EXACT_TOKEN=df430427-afb2-4661-aec8-d80c8c1a3c98|' .env
echo -e "${GREEN}.env atualizado${NC}"

# ─── 2. Backup dos arquivos ───────────────────────────
echo -e "${BLUE}Fazendo backups...${NC}"
cp src/api/exact/exact-client.ts src/api/exact/exact-client.ts.bak2
cp src/mappers/lead-mapper.ts src/mappers/lead-mapper.ts.bak7
echo -e "${GREEN}Backups criados${NC}"

# ─── 3. Reescreve exact-client.ts ─────────────────────
echo -e "${BLUE}Atualizando exact-client.ts...${NC}"

cat > src/api/exact/exact-client.ts << 'EXACTEOF'
import { env } from '../../config/env';
import { logger } from '../../utils/logger';

export class ExactClient {
  private baseUrl = env.EXACT_API_URL;
  private token = env.EXACT_TOKEN;

  private headers() {
    return {
      'token_exact': this.token,
      'Content-Type': 'application/json',
    };
  }

  /**
   * Verifica se ja existe lead com esse telefone.
   */
  async buscarLeadPorTelefone(phone: string): Promise<any | null> {
    const url = `${this.baseUrl}/Leads?$filter=phone1 eq '${phone}'`;
    const res = await fetch(url, { headers: this.headers() });

    if (!res.ok) return null;

    const data = await res.json();
    return data?.value?.[0] ?? null;
  }

  /**
   * Cria um lead no Exact Spotter.
   * Retorna o ID numerico criado (value na resposta 201).
   */
  async criarLead(payload: any): Promise<number> {
    logger.info(`POST /LeadsAdd - ${payload.lead?.name ?? '?'}`);

    const res = await fetch(`${this.baseUrl}/LeadsAdd`, {
      method: 'POST',
      headers: this.headers(),
      body: JSON.stringify(payload),
    });

    if (!res.ok) {
      const texto = await res.text();
      throw new Error(`Exact Lead erro ${res.status}: ${texto}`);
    }

    const data = await res.json();
    // A API retorna { "@odata.context": ..., "value": 52511571 }
    const id = data?.value ?? data?.ID ?? data?.id;
    if (!id) {
      throw new Error(`Exact Lead: resposta sem ID: ${JSON.stringify(data)}`);
    }
    return Number(id);
  }
}
EXACTEOF

echo -e "${GREEN}exact-client.ts atualizado${NC}"

# ─── 4. Reescreve lead-mapper.ts ──────────────────────
echo -e "${BLUE}Atualizando lead-mapper.ts...${NC}"

cat > src/mappers/lead-mapper.ts << 'MAPPEREOF'
import { normalizarNome } from '../utils/name';
import { normalizarTelefone } from '../utils/phone';
import { LeadVesti } from '../validators/lead-validator';

export interface ExactLeadInterno {
  name: string;
  source: string;
  subSource: string;
  industry: string;
  ddiPhone: string;
  phone: string;
  cpfcnpj?: string;
  funnelId?: number;
  stage?: string;
}

export interface ExactPayload {
  duplicityValidation: boolean;
  lead: ExactLeadInterno;
}

/**
 * Valores fixos definidos para o mapeamento.
 */
const ORIGEM_PADRAO = 'Inbound Marketing';
const SUBORIGEM_PADRAO = 'Em análise';
const MERCADO_PADRAO = 'Em Análise';

// Opcional: ID do funil. Se nao informado, o Exact usa o funil padrao.
// Se voce quiser forcar a entrada na coluna "Entrada", precisa do funnelId.
const FUNNEL_ID: number | undefined = undefined;

export function mapearParaExact(lead: LeadVesti): ExactPayload {
  const tel = normalizarTelefone(lead.phone || '');
  if (!tel) {
    throw new Error('Telefone invalido apos normalizacao');
  }

  const nomeLead = normalizarNome(lead.name ?? '');
  if (!nomeLead) {
    throw new Error('Nome do lead vazio');
  }

  const payload: ExactPayload = {
    duplicityValidation: true,
    lead: {
      name: nomeLead,
      source: ORIGEM_PADRAO,
      subSource: SUBORIGEM_PADRAO,
      industry: MERCADO_PADRAO,
      ddiPhone: tel.ddi,
      phone: tel.phone,
      cpfcnpj: lead.document?.trim() || undefined,
      funnelId: FUNNEL_ID,
    },
  };

  return payload;
}
MAPPEREOF

echo -e "${GREEN}lead-mapper.ts atualizado${NC}"

# ─── 5. Atualiza lead-service.ts (usar payload.lead) ─
echo -e "${BLUE}Atualizando lead-service.ts...${NC}"

cp src/services/lead-service.ts src/services/lead-service.ts.bak-exact2

# Substitui as referencias leadPayload.phone e leadPayload.name
sed -i 's/leadPayload\.phone/leadPayload.lead.phone/g' src/services/lead-service.ts
sed -i 's/leadPayload\.name/leadPayload.lead.name/g' src/services/lead-service.ts
sed -i 's/leadPayload\.source/leadPayload.lead.source/g' src/services/lead-service.ts
sed -i 's/leadPayload\.subSource/leadPayload.lead.subSource/g' src/services/lead-service.ts

echo -e "${GREEN}lead-service.ts atualizado${NC}"

echo ""
echo -e "${VIOLET}"
echo "=========================================================="
echo "   CORRECAO APLICADA"
echo "=========================================================="
echo -e "${NC}"
echo ""
echo "Resumo das mudancas:"
echo "  - Header: 'token_exact' (era 'Authorization')"
echo "  - Payload: aninhado em 'lead' (era plano)"
echo "  - ID retornado em 'value' (era ID/id)"
echo "  - Campo 'industry' (era 'market')"
echo "  - Campo 'cpfcnpj' (era 'document')"
echo ""
echo "Rodando dry-run para conferir..."
echo ""

npm run dry-run 2>&1 | tail -15

