-- ============================================================================
-- TeslaMate Tire Management - Example Data (v2 - physical tire sets)
-- ============================================================================
-- Sample data for testing the physical-sets schema.
-- Adapt the names, dates and IDs to your own tires.
--
-- ⚠️ Use this on a fresh/test database (or reset your tire data first).
-- The example assumes tire_model IDs 1-3 and physical_set IDs 1-3.
--
-- The example uses 3 physical sets:
--   #1 Michelin PilotSport 3  (summer)
--   #2 Goodyear UltraGrip    (winter)
--   #3 Hankook Ventus iOn S  (summer)
-- and their successive mounting periods.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. Tire models (catalogue, reusable across physical sets)
-- ----------------------------------------------------------------------------
INSERT INTO tire_models (brand, model, tire_size, type) VALUES
('Michelin', 'PilotSport 3',          '245/45 R19', 'Summer'),
('Goodyear', 'UltraGrip Performance +','245/45 R19', 'Winter'),
('Hankook',  'Ventus iOn S IK01',     '245/45 R19', 'Summer');

-- ----------------------------------------------------------------------------
-- 2. Physical sets (the tires you actually own)
-- ----------------------------------------------------------------------------
INSERT INTO physical_tire_sets (car_id, name, tire_model_id, purchase_date, notes) VALUES
(1, 'Michelin PilotSport 3 Summer #1', 1, '2022-05-12', 'First summer set'),
(1, 'Goodyear UltraGrip Performance + Winter #1', 2, '2022-12-13', 'Winter set'),
(1, 'Hankook Ventus iOn S IK01 Summer #1', 3, '2024-06-05', 'EV-optimised summer set');

-- ----------------------------------------------------------------------------
-- 3. Usage periods (when each set was mounted)
--    date_end = NULL marks the currently mounted period.
-- ----------------------------------------------------------------------------
INSERT INTO tire_periods (physical_set_id, car_id, name, date_start, date_end, notes) VALUES
-- Michelin
(1, 1, 'Été 2022',        '2022-05-12', '2022-12-13', NULL),
(1, 1, 'Été 2023',        '2023-06-07', '2023-11-17', NULL),
-- Goodyear
(2, 1, 'Hiver 2022-2023', '2022-12-13', '2023-06-07', NULL),
(2, 1, 'Hiver 2023-2024', '2023-11-17', '2024-06-05', NULL),
(2, 1, 'Hiver 2024-2025', '2024-11-08', '2025-04-12', NULL),
(2, 1, 'Hiver 2025-2026', '2025-11-17', '2026-05-06', NULL),
-- Hankook
(3, 1, 'Été 2024',        '2024-06-05', '2024-11-08', NULL),
(3, 1, 'Été 2025',        '2025-04-12', '2025-11-17', NULL),
(3, 1, 'Été 2026',        '2026-05-06', '2026-11-17', NULL),
-- Goodyear, currently mounted
(2, 1, 'Hiver 2026-2027', '2026-11-17', NULL, 'Currently mounted');

-- ----------------------------------------------------------------------------
-- 4. Recalculate statistics from TeslaMate drives
-- ----------------------------------------------------------------------------
-- Trips < 5 km are ignored for consumption/efficiency; date_end is exclusive.
SELECT update_tire_statistics();

-- ----------------------------------------------------------------------------
-- 5. Verification
-- ----------------------------------------------------------------------------
-- Physical sets with lifetime statistics
SELECT
    id,
    name,
    tire_model,
    total_kilometers,
    total_periods,
    avg_consumption_wh_km,
    avg_efficiency_percent,
    is_currently_active
FROM physical_sets_with_stats
ORDER BY id;

-- Detailed usage periods
SELECT
    physical_set_name,
    period_name,
    date_start,
    date_end,
    kilometers,
    consumption_wh_km,
    efficiency_percent
FROM tire_periods_with_stats
ORDER BY date_start;

-- ----------------------------------------------------------------------------
-- 6. Reset (optional, for repeated tests)
-- ----------------------------------------------------------------------------
-- DELETE FROM physical_tire_sets;  -- cascades periods + statistics
-- DELETE FROM tire_models;
