-- Задание 2. Сразу после задания 1, до загрузки данных.
BEGIN;
CREATE EXTENSION IF NOT EXISTS btree_gist;
CREATE SCHEMA infrastructure;
CREATE SCHEMA monitoring;
CREATE SCHEMA maintenance;
CREATE SCHEMA insurance;
CREATE SCHEMA reporting;

CREATE TABLE infrastructure.branches (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT branches_pk PRIMARY KEY,
    city TEXT NOT NULL,
    address TEXT NOT NULL,
    has_autonomous_dock BOOLEAN NOT NULL DEFAULT FALSE,
    CONSTRAINT branch_uq UNIQUE (city, address)
);
COMMENT ON TABLE infrastructure.branches IS 'Филиалы';
COMMENT ON COLUMN infrastructure.branches.id IS 'Идентификатор записи';
COMMENT ON COLUMN infrastructure.branches.city IS 'Город';
COMMENT ON COLUMN infrastructure.branches.address IS 'Адрес';
COMMENT ON COLUMN infrastructure.branches.has_autonomous_dock IS 'Есть автономный хаб';

CREATE TABLE infrastructure.employees (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT employees_pk PRIMARY KEY,
    branch_id BIGINT CONSTRAINT employees_branch_id_fk REFERENCES infrastructure.branches(id) NOT NULL,
    full_name TEXT NOT NULL,
    role TEXT NOT NULL CONSTRAINT employees_role_ck CHECK (role IN ('manager','mechanic','remote_operator')),
    hire_date DATE NOT NULL
);
COMMENT ON TABLE infrastructure.employees IS 'Сотрудники';
COMMENT ON COLUMN infrastructure.employees.id IS 'Идентификатор записи';
COMMENT ON COLUMN infrastructure.employees.branch_id IS 'Филиал';
COMMENT ON COLUMN infrastructure.employees.full_name IS 'ФИО';
COMMENT ON COLUMN infrastructure.employees.role IS 'Должность';
COMMENT ON COLUMN infrastructure.employees.hire_date IS 'Дата найма';

CREATE TABLE clients.driver_licenses (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT driver_licenses_pk PRIMARY KEY,
    client_id BIGINT CONSTRAINT driver_licenses_client_id_fk REFERENCES clients.clients(id) NOT NULL CONSTRAINT driver_licenses_client_id_uq UNIQUE,
    license_number TEXT NOT NULL CONSTRAINT driver_licenses_license_number_uq UNIQUE,
    issue_date DATE NOT NULL,
    expiry_date DATE NOT NULL CONSTRAINT driver_licenses_expiry_date_ck CHECK (expiry_date > issue_date)
);
COMMENT ON TABLE clients.driver_licenses IS 'Права';
COMMENT ON COLUMN clients.driver_licenses.id IS 'Идентификатор записи';
COMMENT ON COLUMN clients.driver_licenses.client_id IS 'Владелец';
COMMENT ON COLUMN clients.driver_licenses.license_number IS 'Номер';
COMMENT ON COLUMN clients.driver_licenses.issue_date IS 'Дата выдачи';
COMMENT ON COLUMN clients.driver_licenses.expiry_date IS 'Действует по дату включительно';

CREATE TABLE clients.license_categories (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT license_categories_pk PRIMARY KEY,
    code TEXT NOT NULL CONSTRAINT license_categories_code_uq UNIQUE
);
COMMENT ON TABLE clients.license_categories IS 'Категории прав';
COMMENT ON COLUMN clients.license_categories.id IS 'Идентификатор записи';
COMMENT ON COLUMN clients.license_categories.code IS 'Обозначение категории';

INSERT INTO clients.license_categories(code) VALUES ('B'), ('C'), ('CE');

CREATE TABLE clients.driver_license_categories (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT driver_license_categories_pk PRIMARY KEY,
    license_id BIGINT CONSTRAINT driver_license_categories_license_id_fk REFERENCES clients.driver_licenses(id) NOT NULL,
    category_id BIGINT CONSTRAINT driver_license_categories_category_id_fk REFERENCES clients.license_categories(id) NOT NULL,
    CONSTRAINT license_category_uq UNIQUE (license_id, category_id)
);
COMMENT ON TABLE clients.driver_license_categories IS 'Открытые категории';
COMMENT ON COLUMN clients.driver_license_categories.id IS 'Идентификатор записи';
COMMENT ON COLUMN clients.driver_license_categories.license_id IS 'Удостоверение';
COMMENT ON COLUMN clients.driver_license_categories.category_id IS 'Категория';

