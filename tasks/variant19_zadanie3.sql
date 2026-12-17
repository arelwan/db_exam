-- Задание 3. После схемы №2, до загрузки данных.
BEGIN;

CREATE FUNCTION fleet.track_status() RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE
    changed_at TIMESTAMPTZ := clock_timestamp();
BEGIN
    IF TG_OP = 'INSERT' THEN
        changed_at := NEW.commissioned_at;
    ELSIF OLD.status = NEW.status THEN
        RETURN NEW;
    ELSE
        UPDATE fleet.vehicle_status_history SET ended_at = changed_at
        WHERE vehicle_id = NEW.id AND ended_at IS NULL;
    END IF;
    INSERT INTO fleet.vehicle_status_history(vehicle_id, status, started_at, reason)
    VALUES (NEW.id, NEW.status, changed_at, TG_OP);
    RETURN NEW;
END $$;

CREATE TRIGGER status_changed AFTER INSERT OR UPDATE OF status ON fleet.vehicles
FOR EACH ROW EXECUTE FUNCTION fleet.track_status();

-- Обе операции блокируют одну строку машины, чтобы ТО и выдача не прошли одновременно.
CREATE FUNCTION maintenance.check_period() RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    PERFORM 1 FROM fleet.vehicles WHERE id = NEW.vehicle_id FOR UPDATE;
    IF EXISTS (
        SELECT FROM rental.rental_contracts WHERE vehicle_id = NEW.vehicle_id
        AND status <> 'cancelled'
        AND tstzrange(start_date, COALESCE(actual_end_date, planned_end_date))
            && tstzrange(NEW.started_at, NEW.completed_at)
    ) THEN
        RAISE EXCEPTION 'ТО пересекает аренду' USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER service_check BEFORE INSERT OR UPDATE ON maintenance.maintenance_records
FOR EACH ROW EXECUTE FUNCTION maintenance.check_period();

CREATE FUNCTION rental.check_trip() RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE
    car RECORD;
    terms rental.tariffs%ROWTYPE;
    child BOOLEAN;
    trip_date DATE := (NEW.start_date AT TIME ZONE 'Europe/Moscow')::DATE;
