export function normalizarTelefone(telefone: string): { ddi: string; phone: string } | null {
  if (!telefone) return null;
  const digits = telefone.replace(/\D/g, '');
  let ddi = '55';
  let numero = digits;
  if (digits.startsWith('55') && digits.length >= 12) {
    ddi = '55';
    numero = digits.slice(2);
  }
  numero = numero.replace(/^0+/, '');
  if (numero.length < 10 || numero.length > 11) return null;
  return { ddi, phone: numero };
}