CREATE TABLE clients.guardians_consent (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT guardians_consent_pk PRIMARY KEY,
    guardian_client_id BIGINT CONSTRAINT guardians_consent_guardian_client_id_fk REFERENCES clients.clients(id) NOT NULL,
    minor_client_id BIGINT CONSTRAINT guardians_consent_minor_client_id_fk REFERENCES clients.clients(id) NOT NULL CONSTRAINT guardians_consent_minor_client_id_ck CHECK (minor_client_id <> guardian_client_id),
    document_scan_url TEXT,
    approved_at TIMESTAMPTZ NOT NULL,
    valid_from TIMESTAMPTZ NOT NULL CONSTRAINT guardians_consent_valid_from_ck CHECK (valid_from >= approved_at),
    valid_until TIMESTAMPTZ NOT NULL CONSTRAINT guardians_consent_valid_until_ck CHECK (valid_until > valid_from),
    revoked_at TIMESTAMPTZ CONSTRAINT guardians_consent_revoked_at_ck CHECK (revoked_at >= approved_at),
    max_trip_amount NUMERIC(14,2) NOT NULL CONSTRAINT guardians_consent_max_trip_amount_ck CHECK (max_trip_amount > 0),
    accepted_terms_version TEXT NOT NULL
);
COMMENT ON TABLE clients.guardians_consent IS 'Многоразовые согласия';
COMMENT ON COLUMN clients.guardians_consent.id IS 'Идентификатор записи';
COMMENT ON COLUMN clients.guardians_consent.guardian_client_id IS 'Представитель';
COMMENT ON COLUMN clients.guardians_consent.minor_client_id IS 'Ребёнок';
COMMENT ON COLUMN clients.guardians_consent.document_scan_url IS 'Адрес подтверждения';
COMMENT ON COLUMN clients.guardians_consent.approved_at IS 'Подтверждение';
COMMENT ON COLUMN clients.guardians_consent.valid_from IS 'Начало';
COMMENT ON COLUMN clients.guardians_consent.valid_until IS 'Окончание';
COMMENT ON COLUMN clients.guardians_consent.revoked_at IS 'Отзыв';
COMMENT ON COLUMN clients.guardians_consent.max_trip_amount IS 'Лимит поездки';
COMMENT ON COLUMN clients.guardians_consent.accepted_terms_version IS 'Версия оферты';

CREATE TABLE fleet.vehicle_categories (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT vehicle_categories_pk PRIMARY KEY,
    name TEXT NOT NULL CONSTRAINT vehicle_categories_name_uq UNIQUE,
    is_passenger BOOLEAN NOT NULL,
    license_category_id BIGINT CONSTRAINT vehicle_categories_license_category_id_fk REFERENCES clients.license_categories(id) NOT NULL
);
COMMENT ON TABLE fleet.vehicle_categories IS 'Назначение транспорта';
COMMENT ON COLUMN fleet.vehicle_categories.id IS 'Идентификатор записи';
COMMENT ON COLUMN fleet.vehicle_categories.name IS 'Название';
COMMENT ON COLUMN fleet.vehicle_categories.is_passenger IS 'Легковой транспорт';
COMMENT ON COLUMN fleet.vehicle_categories.license_category_id IS 'Права для ручного управления';

CREATE TABLE maintenance.fuel_types (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT fuel_types_pk PRIMARY KEY,
    name TEXT NOT NULL CONSTRAINT fuel_types_name_uq UNIQUE,
    unit TEXT NOT NULL CONSTRAINT fuel_types_unit_ck CHECK (unit IN ('л','кВт·ч'))
);
COMMENT ON TABLE maintenance.fuel_types IS 'Топливо и электричество';
COMMENT ON COLUMN maintenance.fuel_types.id IS 'Идентификатор записи';
COMMENT ON COLUMN maintenance.fuel_types.name IS 'Вид';
COMMENT ON COLUMN maintenance.fuel_types.unit IS 'Единица учёта';

ALTER TABLE fleet.vehicle_models
    ADD COLUMN category_id BIGINT NOT NULL REFERENCES fleet.vehicle_categories,
    ADD COLUMN fuel_type_id BIGINT NOT NULL REFERENCES maintenance.fuel_types,
    ADD COLUMN autonomy_level SMALLINT NOT NULL CHECK (autonomy_level IN (0,4,5)),
    ADD COLUMN cargo_capacity_kg INTEGER CHECK (cargo_capacity_kg > 0);

CREATE TYPE fleet.vehicle_status AS ENUM (
    'available', 'rented', 'maintenance', 'autonomous_transit', 'refueling', 'out_of_service'
);

ALTER TABLE fleet.vehicles
    ADD COLUMN vin VARCHAR(17) NOT NULL UNIQUE CHECK (length(vin) = 17),
    ADD COLUMN branch_id BIGINT NOT NULL REFERENCES infrastructure.branches,
    ADD COLUMN current_mileage INTEGER NOT NULL DEFAULT 0 CHECK (current_mileage >= 0),
    ADD COLUMN status fleet.vehicle_status NOT NULL DEFAULT 'available',
    ADD COLUMN commissioned_at TIMESTAMPTZ NOT NULL DEFAULT now();

