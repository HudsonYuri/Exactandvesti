#!/usr/bin/env bash

set -e

GREEN='\033[0;32m'
VIOLET='\033[0;35m'
BLUE='\033[0;34m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${VIOLET}"
echo "╔══════════════════════════════════════════════════════════╗"
echo "║   Correção: filtro para profile === null                ║"
echo "╚══════════════════════════════════════════════════════════╝"
echo -e "${NC}"

if [ ! -f "package.json" ] || [ ! -d "src" ]; then
  echo -e "${RED}✖ Execute dentro da pasta vesti-exact-integrator${NC}"
  exit 1
fi

echo -e "${BLUE}▶ Backup...${NC}"
cp src/services/lead-service.ts src/services/lead-service.ts.bak2

echo -e "${BLUE}▶ Atualizando lead-service.ts...${NC}"

# Substitui a função isLiberar
python3 - << 'PYEOF'
import re

path = 'src/services/lead-service.ts'
with open(path, 'r', encoding='utf-8') as f:
    conteudo = f.read()

# Nova função isLiberar — considera profile === null como "LIBERAR"
nova_funcao = '''/**
 * Verifica se o cliente Vesti está aguardando liberação.
 * Regra: profile === null significa que o botão "Liberar" está ativo no painel.
 * Quando profile.name === "Liberado", o vendedor já clicou e devemos ignorar.
 */
function isLiberar(cliente: any): boolean {
  const perfil =
    cliente.profile?.name ??
    cliente.profile ??
    cliente.perfil?.name ??
    cliente.perfil;

  // profile null/undefined => aguardando liberação
  if (perfil === null || perfil === undefined) {
    return true;
  }

  // Se tiver string, aceita apenas "LIBERAR" (caso algum dia exista)
  if (typeof perfil === 'string') {
    return perfil.toUpperCase().trim() === 'LIBERAR';
  }

  // Qualquer outro valor (ex: {name: "Liberado"}) => ignorar
  return false;
}'''

# Regex para substituir a função antiga (de /** ... */ até o } final)
padrao = r'/\*\*\s*\n\s*\*\s*Verifica se o perfil do cliente Vesti[\s\S]*?\n\}'
conteudo_novo = re.sub(padrao, nova_funcao, conteudo, count=1)

if conteudo_novo == conteudo:
    print('⚠ Não consegui substituir a função. Verifica o arquivo manualmente.')
    exit(1)

with open(path, 'w', encoding='utf-8') as f:
    f.write(conteudo_novo)

print('✔ Função isLiberar atualizada')
PYEOF

echo -e "${GREEN}✔ lead-service.ts atualizado${NC}"

echo ""
echo -e "${VIOLET}"
echo "╔══════════════════════════════════════════════════════════╗"
echo "║   ✔ FILTRO CORRIGIDO                                    ║"
echo "╚══════════════════════════════════════════════════════════╝"
echo -e "${NC}"

echo -e "${GREEN}Nova regra:${NC}"
echo ""
echo "  profile === null           → LIBERAR (envia ao Exact)"
echo "  profile.name === Liberado  → JÁ LIBERADO (ignora)"
echo "  qualquer outro valor       → IGNORA"
echo ""
echo -e "${GREEN}Rodando dry-run...${NC}"
echo ""

npm run dry-run
