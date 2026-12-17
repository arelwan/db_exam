-- Проверка после соответствующего задания. Запуск через psql с ON_ERROR_STOP=1.
BEGIN;
-- Январь: 50 машин × 744 часа минус 24 часа ТО.
DO $$
DECLARE
    hours NUMERIC;
BEGIN
    SELECT sum(available_hours) INTO hours
    FROM reporting.monthly_fleet_utilization
    WHERE month_start = DATE '2025-01-01' AND branch_id BETWEEN -5 AND -1;
    IF hours IS DISTINCT FROM 37176 THEN
        RAISE EXCEPTION 'Неверное доступное время: %', hours;
    END IF;
END $$;

-- Договор № 25 делится поровну между двумя месяцами.
DO $$
BEGIN
    IF (SELECT sum(rented_hours) FROM reporting.monthly_fleet_utilization
        WHERE branch_id BETWEEN -5 AND -1 AND month_start = '2025-01-01') IS DISTINCT FROM 240
       OR (SELECT sum(rented_hours) FROM reporting.monthly_fleet_utilization
        WHERE branch_id BETWEEN -5 AND -1 AND month_start = '2025-02-01') IS DISTINCT FROM 194 THEN
        RAISE EXCEPTION 'Ошибка разделения интервалов по месяцам';
    END IF;
END $$;
ROLLBACK;