CREATE TABLE fleet.vehicle_status_history (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT vehicle_status_history_pk PRIMARY KEY,
    vehicle_id BIGINT CONSTRAINT vehicle_status_history_vehicle_id_fk REFERENCES fleet.vehicles(id) NOT NULL,
    status fleet.vehicle_status NOT NULL,
    started_at TIMESTAMPTZ NOT NULL,
    ended_at TIMESTAMPTZ CONSTRAINT vehicle_status_history_ended_at_ck CHECK (ended_at >= started_at),
    reason TEXT,
    CONSTRAINT status_period EXCLUDE USING gist (vehicle_id WITH =, tstzrange(started_at, ended_at) WITH &&)
);
COMMENT ON TABLE fleet.vehicle_status_history IS 'История состояний';
COMMENT ON COLUMN fleet.vehicle_status_history.id IS 'Идентификатор записи';
COMMENT ON COLUMN fleet.vehicle_status_history.vehicle_id IS 'Автомобиль';
COMMENT ON COLUMN fleet.vehicle_status_history.status IS 'Состояние';
COMMENT ON COLUMN fleet.vehicle_status_history.started_at IS 'Начало';
COMMENT ON COLUMN fleet.vehicle_status_history.ended_at IS 'Конец';
COMMENT ON COLUMN fleet.vehicle_status_history.reason IS 'Причина';

CREATE TABLE fleet.vehicle_relocations (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT vehicle_relocations_pk PRIMARY KEY,
    vehicle_id BIGINT CONSTRAINT vehicle_relocations_vehicle_id_fk REFERENCES fleet.vehicles(id) NOT NULL,
    origin TEXT NOT NULL,
    destination TEXT NOT NULL,
    purpose TEXT NOT NULL,
    started_at TIMESTAMPTZ NOT NULL,
    ended_at TIMESTAMPTZ CONSTRAINT vehicle_relocations_ended_at_ck CHECK (ended_at > started_at),
    start_mileage INTEGER NOT NULL CONSTRAINT vehicle_relocations_start_mileage_ck CHECK (start_mileage >= 0),
    end_mileage INTEGER CONSTRAINT vehicle_relocations_end_mileage_ck CHECK (end_mileage >= start_mileage)
);
COMMENT ON TABLE fleet.vehicle_relocations IS 'Служебные перемещения';
COMMENT ON COLUMN fleet.vehicle_relocations.id IS 'Идентификатор записи';
COMMENT ON COLUMN fleet.vehicle_relocations.vehicle_id IS 'Автомобиль';
COMMENT ON COLUMN fleet.vehicle_relocations.origin IS 'Откуда';
COMMENT ON COLUMN fleet.vehicle_relocations.destination IS 'Куда';
COMMENT ON COLUMN fleet.vehicle_relocations.purpose IS 'Причина';
COMMENT ON COLUMN fleet.vehicle_relocations.started_at IS 'Выезд';
COMMENT ON COLUMN fleet.vehicle_relocations.ended_at IS 'Прибытие';
COMMENT ON COLUMN fleet.vehicle_relocations.start_mileage IS 'Пробег на выезде';
COMMENT ON COLUMN fleet.vehicle_relocations.end_mileage IS 'Пробег при прибытии';

CREATE TABLE rental.tariffs (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT tariffs_pk PRIMARY KEY,
    name TEXT NOT NULL CONSTRAINT tariffs_name_uq UNIQUE,
    category_id BIGINT CONSTRAINT tariffs_category_id_fk REFERENCES fleet.vehicle_categories(id) NOT NULL,
    billing_type TEXT NOT NULL CONSTRAINT tariffs_billing_type_ck CHECK (billing_type IN ('daily','hourly','per_km')),
    rate NUMERIC(14,2) NOT NULL CONSTRAINT tariffs_rate_ck CHECK (rate > 0),
    mileage_limit_per_day INTEGER CONSTRAINT tariffs_mileage_limit_per_day_ck CHECK (mileage_limit_per_day > 0),
    overmileage_rate NUMERIC(14,2) CONSTRAINT tariffs_overmileage_rate_ck CHECK (overmileage_rate > 0),
    child_trip BOOLEAN NOT NULL DEFAULT FALSE,
    terms_version TEXT NOT NULL,
    coverage TEXT,
    CONSTRAINT tariff_limits CHECK ((mileage_limit_per_day IS NULL) = (overmileage_rate IS NULL)),
    CONSTRAINT tariff_cover CHECK (NOT child_trip OR coverage IS NOT NULL)
);
COMMENT ON TABLE rental.tariffs IS 'Тарифы';
COMMENT ON COLUMN rental.tariffs.id IS 'Идентификатор записи';
COMMENT ON COLUMN rental.tariffs.name IS 'Название';
COMMENT ON COLUMN rental.tariffs.category_id IS 'Категория машины';
COMMENT ON COLUMN rental.tariffs.billing_type IS 'Единица расчёта';
COMMENT ON COLUMN rental.tariffs.rate IS 'Цена единицы';
COMMENT ON COLUMN rental.tariffs.mileage_limit_per_day IS 'Суточный лимит';
COMMENT ON COLUMN rental.tariffs.overmileage_rate IS 'Цена лишнего км';
COMMENT ON COLUMN rental.tariffs.child_trip IS 'Детский тариф';
COMMENT ON COLUMN rental.tariffs.terms_version IS 'Редакция оферты';
COMMENT ON COLUMN rental.tariffs.coverage IS 'Условия страхового покрытия';

