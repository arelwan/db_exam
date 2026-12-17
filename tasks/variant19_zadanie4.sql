-- Задание 4. Однократная миграция после задания 3. Сохраняет номера полисов.
BEGIN;
LOCK TABLE insurance.insurances IN ACCESS EXCLUSIVE MODE;

CREATE TABLE insurance.insurance_companies (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT insurance_companies_pk PRIMARY KEY,
    name TEXT NOT NULL CONSTRAINT insurance_companies_name_uq UNIQUE,
    external_id TEXT CONSTRAINT insurance_companies_external_id_uq UNIQUE
);
COMMENT ON TABLE insurance.insurance_companies IS 'Страховые организации';
COMMENT ON COLUMN insurance.insurance_companies.id IS 'Идентификатор записи';
COMMENT ON COLUMN insurance.insurance_companies.name IS 'Наименование';
COMMENT ON COLUMN insurance.insurance_companies.external_id IS 'Код партнёра';

INSERT INTO insurance.insurance_companies(name)
SELECT DISTINCT company_name FROM insurance.insurances;

ALTER TABLE insurance.insurances ADD COLUMN company_id BIGINT
    CONSTRAINT insurer_fk REFERENCES insurance.insurance_companies;
UPDATE insurance.insurances p SET company_id = c.id
FROM insurance.insurance_companies c WHERE c.name = p.company_name;

-- Если хотя бы один полис не сопоставлен, NOT NULL отменит миграцию.
ALTER TABLE insurance.insurances ALTER COLUMN company_id SET NOT NULL;
ALTER TABLE insurance.insurances DROP COLUMN company_name;
COMMENT ON COLUMN insurance.insurances.company_id IS 'Страховщик';
CREATE INDEX policies_by_company ON insurance.insurances(company_id);

CREATE TABLE insurance.insurance_claims (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT insurance_claims_pk PRIMARY KEY,
    insurance_id BIGINT CONSTRAINT insurance_claims_insurance_id_fk REFERENCES insurance.insurances(id) NOT NULL,
    accident_id BIGINT CONSTRAINT insurance_claims_accident_id_fk REFERENCES insurance.accidents(id) NOT NULL,
    external_id TEXT NOT NULL CONSTRAINT insurance_claims_external_id_uq UNIQUE,
    submitted_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    status TEXT NOT NULL CONSTRAINT insurance_claims_status_ck CHECK (status IN ('submitted','review','approved','rejected','paid')),
    CONSTRAINT one_claim UNIQUE (insurance_id, accident_id)
);
COMMENT ON TABLE insurance.insurance_claims IS 'Заявления';
COMMENT ON COLUMN insurance.insurance_claims.id IS 'Идентификатор записи';
COMMENT ON COLUMN insurance.insurance_claims.insurance_id IS 'Полис';
COMMENT ON COLUMN insurance.insurance_claims.accident_id IS 'ДТП';
COMMENT ON COLUMN insurance.insurance_claims.external_id IS 'Внешний ключ заявления';
COMMENT ON COLUMN insurance.insurance_claims.submitted_at IS 'Дата обращения';
COMMENT ON COLUMN insurance.insurance_claims.status IS 'Решение';

CREATE TABLE insurance.claim_status_history (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT claim_status_history_pk PRIMARY KEY,
    claim_id BIGINT CONSTRAINT claim_status_history_claim_id_fk REFERENCES insurance.insurance_claims(id) NOT NULL,
    status TEXT NOT NULL,
    changed_at TIMESTAMPTZ NOT NULL
);
COMMENT ON TABLE insurance.claim_status_history IS 'История решений';
COMMENT ON COLUMN insurance.claim_status_history.id IS 'Идентификатор записи';
COMMENT ON COLUMN insurance.claim_status_history.claim_id IS 'Заявление';
COMMENT ON COLUMN insurance.claim_status_history.status IS 'Состояние';
COMMENT ON COLUMN insurance.claim_status_history.changed_at IS 'Дата изменения';

CREATE TABLE insurance.insurance_exchange_logs (
    id BIGINT GENERATED ALWAYS AS IDENTITY CONSTRAINT insurance_exchange_logs_pk PRIMARY KEY,
    claim_id BIGINT CONSTRAINT insurance_exchange_logs_claim_id_fk REFERENCES insurance.insurance_claims(id) NOT NULL,
    direction TEXT NOT NULL CONSTRAINT insurance_exchange_logs_direction_ck CHECK (direction IN ('incoming','outgoing')),
    exchanged_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    message_id TEXT NOT NULL CONSTRAINT insurance_exchange_logs_message_id_uq UNIQUE,
    result TEXT NOT NULL
);
COMMENT ON TABLE insurance.insurance_exchange_logs IS 'Журнал взаимодействия';
COMMENT ON COLUMN insurance.insurance_exchange_logs.id IS 'Идентификатор записи';
COMMENT ON COLUMN insurance.insurance_exchange_logs.claim_id IS 'Заявление';
COMMENT ON COLUMN insurance.insurance_exchange_logs.direction IS 'Направление';
COMMENT ON COLUMN insurance.insurance_exchange_logs.exchanged_at IS 'Время';
COMMENT ON COLUMN insurance.insurance_exchange_logs.message_id IS 'Идентификатор сообщения';
COMMENT ON COLUMN insurance.insurance_exchange_logs.result IS 'Итог обмена';

CREATE FUNCTION insurance.record_claim() RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    IF NOT EXISTS (
        SELECT FROM insurance.accidents a
        JOIN rental.rental_contracts c ON c.id = a.contract_id
        JOIN insurance.insurances p ON p.vehicle_id = c.vehicle_id
        WHERE a.id = NEW.accident_id AND p.id = NEW.insurance_id
          AND (a.accident_date AT TIME ZONE 'Europe/Moscow')::DATE BETWEEN p.valid_from AND p.valid_to
    ) THEN
        RAISE EXCEPTION 'Полис не покрывает ДТП' USING ERRCODE = '23514';
    END IF;
    IF TG_OP = 'INSERT' OR OLD.status <> NEW.status THEN
        INSERT INTO insurance.claim_status_history(claim_id, status, changed_at)
        VALUES (NEW.id, NEW.status, CASE WHEN TG_OP = 'INSERT' THEN NEW.submitted_at ELSE clock_timestamp() END);
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER claim_history AFTER INSERT OR UPDATE ON insurance.insurance_claims
FOR EACH ROW EXECUTE FUNCTION insurance.record_claim();
COMMIT;
