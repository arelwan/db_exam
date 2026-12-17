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
ROLLBACK;