ALTER TABLE rental.rental_contracts
    ADD COLUMN passenger_id BIGINT REFERENCES clients.clients,
    ADD COLUMN initiator_id BIGINT NOT NULL REFERENCES clients.clients,
    ADD COLUMN consent_id BIGINT REFERENCES clients.guardians_consent,
    ADD COLUMN accepted_terms_version TEXT,
    ADD COLUMN tariff_id BIGINT NOT NULL REFERENCES rental.tariffs,
    ADD COLUMN employee_id BIGINT NOT NULL REFERENCES infrastructure.employees,
    ADD COLUMN pickup_branch_id BIGINT NOT NULL REFERENCES infrastructure.branches,
    ADD COLUMN return_branch_id BIGINT NOT NULL REFERENCES infrastructure.branches,
    ADD COLUMN start_mileage INTEGER NOT NULL CHECK (start_mileage >= 0),
    ADD COLUMN end_mileage INTEGER CHECK (end_mileage >= start_mileage),
    ADD COLUMN trip_mode TEXT NOT NULL CHECK (trip_mode IN ('manual','autonomous_passenger','autonomous_cargo')),
    ADD COLUMN status TEXT NOT NULL CHECK (status IN ('reserved','active','completed','cancelled','terminated')),
    ADD CONSTRAINT return_fields CHECK (
        (status IN ('completed','terminated')) = (actual_end_date IS NOT NULL)
        AND (actual_end_date IS NULL) = (end_mileage IS NULL)
    ),
    ADD CONSTRAINT unique_booking EXCLUDE USING gist (
        vehicle_id WITH =,
        tstzrange(start_date, COALESCE(actual_end_date, planned_end_date)) WITH &&
    ) WHERE (status <> 'cancelled');

CREATE TABLE rental.contract_tariff_terms (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT contract_tariff_terms_pk PRIMARY KEY,
    contract_id BIGINT CONSTRAINT contract_tariff_terms_contract_id_fk REFERENCES rental.rental_contracts(id) NOT NULL CONSTRAINT contract_tariff_terms_contract_id_uq UNIQUE,
    billing_type TEXT NOT NULL CONSTRAINT contract_tariff_terms_billing_type_ck CHECK (billing_type IN ('daily','hourly','per_km')),
    rate NUMERIC(14,2) NOT NULL CONSTRAINT contract_tariff_terms_rate_ck CHECK (rate > 0),
    mileage_limit_per_day INTEGER CONSTRAINT contract_tariff_terms_mileage_limit_per_day_ck CHECK (mileage_limit_per_day > 0),
    overmileage_rate NUMERIC(14,2) CONSTRAINT contract_tariff_terms_overmileage_rate_ck CHECK (overmileage_rate > 0),
    child_trip BOOLEAN NOT NULL DEFAULT FALSE,
    terms_version TEXT NOT NULL,
    coverage TEXT,
    CONSTRAINT snapshot_limits CHECK ((mileage_limit_per_day IS NULL) = (overmileage_rate IS NULL)),
    CONSTRAINT snapshot_cover CHECK (NOT child_trip OR coverage IS NOT NULL)
);
COMMENT ON TABLE rental.contract_tariff_terms IS 'Условия на момент заказа';
COMMENT ON COLUMN rental.contract_tariff_terms.id IS 'Идентификатор записи';
COMMENT ON COLUMN rental.contract_tariff_terms.contract_id IS 'Договор';
COMMENT ON COLUMN rental.contract_tariff_terms.billing_type IS 'Единица расчёта';
COMMENT ON COLUMN rental.contract_tariff_terms.rate IS 'Цена единицы';
COMMENT ON COLUMN rental.contract_tariff_terms.mileage_limit_per_day IS 'Суточный лимит';
COMMENT ON COLUMN rental.contract_tariff_terms.overmileage_rate IS 'Цена лишнего км';
COMMENT ON COLUMN rental.contract_tariff_terms.child_trip IS 'Детский тариф';
COMMENT ON COLUMN rental.contract_tariff_terms.terms_version IS 'Редакция оферты';
COMMENT ON COLUMN rental.contract_tariff_terms.coverage IS 'Условия страхового покрытия';

