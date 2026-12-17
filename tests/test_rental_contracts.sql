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
ROLLBACK;
