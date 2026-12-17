-- Проверка после соответствующего задания. Запуск через psql с ON_ERROR_STOP=1.
BEGIN;
-- Проверяем целостность после миграции и отказ при неизвестном страховщике.
DO $$
BEGIN
    IF EXISTS (SELECT FROM insurance.insurances p LEFT JOIN insurance.insurance_companies c
               ON c.id = p.company_id WHERE c.id IS NULL) THEN
        RAISE EXCEPTION 'Потерян страховщик';
    END IF;
    IF EXISTS (SELECT FROM insurance.insurance_claims WHERE external_id IS NULL) THEN
        RAISE EXCEPTION 'Нет внешнего номера';
    END IF;
    IF EXISTS (SELECT FROM insurance.insurances) THEN
        BEGIN
            UPDATE insurance.insurances SET company_id = -9999999;
            RAISE EXCEPTION 'Принят неизвестный страховщик';
        EXCEPTION WHEN foreign_key_violation THEN NULL;
        END;
    END IF;
END $$;
ROLLBACK;