BEGIN
    IF TG_OP = 'UPDATE' THEN
        IF (NEW.client_id, NEW.vehicle_id, NEW.initiator_id, NEW.passenger_id, NEW.tariff_id,
            NEW.start_date, NEW.start_mileage, NEW.trip_mode, NEW.consent_id, NEW.accepted_terms_version)
            IS DISTINCT FROM
           (OLD.client_id, OLD.vehicle_id, OLD.initiator_id, OLD.passenger_id, OLD.tariff_id,
            OLD.start_date, OLD.start_mileage, OLD.trip_mode, OLD.consent_id, OLD.accepted_terms_version)
        THEN
            RAISE EXCEPTION 'Изменение сторон и исходных условий запрещено';
        END IF;
        IF OLD.status IN ('completed','terminated','cancelled') AND NEW IS DISTINCT FROM OLD THEN
            RAISE EXCEPTION 'Договор закрыт';
        END IF;
        IF OLD.status <> NEW.status AND NOT (
            (OLD.status = 'reserved' AND NEW.status IN ('active','cancelled'))
            OR (OLD.status = 'active' AND NEW.status IN ('completed','terminated'))
        ) THEN
            RAISE EXCEPTION 'Недопустимый переход статуса';
        END IF;
    END IF;
    IF NEW.status = 'cancelled' THEN RETURN NEW; END IF;

    SELECT v.status, m.autonomy_level, m.category_id, c.is_passenger, c.license_category_id
    INTO STRICT car FROM fleet.vehicles v
    JOIN fleet.vehicle_models m ON m.id = v.model_id
    JOIN fleet.vehicle_categories c ON c.id = m.category_id
    WHERE v.id = NEW.vehicle_id FOR UPDATE OF v;

    IF EXISTS (
        SELECT FROM maintenance.maintenance_records WHERE vehicle_id = NEW.vehicle_id
        AND tstzrange(started_at, completed_at)
            && tstzrange(NEW.start_date, COALESCE(NEW.actual_end_date, NEW.planned_end_date))
    ) THEN
        RAISE EXCEPTION 'Автомобиль на ТО' USING ERRCODE = '23514';
    END IF;

    -- При возврате не пересматриваем согласие и права задним числом.
    IF TG_OP = 'UPDATE' AND NEW.status IN ('completed','terminated') THEN RETURN NEW; END IF;
    IF NEW.status = 'active' AND car.status <> 'available'
       AND (TG_OP = 'INSERT' OR OLD.status <> 'active') THEN
        RAISE EXCEPTION 'Машина занята' USING ERRCODE = '23514';
    END IF;

    SELECT * INTO STRICT terms FROM rental.tariffs WHERE id = NEW.tariff_id FOR SHARE;
    IF TG_OP = 'UPDATE' THEN
        SELECT child_trip, terms_version INTO STRICT terms.child_trip, terms.terms_version
        FROM rental.contract_tariff_terms WHERE contract_id = NEW.id;
    END IF;
    IF car.category_id <> terms.category_id
       OR (NEW.trip_mode = 'manual') <> (car.autonomy_level = 0)
       OR (NEW.trip_mode = 'autonomous_cargo' AND car.is_passenger)
       OR (NEW.trip_mode = 'autonomous_passenger' AND NOT car.is_passenger) THEN
        RAISE EXCEPTION 'Несовместимый тариф или режим' USING ERRCODE = '23514';
    END IF;
    IF NOT EXISTS (SELECT FROM clients.clients WHERE id = NEW.client_id
                   AND birth_date + INTERVAL '18 years' <= trip_date) THEN
        RAISE EXCEPTION 'Заказчик должен быть взрослым' USING ERRCODE = '23514';
    END IF;
    IF NEW.trip_mode = 'manual' AND NOT EXISTS (
        SELECT FROM clients.driver_licenses d
        JOIN clients.driver_license_categories dc ON dc.license_id = d.id
        WHERE d.client_id = NEW.client_id AND dc.category_id = car.license_category_id
        AND trip_date BETWEEN d.issue_date AND d.expiry_date
    ) THEN
        RAISE EXCEPTION 'Нет действующих прав нужной категории' USING ERRCODE = '23514';
    END IF;

    SELECT birth_date + INTERVAL '18 years' > trip_date INTO STRICT child
    FROM clients.clients WHERE id = COALESCE(NEW.passenger_id, NEW.client_id);
    IF child <> terms.child_trip OR (child AND
        (car.autonomy_level <> 5 OR NEW.trip_mode <> 'autonomous_passenger')) THEN
        RAISE EXCEPTION 'Нарушены условия детского тарифа' USING ERRCODE = '23514';
    END IF;
    IF NEW.initiator_id <> NEW.client_id THEN
        IF NOT child OR NEW.initiator_id IS DISTINCT FROM NEW.passenger_id OR NOT EXISTS (
            SELECT FROM clients.guardians_consent g
            WHERE g.id = NEW.consent_id AND g.guardian_client_id = NEW.client_id
              AND g.minor_client_id = NEW.passenger_id
              AND NEW.start_date >= g.valid_from AND NEW.planned_end_date <= g.valid_until
              AND (g.revoked_at IS NULL OR g.revoked_at > NEW.start_date)
              AND NEW.total_cost BETWEEN 0 AND g.max_trip_amount
              AND g.accepted_terms_version = terms.terms_version
            FOR SHARE
        ) THEN
            RAISE EXCEPTION 'Нет действующего согласия' USING ERRCODE = '23514';
        END IF;
    ELSIF child AND NEW.accepted_terms_version IS DISTINCT FROM terms.terms_version THEN
        RAISE EXCEPTION 'Не принята оферта' USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER validate_trip BEFORE INSERT OR UPDATE ON rental.rental_contracts
FOR EACH ROW EXECUTE FUNCTION rental.check_trip();

CREATE FUNCTION rental.finish_trip() RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE
    terms rental.contract_tariff_terms%ROWTYPE;
    days_used INTEGER;
    excess INTEGER;
