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
ROLLBACK;
