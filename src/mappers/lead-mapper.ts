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
const SUBORIGEM_PADRAO = 'VESTI';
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
