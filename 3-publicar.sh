#!/usr/bin/env bash
set -e

GREEN='\033[0;32m'
VIOLET='\033[0;35m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo -e "${VIOLET}"
echo "=========================================================="
echo "   3/3 - Preparar publicacao"
echo "=========================================================="
echo -e "${NC}"

# Garantir .gitignore correto
for item in "node_modules/" "dist/" ".env" "data/" "relatorios/" "*.bak*"; do
  if ! grep -q "$item" .gitignore 2>/dev/null; then
    echo "$item" >> .gitignore
  fi
done

echo -e "${GREEN}.gitignore atualizado${NC}"

# Inicializar git se nao tiver
if [ ! -d ".git" ]; then
  git init
  git branch -M main
  echo -e "${GREEN}Git inicializado${NC}"
fi

echo ""
echo -e "${VIOLET}"
echo "=========================================================="
echo "   PROXIMO PASSO - MANUAL"
echo "=========================================================="
echo -e "${NC}"
echo ""
echo -e "${YELLOW}PASSO 1: Subir pro GitHub${NC}"
echo ""
echo "  1a. Crie um repositorio no GitHub: https://github.com/new"
echo "      Nome sugerido: vesti-exact-bot"
echo "      Deixe PRIVADO (importante!)"
echo ""
echo "  1b. No terminal, rode:"
echo ""
echo "      git add ."
echo "      git commit -m \"Bot Vesti -> Exact Spotter\""
echo "      git remote add origin https://github.com/SEU-USUARIO/vesti-exact-bot.git"
echo "      git push -u origin main"
echo ""
echo -e "${YELLOW}PASSO 2: Criar Web Service no Render${NC}"
echo ""
echo "  2a. Acesse https://dashboard.render.com"
echo "  2b. New > Web Service"
echo "  2c. Conecte seu GitHub e escolha o repositorio"
echo "  2d. Preencha:"
echo "       Name: vesti-exact-bot"
echo "       Runtime: Node"
echo "       Build Command: npm install"
echo "       Start Command: npm run start:prod"
echo "       Instance Type: Free"
echo ""
echo -e "${YELLOW}PASSO 3: Variaveis de ambiente no Render${NC}"
echo ""
echo "  Adicione UMA POR UMA no painel do Render:"
echo ""
echo "    VESTI_API_URL=https://integracao.meuvesti.com/api"
echo "    VESTI_API_KEY=<sua chave>"
echo "    VESTI_COMPANY_ID=<seu company id>"
echo "    EXACT_API_URL=https://api.exactspotter.com/v3"
echo "    EXACT_TOKEN=<seu token exact>"
echo "    TURSO_DATABASE_URL=<url do turso>"
echo "    TURSO_AUTH_TOKEN=<token do turso>"
echo "    NODE_ENV=production"
echo "    DRY_RUN=false"
echo "    LOG_LEVEL=info"
echo ""
echo -e "${YELLOW}PASSO 4: Deploy${NC}"
echo ""
echo "  Clique em 'Create Web Service'"
echo "  Aguarde o build (2-3 minutos)"
echo "  Voce vai receber uma URL tipo: https://vesti-exact-bot.onrender.com"
echo "  Compartilhe essa URL com sua equipe!"
echo ""
echo -e "${GREEN}Pronto!${NC}"
echo ""