BEGIN
    IF TG_OP = 'INSERT' THEN
        INSERT INTO rental.contract_tariff_terms
            (contract_id, billing_type, rate, mileage_limit_per_day, overmileage_rate,
             child_trip, terms_version, coverage)
        SELECT NEW.id, billing_type, rate, mileage_limit_per_day, overmileage_rate,
               child_trip, terms_version, coverage
        FROM rental.tariffs WHERE id = NEW.tariff_id;
    ELSIF NEW.status = OLD.status THEN
        RETURN NEW;
    END IF;
    IF NEW.status = 'active' THEN
        UPDATE fleet.vehicles SET status = 'rented' WHERE id = NEW.vehicle_id;
    ELSIF NEW.status IN ('completed','terminated') THEN
        SELECT * INTO STRICT terms FROM rental.contract_tariff_terms WHERE contract_id = NEW.id;
        days_used := ceil(extract(epoch FROM NEW.actual_end_date - NEW.start_date) / 86400);
        excess := NEW.end_mileage - NEW.start_mileage - days_used * terms.mileage_limit_per_day;
        IF excess > 0 THEN
            INSERT INTO finance.fines(contract_id, reason, amount, issued_at)
            VALUES (NEW.id, 'overmileage', excess * terms.overmileage_rate, NEW.actual_end_date);
        END IF;
        UPDATE fleet.vehicles
        SET current_mileage = greatest(current_mileage, NEW.end_mileage),
            status = CASE WHEN OLD.status = 'active' THEN 'available' ELSE status END
        WHERE id = NEW.vehicle_id;
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER settle_trip AFTER INSERT OR UPDATE ON rental.rental_contracts
FOR EACH ROW EXECUTE FUNCTION rental.finish_trip();

CREATE FUNCTION finance.verify_charge() RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    IF TG_TABLE_NAME = 'fines' THEN
        IF NEW.incident_id IS NOT NULL AND NOT EXISTS (
            SELECT FROM monitoring.vehicle_incidents WHERE id = NEW.incident_id
              AND contract_id = NEW.contract_id AND status = 'confirmed'
        ) THEN RAISE EXCEPTION 'Нарушение не подтверждено' USING ERRCODE = '23514'; END IF;
    ELSIF NEW.fine_id IS NOT NULL THEN
        IF NOT EXISTS (SELECT FROM finance.fines WHERE id = NEW.fine_id
                       AND contract_id = NEW.contract_id AND amount = NEW.amount
                       AND (reason = 'overmileage') = (NEW.payment_type = 'overmileage')) THEN
            RAISE EXCEPTION 'Платёж не соответствует штрафу' USING ERRCODE = '23514';
        END IF;
    END IF;
    RETURN NEW;
END $$;

CREATE TRIGGER verify_incident BEFORE INSERT OR UPDATE ON finance.fines
FOR EACH ROW EXECUTE FUNCTION finance.verify_charge();
CREATE TRIGGER verify_payment BEFORE INSERT OR UPDATE ON finance.payments
FOR EACH ROW EXECUTE FUNCTION finance.verify_charge();
CREATE UNIQUE INDEX paid_once ON finance.payments(fine_id) WHERE status = 'paid';

CREATE FUNCTION finance.sync_payment() RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    UPDATE finance.fines f SET is_paid = EXISTS (
        SELECT FROM finance.payments WHERE fine_id = f.id AND status = 'paid'
    ) WHERE f.id IN (OLD.fine_id, NEW.fine_id);
    RETURN NULL;
END $$;
CREATE TRIGGER sync_paid AFTER INSERT OR UPDATE OR DELETE ON finance.payments
FOR EACH ROW EXECUTE FUNCTION finance.sync_payment();

