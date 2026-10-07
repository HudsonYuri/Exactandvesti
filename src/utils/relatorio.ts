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