ALTER TABLE finance.deposits
    ADD COLUMN held_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    ADD COLUMN refunded_at TIMESTAMPTZ CHECK (refunded_at >= held_at),
    ADD COLUMN withheld_amount NUMERIC(14,2) NOT NULL DEFAULT 0 CHECK (withheld_amount BETWEEN 0 AND amount),
    ADD COLUMN status TEXT NOT NULL DEFAULT 'held' CHECK (status IN ('held','refunded','withheld'));

CREATE TABLE monitoring.remote_monitoring_sessions (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT remote_monitoring_sessions_pk PRIMARY KEY,
    contract_id BIGINT CONSTRAINT remote_monitoring_sessions_contract_id_fk REFERENCES rental.rental_contracts(id) NOT NULL,
    operator_id BIGINT CONSTRAINT remote_monitoring_sessions_operator_id_fk REFERENCES infrastructure.employees(id) NOT NULL,
    started_at TIMESTAMPTZ NOT NULL,
    ended_at TIMESTAMPTZ CONSTRAINT remote_monitoring_sessions_ended_at_ck CHECK (ended_at >= started_at),
    route_destination TEXT NOT NULL,
    sleep_mode_active BOOLEAN NOT NULL DEFAULT FALSE,
    incidents_notes TEXT
);
COMMENT ON TABLE monitoring.remote_monitoring_sessions IS 'Наблюдение за телеметрией';
COMMENT ON COLUMN monitoring.remote_monitoring_sessions.id IS 'Идентификатор записи';
COMMENT ON COLUMN monitoring.remote_monitoring_sessions.contract_id IS 'Договор';
COMMENT ON COLUMN monitoring.remote_monitoring_sessions.operator_id IS 'Диспетчер';
COMMENT ON COLUMN monitoring.remote_monitoring_sessions.started_at IS 'Начало';
COMMENT ON COLUMN monitoring.remote_monitoring_sessions.ended_at IS 'Конец';
COMMENT ON COLUMN monitoring.remote_monitoring_sessions.route_destination IS 'Маршрут';
COMMENT ON COLUMN monitoring.remote_monitoring_sessions.sleep_mode_active IS 'Режим сна';
COMMENT ON COLUMN monitoring.remote_monitoring_sessions.incidents_notes IS 'Примечание';

CREATE TABLE monitoring.guardian_monitoring_sessions (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT guardian_monitoring_sessions_pk PRIMARY KEY,
    contract_id BIGINT CONSTRAINT guardian_monitoring_sessions_contract_id_fk REFERENCES rental.rental_contracts(id) NOT NULL,
    guardian_client_id BIGINT CONSTRAINT guardian_monitoring_sessions_guardian_client_id_fk REFERENCES clients.clients(id) NOT NULL,
    started_at TIMESTAMPTZ NOT NULL,
    ended_at TIMESTAMPTZ CONSTRAINT guardian_monitoring_sessions_ended_at_ck CHECK (ended_at >= started_at)
);
COMMENT ON TABLE monitoring.guardian_monitoring_sessions IS 'Доступ представителя к салону';
COMMENT ON COLUMN monitoring.guardian_monitoring_sessions.id IS 'Идентификатор записи';
COMMENT ON COLUMN monitoring.guardian_monitoring_sessions.contract_id IS 'Договор';
COMMENT ON COLUMN monitoring.guardian_monitoring_sessions.guardian_client_id IS 'Представитель';
COMMENT ON COLUMN monitoring.guardian_monitoring_sessions.started_at IS 'Начало';
COMMENT ON COLUMN monitoring.guardian_monitoring_sessions.ended_at IS 'Конец';

CREATE TABLE monitoring.vehicle_incidents (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT vehicle_incidents_pk PRIMARY KEY,
    contract_id BIGINT CONSTRAINT vehicle_incidents_contract_id_fk REFERENCES rental.rental_contracts(id) NOT NULL,
    incident_type TEXT NOT NULL,
    detected_at TIMESTAMPTZ NOT NULL,
    severity TEXT NOT NULL,
    operator_id BIGINT CONSTRAINT vehicle_incidents_operator_id_fk REFERENCES infrastructure.employees(id),
    reviewed_at TIMESTAMPTZ CONSTRAINT vehicle_incidents_reviewed_at_ck CHECK (reviewed_at >= detected_at),
    status TEXT NOT NULL CONSTRAINT vehicle_incidents_status_ck CHECK (status IN ('pending','confirmed','dismissed')),
    description TEXT NOT NULL,
    CONSTRAINT reviewed CHECK (status = 'pending' OR (reviewed_at IS NOT NULL AND operator_id IS NOT NULL))
);
COMMENT ON TABLE monitoring.vehicle_incidents IS 'Сигналы системы';
COMMENT ON COLUMN monitoring.vehicle_incidents.id IS 'Идентификатор записи';
COMMENT ON COLUMN monitoring.vehicle_incidents.contract_id IS 'Договор';
COMMENT ON COLUMN monitoring.vehicle_incidents.incident_type IS 'Событие';
COMMENT ON COLUMN monitoring.vehicle_incidents.detected_at IS 'Время события';
COMMENT ON COLUMN monitoring.vehicle_incidents.severity IS 'Критичность';
COMMENT ON COLUMN monitoring.vehicle_incidents.operator_id IS 'Диспетчер';
COMMENT ON COLUMN monitoring.vehicle_incidents.reviewed_at IS 'Проверка';
COMMENT ON COLUMN monitoring.vehicle_incidents.status IS 'Решение';
COMMENT ON COLUMN monitoring.vehicle_incidents.description IS 'Описание';

