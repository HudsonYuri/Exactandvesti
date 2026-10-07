import { env } from '../../config/env';
import { logger } from '../../utils/logger';

export class VestiClient {
  private baseUrl = env.VESTI_API_URL;
  private apiKey = env.VESTI_API_KEY;
  private companyId = env.VESTI_COMPANY_ID;

  async listarClientes(
    page = 1,
    perPage = 100,
    startDate?: string,
    endDate?: string
  ): Promise<any> {
    const hoje = new Date();
    const inicio = new Date();
    inicio.setDate(hoje.getDate() - 30);

    const start = startDate ?? this.formatarData(inicio);
    const end = endDate ?? this.formatarData(hoje);

    const params = new URLSearchParams({
      page: String(page),
      perpage: String(perPage),
      start_date: start,
      end_date: end,
    });

    const url = `${this.baseUrl}/v1/customers/company/${this.companyId}?${params}`;
    logger.debug(`GET ${url}`);

    const res = await fetch(url, {
      headers: {
        apikey: this.apiKey,
        'Content-Type': 'application/json',
      },
    });

    if (!res.ok) {
      throw new Error(`Vesti API erro ${res.status}: ${await res.text()}`);
    }

    return res.json();
  }

  private formatarData(d: Date): string {
    const y = d.getFullYear();
    const m = String(d.getMonth() + 1).padStart(2, '0');
    const day = String(d.getDate()).padStart(2, '0');
    return `${y}-${m}-${day} 00:00:00`;
  }
}
