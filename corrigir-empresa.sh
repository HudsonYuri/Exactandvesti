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
echo "   Correcao: empresa em company_information.company_name"
echo "=========================================================="
echo -e "${NC}"

# Verifica se esta na pasta certa
if [ ! -f "package.json" ] || [ ! -d "src" ]; then
  echo -e "${RED}Execute este script dentro da pasta 'vesti-exact-integrator'${NC}"
  exit 1
fi

# Backup
echo -e "${BLUE}Fazendo backup...${NC}"
cp src/validators/lead-validator.ts src/validators/lead-validator.ts.bak3
cp src/mappers/lead-mapper.ts src/mappers/lead-mapper.ts.bak3
echo -e "${GREEN}Backups criados${NC}"

# Reescreve lead-validator.ts
echo -e "${BLUE}Atualizando lead-validator.ts...${NC}"

cat > src/validators/lead-validator.ts << 'VALIDATOREOF'
export interface LeadVesti {
  id: string;
  integration_id?: string;
  name?: string;
  phone?: string;
  email?: string;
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
  if (!lead.email || lead.email.trim() === '') {
    return { valido: false, motivo: 'E-mail ausente' };
  }
  const empresa = lead.company_information?.company_name;
  if (!empresa || empresa.trim() === '') {
    return { valido: false, motivo: 'Empresa (lead.name) ausente' };
  }
  return { valido: true };
}
VALIDATOREOF

echo -e "${GREEN}lead-validator.ts atualizado${NC}"

# Reescreve lead-mapper.ts
echo -e "${BLUE}Atualizando lead-mapper.ts...${NC}"

cat > src/mappers/lead-mapper.ts << 'MAPPEREOF'
import { normalizarNome } from '../utils/name';
import { normalizarTelefone } from '../utils/phone';
import { LeadVesti } from '../validators/lead-validator';

export interface ExactLeadPayload {
  name: string;
  source: string;
  subSource?: string;
  ddiPhone: string;
  phone: string;
  duplicityValidation: boolean;
}

export interface ExactPersonPayload {
  name: string;
  email: string;
  ddiPhone1: string;
  phone1: string;
}

export function mapearParaExact(lead: LeadVesti) {
  const tel = normalizarTelefone(lead.phone || '');
  if (!tel) {
    throw new Error('Telefone invalido apos normalizacao');
  }

  const empresa = lead.company_information?.company_name ?? lead.name ?? '';
  const origem = lead.origin ?? 'Link';
  const suborigem = lead.utm_source ?? undefined;

  const leadPayload: ExactLeadPayload = {
    name: empresa.trim(),
    source: origem.trim(),
    subSource: suborigem?.trim(),
    ddiPhone: tel.ddi,
    phone: tel.phone,
    duplicityValidation: true,
  };

  const personPayload: ExactPersonPayload = {
    name: normalizarNome(lead.name!),
    email: lead.email!.trim().toLowerCase(),
    ddiPhone1: tel.ddi,
    phone1: tel.phone,
  };

  return { leadPayload, personPayload };
}
MAPPEREOF

echo -e "${GREEN}lead-mapper.ts atualizado${NC}"

echo ""
echo -e "${VIOLET}"
echo "=========================================================="
echo "   CORRECAO APLICADA"
echo "=========================================================="
echo -e "${NC}"
echo ""
echo -e "${GREEN}O que mudou:${NC}"
echo "  - Interface LeadVesti agora tem company_information"
echo "  - Validador busca empresa em company_information.company_name"
echo "  - Mapper usa company_information.company_name"
echo "  - Fallback para lead.name se empresa nao existir"
echo ""
echo -e "${YELLOW}Backups:${NC}"
echo "  src/validators/lead-validator.ts.bak3"
echo "  src/mappers/lead-mapper.ts.bak3"
echo ""
echo -e "${GREEN}Rodando dry-run...${NC}"
echo ""

npm run dry-run
