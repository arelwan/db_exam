-- Проверка после соответствующего задания. Запуск через psql с ON_ERROR_STOP=1.
BEGIN;
-- Требуются демонстрационные договоры и согласие.
DO $$
BEGIN
    IF to_regprocedure('rental.check_trip()') IS NULL THEN
        RAISE EXCEPTION 'Нет проверки заказа';
    END IF;
    UPDATE clients.guardians_consent SET revoked_at = approved_at WHERE id = -1;
    UPDATE rental.rental_contracts SET status = 'active' WHERE id = -301;
    IF NOT FOUND THEN RAISE EXCEPTION 'Нет демоданных'; END IF;
    RAISE EXCEPTION 'Принято отозванное согласие';
EXCEPTION WHEN check_violation THEN
    IF SQLERRM <> 'Нет действующего согласия' THEN RAISE; END IF;
END $$;

DO $$
BEGIN
    BEGIN
        INSERT INTO rental.rental_contracts
            (client_id, initiator_id, passenger_id, vehicle_id, tariff_id, employee_id,
             pickup_branch_id, return_branch_id, start_date, planned_end_date, start_mileage,
             trip_mode, status, total_cost)
        VALUES (-1,-100,-100,-2,-2,-2,-2,-2,'2027-02-01','2027-02-02',95,
                'autonomous_passenger','reserved',450);
        RAISE EXCEPTION 'Заказ без согласия';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM <> 'Нет действующего согласия' THEN RAISE; END IF;
    END;
    BEGIN
        INSERT INTO rental.rental_contracts
            (client_id, initiator_id, passenger_id, vehicle_id, tariff_id, employee_id,
             pickup_branch_id, return_branch_id, start_date, planned_end_date, start_mileage,
             trip_mode, status, accepted_terms_version)
        VALUES (-1,-1,-100,-1,-1,-1,-1,-1,'2027-02-01','2027-02-02',2000,
                'manual','reserved','v1');
        RAISE EXCEPTION 'Разрешена детская поездка на обычной машине';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM <> 'Нарушены условия детского тарифа' THEN RAISE; END IF;
    END;
    BEGIN
        UPDATE monitoring.guardian_monitoring_sessions SET guardian_client_id = -2 WHERE id = -2;
        RAISE EXCEPTION 'Открыт доступ постороннему';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
END $$;
ROLLBACK;
