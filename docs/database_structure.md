# Словарь данных · db_exam

[К проекту](../README.md) · [Условия работы](dev_assumptions.md) · [Проверки](test_results.md)

Состояние после четырёх заданий по системному каталогу PostgreSQL 17.12. В девяти схемах 33 таблицы и одно представление. Всего 231 поле с учётом представления.

[Клиенты](#clients) · [Автопарк](#fleet) · [Договоры и тарифы](#rental) · [Мониторинг](#monitoring) · [Финансы](#finance) · [Филиалы и сотрудники](#infrastructure) · [Эксплуатация](#maintenance) · [Страхование](#insurance) · [Отчётность](#reporting)

Во всех таблицах `id` — первичный ключ `BIGINT GENERATED ALWAYS AS IDENTITY`. PK и UNIQUE автоматически создают уникальные индексы B-tree. В колонке «Связь» указан объект внешнего ключа, во всех случаях ссылка ведёт на `id`. Для FK действуют стандартные правила PostgreSQL `NO ACTION`. Дополнительные индексы приведены под таблицами. Ограничения EXCLUDE используют GiST для проверки пересекающихся интервалов.

Тип `timestamptz` хранит момент времени. Для `fleet.vehicle_status` допустимы `available`, `rented`, `maintenance`, `autonomous_transit`, `refueling` и `out_of_service`. В представлении обязательность вычисляемых полей не задаётся.

## clients

**Клиенты**

### clients.clients

Клиенты.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `full_name` | `text` | Да | — | — | ФИО |
| `birth_date` | `date` | Да | — | — | Дата рождения |
| `passport_series` | `character(4)` | Нет | — | — | Серия паспорта |
| `passport_number` | `character(6)` | Нет | — | — | Номер паспорта |
| `passport_issuer` | `text` | Нет | — | — | Кем выдан паспорт |
| `phone` | `text` | Нет | — | — | Телефон |
| `email` | `text` | Нет | — | — | Электронная почта |
| `db_role` | `name` | Нет | — | — | Имя роли, связанной с клиентом администратором |

- `UNIQUE (db_role)`
- `UNIQUE (email)`
- `UNIQUE (phone)`
- `CHECK ((passport_series IS NULL) = (passport_number IS NULL))`
- `UNIQUE (passport_series, passport_number)`

### clients.driver_license_categories

Открытые категории.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `license_id` | `bigint` | Да | — | `clients.driver_licenses` | Удостоверение |
| `category_id` | `bigint` | Да | — | `clients.license_categories` | Категория |

- `UNIQUE (license_id, category_id)`

### clients.driver_licenses

Права.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `client_id` | `bigint` | Да | — | `clients.clients` | Владелец |
| `license_number` | `text` | Да | — | — | Номер |
| `issue_date` | `date` | Да | — | — | Дата выдачи |
| `expiry_date` | `date` | Да | — | — | Действует по дату включительно |

- `UNIQUE (client_id)`
- `CHECK (expiry_date > issue_date)`
- `UNIQUE (license_number)`

### clients.guardians_consent

Многоразовые согласия.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `guardian_client_id` | `bigint` | Да | — | `clients.clients` | Представитель |
| `minor_client_id` | `bigint` | Да | — | `clients.clients` | Ребёнок |
| `document_scan_url` | `text` | Нет | — | — | Адрес подтверждения |
| `approved_at` | `timestamptz` | Да | — | — | Подтверждение |
| `valid_from` | `timestamptz` | Да | — | — | Начало |
| `valid_until` | `timestamptz` | Да | — | — | Окончание |
| `revoked_at` | `timestamptz` | Нет | — | — | Отзыв |
| `max_trip_amount` | `numeric(14,2)` | Да | — | — | Лимит поездки |
| `accepted_terms_version` | `text` | Да | — | — | Версия оферты |

- `CHECK (max_trip_amount > 0)`
- `CHECK (minor_client_id <> guardian_client_id)`
- `CHECK (revoked_at >= approved_at)`
- `CHECK (valid_from >= approved_at)`
- `CHECK (valid_until > valid_from)`

### clients.license_categories

Категории прав.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `code` | `text` | Да | — | — | Обозначение категории |

- `UNIQUE (code)`

## fleet

**Автопарк**

### fleet.vehicle_categories

Назначение транспорта.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `name` | `text` | Да | — | — | Название |
| `is_passenger` | `boolean` | Да | — | — | Легковой транспорт |
| `license_category_id` | `bigint` | Да | — | `clients.license_categories` | Права для ручного управления |

- `UNIQUE (name)`

### fleet.vehicle_models

Модели.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `brand` | `text` | Да | — | — | Марка |
| `model` | `text` | Да | — | — | Модель и модификация |
| `category_id` | `bigint` | Да | — | `fleet.vehicle_categories` | Категория транспорта |
| `fuel_type_id` | `bigint` | Да | — | `maintenance.fuel_types` | Вид топлива или энергии |
| `autonomy_level` | `smallint` | Да | — | — | Уровень автономности |
| `cargo_capacity_kg` | `integer` | Нет | — | — | Грузоподъёмность, кг |

- `UNIQUE (brand, model)`
- `CHECK (autonomy_level = ANY (ARRAY[0, 4, 5]))`
- `CHECK (cargo_capacity_kg > 0)`

### fleet.vehicle_relocations

Служебные перемещения.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `vehicle_id` | `bigint` | Да | — | `fleet.vehicles` | Автомобиль |
| `origin` | `text` | Да | — | — | Откуда |
| `destination` | `text` | Да | — | — | Куда |
| `purpose` | `text` | Да | — | — | Причина |
| `started_at` | `timestamptz` | Да | — | — | Выезд |
| `ended_at` | `timestamptz` | Нет | — | — | Прибытие |
| `start_mileage` | `integer` | Да | — | — | Пробег на выезде |
| `end_mileage` | `integer` | Нет | — | — | Пробег при прибытии |

- `CHECK (end_mileage >= start_mileage)`
- `CHECK (ended_at > started_at)`
- `CHECK (start_mileage >= 0)`

### fleet.vehicle_status_history

История состояний.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `vehicle_id` | `bigint` | Да | — | `fleet.vehicles` | Автомобиль |
| `status` | `fleet.vehicle_status` | Да | — | — | Состояние |
| `started_at` | `timestamptz` | Да | — | — | Начало |
| `ended_at` | `timestamptz` | Нет | — | — | Конец |
| `reason` | `text` | Нет | — | — | Причина |

- `EXCLUDE USING gist (vehicle_id WITH =, tstzrange(started_at, ended_at) WITH &&)`
- `CHECK (ended_at >= started_at)`

### fleet.vehicles

Автомобили.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `model_id` | `bigint` | Да | — | `fleet.vehicle_models` | Модель |
| `plate_number` | `text` | Да | — | — | Госномер |
| `vin` | `character varying(17)` | Да | — | — | Идентификационный номер машины |
| `branch_id` | `bigint` | Да | — | `infrastructure.branches` | Базовый филиал |
| `current_mileage` | `integer` | Да | `0` | — | Пробег, км |
| `status` | `fleet.vehicle_status` | Да | `'available'::fleet.vehicle_status` | — | Текущее состояние |
| `commissioned_at` | `timestamptz` | Да | `now()` | — | Начало учёта в доступном времени |

- `CHECK (current_mileage >= 0)`
- `UNIQUE (plate_number)`
- `CHECK (length(vin) = 17)`
- `UNIQUE (vin)`

Дополнительный индекс `INDEX vehicles_by_branch ON fleet.vehicles USING btree (branch_id, status)`.

Триггеры — `status_changed`.

## rental

**Договоры и тарифы**

### rental.contract_tariff_terms

Условия на момент заказа.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `contract_id` | `bigint` | Да | — | `rental.rental_contracts` | Договор |
| `billing_type` | `text` | Да | — | — | Единица расчёта |
| `rate` | `numeric(14,2)` | Да | — | — | Цена единицы |
| `mileage_limit_per_day` | `integer` | Нет | — | — | Суточный лимит |
| `overmileage_rate` | `numeric(14,2)` | Нет | — | — | Цена лишнего км |
| `child_trip` | `boolean` | Да | `false` | — | Детский тариф |
| `terms_version` | `text` | Да | — | — | Редакция оферты |
| `coverage` | `text` | Нет | — | — | Условия страхового покрытия |

- `CHECK (billing_type = ANY (ARRAY['daily', 'hourly', 'per_km']))`
- `UNIQUE (contract_id)`
- `CHECK (mileage_limit_per_day > 0)`
- `CHECK (overmileage_rate > 0)`
- `CHECK (rate > 0)`
- `CHECK (NOT child_trip OR coverage IS NOT NULL)`
- `CHECK ((mileage_limit_per_day IS NULL) = (overmileage_rate IS NULL))`

### rental.rental_contracts

Договоры аренды.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `client_id` | `bigint` | Да | — | `clients.clients` | Заказчик и плательщик |
| `vehicle_id` | `bigint` | Да | — | `fleet.vehicles` | Машина |
| `start_date` | `timestamptz` | Да | — | — | Начало аренды |
| `planned_end_date` | `timestamptz` | Да | — | — | План возврата |
| `actual_end_date` | `timestamptz` | Нет | — | — | Фактический возврат |
| `total_cost` | `numeric(14,2)` | Нет | — | — | Стоимость без штрафов |
| `passenger_id` | `bigint` | Нет | — | `clients.clients` | Пассажир, если отличается от заказчика |
| `initiator_id` | `bigint` | Да | — | `clients.clients` | Кто оформил заказ |
| `consent_id` | `bigint` | Нет | — | `clients.guardians_consent` | Основание самостоятельного заказа ребёнком |
| `accepted_terms_version` | `text` | Нет | — | — | Принятая версия оферты |
| `tariff_id` | `bigint` | Да | — | `rental.tariffs` | Выбранный тариф |
| `employee_id` | `bigint` | Да | — | `infrastructure.employees` | Оформивший сотрудник |
| `pickup_branch_id` | `bigint` | Да | — | `infrastructure.branches` | Филиал выдачи |
| `return_branch_id` | `bigint` | Да | — | `infrastructure.branches` | Филиал возврата |
| `start_mileage` | `integer` | Да | — | — | Одометр при выдаче, км |
| `end_mileage` | `integer` | Нет | — | — | Одометр при возврате, км |
| `trip_mode` | `text` | Да | — | — | Режим поездки |
| `status` | `text` | Да | — | — | Текущее состояние |

- `CHECK (actual_end_date > start_date)`
- `CHECK (end_mileage >= start_mileage)`
- `CHECK (planned_end_date > start_date)`
- `CHECK (start_mileage >= 0)`
- `CHECK (status = ANY (ARRAY['reserved', 'active', 'completed', 'cancelled', 'terminated']))`
- `CHECK (total_cost >= 0)`
- `CHECK (trip_mode = ANY (ARRAY['manual', 'autonomous_passenger', 'autonomous_cargo']))`
- `CHECK ((status = ANY (ARRAY['completed', 'terminated'])) = (actual_end_date IS NOT NULL) AND (actual_end_date IS NULL) = (end_mileage IS NULL))`
- `EXCLUDE USING gist (vehicle_id WITH =, tstzrange(start_date, COALESCE(actual_end_date, planned_end_date)) WITH &&) WHERE (status <> 'cancelled')`

Дополнительный индекс `INDEX contracts_by_client ON rental.rental_contracts USING btree (client_id, start_date)`.

Триггеры — `validate_trip`, `settle_trip`, `price_on_return`.

### rental.tariffs

Тарифы.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `name` | `text` | Да | — | — | Название |
| `category_id` | `bigint` | Да | — | `fleet.vehicle_categories` | Категория машины |
| `billing_type` | `text` | Да | — | — | Единица расчёта |
| `rate` | `numeric(14,2)` | Да | — | — | Цена единицы |
| `mileage_limit_per_day` | `integer` | Нет | — | — | Суточный лимит |
| `overmileage_rate` | `numeric(14,2)` | Нет | — | — | Цена лишнего км |
| `child_trip` | `boolean` | Да | `false` | — | Детский тариф |
| `terms_version` | `text` | Да | — | — | Редакция оферты |
| `coverage` | `text` | Нет | — | — | Условия страхового покрытия |

- `CHECK (NOT child_trip OR coverage IS NOT NULL)`
- `CHECK ((mileage_limit_per_day IS NULL) = (overmileage_rate IS NULL))`
- `CHECK (billing_type = ANY (ARRAY['daily', 'hourly', 'per_km']))`
- `CHECK (mileage_limit_per_day > 0)`
- `UNIQUE (name)`
- `CHECK (overmileage_rate > 0)`
- `CHECK (rate > 0)`

## monitoring

**Мониторинг**

### monitoring.cabin_access_logs

Экстренный доступ оператора.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `incident_id` | `bigint` | Да | — | `monitoring.vehicle_incidents` | Сигнал |
| `operator_id` | `bigint` | Да | — | `infrastructure.employees` | Диспетчер |
| `reason` | `text` | Да | — | — | Причина |
| `started_at` | `timestamptz` | Да | — | — | Начало |
| `ended_at` | `timestamptz` | Нет | — | — | Конец |

- `CHECK (ended_at >= started_at)`

Триггеры — `access_check`.

### monitoring.guardian_monitoring_sessions

Доступ представителя к салону.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `contract_id` | `bigint` | Да | — | `rental.rental_contracts` | Договор |
| `guardian_client_id` | `bigint` | Да | — | `clients.clients` | Представитель |
| `started_at` | `timestamptz` | Да | — | — | Начало |
| `ended_at` | `timestamptz` | Нет | — | — | Конец |

- `CHECK (ended_at >= started_at)`

Триггеры — `access_check`.

### monitoring.remote_monitoring_sessions

Наблюдение за телеметрией.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `contract_id` | `bigint` | Да | — | `rental.rental_contracts` | Договор |
| `operator_id` | `bigint` | Да | — | `infrastructure.employees` | Диспетчер |
| `started_at` | `timestamptz` | Да | — | — | Начало |
| `ended_at` | `timestamptz` | Нет | — | — | Конец |
| `route_destination` | `text` | Да | — | — | Маршрут |
| `sleep_mode_active` | `boolean` | Да | `false` | — | Режим сна |
| `incidents_notes` | `text` | Нет | — | — | Примечание |

- `CHECK (ended_at >= started_at)`

Триггеры — `access_check`.

### monitoring.vehicle_incidents

Сигналы системы.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `contract_id` | `bigint` | Да | — | `rental.rental_contracts` | Договор |
| `incident_type` | `text` | Да | — | — | Событие |
| `detected_at` | `timestamptz` | Да | — | — | Время события |
| `severity` | `text` | Да | — | — | Критичность |
| `operator_id` | `bigint` | Нет | — | `infrastructure.employees` | Диспетчер |
| `reviewed_at` | `timestamptz` | Нет | — | — | Проверка |
| `status` | `text` | Да | — | — | Решение |
| `description` | `text` | Да | — | — | Описание |

- `CHECK (status = 'pending' OR reviewed_at IS NOT NULL AND operator_id IS NOT NULL)`
- `CHECK (reviewed_at >= detected_at)`
- `CHECK (status = ANY (ARRAY['pending', 'confirmed', 'dismissed']))`

Дополнительный индекс `INDEX incidents_by_contract ON monitoring.vehicle_incidents USING btree (contract_id, detected_at)`.

## finance

**Финансы**

### finance.deposits

Залоги.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `contract_id` | `bigint` | Да | — | `rental.rental_contracts` | Договор |
| `amount` | `numeric(14,2)` | Да | — | — | Сумма в рублях |
| `held_at` | `timestamptz` | Да | `now()` | — | Момент блокировки залога |
| `refunded_at` | `timestamptz` | Нет | — | — | Дата возврата залога |
| `withheld_amount` | `numeric(14,2)` | Да | `0` | — | Удержано, ₽ |
| `status` | `text` | Да | `'held'::text` | — | Текущее состояние |

- `CHECK (amount > 0)`
- `CHECK (refunded_at >= held_at)`
- `CHECK (withheld_amount >= 0 AND withheld_amount <= amount)`
- `UNIQUE (contract_id)`
- `CHECK (status = ANY (ARRAY['held', 'refunded', 'withheld']))`

### finance.fines

Штрафы.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `contract_id` | `bigint` | Да | — | `rental.rental_contracts` | Договор |
| `reason` | `text` | Да | — | — | Основание |
| `amount` | `numeric(14,2)` | Да | — | — | Сумма в рублях |
| `issued_at` | `timestamptz` | Да | `now()` | — | Дата начисления |
| `is_paid` | `boolean` | Да | `false` | — | Оплачен |
| `incident_id` | `bigint` | Нет | — | `monitoring.vehicle_incidents` | Подтверждённое нарушение |

- `CHECK (amount > 0)`
- `UNIQUE (incident_id)`

Дополнительный индекс `UNIQUE INDEX one_overmileage ON finance.fines USING btree (contract_id) WHERE (reason = 'overmileage'::text)`.

Дополнительный индекс `INDEX fines_by_contract ON finance.fines USING btree (contract_id)`.

Триггеры — `verify_incident`.

### finance.payments

Поступления.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `contract_id` | `bigint` | Да | — | `rental.rental_contracts` | Договор |
| `fine_id` | `bigint` | Нет | — | `finance.fines` | Погашаемый штраф |
| `amount` | `numeric(14,2)` | Да | — | — | Сумма |
| `payment_date` | `timestamptz` | Да | `now()` | — | Дата оплаты |
| `payment_type` | `text` | Да | — | — | Назначение |
| `status` | `text` | Да | — | — | Состояние |

- `CHECK ((fine_id IS NOT NULL) = (payment_type = ANY (ARRAY['overmileage', 'fine'])))`
- `CHECK (amount > 0)`
- `CHECK (payment_type = ANY (ARRAY['rent', 'overmileage', 'cargo_extra', 'fine']))`
- `CHECK (status = ANY (ARRAY['pending', 'paid', 'failed']))`

Дополнительный индекс `INDEX payments_by_contract ON finance.payments USING btree (contract_id, payment_date)`.

Дополнительный индекс `UNIQUE INDEX paid_once ON finance.payments USING btree (fine_id) WHERE (status = 'paid'::text)`.

Триггеры — `verify_payment`, `sync_paid`.

## infrastructure

**Филиалы и сотрудники**

### infrastructure.branches

Филиалы.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `city` | `text` | Да | — | — | Город |
| `address` | `text` | Да | — | — | Адрес |
| `has_autonomous_dock` | `boolean` | Да | `false` | — | Есть автономный хаб |

- `UNIQUE (city, address)`

### infrastructure.employees

Сотрудники.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `branch_id` | `bigint` | Да | — | `infrastructure.branches` | Филиал |
| `full_name` | `text` | Да | — | — | ФИО |
| `role` | `text` | Да | — | — | Должность |
| `hire_date` | `date` | Да | — | — | Дата найма |

- `CHECK (role = ANY (ARRAY['manager', 'mechanic', 'remote_operator']))`

## maintenance

**Эксплуатация**

### maintenance.fuel_cards

Топливные карты.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `card_number` | `text` | Да | — | — | Номер |
| `provider` | `text` | Да | — | — | Поставщик |
| `branch_id` | `bigint` | Да | — | `infrastructure.branches` | Филиал |
| `issued_at` | `date` | Да | — | — | Выдача |
| `expires_at` | `date` | Да | — | — | Срок |
| `monthly_limit` | `numeric(14,2)` | Да | — | — | Лимит расходов |
| `status` | `text` | Да | — | — | Состояние |

- `UNIQUE (card_number)`
- `CHECK (expires_at > issued_at)`
- `CHECK (monthly_limit > 0)`
- `CHECK (status = ANY (ARRAY['active', 'blocked', 'expired']))`

### maintenance.fuel_stations

Станции.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `name` | `text` | Да | — | — | Название |
| `address` | `text` | Да | — | — | Местоположение |

### maintenance.fuel_types

Топливо и электричество.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `name` | `text` | Да | — | — | Вид |
| `unit` | `text` | Да | — | — | Единица учёта |

- `UNIQUE (name)`
- `CHECK (unit = ANY (ARRAY['л', 'кВт·ч']))`

### maintenance.maintenance_records

ТО и ремонт.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `vehicle_id` | `bigint` | Да | — | `fleet.vehicles` | Машина |
| `employee_id` | `bigint` | Да | — | `infrastructure.employees` | Механик |
| `started_at` | `timestamptz` | Да | — | — | Начало |
| `completed_at` | `timestamptz` | Нет | — | — | Завершение |
| `maintenance_type` | `text` | Да | — | — | Тип работ |
| `description` | `text` | Да | — | — | Описание |
| `cost` | `numeric(14,2)` | Да | — | — | Расходы |
| `next_service_mileage` | `integer` | Нет | — | — | Плановый пробег |

- `CHECK (completed_at > started_at)`
- `CHECK (cost >= 0)`
- `CHECK (next_service_mileage >= 0)`
- `EXCLUDE USING gist (vehicle_id WITH =, tstzrange(started_at, completed_at) WITH &&)`

Триггеры — `service_check`.

### maintenance.refueling_records

Заправки и зарядки.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `vehicle_id` | `bigint` | Да | — | `fleet.vehicles` | Транспорт |
| `fuel_card_id` | `bigint` | Нет | — | `maintenance.fuel_cards` | Карта |
| `employee_id` | `bigint` | Нет | — | `infrastructure.employees` | Сотрудник |
| `station_id` | `bigint` | Да | — | `maintenance.fuel_stations` | Станция |
| `refueled_at` | `timestamptz` | Да | — | — | Дата |
| `quantity` | `numeric(12,3)` | Да | — | — | Объём в единицах топлива модели |
| `unit_price` | `numeric(14,2)` | Да | — | — | Цена единицы |
| `mileage` | `integer` | Да | — | — | Пробег |
| `refueling_mode` | `text` | Да | — | — | Режим |

- `CHECK (employee_id IS NOT NULL OR refueling_mode = 'automatic')`
- `CHECK (mileage >= 0)`
- `CHECK (quantity > 0)`
- `CHECK (refueling_mode = ANY (ARRAY['manual', 'automatic']))`
- `CHECK (unit_price > 0)`

Дополнительный индекс `INDEX fuel_by_vehicle ON maintenance.refueling_records USING btree (vehicle_id, refueled_at)`.

## insurance

**Страхование**

### insurance.accidents

ДТП во время аренды.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `contract_id` | `bigint` | Да | — | `rental.rental_contracts` | Договор определяет машину |
| `accident_date` | `timestamptz` | Да | — | — | Дата |
| `description` | `text` | Да | — | — | Обстоятельства |
| `autopilot_engaged` | `boolean` | Да | — | — | Автопилот |
| `damage_cost` | `numeric(14,2)` | Да | — | — | Ущерб |

- `CHECK (damage_cost >= 0)`

### insurance.claim_status_history

История решений.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `claim_id` | `bigint` | Да | — | `insurance.insurance_claims` | Заявление |
| `status` | `text` | Да | — | — | Состояние |
| `changed_at` | `timestamptz` | Да | — | — | Дата изменения |

### insurance.insurance_claims

Заявления.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `insurance_id` | `bigint` | Да | — | `insurance.insurances` | Полис |
| `accident_id` | `bigint` | Да | — | `insurance.accidents` | ДТП |
| `external_id` | `text` | Да | — | — | Внешний ключ заявления |
| `submitted_at` | `timestamptz` | Да | `now()` | — | Дата обращения |
| `status` | `text` | Да | — | — | Решение |

- `UNIQUE (external_id)`
- `CHECK (status = ANY (ARRAY['submitted', 'review', 'approved', 'rejected', 'paid']))`
- `UNIQUE (insurance_id, accident_id)`

Триггеры — `claim_history`.

### insurance.insurance_companies

Страховые организации.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `name` | `text` | Да | — | — | Наименование |
| `external_id` | `text` | Нет | — | — | Код партнёра |

- `UNIQUE (external_id)`
- `UNIQUE (name)`

### insurance.insurance_exchange_logs

Журнал взаимодействия.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `claim_id` | `bigint` | Да | — | `insurance.insurance_claims` | Заявление |
| `direction` | `text` | Да | — | — | Направление |
| `exchanged_at` | `timestamptz` | Да | `now()` | — | Время |
| `message_id` | `text` | Да | — | — | Идентификатор сообщения |
| `result` | `text` | Да | — | — | Итог обмена |

- `CHECK (direction = ANY (ARRAY['incoming', 'outgoing']))`
- `UNIQUE (message_id)`

### insurance.insurances

Полисы.

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `id` | `bigint` | Да | IDENTITY | — | Идентификатор записи |
| `vehicle_id` | `bigint` | Да | — | `fleet.vehicles` | Машина |
| `policy_number` | `text` | Да | — | — | Номер |
| `insurance_type` | `text` | Да | — | — | Вид страхования |
| `valid_from` | `date` | Да | — | — | Начало |
| `valid_to` | `date` | Да | — | — | Окончание |
| `company_id` | `bigint` | Да | — | `insurance.insurance_companies` | Страховщик |

- `UNIQUE (policy_number)`
- `CHECK (valid_to >= valid_from)`

Дополнительный индекс `INDEX policies_by_vehicle ON insurance.insurances USING btree (vehicle_id, valid_to)`.

Дополнительный индекс `INDEX policies_by_company ON insurance.insurances USING btree (company_id)`.

## reporting

**Отчётность**

### reporting.monthly_fleet_utilization

Загрузка автопарка за месяц по филиалу (представление).

| Поле | Тип | Обязательно | По умолчанию | Связь | Значение |
|---|---|---|---|---|---|
| `month_start` | `date` | — | — | — | Первое число месяца по Москве |
| `branch_id` | `bigint` | — | — | — | Базовый филиал |
| `vehicle_count` | `bigint` | — | — | — | Машины филиала в периоде |
| `rented_hours` | `numeric` | — | — | — | Машино-часы в аренде |
| `service_hours` | `numeric` | — | — | — | Машино-часы на ТО |
| `available_hours` | `numeric` | — | — | — | Машино-часы за вычетом ТО |
| `utilization_pct` | `numeric` | — | — | — | Загрузка в процентах, NULL при нулевой базе |
