export function normalizarNome(nome: string): string {
  if (!nome) return '';
  const preposicoes = ['de', 'da', 'do', 'das', 'dos', 'e'];
  return nome
    .trim()
    .replace(/\s+/g, ' ')
    .toLowerCase()
    .split(' ')
    .map((palavra, index) => {
      if (index > 0 && preposicoes.includes(palavra)) return palavra;
      return palavra.charAt(0).toUpperCase() + palavra.slice(1);
    })
    .join(' ');
}
