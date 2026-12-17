# ОПБД · Вариант 19 — Автопрокат

Учебная база PostgreSQL для федеральной сети проката легковых машин и грузовиков. Компания оформляет обычные и беспилотные поездки, принимает машины в разных филиалах и учитывает платежи, техническое обслуживание и страховые случаи.

**33 таблицы · 9 схем · 4 последовательных задания · 7 SQL-тестов**

[Трактовка задания](docs/interpretaton_tor.md) · [Допущения](docs/dev_assumptions.md) · [Нормализация](docs/normalization_docs.md) · [Словарь данных](docs/database_structure.md) · [Миграция](docs/diff.md) · [Результаты](docs/test_results.md)

## Что можно проверить за несколько минут

Если учебные данные уже загружены, переходите к [примерам запросов](#примеры-запросов). На новой копии сначала выполните [развёртывание](#развёртывание).

| Сценарий | Ожидаемый результат на учебных данных |
|---|---|
| Возврат машины по договору `-1` | 750 км за трое суток, 150 км сверх лимита, оплаченный штраф 2250 ₽ |
| Самостоятельный заказ ребёнка `-301` | Машина уровня 5, заказчик — родитель. При отзыве согласия выдача отклоняется |
| Загрузка сети в январе 2025 года | 240 часов аренды из 37 176 доступных, или 0,65% |
| Доступ клиента `exam_client_demo` | Видны 83 договора одного заказчика из 301 договора сети |
| Заявление `DEMO-CLAIM` | В истории отражены подача и переход на рассмотрение |

## Стек и выбор СУБД

Используются PostgreSQL 17 (проверено на 17.12), SQL, PL/pgSQL, расширение `btree_gist`, Docker Compose, PowerShell, Git, GitHub и Markdown.

Для сети с большим потоком заказов, сопоставимым по характеру с сервисом Яндекс Go, важны согласованные действия разных филиалов. В PostgreSQL ограничение GiST запрещает пересечение бронирований одной машины, а транзакция объединяет возврат, изменение пробега и начисление штрафа. MVCC поддерживает одновременную работу читателей и авторов изменений. Политики RLS ограничивают чтение клиентских данных. Диапазоны времени позволяют разделить аренду на части по месяцам прямо в SQL.

При росте объёма данных можно рассмотреть секционирование журналов и реплики для чтения. В проекте развёрнут один локальный экземпляр. Испытания под нагрузкой федеральной сети не проводились.

## Структура проекта

| Путь | Содержание |
|---|---|
| [docker-compose.yaml](docker-compose.yaml) | Сервис `db`, порт `127.0.0.1:5432`, том `pg-data` |
| [tasks/](tasks/) | Задания, выполняемые по порядку |
| [seeds/](seeds/) | Генерация и удаление учебных записей |
| [tests/](tests/) | Проверка окружения и SQL-сценарии |
| [docs/](docs/) | Проектные решения, словарь, сравнение схем и результаты |

### Модель данных

| Схема | Таблиц | Назначение |
|---|---:|---|
| [clients](docs/database_structure.md#clients) | 5 | Профили, удостоверения, категории прав и согласия |
| [fleet](docs/database_structure.md#fleet) | 5 | Категории, модели, машины, состояния и перемещения |
| [rental](docs/database_structure.md#rental) | 3 | Тарифы, договоры и снимки условий |
| [monitoring](docs/database_structure.md#monitoring) | 4 | Наблюдение родителя и диспетчера, события и доступ к салону |
| [finance](docs/database_structure.md#finance) | 3 | Платежи, залоги и штрафы |
| [infrastructure](docs/database_structure.md#infrastructure) | 2 | Филиалы и сотрудники |
| [maintenance](docs/database_structure.md#maintenance) | 5 | ТО, топливо, карты, станции и заправки |
| [insurance](docs/database_structure.md#insurance) | 6 | Полисы, ДТП, страховщики, заявления, статусы и сообщения |
| [reporting](docs/database_structure.md#reporting) | 0 | Одно представление загрузки по филиалам и месяцам |

### ER-диаграмма

[Открыть SVG для увеличения](docs/erd/database.svg) · [Исходник PlantUML](docs/erd/database.puml) · [Словарь полей и ограничений](docs/database_structure.md)

![Связи 33 таблиц автопроката и источники месячного отчёта](docs/erd/database.svg)

Начните с `rental.rental_contracts` в жёлтом блоке. Договор связывает заказчика, машину, тариф и филиалы. От него можно перейти к платежам, наблюдению и ДТП. У нескольких связей с одной таблицей подписаны имена полей, например `pickup_branch_id` и `return_branch_id`.

Сплошные линии показывают 51 внешний ключ. Число у конца линии указывает, сколько записей с этой стороны может соответствовать одной записи с другой. Например, у договора может быть один залог или ни одного (`0..1`), а штрафов — любое количество (`0..*`). Пунктир ведёт от трёх источников данных к расчётному представлению. Составные ограничения перечислены в словаре.

Для повторной генерации использовались Java 21 и PlantUML 1.2025.4. Из корня проекта в PowerShell укажите путь к локальному JAR.

```powershell
$jar = 'C:\tools\plantuml-1.2025.4.jar'
java '-Djava.awt.headless=true' '-DPLANTUML_LIMIT_SIZE=16000' -jar $jar -charset UTF-8 -nometadata -tsvg docs/erd/database.puml
```

## Развёртывание

### 1. Запуск PostgreSQL

Понадобятся запущенный Docker с Compose и PowerShell 7. Все команды выполняются из корня репозитория в одном сеансе. В новой копии создайте локальный файл `.env` со строкой `POSTGRES_PASSWORD=ваш_локальный_пароль`, указав собственный пароль. Файл исключён из Git. Пароль применяется при первой инициализации тома.

```powershell
./tests/test_environment.ps1 -ConfigOnly
docker compose up -d --no-deps --wait db
./tests/test_environment.ps1
```

Сервис `gui` не участвует в работе. Для остановки без удаления данных используйте `docker compose stop db`.

### 2. Подготовка запуска SQL

Функция передаёт UTF-8 в `psql` внутри контейнера. При первой ошибке выполнение текущего сценария прекращается.

```powershell
function Invoke-ExamSqlFile([string]$Path) {
    $OutputEncoding = [System.Text.UTF8Encoding]::new($false)
    Get-Content -LiteralPath $Path -Raw -Encoding utf8 -ErrorAction Stop |
        docker compose exec -T db psql -X -U admin -d db_exam -v ON_ERROR_STOP=1

    if ($LASTEXITCODE -ne 0) {
        throw "Ошибка выполнения $Path"
    }
}

docker compose exec -T db psql -X -U admin -d db_exam -c "SELECT to_regclass('rental.rental_contracts') AS contracts, to_regclass('insurance.insurance_claims') AS claims;"
```

Если обе таблицы уже есть, пропустите шаг 3. Если есть только `contracts`, проверьте, на каком задании остановилось развёртывание. Каждый файл фиксирует собственную транзакцию. Повторный запуск с первого файла поверх существующей схемы не предусмотрен.

### 3. Создание схемы в пустой базе

| Порядок | Файл | Результат |
|---|---|---|
| 1 | [Ядро](tasks/variant19_zadanie1.sql) | Шесть нормализованных таблиц |
| 2 | [Расширение](tasks/variant19_zadanie2.sql) | 29 таблиц, внешние ключи, индексы и ограничения |
| 3 | [Логика](tasks/variant19_zadanie3.sql) | Функции, триггеры, отчёт, роли и RLS |
| 4 | [Миграция](tasks/variant19_zadanie4.sql) | 33 таблицы, перенос полисов и поддержка обмена со страховщиками |

```powershell
foreach ($number in 1..4) {
    Invoke-ExamSqlFile "./tasks/variant19_zadanie$number.sql"
}
```

Запуск рассчитан на владельца учебной базы с правом создавать расширения и роли. Роли PostgreSQL действуют на весь кластер. Для клиента используется отдельная роль с ограниченным чтением.

### 4. Примеры и тесты

В [наборе](seeds/add_synthetics_datas.sql) пять филиалов, 25 сотрудников, 100 клиентов, 50 машин, 300 завершённых договоров за 2025 год и одна дополнительная бронь. Проверить наличие примеров можно по договору `-1`.

```powershell
docker compose exec -T db psql -X -U admin -d db_exam -c "SELECT count(*) FROM rental.rental_contracts WHERE id = -1;"
```

Если учебный набор ещё не загружен, выполните один раз в подготовленной базе со свободными отрицательными идентификаторами.

```powershell
Invoke-ExamSqlFile ./seeds/add_synthetics_datas.sql
```

Для повторной проверки уже заполненной базы достаточно функции из шага 2 и следующего цикла.

```powershell
foreach ($file in Get-ChildItem ./tests/test_*.sql) {
    Invoke-ExamSqlFile $file.FullName
    Write-Output "PASS $($file.Name)"
}
```

Тесты рассчитаны на исходные примеры и завершаются откатом. Для удаления набора предусмотрен отдельный [сценарий очистки](seeds/remove_synthetics_datas.sql). Только когда примеры больше не нужны, выполните `Invoke-ExamSqlFile ./seeds/remove_synthetics_datas.sql`. Скрипт проверяет контрольные признаки набора и удаляет записи в порядке зависимостей. При изменении состава примеров возможен отказ. Используйте отдельную учебную базу.

## Примеры запросов

Откройте сеанс `docker compose exec db psql -X -U admin -d db_exam`. Для выхода используйте `\q`.

### Возврат и начисление за лишние километры

```sql
SELECT c.id, c.end_mileage - c.start_mileage AS km,
       c.total_cost, f.amount AS fine, f.is_paid
FROM rental.rental_contracts c
JOIN finance.fines f ON f.contract_id = c.id
WHERE c.id = -1 AND f.reason = 'overmileage';
```

Базовая стоимость составляет 9000 ₽. Начисление за перепробег хранится отдельно, поэтому его можно оплатить своим платежом.

### Загрузка по филиалам

```sql
SELECT b.city, u.vehicle_count, u.rented_hours, u.available_hours, u.utilization_pct
FROM reporting.monthly_fleet_utilization u
JOIN infrastructure.branches b ON b.id = u.branch_id
WHERE u.month_start = DATE '2025-01-01'
ORDER BY b.city;
```

[Годовой отчёт по всей сети](docs/test_results.md) суммирует машино-часы каждого филиала.

### Проверка доступа арендатора

```sql
BEGIN;
SET LOCAL ROLE exam_client_demo;
SELECT client_id, count(*) FROM rental.rental_contracts GROUP BY client_id;
ROLLBACK;
```

В результате одна строка для клиента `-1`. После отката сеанс возвращается к исходной роли.

## Готовность к сдаче

- [x] Четыре SQL-задания, загрузка и очистка примеров.
- [x] Нормализация, трактовка задания, допущения и словарь данных.
- [x] Триггер перепробега, месячный отчёт и приватность.
- [x] Миграция, сравнение схем и результаты проверок.
- [x] ER-диаграмма PlantUML и SVG с проверкой по каталогу PostgreSQL.
