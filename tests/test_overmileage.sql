-- Проверка после соответствующего задания. Запуск через psql с ON_ERROR_STOP=1.
BEGIN;
-- Проверка на демонстрационном договоре, повторная запись не должна удвоить штраф.
DO $$
BEGIN
    IF to_regprocedure('rental.finish_trip()') IS NULL THEN
        RAISE EXCEPTION 'Нет обработки возврата';
    END IF;
    UPDATE rental.rental_contracts SET total_cost = total_cost WHERE id = -1;
    IF (SELECT count(*) FROM finance.fines WHERE contract_id = -1
        AND reason = 'overmileage' AND amount = 2250) <> 1 THEN
        RAISE EXCEPTION 'Ожидался один штраф 150 × 15';
    END IF;
END $$;

-- Изменение прайса после бронирования не меняет расчёт при возврате.
DO $$
DECLARE
    trip BIGINT;
BEGIN
    INSERT INTO rental.rental_contracts
        (client_id, initiator_id, vehicle_id, tariff_id, employee_id, pickup_branch_id,
         return_branch_id, start_date, planned_end_date, start_mileage, trip_mode, status)
    VALUES (-1,-1,-1,-1,-1,-1,-1,'2027-03-01','2027-03-02',2000,'manual','reserved')
    RETURNING id INTO trip;
    UPDATE rental.tariffs SET overmileage_rate = 100 WHERE id = -1;
    UPDATE rental.rental_contracts SET status = 'active' WHERE id = trip;
    UPDATE rental.rental_contracts SET status = 'completed', actual_end_date = planned_end_date,
        end_mileage = 2201 WHERE id = trip;
    IF (SELECT total_cost FROM rental.rental_contracts WHERE id = trip) IS DISTINCT FROM 3000 THEN
        RAISE EXCEPTION 'Не рассчитана суточная стоимость аренды';
    END IF;
    IF (SELECT amount FROM finance.fines WHERE contract_id = trip) IS DISTINCT FROM 15 THEN
        RAISE EXCEPTION 'Применена неверная цена перепробега';
    END IF;
END $$;

-- Сверяем завершённые поездки с контрольными значениями трёх тарифов.
DO $$
BEGIN
    IF (SELECT count(*) FROM rental.rental_contracts
        WHERE (id, total_cost) IN ((-1,9000),(-2,450),(-3,9600),(-4,1000))) <> 4 THEN
        RAISE EXCEPTION 'Ошибка проверки тарифов';
    END IF;
END $$;
ROLLBACK;
