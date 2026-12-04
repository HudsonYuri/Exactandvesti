import { VestiClient } from '../api/vesti/vesti-client';
import { ExactClient } from '../api/exact/exact-client';
import { validarLead, LeadVesti } from '../validators/lead-validator';
import { mapearParaExact } from '../mappers/lead-mapper';
import {
  jaFoiProcessado,
  registrarTentativa,
  marcarSucesso,
  marcarErro,
  marcarJaExistente,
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

    if (await jaFoiProcessado(id)) {
      return { resultado: 'SKIPPED', motivo: 'Ja processado anteriormente', exactLeadId: '' };
    }

    const validacao = validarLead(cliente);
    if (!validacao.valido) {
      await registrarTentativa({ vesti_customer_id: id, status: 'SKIPPED', mensagem_erro: validacao.motivo });
      return { resultado: 'SKIPPED', motivo: validacao.motivo ?? '', exactLeadId: '' };
    }

    // Monta o payload no formato correto: { duplicityValidation, lead: { ... } }
    let payload;
    try {
      payload = mapearParaExact(cliente);
    } catch (e: any) {
      return { resultado: 'SKIPPED', motivo: e.message, exactLeadId: '' };
    }

    // Verifica duplicidade pelo telefone normalizado
    const existente = await this.exact.buscarLeadPorTelefone(payload.lead.phone);
    if (existente) {
      await registrarTentativa({ vesti_customer_id: id, status: 'SKIPPED', mensagem_erro: 'Lead ja existe no Exact' });
      return { resultado: 'SKIPPED', motivo: 'Lead ja existe no Exact', exactLeadId: String(existente.id ?? '') };
    }

    if (env.DRY_RUN) {
      logger.info(`[DRY-RUN] [${id}] Lead SERIA criado: ${payload.lead.name}`);
      await registrarTentativa({
        vesti_customer_id: id,
        status: 'PENDING',
        nome: payload.lead.name,
        telefone: payload.lead.phone,
        origem: payload.lead.source,
        suborigem: payload.lead.subSource,
      });
      return { resultado: 'SKIPPED', motivo: 'DRY-RUN (nada foi criado)', exactLeadId: '' };
    }

    try {
      const exactLeadId = await this.exact.criarLead(payload);
      await marcarSucesso(id, String(exactLeadId));
      logger.info(`[${id}] Lead criado no Exact - ID ${exactLeadId}`);
      return { resultado: 'SUCCESS', motivo: '', exactLeadId: String(exactLeadId) };
    } catch (e: any) {
      // O Exact recusa com 400 "Lead already exists" quando o lead ja esta la.
      // Isso nao e erro: registra como ja existente para nao tentar de novo.
      if (/already exists/i.test(e.message)) {
        await marcarJaExistente(id, 'Lead ja existia no Exact');
        logger.info(`[${id}] Lead ja existia no Exact`);
        return { resultado: 'SKIPPED', motivo: 'Lead ja existia no Exact', exactLeadId: '' };
      }
      await marcarErro(id, e.message);
      logger.error(`[${id}] erro: ${e.message}`);
      return { resultado: 'ERROR', motivo: e.message, exactLeadId: '' };
    }
  }
}
