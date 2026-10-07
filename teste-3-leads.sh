#!/usr/bin/env bash

set -e

GREEN='\033[0;32m'
VIOLET='\033[0;35m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${VIOLET}"
echo "=========================================================="
echo "   TESTE CONTROLADO - 3 leads reais no Exact"
echo "=========================================================="
echo -e "${NC}"

if [ ! -f "package.json" ] || [ ! -d "src" ]; then
  echo -e "${RED}Execute dentro da pasta 'vesti-exact-integrator'${NC}"
  exit 1
fi

# Confirma com o usuario
echo -e "${YELLOW}ATENCAO: este teste vai CRIAR 3 LEADS REAIS no Exact Spotter.${NC}"
echo -e "${YELLOW}Depois voce pode apaga-los manualmente se quiser.${NC}"
echo ""
read -p "Continuar? (s/N): " resposta

if [ "$resposta" != "s" ] && [ "$resposta" != "S" ]; then
  echo -e "${RED}Cancelado.${NC}"
  exit 0
fi

# Backup do lead-service.ts
echo -e "${BLUE}Fazendo backup...${NC}"
cp src/services/lead-service.ts src/services/lead-service.ts.bak-teste3

# Adiciona slice(0,3) apos o filtro
echo -e "${BLUE}Limitando a 3 leads...${NC}"
sed -i 's/const liberar = clientes.filter(isLiberar);/const liberar = clientes.filter(isLiberar).slice(0, 3);/' src/services/lead-service.ts

# Vira DRY_RUN=false no .env
echo -e "${BLUE}Ativando modo PRODUCAO temporariamente...${NC}"
sed -i 's/^DRY_RUN=true/DRY_RUN=false/' .env

# Confirma
echo ""
echo -e "${GREEN}Configuracao atual:${NC}"
grep DRY_RUN .env
grep -n "slice(0, 3)" src/services/lead-service.ts || echo -e "${RED}ERRO: slice nao foi aplicado${NC}"
echo ""

echo -e "${YELLOW}Rodando teste...${NC}"
echo ""

# Roda
npx tsx src/index.ts 2>&1 | tail -30

# Volta o DRY_RUN=true
echo ""
echo -e "${BLUE}Voltando DRY_RUN=true...${NC}"
sed -i 's/^DRY_RUN=false/DRY_RUN=true/' .env

# Remove o slice
echo -e "${BLUE}Removendo limite de 3...${NC}"
cp src/services/lead-service.ts.bak-teste3 src/services/lead-service.ts

echo ""
echo -e "${VIOLET}"
echo "=========================================================="
echo "   TESTE CONCLUIDO"
echo "=========================================================="
echo -e "${NC}"
echo ""
echo -e "${GREEN}Confira no painel do Exact:${NC}"
echo "  1. Abra o Exact Spotter"
echo "  2. Veja se 3 novos leads foram criados"
echo "  3. Verifique: nome, telefone, CPF/CNPJ, origem, sub-origem, mercado"
echo ""
echo -e "${GREEN}Confira o CSV:${NC}"
ls -la relatorios/ | tail -3
echo ""
