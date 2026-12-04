import { dbRun, dbGet } from './database';

export type LeadStatus = 'PENDING' | 'SUCCESS' | 'ERROR' | 'SKIPPED' | 'EXISTS';

export interface ProcessedLead {
  vesti_customer_id: string;
  vesti_integration_id?: string;
  nome?: string;
  empresa?: string;
  telefone?: string;
  email?: string;
  origem?: string;
  suborigem?: string;
  status: LeadStatus;
  exact_lead_id?: string;
  tentativas?: number;
  mensagem_erro?: string;
}

export async function jaFoiProcessado(vestiCustomerId: string): Promise<boolean> {
  const row = await dbGet(
    `SELECT 1 FROM processed_leads WHERE vesti_customer_id = ? AND status IN ('SUCCESS', 'EXISTS')`,
    [vestiCustomerId]
  );
  return !!row;
}

export async function registrarTentativa(lead: ProcessedLead) {
  const existing: any = await dbGet(
    `SELECT id FROM processed_leads WHERE vesti_customer_id = ?`,
    [lead.vesti_customer_id]
  );

  if (existing) {
    await dbRun(
      `UPDATE processed_leads SET
        status = ?,
        tentativas = tentativas + 1,
        mensagem_erro = ?,
        updated_at = CURRENT_TIMESTAMP
       WHERE id = ?`,
      [lead.status, lead.mensagem_erro ?? null, existing.id]
    );
    return;
  }

  await dbRun(
    `INSERT INTO processed_leads (
      vesti_customer_id, vesti_integration_id,
      nome, empresa, telefone, email, origem, suborigem,
      status, exact_lead_id, mensagem_erro
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
    [
      lead.vesti_customer_id,
      lead.vesti_integration_id ?? null,
      lead.nome ?? null,
      lead.empresa ?? null,
      lead.telefone ?? null,
      lead.email ?? null,
      lead.origem ?? null,
      lead.suborigem ?? null,
      lead.status,
      lead.exact_lead_id ?? null,
      lead.mensagem_erro ?? null,
    ]
  );
}

// Garante que a linha exista antes do UPDATE. Sem isso, um lead enviado em
// modo producao sem um dry-run antes nunca era registrado, e o bot tentava
// cria-lo de novo a cada execucao.
async function garantirLinha(vestiCustomerId: string) {
  await dbRun(
    `INSERT OR IGNORE INTO processed_leads (vesti_customer_id, status) VALUES (?, 'PENDING')`,
    [vestiCustomerId]
  );
}

export async function marcarSucesso(vestiCustomerId: string, exactLeadId: string) {
  await garantirLinha(vestiCustomerId);
  await dbRun(
    `UPDATE processed_leads SET
      status = 'SUCCESS',
      exact_lead_id = ?,
      processed_at = CURRENT_TIMESTAMP,
      updated_at = CURRENT_TIMESTAMP,
      mensagem_erro = NULL
     WHERE vesti_customer_id = ?`,
    [exactLeadId, vestiCustomerId]
  );
}

export async function marcarJaExistente(vestiCustomerId: string, mensagem: string) {
  await garantirLinha(vestiCustomerId);
  await dbRun(
    `UPDATE processed_leads SET
      status = 'EXISTS',
      mensagem_erro = ?,
      processed_at = CURRENT_TIMESTAMP,
      updated_at = CURRENT_TIMESTAMP
     WHERE vesti_customer_id = ?`,
    [mensagem, vestiCustomerId]
  );
}

export async function marcarErro(vestiCustomerId: string, mensagem: string) {
  await garantirLinha(vestiCustomerId);
  await dbRun(
    `UPDATE processed_leads SET
      status = 'ERROR',
      tentativas = tentativas + 1,
      mensagem_erro = ?,
      updated_at = CURRENT_TIMESTAMP
     WHERE vesti_customer_id = ?`,
    [mensagem, vestiCustomerId]
  );
}