CREATE TABLE monitoring.cabin_access_logs (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT cabin_access_logs_pk PRIMARY KEY,
    incident_id BIGINT CONSTRAINT cabin_access_logs_incident_id_fk REFERENCES monitoring.vehicle_incidents(id) NOT NULL,
    operator_id BIGINT CONSTRAINT cabin_access_logs_operator_id_fk REFERENCES infrastructure.employees(id) NOT NULL,
    reason TEXT NOT NULL,
    started_at TIMESTAMPTZ NOT NULL,
    ended_at TIMESTAMPTZ CONSTRAINT cabin_access_logs_ended_at_ck CHECK (ended_at >= started_at)
);
COMMENT ON TABLE monitoring.cabin_access_logs IS 'Экстренный доступ оператора';
COMMENT ON COLUMN monitoring.cabin_access_logs.id IS 'Идентификатор записи';
COMMENT ON COLUMN monitoring.cabin_access_logs.incident_id IS 'Сигнал';
COMMENT ON COLUMN monitoring.cabin_access_logs.operator_id IS 'Диспетчер';
COMMENT ON COLUMN monitoring.cabin_access_logs.reason IS 'Причина';
COMMENT ON COLUMN monitoring.cabin_access_logs.started_at IS 'Начало';
COMMENT ON COLUMN monitoring.cabin_access_logs.ended_at IS 'Конец';

ALTER TABLE finance.fines
    ADD COLUMN incident_id BIGINT UNIQUE REFERENCES monitoring.vehicle_incidents;
CREATE UNIQUE INDEX one_overmileage ON finance.fines(contract_id) WHERE reason = 'overmileage';

CREATE TABLE finance.payments (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT payments_pk PRIMARY KEY,
    contract_id BIGINT CONSTRAINT payments_contract_id_fk REFERENCES rental.rental_contracts(id) NOT NULL,
    fine_id BIGINT CONSTRAINT payments_fine_id_fk REFERENCES finance.fines(id),
    amount NUMERIC(14,2) NOT NULL CONSTRAINT payments_amount_ck CHECK (amount > 0),
    payment_date TIMESTAMPTZ NOT NULL DEFAULT now(),
    payment_type TEXT NOT NULL CONSTRAINT payments_payment_type_ck CHECK (payment_type IN ('rent','overmileage','cargo_extra','fine')),
    status TEXT NOT NULL CONSTRAINT payments_status_ck CHECK (status IN ('pending','paid','failed')),
    CONSTRAINT fine_payment CHECK ((fine_id IS NOT NULL) = (payment_type IN ('overmileage','fine')))
);
COMMENT ON TABLE finance.payments IS 'Поступления';
COMMENT ON COLUMN finance.payments.id IS 'Идентификатор записи';
COMMENT ON COLUMN finance.payments.contract_id IS 'Договор';
COMMENT ON COLUMN finance.payments.fine_id IS 'Погашаемый штраф';
COMMENT ON COLUMN finance.payments.amount IS 'Сумма';
COMMENT ON COLUMN finance.payments.payment_date IS 'Дата оплаты';
COMMENT ON COLUMN finance.payments.payment_type IS 'Назначение';
COMMENT ON COLUMN finance.payments.status IS 'Состояние';