CREATE FUNCTION monitoring.check_access() RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
    IF TG_TABLE_NAME = 'guardian_monitoring_sessions' THEN
        IF NOT EXISTS (
            SELECT FROM rental.rental_contracts c
            JOIN rental.contract_tariff_terms t ON t.contract_id = c.id
            WHERE c.id = NEW.contract_id AND c.client_id = NEW.guardian_client_id
              AND t.child_trip AND NEW.started_at >= c.start_date
              AND COALESCE(NEW.ended_at, NEW.started_at) <= COALESCE(c.actual_end_date, c.planned_end_date)
        ) THEN RAISE EXCEPTION 'Нет доступа представителя' USING ERRCODE = '23514'; END IF;
    ELSE
        IF NOT EXISTS (SELECT FROM infrastructure.employees
                       WHERE id = NEW.operator_id AND role = 'remote_operator') THEN
            RAISE EXCEPTION 'Требуется диспетчер' USING ERRCODE = '23514';
        END IF;
        IF TG_TABLE_NAME = 'cabin_access_logs' THEN
            IF NOT EXISTS (SELECT FROM monitoring.vehicle_incidents
                           WHERE id = NEW.incident_id AND detected_at <= NEW.started_at
                           AND (reviewed_at IS NULL OR reviewed_at >= NEW.started_at)
                           AND (operator_id IS NULL OR operator_id = NEW.operator_id)) THEN
                RAISE EXCEPTION 'Нет основания для доступа' USING ERRCODE = '23514';
            END IF;
        END IF;
    END IF;
    RETURN NEW;
END $$;
CREATE TRIGGER access_check BEFORE INSERT OR UPDATE ON monitoring.remote_monitoring_sessions
FOR EACH ROW EXECUTE FUNCTION monitoring.check_access();
CREATE TRIGGER access_check BEFORE INSERT OR UPDATE ON monitoring.guardian_monitoring_sessions
FOR EACH ROW EXECUTE FUNCTION monitoring.check_access();
CREATE TRIGGER access_check BEFORE INSERT OR UPDATE ON monitoring.cabin_access_logs
FOR EACH ROW EXECUTE FUNCTION monitoring.check_access();

-- Единый календарь по Москве. Пересечение диапазонов обрезает аренду и ТО по месяцу.
CREATE VIEW reporting.monthly_fleet_utilization AS
WITH periods AS (
    SELECT v.id, v.branch_id, m::DATE AS month_start,
           tstzrange(greatest(v.commissioned_at, m AT TIME ZONE 'Europe/Moscow'),
                     least(now(), (m + INTERVAL '1 month') AT TIME ZONE 'Europe/Moscow')) AS span
    FROM fleet.vehicles v
    CROSS JOIN LATERAL generate_series(
        date_trunc('month', v.commissioned_at AT TIME ZONE 'Europe/Moscow'),
        now() AT TIME ZONE 'Europe/Moscow', INTERVAL '1 month'
    ) m
    WHERE v.commissioned_at < now()
), durations AS (
    SELECT p.*,
        COALESCE((SELECT sum(upper(part) - lower(part))
            FROM rental.rental_contracts c
            CROSS JOIN LATERAL (SELECT p.span * tstzrange(c.start_date, c.actual_end_date) AS part) r
            WHERE c.vehicle_id = p.id AND c.status IN ('active','completed','terminated')
        ), INTERVAL '0') AS rented,
        COALESCE((SELECT sum(upper(part) - lower(part))
            FROM maintenance.maintenance_records s
            CROSS JOIN LATERAL (SELECT p.span * tstzrange(s.started_at, s.completed_at) AS part) r
            WHERE s.vehicle_id = p.id
        ), INTERVAL '0') AS service
    FROM periods p
), totals AS (
    SELECT month_start, branch_id, count(*) AS vehicle_count,
           sum(extract(epoch FROM rented)) / 3600 AS rented_hours,
           sum(extract(epoch FROM service)) / 3600 AS service_hours,
           sum(extract(epoch FROM upper(span) - lower(span) - service)) / 3600 AS available_hours
    FROM durations GROUP BY month_start, branch_id
)
SELECT *, round(100 * rented_hours / NULLIF(available_hours, 0), 2) AS utilization_pct
FROM totals;

-- Роли существуют на уровне кластера. Клиентам не выдаётся право менять привязку.
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'exam_renter') THEN
        CREATE ROLE exam_renter NOLOGIN;
    END IF;
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'exam_client_demo') THEN
        CREATE ROLE exam_client_demo NOLOGIN IN ROLE exam_renter;
    END IF;
