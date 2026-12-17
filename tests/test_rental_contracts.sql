-- Проверка после соответствующего задания. Запуск через psql с ON_ERROR_STOP=1.
BEGIN;
-- Структура задания 2 и запрет двойного бронирования.
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_constraint
                   WHERE conrelid = 'rental.rental_contracts'::regclass
                     AND contype = 'x') THEN
        RAISE EXCEPTION 'Нет защиты от пересечения аренд';
    END IF;
    PERFORM 1 FROM maintenance.refueling_records LIMIT 0;
    PERFORM 1 FROM monitoring.cabin_access_logs LIMIT 0;
END $$;

-- Интеграционные сценарии после загрузки seeds.
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM rental.rental_contracts WHERE id = -301) THEN
        RAISE EXCEPTION 'Загрузите учебные данные';
    END IF;
    BEGIN
        INSERT INTO rental.rental_contracts
            (client_id, initiator_id, vehicle_id, tariff_id, employee_id, pickup_branch_id,
             return_branch_id, start_date, planned_end_date, start_mileage, trip_mode, status)
        SELECT client_id, initiator_id, vehicle_id, tariff_id, employee_id, pickup_branch_id,
               return_branch_id, start_date, planned_end_date, start_mileage, trip_mode, 'reserved'
        FROM rental.rental_contracts WHERE id = -1;
        RAISE EXCEPTION 'Двойная бронь';
    EXCEPTION WHEN exclusion_violation THEN NULL;
    END;
    BEGIN
        UPDATE clients.driver_licenses SET expiry_date = '2024-01-01' WHERE id = -1;
        INSERT INTO rental.rental_contracts
            (client_id, initiator_id, vehicle_id, tariff_id, employee_id, pickup_branch_id,
             return_branch_id, start_date, planned_end_date, start_mileage, trip_mode, status)
        VALUES (-1,-1,-1,-1,-1,-1,-1,'2027-03-01','2027-03-02',2000,'manual','reserved');
        RAISE EXCEPTION 'Приняты просроченные права';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM <> 'Нет действующих прав нужной категории' THEN RAISE; END IF;
    END;
    BEGIN
        INSERT INTO maintenance.maintenance_records
            (vehicle_id, employee_id, started_at, completed_at, maintenance_type, description, cost)
        SELECT vehicle_id, -11, start_date, planned_end_date, 'ТО', 'Тест', 100
        FROM rental.rental_contracts WHERE id = -301;
        RAISE EXCEPTION 'Принято пересечение ТО с бронью';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM <> 'ТО пересекает аренду' THEN RAISE; END IF;
    END;
    BEGIN
        INSERT INTO finance.payments(contract_id, amount, payment_type, status)
        VALUES (-1,-10,'rent','paid');
        RAISE EXCEPTION 'Принят отрицательный платёж';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
END $$;
ROLLBACK;
