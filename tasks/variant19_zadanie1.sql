-- Задание 1. Выполнить первым в пустой базе db_exam.
-- Клиент; Паспорт; Машина; Марка; Госномер; Дата выдачи; Дата возврата; Стоимость; Депозит; Штрафы.
-- 1НФ: один штраф на строку, паспорт разбит на реквизиты.
-- 2НФ: атрибуты договора не зависят от номера штрафа внутри договора.
-- 3НФ: паспорт определяет клиента, госномер — машину, модель — марку.
-- Залог необязателен и единственный для договора. Штрафов может быть несколько.
BEGIN;

CREATE SCHEMA clients;
CREATE SCHEMA fleet;
CREATE SCHEMA rental;
CREATE SCHEMA finance;

CREATE TABLE clients.clients (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT clients_pk PRIMARY KEY,
    full_name TEXT NOT NULL,
    birth_date DATE NOT NULL,
    passport_series CHAR(4),
    passport_number CHAR(6),
    passport_issuer TEXT,
    phone TEXT CONSTRAINT clients_phone_uq UNIQUE,
    email TEXT CONSTRAINT clients_email_uq UNIQUE,
    CONSTRAINT passport_uq UNIQUE (passport_series, passport_number),
    CONSTRAINT passport_pair CHECK ((passport_series IS NULL) = (passport_number IS NULL))
);
COMMENT ON TABLE clients.clients IS 'Клиенты';
COMMENT ON COLUMN clients.clients.id IS 'Идентификатор записи';
COMMENT ON COLUMN clients.clients.full_name IS 'ФИО';
COMMENT ON COLUMN clients.clients.birth_date IS 'Дата рождения';
COMMENT ON COLUMN clients.clients.passport_series IS 'Серия паспорта';
COMMENT ON COLUMN clients.clients.passport_number IS 'Номер паспорта';
COMMENT ON COLUMN clients.clients.passport_issuer IS 'Кем выдан паспорт';
COMMENT ON COLUMN clients.clients.phone IS 'Телефон';
COMMENT ON COLUMN clients.clients.email IS 'Электронная почта';

CREATE TABLE fleet.vehicle_models (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT vehicle_models_pk PRIMARY KEY,
    brand TEXT NOT NULL,
    model TEXT NOT NULL,
    CONSTRAINT model_uq UNIQUE (brand, model)
);
COMMENT ON TABLE fleet.vehicle_models IS 'Модели';
COMMENT ON COLUMN fleet.vehicle_models.id IS 'Идентификатор записи';
COMMENT ON COLUMN fleet.vehicle_models.brand IS 'Марка';
COMMENT ON COLUMN fleet.vehicle_models.model IS 'Модель и модификация';

CREATE TABLE fleet.vehicles (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT vehicles_pk PRIMARY KEY,
    model_id BIGINT CONSTRAINT vehicles_model_id_fk REFERENCES fleet.vehicle_models(id) NOT NULL,
    plate_number TEXT NOT NULL CONSTRAINT vehicles_plate_number_uq UNIQUE
);
COMMENT ON TABLE fleet.vehicles IS 'Автомобили';
COMMENT ON COLUMN fleet.vehicles.id IS 'Идентификатор записи';
COMMENT ON COLUMN fleet.vehicles.model_id IS 'Модель';
COMMENT ON COLUMN fleet.vehicles.plate_number IS 'Госномер';

CREATE TABLE rental.rental_contracts (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT rental_contracts_pk PRIMARY KEY,
    client_id BIGINT CONSTRAINT rental_contracts_client_id_fk REFERENCES clients.clients(id) NOT NULL,
    vehicle_id BIGINT CONSTRAINT rental_contracts_vehicle_id_fk REFERENCES fleet.vehicles(id) NOT NULL,
    start_date TIMESTAMPTZ NOT NULL,
    planned_end_date TIMESTAMPTZ NOT NULL CONSTRAINT rental_contracts_planned_end_date_ck CHECK (planned_end_date > start_date),
    actual_end_date TIMESTAMPTZ CONSTRAINT rental_contracts_actual_end_date_ck CHECK (actual_end_date > start_date),
    total_cost NUMERIC(14,2) CONSTRAINT rental_contracts_total_cost_ck CHECK (total_cost >= 0)
);
COMMENT ON TABLE rental.rental_contracts IS 'Договоры аренды';
COMMENT ON COLUMN rental.rental_contracts.id IS 'Идентификатор записи';
COMMENT ON COLUMN rental.rental_contracts.client_id IS 'Заказчик и плательщик';
COMMENT ON COLUMN rental.rental_contracts.vehicle_id IS 'Машина';
COMMENT ON COLUMN rental.rental_contracts.start_date IS 'Начало аренды';
COMMENT ON COLUMN rental.rental_contracts.planned_end_date IS 'План возврата';
COMMENT ON COLUMN rental.rental_contracts.actual_end_date IS 'Фактический возврат';
COMMENT ON COLUMN rental.rental_contracts.total_cost IS 'Стоимость без штрафов';

CREATE TABLE finance.deposits (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT deposits_pk PRIMARY KEY,
    contract_id BIGINT CONSTRAINT deposits_contract_id_fk REFERENCES rental.rental_contracts(id) NOT NULL CONSTRAINT deposits_contract_id_uq UNIQUE,
    amount NUMERIC(14,2) NOT NULL CONSTRAINT deposits_amount_ck CHECK (amount > 0)
);
COMMENT ON TABLE finance.deposits IS 'Залоги';
COMMENT ON COLUMN finance.deposits.id IS 'Идентификатор записи';
COMMENT ON COLUMN finance.deposits.contract_id IS 'Договор';
COMMENT ON COLUMN finance.deposits.amount IS 'Сумма в рублях';

CREATE TABLE finance.fines (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT fines_pk PRIMARY KEY,
    contract_id BIGINT CONSTRAINT fines_contract_id_fk REFERENCES rental.rental_contracts(id) NOT NULL,
    reason TEXT NOT NULL,
    amount NUMERIC(14,2) NOT NULL CONSTRAINT fines_amount_ck CHECK (amount > 0),
    issued_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    is_paid BOOLEAN NOT NULL DEFAULT FALSE
);
COMMENT ON TABLE finance.fines IS 'Штрафы';
COMMENT ON COLUMN finance.fines.id IS 'Идентификатор записи';
COMMENT ON COLUMN finance.fines.contract_id IS 'Договор';
COMMENT ON COLUMN finance.fines.reason IS 'Основание';
COMMENT ON COLUMN finance.fines.amount IS 'Сумма в рублях';
COMMENT ON COLUMN finance.fines.issued_at IS 'Дата начисления';
COMMENT ON COLUMN finance.fines.is_paid IS 'Оплачен';

COMMIT;
