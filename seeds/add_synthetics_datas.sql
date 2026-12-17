-- После задания 4. Отрицательные ключи -1…-301 зарезервированы под этот набор.
-- Повторная загрузка без очистки завершится конфликтом ключей и откатом.
BEGIN;
SET LOCAL TIME ZONE 'Europe/Moscow';

INSERT INTO infrastructure.branches(id, city, address, has_autonomous_dock)
OVERRIDING SYSTEM VALUE
SELECT -i, city, 'Учебная улица, ' || i, TRUE
FROM unnest(ARRAY['Пермь','Казань','Москва','Уфа','Екатеринбург']) WITH ORDINALITY AS b(city,i);

INSERT INTO infrastructure.employees(id, branch_id, full_name, role, hire_date)
OVERRIDING SYSTEM VALUE
SELECT -i, -1 - (i-1)%5, 'Сотрудник ' || i,
       CASE WHEN i <= 10 THEN 'manager' WHEN i <= 20 THEN 'mechanic' ELSE 'remote_operator' END,
       DATE '2022-01-01' + i
FROM generate_series(1,25) i;

INSERT INTO clients.clients(id, full_name, birth_date, email, db_role)
OVERRIDING SYSTEM VALUE
SELECT -i, 'Клиент ' || i,
       CASE WHEN i > 90 THEN DATE '2013-01-01' ELSE DATE '1985-01-01' END + i,
       'demo' || i || '@example.invalid',
       CASE WHEN i = 1 THEN 'exam_client_demo' END
FROM generate_series(1,100) i;

INSERT INTO clients.driver_licenses(id, client_id, license_number, issue_date, expiry_date)
OVERRIDING SYSTEM VALUE
SELECT -i, -i, 'DEMO-' || i, DATE '2022-01-01', DATE '2032-01-01'
FROM generate_series(1,90) i;
INSERT INTO clients.driver_license_categories(id, license_id, category_id)
OVERRIDING SYSTEM VALUE
SELECT id, id, (SELECT id FROM clients.license_categories WHERE code = 'B')
FROM clients.driver_licenses WHERE id BETWEEN -90 AND -1;

INSERT INTO clients.guardians_consent
    (id, guardian_client_id, minor_client_id, approved_at, valid_from, valid_until,
     max_trip_amount, accepted_terms_version)
OVERRIDING SYSTEM VALUE VALUES
    (-1,-1,-100,'2024-12-01','2025-01-01','2030-01-01',5000,'v1');

INSERT INTO maintenance.fuel_types(id, name, unit) OVERRIDING SYSTEM VALUE VALUES
    (-1,'АИ-95','л'), (-2,'Электричество','кВт·ч'), (-3,'Дизель','л');
INSERT INTO fleet.vehicle_categories(id, name, is_passenger, license_category_id)
OVERRIDING SYSTEM VALUE
SELECT -1, 'Легковой', TRUE, id FROM clients.license_categories WHERE code = 'B'
UNION ALL
SELECT -2, 'Тягач', FALSE, id FROM clients.license_categories WHERE code = 'CE';

INSERT INTO fleet.vehicle_models
    (id, brand, model, category_id, fuel_type_id, autonomy_level, cargo_capacity_kg)
OVERRIDING SYSTEM VALUE VALUES
    (-1,'Демо','Город',-1,-1,0,NULL),
    (-2,'Демо','Спутник',-1,-2,5,NULL),
    (-3,'Демо','Магистраль',-2,-3,4,18000),
    (-4,'Демо','Маршрут',-1,-2,4,NULL);

INSERT INTO fleet.vehicles(id, model_id, plate_number, vin, branch_id, commissioned_at)
OVERRIDING SYSTEM VALUE
SELECT -i, -1-(i-1)%4, 'DEMO-' || i, 'TST' || lpad(i::TEXT,14,'0'), -1-(i-1)%5, '2025-01-01'
FROM generate_series(1,50) i;

INSERT INTO rental.tariffs
    (id, name, category_id, billing_type, rate, mileage_limit_per_day,
     overmileage_rate, child_trip, terms_version, coverage)
OVERRIDING SYSTEM VALUE VALUES
    (-1,'Сутки',-1,'daily',3000,200,15,FALSE,'v1',NULL),
    (-2,'Детский',-1,'per_km',30,NULL,NULL,TRUE,'v1','Страхование пассажира'),
    (-3,'Груз',-2,'per_km',80,NULL,NULL,FALSE,'v1',NULL),
    (-4,'Городской',-1,'hourly',500,NULL,NULL,FALSE,'v1',NULL);

