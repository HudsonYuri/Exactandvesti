@echo off
title Vesti → Exact Spotter
cd /d "%~dp0"
echo.
echo ╔════════════════════════════════════════════╗
echo ║   VESTI -^> EXACT SPOTTER                   ║
echo ║   Abrindo painel...                        ║
echo ╚════════════════════════════════════════════╝
echo.
start "" http://localhost:3000
call npm run painel
pause
