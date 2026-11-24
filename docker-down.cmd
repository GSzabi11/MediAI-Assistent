@echo off
rem Leallitja a Docker-es MediAI-t. A DB adata (db_data kotet) es a backend\data megmarad.
rem SOHA ne add hozza a -v kapcsolot: az a DB kotetet is torolne.
cd /d "%~dp0"
docker compose -f compose.yaml -f compose.full.yaml down
