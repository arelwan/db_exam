# Запуск из корня проекта. Ключ -ConfigOnly пропускает подключение к БД.
param(
    [switch]$ConfigOnly
)

$ErrorActionPreference = 'Stop'

# 1. Проверяем настройки сервиса db без запуска контейнера.
$configJson = docker compose config --format json
if ($LASTEXITCODE -ne 0) {
    throw 'Не удалось прочитать конфигурацию Docker Compose.'
}

$config = $configJson | ConvertFrom-Json
$db = $config.services.db

if ($db.image -ne 'postgres:17') {
    throw "Ожидался образ postgres:17, получен $($db.image)."
}

if ($db.environment.POSTGRES_DB -ne 'db_exam') {
    throw 'В POSTGRES_DB должно быть указано имя базы db_exam.'
}

if ($db.environment.POSTGRES_USER -ne 'admin') {
    throw 'В POSTGRES_USER должен быть указан пользователь admin.'
}

$dataVolume = $db.volumes | Where-Object {
    $_.source -eq 'pg-data' -and
    $_.target -eq '/var/lib/postgresql/data'
}

if (-not $dataVolume) {
    throw 'Том pg-data должен быть подключён к /var/lib/postgresql/data.'
}

Write-Output 'PASS Compose: image, database, user, volume'

if ($ConfigOnly) {
    return
}

# 2. Запрашиваем параметры работающего сервера и доступность расширения.
$sql = @"
SELECT
    current_database(),
    current_user,
    current_setting('server_version_num')::int / 10000 AS major_version,
    EXISTS (
        SELECT 1
        FROM pg_available_extensions
        WHERE name = 'btree_gist'
    ) AS has_btree_gist;
"@

# Получаем одну строку без заголовков с разделителем | между полями.
$result = docker compose exec -T db psql -XAt `
    -U admin `
    -d db_exam `
    -v ON_ERROR_STOP=1 `
    -c $sql

if ($LASTEXITCODE -ne 0) {
    throw 'Не удалось выполнить запрос через psql. Проверьте запуск сервиса db и подключение.'
}

# 3. Сверяем каждое поле, чтобы сразу указать причину ошибки.
$database, $username, $majorVersion, $hasBtreeGist = $result -split '\|'

if ($database -ne 'db_exam') {
    throw "Ожидалась база db_exam, получена $database."
}

if ($username -ne 'admin') {
    throw "Ожидался пользователь admin, получен $username."
}

if ($majorVersion -ne '17') {
    throw "Ожидался PostgreSQL 17, получена версия $majorVersion."
}

if ($hasBtreeGist -ne 't') {
    throw 'Расширение btree_gist недоступно на сервере.'
}

Write-Output "PASS PostgreSQL: $result"
