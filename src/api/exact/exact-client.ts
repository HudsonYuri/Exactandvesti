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