END $$;
ALTER TABLE clients.clients ADD COLUMN db_role NAME UNIQUE;
COMMENT ON COLUMN clients.clients.db_role IS 'Имя роли, связанной с клиентом администратором';

GRANT USAGE ON SCHEMA clients, rental, finance, monitoring TO exam_renter;
ALTER TABLE clients.clients ENABLE ROW LEVEL SECURITY;
CREATE POLICY own_profile ON clients.clients FOR SELECT TO exam_renter USING (db_role = current_user);
GRANT SELECT ON clients.clients TO exam_renter;

ALTER TABLE rental.rental_contracts ENABLE ROW LEVEL SECURITY;
CREATE POLICY own_trips ON rental.rental_contracts FOR SELECT TO exam_renter
    USING (client_id IN (SELECT id FROM clients.clients));
GRANT SELECT ON rental.rental_contracts TO exam_renter;

ALTER TABLE finance.fines ENABLE ROW LEVEL SECURITY;
CREATE POLICY own_contract ON finance.fines FOR SELECT TO exam_renter
    USING (contract_id IN (SELECT id FROM rental.rental_contracts));
GRANT SELECT ON finance.fines TO exam_renter;

ALTER TABLE finance.deposits ENABLE ROW LEVEL SECURITY;
CREATE POLICY own_contract ON finance.deposits FOR SELECT TO exam_renter
    USING (contract_id IN (SELECT id FROM rental.rental_contracts));
GRANT SELECT ON finance.deposits TO exam_renter;

ALTER TABLE finance.payments ENABLE ROW LEVEL SECURITY;
CREATE POLICY own_contract ON finance.payments FOR SELECT TO exam_renter
    USING (contract_id IN (SELECT id FROM rental.rental_contracts));
GRANT SELECT ON finance.payments TO exam_renter;

ALTER TABLE rental.contract_tariff_terms ENABLE ROW LEVEL SECURITY;
CREATE POLICY own_contract ON rental.contract_tariff_terms FOR SELECT TO exam_renter
    USING (contract_id IN (SELECT id FROM rental.rental_contracts));
GRANT SELECT ON rental.contract_tariff_terms TO exam_renter;

ALTER TABLE monitoring.guardian_monitoring_sessions ENABLE ROW LEVEL SECURITY;
CREATE POLICY own_contract ON monitoring.guardian_monitoring_sessions FOR SELECT TO exam_renter
    USING (contract_id IN (SELECT id FROM rental.rental_contracts));
GRANT SELECT ON monitoring.guardian_monitoring_sessions TO exam_renter;
-- Начатые часы и сутки округляем вверх. Штрафы учитываются отдельно.
CREATE FUNCTION rental.calculate_cost() RETURNS TRIGGER LANGUAGE plpgsql AS $$
DECLARE
    unit_name TEXT;
    price NUMERIC;
    seconds_used NUMERIC;
BEGIN
    IF NEW.status NOT IN ('completed','terminated') OR
       (TG_OP = 'UPDATE' AND OLD.status = NEW.status) THEN
        RETURN NEW;
    END IF;
    IF TG_OP = 'INSERT' THEN
        SELECT billing_type, rate INTO STRICT unit_name, price
        FROM rental.tariffs WHERE id = NEW.tariff_id;
    ELSE
        SELECT billing_type, rate INTO STRICT unit_name, price
        FROM rental.contract_tariff_terms WHERE contract_id = NEW.id;
    END IF;
    seconds_used := extract(epoch FROM NEW.actual_end_date - NEW.start_date);
    NEW.total_cost := price * CASE unit_name
        WHEN 'daily' THEN ceil(seconds_used / 86400)
        WHEN 'hourly' THEN ceil(seconds_used / 3600)
        WHEN 'per_km' THEN NEW.end_mileage - NEW.start_mileage
    END;
    RETURN NEW;
END $$;

CREATE TRIGGER price_on_return BEFORE INSERT OR UPDATE ON rental.rental_contracts
FOR EACH ROW EXECUTE FUNCTION rental.calculate_cost();
COMMIT;
