-- Только для набора add_synthetics_datas.sql. Сначала удаляем зависимые записи.
-- Прямые вставки используют зарезервированные отрицательные ключи.
-- Для созданных триггерами записей проверяем количество и владельца.
BEGIN;
DO $$
BEGIN
    IF (SELECT count(*) FROM clients.clients
        WHERE id BETWEEN -100 AND -1 AND email = 'demo' || abs(id) || '@example.invalid') <> 100
       OR (SELECT count(*) FROM fleet.vehicles
           WHERE id BETWEEN -50 AND -1 AND plate_number = 'DEMO-' || abs(id)) <> 50
       OR (SELECT count(*) FROM rental.rental_contracts WHERE id BETWEEN -301 AND -1) <> 301
       OR NOT EXISTS (SELECT FROM insurance.insurance_claims WHERE id = -1 AND external_id = 'DEMO-CLAIM')
       OR (SELECT count(*) FROM insurance.claim_status_history WHERE claim_id = -1) <> 2
       OR (SELECT count(*) FROM fleet.vehicle_status_history WHERE vehicle_id BETWEEN -50 AND -1) <> 650
    THEN
        RAISE EXCEPTION 'Набор отсутствует или изменён. Удаление отменено';
    END IF;
END $$;

DELETE FROM insurance.insurance_exchange_logs WHERE id = -1 AND message_id = 'DEMO-MSG';
DELETE FROM insurance.claim_status_history WHERE claim_id = -1;
DELETE FROM insurance.insurance_claims WHERE id = -1;
DELETE FROM insurance.accidents WHERE id = -1 AND contract_id = -3;
DELETE FROM insurance.insurances WHERE id BETWEEN -50 AND -1 AND policy_number = 'DEMO-POL-' || abs(id);
DELETE FROM insurance.insurance_companies WHERE id = -1 AND external_id = 'DEMO-INS';

DELETE FROM maintenance.refueling_records WHERE id = -1 AND vehicle_id = -2;
DELETE FROM fleet.vehicle_relocations WHERE id = -1 AND vehicle_id = -2;
DELETE FROM maintenance.fuel_stations WHERE id = -1 AND name = 'Энергия';
DELETE FROM maintenance.fuel_cards WHERE id = -1 AND card_number = 'DEMO-1';
DELETE FROM maintenance.maintenance_records WHERE id = -1 AND vehicle_id = -2;

DELETE FROM finance.payments WHERE id BETWEEN -301 AND -1 AND (id = contract_id OR id = -301);
DELETE FROM finance.deposits WHERE id BETWEEN -300 AND -1 AND id = contract_id AND (-id-1)%50%4 = 0;
DELETE FROM finance.fines WHERE contract_id = -1 AND reason = 'overmileage';
DELETE FROM finance.fines WHERE id = -1 AND incident_id = -1;
DELETE FROM monitoring.cabin_access_logs WHERE id = -1 AND incident_id = -1;
DELETE FROM monitoring.vehicle_incidents WHERE id = -1 AND contract_id = -4;
DELETE FROM monitoring.guardian_monitoring_sessions
WHERE id BETWEEN -300 AND -1 AND id = contract_id AND (-id-1)%50%4 = 1;
DELETE FROM monitoring.remote_monitoring_sessions
WHERE id BETWEEN -300 AND -1 AND id = contract_id AND (-id-1)%50%4 <> 0;
DELETE FROM rental.contract_tariff_terms WHERE contract_id BETWEEN -301 AND -1;
DELETE FROM rental.rental_contracts WHERE id BETWEEN -301 AND -1;
DELETE FROM rental.tariffs WHERE id BETWEEN -4 AND -1;

DELETE FROM fleet.vehicle_status_history WHERE vehicle_id BETWEEN -50 AND -1;
DELETE FROM fleet.vehicles WHERE id BETWEEN -50 AND -1;
DELETE FROM fleet.vehicle_models WHERE id BETWEEN -4 AND -1 AND brand = 'Демо';
DELETE FROM fleet.vehicle_categories WHERE id IN (-1,-2);
DELETE FROM maintenance.fuel_types WHERE id IN (-1,-2,-3);
DELETE FROM clients.guardians_consent WHERE id = -1 AND minor_client_id = -100;
DELETE FROM clients.driver_license_categories WHERE id BETWEEN -90 AND -1 AND license_id = id;
DELETE FROM clients.driver_licenses WHERE id BETWEEN -90 AND -1 AND client_id = id;
DELETE FROM clients.clients WHERE id BETWEEN -100 AND -1;
DELETE FROM infrastructure.employees WHERE id BETWEEN -25 AND -1 AND full_name = 'Сотрудник ' || abs(id);
DELETE FROM infrastructure.branches WHERE id BETWEEN -5 AND -1 AND address = 'Учебная улица, ' || abs(id);
COMMIT;