CREATE TABLE maintenance.maintenance_records (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT maintenance_records_pk PRIMARY KEY,
    vehicle_id BIGINT CONSTRAINT maintenance_records_vehicle_id_fk REFERENCES fleet.vehicles(id) NOT NULL,
    employee_id BIGINT CONSTRAINT maintenance_records_employee_id_fk REFERENCES infrastructure.employees(id) NOT NULL,
    started_at TIMESTAMPTZ NOT NULL,
    completed_at TIMESTAMPTZ CONSTRAINT maintenance_records_completed_at_ck CHECK (completed_at > started_at),
    maintenance_type TEXT NOT NULL,
    description TEXT NOT NULL,
    cost NUMERIC(14,2) NOT NULL CONSTRAINT maintenance_records_cost_ck CHECK (cost >= 0),
    next_service_mileage INTEGER CONSTRAINT maintenance_records_next_service_mileage_ck CHECK (next_service_mileage >= 0),
    CONSTRAINT service_period EXCLUDE USING gist (vehicle_id WITH =, tstzrange(started_at, completed_at) WITH &&)
);
COMMENT ON TABLE maintenance.maintenance_records IS 'ТО и ремонт';
COMMENT ON COLUMN maintenance.maintenance_records.id IS 'Идентификатор записи';
COMMENT ON COLUMN maintenance.maintenance_records.vehicle_id IS 'Машина';
COMMENT ON COLUMN maintenance.maintenance_records.employee_id IS 'Механик';
COMMENT ON COLUMN maintenance.maintenance_records.started_at IS 'Начало';
COMMENT ON COLUMN maintenance.maintenance_records.completed_at IS 'Завершение';
COMMENT ON COLUMN maintenance.maintenance_records.maintenance_type IS 'Тип работ';
COMMENT ON COLUMN maintenance.maintenance_records.description IS 'Описание';
COMMENT ON COLUMN maintenance.maintenance_records.cost IS 'Расходы';
COMMENT ON COLUMN maintenance.maintenance_records.next_service_mileage IS 'Плановый пробег';

CREATE TABLE maintenance.fuel_cards (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT fuel_cards_pk PRIMARY KEY,
    card_number TEXT NOT NULL CONSTRAINT fuel_cards_card_number_uq UNIQUE,
    provider TEXT NOT NULL,
    branch_id BIGINT CONSTRAINT fuel_cards_branch_id_fk REFERENCES infrastructure.branches(id) NOT NULL,
    issued_at DATE NOT NULL,
    expires_at DATE NOT NULL CONSTRAINT fuel_cards_expires_at_ck CHECK (expires_at > issued_at),
    monthly_limit NUMERIC(14,2) NOT NULL CONSTRAINT fuel_cards_monthly_limit_ck CHECK (monthly_limit > 0),
    status TEXT NOT NULL CONSTRAINT fuel_cards_status_ck CHECK (status IN ('active','blocked','expired'))
);
COMMENT ON TABLE maintenance.fuel_cards IS 'Топливные карты';
COMMENT ON COLUMN maintenance.fuel_cards.id IS 'Идентификатор записи';
COMMENT ON COLUMN maintenance.fuel_cards.card_number IS 'Номер';
COMMENT ON COLUMN maintenance.fuel_cards.provider IS 'Поставщик';
COMMENT ON COLUMN maintenance.fuel_cards.branch_id IS 'Филиал';
COMMENT ON COLUMN maintenance.fuel_cards.issued_at IS 'Выдача';
COMMENT ON COLUMN maintenance.fuel_cards.expires_at IS 'Срок';
COMMENT ON COLUMN maintenance.fuel_cards.monthly_limit IS 'Лимит расходов';
COMMENT ON COLUMN maintenance.fuel_cards.status IS 'Состояние';

CREATE TABLE maintenance.fuel_stations (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT fuel_stations_pk PRIMARY KEY,
    name TEXT NOT NULL,
    address TEXT NOT NULL
);
COMMENT ON TABLE maintenance.fuel_stations IS 'Станции';
COMMENT ON COLUMN maintenance.fuel_stations.id IS 'Идентификатор записи';
COMMENT ON COLUMN maintenance.fuel_stations.name IS 'Название';
COMMENT ON COLUMN maintenance.fuel_stations.address IS 'Местоположение';

