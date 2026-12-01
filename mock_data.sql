-- Mock data for schema.sql
-- =============================================================================
-- Dealer Indent System — realistic test data
-- =============================================================================
-- Coverage of user-story scenarios:
--   * Multiple dealers (2) to prove ownership scoping.
--   * Indents in both statuses: draft (editable) and submitted (read-only).
--   * At least one indent with multiple lines.
--   * A draft line with quantity = 0 (allowed on draft, blocks submission).
--   * submitted_at consistency: NULL for drafts, set for submitted indents.
--
-- Idempotency: TRUNCATE ... RESTART IDENTITY CASCADE clears all tables and
-- resets identity state so the script can be re-run safely.
--
-- Fixed UUIDs are used so FK references are stable across runs.
-- All names/emails/addresses are fictional (@example.com).
-- =============================================================================

TRUNCATE TABLE indent_line, indent, vehicle_part, dealer RESTART IDENTITY CASCADE;

-- -----------------------------------------------------------------------------
-- dealer (parents first)
-- -----------------------------------------------------------------------------
INSERT INTO dealer (id, name, email) VALUES
    ('11111111-1111-1111-1111-111111111111', 'Northwind Auto Parts',   'orders@northwind-auto.example.com'),
    ('22222222-2222-2222-2222-222222222222', 'Summit Motors Supply',   'purchasing@summit-motors.example.com'),
    ('33333333-3333-3333-3333-333333333333', 'Harborview Fleet Depot', 'indents@harborview-fleet.example.com');

-- -----------------------------------------------------------------------------
-- vehicle_part (shared catalog)
-- -----------------------------------------------------------------------------
INSERT INTO vehicle_part (id, part_name, part_code) VALUES
    ('aaaaaaaa-0000-0000-0000-000000000001', 'Brake Pad Set (Front)',   'BP-FRONT-001'),
    ('aaaaaaaa-0000-0000-0000-000000000002', 'Oil Filter',              'OF-STD-002'),
    ('aaaaaaaa-0000-0000-0000-000000000003', 'Air Filter',              'AF-STD-003'),
    ('aaaaaaaa-0000-0000-0000-000000000004', 'Spark Plug (Iridium)',    'SP-IR-004'),
    ('aaaaaaaa-0000-0000-0000-000000000005', 'Wiper Blade (24 inch)',   'WB-24-005'),
    ('aaaaaaaa-0000-0000-0000-000000000006', 'Headlight Bulb (H4)',     'HB-H4-006');

-- -----------------------------------------------------------------------------
-- indent
--   - draft     -> submitted_at IS NULL
--   - submitted -> submitted_at IS NOT NULL
-- -----------------------------------------------------------------------------
INSERT INTO indent (id, dealer_id, status, submitted_at) VALUES
    -- Dealer 1: a draft (editable) indent with multiple lines.
    ('dddddddd-0000-0000-0000-000000000001',
     '11111111-1111-1111-1111-111111111111',
     'draft', NULL),

    -- Dealer 1: a submitted (read-only) indent with multiple lines.
    ('dddddddd-0000-0000-0000-000000000002',
     '11111111-1111-1111-1111-111111111111',
     'submitted', '2026-10-15 09:30:00+00'),

    -- Dealer 2: a draft indent (proves ownership scoping vs Dealer 1).
    ('dddddddd-0000-0000-0000-000000000003',
     '22222222-2222-2222-2222-222222222222',
     'draft', NULL),

    -- Dealer 2: a submitted indent.
    ('dddddddd-0000-0000-0000-000000000004',
     '22222222-2222-2222-2222-222222222222',
     'submitted', '2026-10-20 14:05:00+00'),

    -- Dealer 3: a draft indent containing a zero-quantity line (edge case).
    ('dddddddd-0000-0000-0000-000000000005',
     '33333333-3333-3333-3333-333333333333',
     'draft', NULL);

-- -----------------------------------------------------------------------------
-- indent_line
--   - quantity >= 0 (CHECK)
--   - submitted indents must have at least one line with quantity > 0
-- -----------------------------------------------------------------------------
INSERT INTO indent_line (id, indent_id, vehicle_part_id, quantity) VALUES
    -- Indent 1 (Dealer 1, draft) — multiple lines.
    ('eeeeeeee-0000-0000-0000-000000000001',
     'dddddddd-0000-0000-0000-000000000001',
     'aaaaaaaa-0000-0000-0000-000000000001', 4),
    ('eeeeeeee-0000-0000-0000-000000000002',
     'dddddddd-0000-0000-0000-000000000001',
     'aaaaaaaa-0000-0000-0000-000000000002', 10),
    ('eeeeeeee-0000-0000-0000-000000000003',
     'dddddddd-0000-0000-0000-000000000001',
     'aaaaaaaa-0000-0000-0000-000000000005', 2),

    -- Indent 2 (Dealer 1, submitted) — multiple lines, all quantity > 0.
    ('eeeeeeee-0000-0000-0000-000000000004',
     'dddddddd-0000-0000-0000-000000000002',
     'aaaaaaaa-0000-0000-0000-000000000003', 6),
    ('eeeeeeee-0000-0000-0000-000000000005',
     'dddddddd-0000-0000-0000-000000000002',
     'aaaaaaaa-0000-0000-0000-000000000004', 12),

    -- Indent 3 (Dealer 2, draft) — single line.
    ('eeeeeeee-0000-0000-0000-000000000006',
     'dddddddd-0000-0000-0000-000000000003',
     'aaaaaaaa-0000-0000-0000-000000000006', 8),

    -- Indent 4 (Dealer 2, submitted) — single line, quantity > 0.
    ('eeeeeeee-0000-0000-0000-000000000007',
     'dddddddd-0000-0000-0000-000000000004',
     'aaaaaaaa-0000-0000-0000-000000000001', 3),

    -- Indent 5 (Dealer 3, draft) — edge case: zero-quantity line allowed on
    -- draft, but would block submission until quantity > 0.
    ('eeeeeeee-0000-0000-0000-000000000008',
     'dddddddd-0000-0000-0000-000000000005',
     'aaaaaaaa-0000-0000-0000-000000000002', 0),
    ('eeeeeeee-0000-0000-0000-000000000009',
     'dddddddd-0000-0000-0000-000000000005',
     'aaaaaaaa-0000-0000-0000-000000000005', 5);