param([switch]$ConfigOnly)
$ErrorActionPreference = 'Stop'
$config = docker compose config --format json | ConvertFrom-Json
if ($LASTEXITCODE -ne 0) { throw 'Compose configuration failed' }
$db = $config.services.db
if ($db.environment.POSTGRES_DB -ne 'db_exam' -or $db.environment.POSTGRES_USER -ne 'admin') { throw 'Unexpected database or user' }
if (-not ($db.volumes | Where-Object { $_.source -eq 'pg-data' -and $_.target -eq '/var/lib/postgresql/data' })) { throw 'Missing PostgreSQL volume' }
if ($db.image -ne 'postgres:17') { throw "Expected postgres:17, got $($db.image)" }
Write-Output 'PASS Compose: image, database, user, volume'
if ($ConfigOnly) { return }
$sql = "SELECT current_database(), current_user, current_setting('server_version_num')::int / 10000, EXISTS (SELECT FROM pg_available_extensions WHERE name = 'btree_gist');"
$result = docker compose exec -T db psql -XAt -U admin -d db_exam -v ON_ERROR_STOP=1 -c $sql
if ($LASTEXITCODE -ne 0 -or $result -ne 'db_exam|admin|17|t') { throw "Database check failed: $result" }
Write-Output "PASS PostgreSQL: $result"
