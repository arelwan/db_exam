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

COMMIT;
