@echo off
setlocal

cd /d "%~dp0"

rem Pelo agendador (tarefa BOM_CEMAG_Diario) o bat e chamado com --agendado:
rem nesse caso nao pausa no fim. Com pause a janela ficava aberta esperando
rem uma tecla, a tarefa seguia "em execucao" e o agendador ignorava as
rem execucoes dos dias seguintes (MultipleInstances = IgnoreNew).
set "AGENDADO="
if /i "%~1"=="--agendado" set "AGENDADO=1"

rem Pelo agendador a janela fecha sozinha, entao toda a saida (git pull, npm
rem e a automacao) vai para logs_execucao\explosao_AAAA-MM-DD_HHMM.log: o bat
rem chama a si mesmo com a saida redirecionada. Logs com mais de 30 dias sao
rem apagados. Pelo atalho nada muda: a saida fica na janela.
if not defined AGENDADO goto inicio
if /i "%~2"=="--logando" goto inicio
if not exist "logs_execucao" mkdir "logs_execucao"
for /f %%d in ('powershell -NoProfile -Command "Get-Date -Format yyyy-MM-dd_HHmm"') do set "LOG_STAMP=%%d"
forfiles /p "logs_execucao" /m *.log /d -30 /c "cmd /c del @path" >nul 2>nul
call "%~f0" --agendado --logando > "logs_execucao\explosao_%LOG_STAMP%.log" 2>&1
exit /b %ERRORLEVEL%

:inicio

where git >nul 2>nul
if errorlevel 1 (
  echo [ERRO] Git nao encontrado no PATH.
  if not defined AGENDADO pause
  exit /b 1
)

where node >nul 2>nul
if errorlevel 1 (
  echo [ERRO] Node.js nao encontrado no PATH.
  if not defined AGENDADO pause
  exit /b 1
)

where npm >nul 2>nul
if errorlevel 1 (
  echo [ERRO] npm nao encontrado no PATH.
  if not defined AGENDADO pause
  exit /b 1
)

echo [1/4] Atualizando repositorio...
git pull --rebase
if errorlevel 1 (
  echo [ERRO] git pull --rebase falhou.
  if not defined AGENDADO pause
  exit /b 1
)

echo [2/4] Instalando dependencias npm...
call npm install
if errorlevel 1 (
  echo [ERRO] npm install falhou.
  if not defined AGENDADO pause
  exit /b 1
)

echo [3/4] Instalando navegador do Playwright...
call npx playwright install chromium
if errorlevel 1 (
  echo [ERRO] npx playwright install chromium falhou.
  if not defined AGENDADO pause
  exit /b 1
)

echo [4/4] Executando automacao...
rem Evita que variaveis de ambiente herdadas do Windows sobrescrevam o .env do projeto.
set "DB_HOST="
set "DB_PORT="
set "DB_NAME="
set "DB_USER="
set "DB_PASSWORD="
set "BASE_PROD="
set "CARRETAS_EXPLODIDAS_TABLE="
set "ITENS_EXPLODIDOS_TABLE="
node bom_cemag.js
set EXIT_CODE=%ERRORLEVEL%

if not "%EXIT_CODE%"=="0" (
  echo [ERRO] A automacao terminou com codigo %EXIT_CODE%.
)

if not defined AGENDADO pause
exit /b %EXIT_CODE%
