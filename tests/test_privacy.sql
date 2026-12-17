-- Проверка после соответствующего задания. Запуск через psql с ON_ERROR_STOP=1.
BEGIN;
-- Роль без LOGIN представляет отдельного клиента при SET ROLE администратора.
SET LOCAL ROLE exam_client_demo;
DO $$
BEGIN
    IF (SELECT count(*) FROM clients.clients) <> 1
        OR NOT EXISTS (SELECT FROM rental.rental_contracts WHERE client_id = -1)
        OR EXISTS (SELECT FROM rental.rental_contracts WHERE client_id <> -1) THEN
        RAISE EXCEPTION 'Нарушена изоляция';
    END IF;
    PERFORM set_config('app.client_id','-2',true);
    IF EXISTS (SELECT FROM clients.clients WHERE id <> -1) THEN
        RAISE EXCEPTION 'Подмена личности';
    END IF;
END $$;
ROLLBACK;
