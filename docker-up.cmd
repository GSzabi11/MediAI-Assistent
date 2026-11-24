@echo off
rem Teljes MediAI Dockerben (compose.yaml + compose.full.yaml). Elotte DB-mentes.
rem Az Ollama a hoston fusson. Bongeszo: http://localhost:5173
cd /d "%~dp0"
docker compose up -d db || goto :err
rem a Postgres fogadjon kapcsolatot, mielott mentunk (max ~60 mp)
set /a n=0
:waitdb
docker compose exec -T db pg_isready -q && goto :dbready
set /a n+=1
if %n% geq 30 goto :err
ping -n 3 127.0.0.1 >nul
goto :waitdb
:dbready
powershell -NoProfile -ExecutionPolicy Bypass -File tools\db-backup.ps1 || goto :err
docker compose -f compose.yaml -f compose.full.yaml up -d --build %* || goto :err
docker compose -f compose.yaml -f compose.full.yaml ps
echo.
echo Kesz: http://localhost:5173   (naplo: docker compose -f compose.yaml -f compose.full.yaml logs -f backend)
exit /b 0
:err
echo HIBA - a fenti uzenetet nezd meg.
exit /b 1