CREATE TABLE maintenance.refueling_records (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT refueling_records_pk PRIMARY KEY,
    vehicle_id BIGINT CONSTRAINT refueling_records_vehicle_id_fk REFERENCES fleet.vehicles(id) NOT NULL,
    fuel_card_id BIGINT CONSTRAINT refueling_records_fuel_card_id_fk REFERENCES maintenance.fuel_cards(id),
    employee_id BIGINT CONSTRAINT refueling_records_employee_id_fk REFERENCES infrastructure.employees(id),
    station_id BIGINT CONSTRAINT refueling_records_station_id_fk REFERENCES maintenance.fuel_stations(id) NOT NULL,
    refueled_at TIMESTAMPTZ NOT NULL,
    quantity NUMERIC(12,3) NOT NULL CONSTRAINT refueling_records_quantity_ck CHECK (quantity > 0),
    unit_price NUMERIC(14,2) NOT NULL CONSTRAINT refueling_records_unit_price_ck CHECK (unit_price > 0),
    mileage INTEGER NOT NULL CONSTRAINT refueling_records_mileage_ck CHECK (mileage >= 0),
    refueling_mode TEXT NOT NULL CONSTRAINT refueling_records_refueling_mode_ck CHECK (refueling_mode IN ('manual','automatic')),
    CONSTRAINT attendant CHECK (employee_id IS NOT NULL OR refueling_mode = 'automatic')
);
COMMENT ON TABLE maintenance.refueling_records IS 'Заправки и зарядки';
COMMENT ON COLUMN maintenance.refueling_records.id IS 'Идентификатор записи';
COMMENT ON COLUMN maintenance.refueling_records.vehicle_id IS 'Транспорт';
COMMENT ON COLUMN maintenance.refueling_records.fuel_card_id IS 'Карта';
COMMENT ON COLUMN maintenance.refueling_records.employee_id IS 'Сотрудник';
COMMENT ON COLUMN maintenance.refueling_records.station_id IS 'Станция';
COMMENT ON COLUMN maintenance.refueling_records.refueled_at IS 'Дата';
COMMENT ON COLUMN maintenance.refueling_records.quantity IS 'Объём в единицах топлива модели';
COMMENT ON COLUMN maintenance.refueling_records.unit_price IS 'Цена единицы';
COMMENT ON COLUMN maintenance.refueling_records.mileage IS 'Пробег';
COMMENT ON COLUMN maintenance.refueling_records.refueling_mode IS 'Режим';

CREATE TABLE insurance.insurances (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT insurances_pk PRIMARY KEY,
    vehicle_id BIGINT CONSTRAINT insurances_vehicle_id_fk REFERENCES fleet.vehicles(id) NOT NULL,
    policy_number TEXT NOT NULL CONSTRAINT insurances_policy_number_uq UNIQUE,
    company_name TEXT NOT NULL,
    insurance_type TEXT NOT NULL,
    valid_from DATE NOT NULL,
    valid_to DATE NOT NULL CONSTRAINT insurances_valid_to_ck CHECK (valid_to >= valid_from)
);
COMMENT ON TABLE insurance.insurances IS 'Полисы';
COMMENT ON COLUMN insurance.insurances.id IS 'Идентификатор записи';
COMMENT ON COLUMN insurance.insurances.vehicle_id IS 'Машина';
COMMENT ON COLUMN insurance.insurances.policy_number IS 'Номер';
COMMENT ON COLUMN insurance.insurances.company_name IS 'Страховщик до миграции';
COMMENT ON COLUMN insurance.insurances.insurance_type IS 'Вид страхования';
COMMENT ON COLUMN insurance.insurances.valid_from IS 'Начало';
COMMENT ON COLUMN insurance.insurances.valid_to IS 'Окончание';

CREATE TABLE insurance.accidents (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT accidents_pk PRIMARY KEY,
    contract_id BIGINT CONSTRAINT accidents_contract_id_fk REFERENCES rental.rental_contracts(id) NOT NULL,
    accident_date TIMESTAMPTZ NOT NULL,
    description TEXT NOT NULL,
    autopilot_engaged BOOLEAN NOT NULL,
    damage_cost NUMERIC(14,2) NOT NULL CONSTRAINT accidents_damage_cost_ck CHECK (damage_cost >= 0)
);
COMMENT ON TABLE insurance.accidents IS 'ДТП во время аренды';
COMMENT ON COLUMN insurance.accidents.id IS 'Идентификатор записи';
COMMENT ON COLUMN insurance.accidents.contract_id IS 'Договор определяет машину';
COMMENT ON COLUMN insurance.accidents.accident_date IS 'Дата';
COMMENT ON COLUMN insurance.accidents.description IS 'Обстоятельства';
COMMENT ON COLUMN insurance.accidents.autopilot_engaged IS 'Автопилот';
COMMENT ON COLUMN insurance.accidents.damage_cost IS 'Ущерб';

CREATE INDEX contracts_by_client ON rental.rental_contracts(client_id, start_date);
CREATE INDEX payments_by_contract ON finance.payments(contract_id, payment_date);
CREATE INDEX fines_by_contract ON finance.fines(contract_id);
CREATE INDEX policies_by_vehicle ON insurance.insurances(vehicle_id, valid_to);
CREATE INDEX vehicles_by_branch ON fleet.vehicles(branch_id, status);
CREATE INDEX incidents_by_contract ON monitoring.vehicle_incidents(contract_id, detected_at);
CREATE INDEX fuel_by_vehicle ON maintenance.refueling_records(vehicle_id, refueled_at);
COMMENT ON COLUMN rental.rental_contracts.initiator_id IS 'Кто оформил заказ';
COMMENT ON COLUMN rental.rental_contracts.consent_id IS 'Основание самостоятельного заказа ребёнком';
COMMENT ON COLUMN fleet.vehicles.commissioned_at IS 'Начало учёта в доступном времени';
COMMIT;
