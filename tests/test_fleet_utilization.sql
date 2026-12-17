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
ROLLBACK;