-- По 25 договоров в месяц. Поездка № 25 пересекает границу января и февраля.
WITH trips AS (
    SELECT i, 1+((i-1)%50)%4 AS kind, 1+(i-1)%50 AS car,
           CASE WHEN i = 25 THEN TIMESTAMPTZ '2025-01-31 12:00'
                ELSE TIMESTAMPTZ '2025-01-03 10:00' + ((i-1)/25)*INTERVAL '1 month'
                     + ((i-1)%25)*INTERVAL '1 day' END AS departure
    FROM generate_series(1,300) i
), route AS (
    SELECT *, CASE WHEN kind = 2 THEN -1 ELSE -1-(i-1)%90 END AS payer,
           CASE WHEN i = 1 THEN 750 WHEN kind = 2 THEN 15 ELSE 120 END AS km
    FROM trips
), mileage AS (
    SELECT *, (sum(km) OVER (PARTITION BY car ORDER BY i) - km)::INTEGER AS initial_km
    FROM route
)
INSERT INTO rental.rental_contracts
    (id, client_id, initiator_id, passenger_id, consent_id, accepted_terms_version,
     vehicle_id, tariff_id, employee_id, pickup_branch_id, return_branch_id,
     start_date, planned_end_date, start_mileage, trip_mode, total_cost, status)
OVERRIDING SYSTEM VALUE
SELECT -i, payer, CASE WHEN (i-1)%50%8 = 1 THEN -100 ELSE payer END,
       CASE WHEN kind = 2 THEN -100 END, CASE WHEN (i-1)%50%8 = 1 THEN -1 END,
       'v1', -car, -kind, -1-(car-1)%5, -1-(car-1)%5, -1-car%5,
       departure, departure + CASE WHEN i = 1 THEN INTERVAL '3 days'
           WHEN kind = 1 THEN INTERVAL '1 day' ELSE INTERVAL '2 hours' END,
       initial_km, CASE kind WHEN 1 THEN 'manual' WHEN 3 THEN 'autonomous_cargo'
           ELSE 'autonomous_passenger' END,
       CASE WHEN i = 1 THEN 9000 WHEN kind = 1 THEN 3000 WHEN kind = 2 THEN 450
           WHEN kind = 3 THEN 9600 ELSE 1000 END, 'reserved'
FROM mileage ORDER BY i;

-- Реальные переходы статусов в порядке выдачи. Возврат запускает расчёт штрафа.
DO $$
DECLARE
    i INTEGER;
BEGIN
    FOR i IN 1..300 LOOP
        UPDATE rental.rental_contracts SET status = 'active' WHERE id = -i;
        UPDATE rental.rental_contracts
        SET status = 'completed', actual_end_date = planned_end_date,
            end_mileage = start_mileage + CASE WHEN i = 1 THEN 750 WHEN (i-1)%50%4 = 1 THEN 15 ELSE 120 END
        WHERE id = -i;
    END LOOP;
END $$;

INSERT INTO rental.rental_contracts
    (id, client_id, initiator_id, passenger_id, consent_id, vehicle_id, tariff_id,
     employee_id, pickup_branch_id, return_branch_id, start_date, planned_end_date,
     start_mileage, trip_mode, total_cost, status)
OVERRIDING SYSTEM VALUE
SELECT -301,-1,-100,-100,-1,-2,-2,-2,-2,-2,'2027-01-01 10:00','2027-01-01 11:00',
       current_mileage + 5,'autonomous_passenger',450,'reserved'
FROM fleet.vehicles WHERE id = -2;

INSERT INTO finance.payments(id, contract_id, amount, payment_date, payment_type, status)
OVERRIDING SYSTEM VALUE
SELECT id, id, total_cost, actual_end_date, 'rent', 'paid'
FROM rental.rental_contracts WHERE id BETWEEN -300 AND -1;
INSERT INTO finance.deposits(id, contract_id, amount, held_at, refunded_at, status)
OVERRIDING SYSTEM VALUE
SELECT id, id, 10000, start_date, actual_end_date, 'refunded'
FROM rental.rental_contracts WHERE id BETWEEN -300 AND -1 AND trip_mode = 'manual';
INSERT INTO finance.payments(id, contract_id, fine_id, amount, payment_date, payment_type, status)
OVERRIDING SYSTEM VALUE
SELECT -301, contract_id, id, amount, issued_at, 'overmileage', 'paid'
FROM finance.fines WHERE contract_id = -1 AND reason = 'overmileage';

