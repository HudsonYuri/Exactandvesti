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
