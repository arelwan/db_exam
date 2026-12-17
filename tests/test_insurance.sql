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

DO $$
BEGIN
    IF (SELECT count(*) FROM insurance.claim_status_history WHERE claim_id = -1) <> 2 THEN
        RAISE EXCEPTION 'Нет истории заявления';
    END IF;
    BEGIN
        UPDATE insurance.insurance_claims SET insurance_id = -2 WHERE id = -1;
        RAISE EXCEPTION 'Для ДТП принят чужой полис';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM <> 'Полис не покрывает ДТП' THEN RAISE; END IF;
    END;
END $$;
ROLLBACK;
