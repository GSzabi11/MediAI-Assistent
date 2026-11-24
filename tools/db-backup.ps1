# Postgres-mentés a futó compose `db` konténerből (pg_dump, egyedi formátum).
# Eredmény: db-backups\mediai_<időpont>.dump (gitignore — betegadat!).
# Visszaállítás (üres / eldobható DB-re):
#   docker compose exec -T db pg_restore -U postgres -d mydatabase --clean --if-exists < db-backups\<fájl>.dump
param([string]$OutDir = (Join-Path $PSScriptRoot '..\db-backups'))
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')

$envVars = @{}
if (Test-Path .env) {
    Get-Content .env | Where-Object { $_ -match '^\s*([A-Z_]+)\s*=\s*(.*)$' } | ForEach-Object {
        $envVars[$Matches[1]] = $Matches[2].Trim()
    }
}
$user = if ($envVars.POSTGRES_USER) { $envVars.POSTGRES_USER } else { 'postgres' }
$db = if ($envVars.POSTGRES_DB) { $envVars.POSTGRES_DB } else { 'mydatabase' }

New-Item -ItemType Directory -Force $OutDir | Out-Null
$file = Join-Path (Resolve-Path $OutDir) ("mediai_{0:yyyyMMdd_HHmmss}.dump" -f (Get-Date))

# a dump a konténerben készül, onnan másoljuk ki (a PowerShell-átirányítás elrontaná a bináris kimenetet)
docker compose exec -T db pg_dump -U $user -d $db -Fc -f /tmp/mediai.dump
if ($LASTEXITCODE -ne 0) { throw "pg_dump sikertelen (fut a db konténer? docker compose up -d db)" }
$cid = (docker compose ps -q db).Trim()
docker cp "${cid}:/tmp/mediai.dump" $file
if ($LASTEXITCODE -ne 0) { throw "docker cp sikertelen" }
docker compose exec -T db rm -f /tmp/mediai.dump | Out-Null

$size = (Get-Item $file).Length
if ($size -lt 1024) { throw "A mentés gyanúsan kicsi ($size bájt): $file" }
Write-Host ("DB-mentés kész: {0} ({1:N1} MB)" -f $file, ($size / 1MB))
