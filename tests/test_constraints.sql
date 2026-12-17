-- Проверка после соответствующего задания. Запуск через psql с ON_ERROR_STOP=1.
BEGIN;
-- Ядро задания 1. Проверка уникальности и ссылочной целостности.
DO $$
DECLARE
    person BIGINT;
BEGIN
    INSERT INTO clients.clients(full_name, birth_date, passport_series, passport_number)
    VALUES ('Тест', DATE '1990-01-01', '0000', '000001') RETURNING id INTO person;

    BEGIN
        INSERT INTO clients.clients(full_name, birth_date, passport_series, passport_number)
        VALUES ('Копия', DATE '1991-01-01', '0000', '000001');
        RAISE EXCEPTION 'Повтор паспорта';
    EXCEPTION WHEN unique_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO finance.fines(contract_id, reason, amount)
        VALUES (-99999999, 'Тест', 100);
        RAISE EXCEPTION 'Нет внешнего ключа';
    EXCEPTION WHEN foreign_key_violation THEN NULL;
    END;

    BEGIN
        UPDATE clients.clients SET full_name = NULL WHERE id = person;
        RAISE EXCEPTION 'Допущено пустое имя';
    EXCEPTION WHEN not_null_violation THEN NULL;
    END;
END $$;
ROLLBACK;
