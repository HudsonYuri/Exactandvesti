#!/usr/bin/env bash
cd "$(dirname "$0")"
echo "▶ Abrindo painel em http://localhost:3000"
(sleep 3 && xdg-open http://localhost:3000 2>/dev/null || open http://localhost:3000 2>/dev/null) &
npm run painel
