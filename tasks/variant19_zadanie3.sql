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
COMMIT;