INSERT INTO monitoring.remote_monitoring_sessions
    (id, contract_id, operator_id, started_at, ended_at, route_destination)
OVERRIDING SYSTEM VALUE
SELECT id, id, -21, start_date, actual_end_date, 'Учебный маршрут'
FROM rental.rental_contracts WHERE id BETWEEN -300 AND -1 AND trip_mode <> 'manual';
INSERT INTO monitoring.guardian_monitoring_sessions
    (id, contract_id, guardian_client_id, started_at, ended_at)
OVERRIDING SYSTEM VALUE
SELECT id, id, client_id, start_date, actual_end_date
FROM rental.rental_contracts WHERE id BETWEEN -300 AND -1 AND passenger_id = -100;

INSERT INTO monitoring.vehicle_incidents
    (id, contract_id, incident_type, detected_at, severity, operator_id, reviewed_at, status, description)
OVERRIDING SYSTEM VALUE VALUES
    (-1,-4,'steering','2025-01-06 10:15','high',-21,'2025-01-06 10:20','confirmed','Вмешательство в управление');
INSERT INTO monitoring.cabin_access_logs(id, incident_id, operator_id, reason, started_at, ended_at)
OVERRIDING SYSTEM VALUE VALUES
    (-1,-1,-21,'Проверка сигнала','2025-01-06 10:16','2025-01-06 10:19');
INSERT INTO finance.fines(id, contract_id, incident_id, reason, amount, issued_at)
OVERRIDING SYSTEM VALUE VALUES (-1,-4,-1,'steering',500,'2025-01-06 10:21');

INSERT INTO maintenance.maintenance_records
    (id, vehicle_id, employee_id, started_at, completed_at, maintenance_type, description, cost)
OVERRIDING SYSTEM VALUE VALUES
    (-1,-2,-11,'2025-01-10','2025-01-11','Калибровка','Проверка лидаров',3000);
INSERT INTO maintenance.fuel_cards
    (id, card_number, provider, branch_id, issued_at, expires_at, monthly_limit, status)
OVERRIDING SYSTEM VALUE VALUES (-1,'DEMO-1','Энергия',-2,'2025-01-01','2028-01-01',50000,'active');
INSERT INTO maintenance.fuel_stations(id, name, address)
OVERRIDING SYSTEM VALUE VALUES (-1,'Энергия','Учебная улица, 2');
INSERT INTO fleet.vehicle_relocations
    (id, vehicle_id, origin, destination, purpose, started_at, ended_at, start_mileage, end_mileage)
OVERRIDING SYSTEM VALUE VALUES
    (-1,-2,'Хаб','Энергия','Зарядка','2025-12-29 12:00','2025-12-29 12:10',90,95);
INSERT INTO maintenance.refueling_records
    (id, vehicle_id, fuel_card_id, station_id, refueled_at, quantity, unit_price, mileage, refueling_mode)
OVERRIDING SYSTEM VALUE VALUES (-1,-2,-1,-1,'2025-12-29 12:15',45,12,95,'automatic');
UPDATE fleet.vehicles SET current_mileage = 95 WHERE id = -2;


INSERT INTO insurance.insurance_companies(id, name, external_id)
OVERRIDING SYSTEM VALUE VALUES (-1,'Учебная страховая','DEMO-INS');
INSERT INTO insurance.insurances
    (id, vehicle_id, company_id, policy_number, insurance_type, valid_from, valid_to)
OVERRIDING SYSTEM VALUE
SELECT id, id, -1, 'DEMO-POL-' || abs(id), 'КАСКО','2025-01-01','2025-12-31'
FROM fleet.vehicles WHERE id BETWEEN -50 AND -1;
INSERT INTO insurance.accidents
    (id, contract_id, accident_date, description, autopilot_engaged, damage_cost)
OVERRIDING SYSTEM VALUE VALUES (-1,-3,'2025-01-05 11:00','Повреждение бампера',TRUE,12000);
INSERT INTO insurance.insurance_claims
    (id, insurance_id, accident_id, external_id, submitted_at, status)
OVERRIDING SYSTEM VALUE VALUES (-1,-3,-1,'DEMO-CLAIM','2025-01-06','submitted');
UPDATE insurance.insurance_claims SET status = 'review' WHERE id = -1;
INSERT INTO insurance.insurance_exchange_logs(id, claim_id, direction, message_id, result)
OVERRIDING SYSTEM VALUE VALUES (-1,-1,'outgoing','DEMO-MSG','Принято');

COMMIT;
