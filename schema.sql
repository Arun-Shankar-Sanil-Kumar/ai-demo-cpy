-- =============================================================================
-- schema.sql — Dealer Indent System (PostgreSQL)
-- =============================================================================
-- Summary
--   PostgreSQL DDL for the approved Dealer Indent data model. A Dealer owns
--   many Indents; each Indent contains one or more Indent Lines, and each
--   Indent Line references a Vehicle Part with a requested quantity. Indents
--   follow a one-way status lifecycle: draft -> submitted.
--
--   Tables (4): dealer, vehicle_part, indent, indent_line
--   Created in dependency order (parents first): dealer, vehicle_part,
--   indent, indent_line.
--
-- ASSUMPTION
--   - Authentication/identity for the "logged-in dealer" lives outside this
--     model; the application supplies dealer.id for ownership scoping.
--   - Quantity is an integer; zero is allowed on a draft line but blocks
--     submission (submission requires at least one line with quantity > 0).
--   - Status lifecycle contains only 'draft' and 'submitted'.
--   - Vehicle Part is a shared catalog entity (not dealer-specific).
--   - created_at / updated_at / submitted_at are standard audit fields.
--   - No delete/withdraw behavior is modeled, so no 'cancelled' status.
--
-- Idempotency
--   DROP TABLE IF EXISTS ... CASCADE is used before each CREATE so the script
--   can be re-run safely. gen_random_uuid() requires the pgcrypto extension
--   (built-in on PostgreSQL 13+).
-- =============================================================================

CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- Drop in reverse dependency order (children first).
DROP TABLE IF EXISTS indent_line CASCADE;
DROP TABLE IF EXISTS indent CASCADE;
DROP TABLE IF EXISTS vehicle_part CASCADE;
DROP TABLE IF EXISTS dealer CASCADE;

-- -----------------------------------------------------------------------------
-- Table: dealer
-- Purpose: The logged-in dealer who owns indents. Used to scope visibility and
--          edit rights (ownership scoping).
-- Business rules:
--   - dealer.email is unique (login identifier).
-- -----------------------------------------------------------------------------
CREATE TABLE dealer (
    id          uuid         PRIMARY KEY DEFAULT gen_random_uuid(),
    name        varchar(200) NOT NULL,
    email       varchar(255) NOT NULL,
    created_at  timestamptz  NOT NULL DEFAULT now(),

    -- Rule: Dealer email is unique.
    CONSTRAINT uq_dealer_email UNIQUE (email)
);

-- -----------------------------------------------------------------------------
-- Table: vehicle_part
-- Purpose: A catalog item that can be requested on an indent line. Provides the
--          part name shown in the indent table.
-- Business rules:
--   - vehicle_part.part_code is unique (catalog code).
-- -----------------------------------------------------------------------------
CREATE TABLE vehicle_part (
    id          uuid         PRIMARY KEY DEFAULT gen_random_uuid(),
    part_name   varchar(200) NOT NULL,
    part_code   varchar(50)  NOT NULL,
    created_at  timestamptz  NOT NULL DEFAULT now(),

    -- Rule: Vehicle part code is unique.
    CONSTRAINT uq_vehicle_part_code UNIQUE (part_code)
);

-- -----------------------------------------------------------------------------
-- Table: indent
-- Purpose: A dealer's request for vehicle parts. Header record that owns its
--          lines and carries the status lifecycle.
-- Business rules:
--   - Each indent belongs to exactly one dealer (NOT NULL + FK).
--   - Status limited to the defined lifecycle values (CHECK).
--   - New indents start as draft (DEFAULT 'draft').
--   - submitted_at is populated when the indent is submitted (application).
--   - Submitted indents cannot be edited (application-enforced read-only).
-- -----------------------------------------------------------------------------
CREATE TABLE indent (
    id            uuid         PRIMARY KEY DEFAULT gen_random_uuid(),
    dealer_id     uuid         NOT NULL,
    status        varchar(20)  NOT NULL DEFAULT 'draft',
    submitted_at  timestamptz  NULL,
    created_at    timestamptz  NOT NULL DEFAULT now(),
    updated_at    timestamptz  NOT NULL DEFAULT now(),

    -- Rule: Each indent belongs to exactly one dealer (ownership scoping).
    CONSTRAINT fk_indent_dealer
        FOREIGN KEY (dealer_id) REFERENCES dealer (id),

    -- Rule: Status is limited to the defined lifecycle values.
    CONSTRAINT ck_indent_status
        CHECK (status IN ('draft', 'submitted')),

    -- Rule: submitted_at is populated when the indent is submitted.
    --   draft     -> submitted_at must be NULL
    --   submitted -> submitted_at must be set
    CONSTRAINT ck_indent_submitted_at
        CHECK (
            (status = 'draft'     AND submitted_at IS NULL)
            OR
            (status = 'submitted' AND submitted_at IS NOT NULL)
        )
);

-- Index on the FK column to support ownership-scoped lookups
-- (filter by indent.dealer_id = logged-in dealer).
CREATE INDEX ix_indent_dealer_id ON indent (dealer_id);

-- -----------------------------------------------------------------------------
-- Table: indent_line
-- Purpose: A single vehicle part request within an indent, holding the
--          requested quantity.
-- Business rules:
--   - Each indent line belongs to exactly one indent (NOT NULL + FK, cascade
--     delete with parent).
--   - Each indent line references exactly one vehicle part (NOT NULL + FK).
--   - Quantity cannot be negative (CHECK quantity >= 0).
--   - Submission requires at least one line with quantity > 0
--     (application-enforced).
-- -----------------------------------------------------------------------------
CREATE TABLE indent_line (
    id               uuid         PRIMARY KEY DEFAULT gen_random_uuid(),
    indent_id        uuid         NOT NULL,
    vehicle_part_id  uuid         NOT NULL,
    quantity         integer      NOT NULL,
    created_at       timestamptz  NOT NULL DEFAULT now(),
    updated_at       timestamptz  NOT NULL DEFAULT now(),

    -- Rule: Each indent line belongs to exactly one indent; cascade delete.
    CONSTRAINT fk_indent_line_indent
        FOREIGN KEY (indent_id) REFERENCES indent (id) ON DELETE CASCADE,

    -- Rule: Each indent line references exactly one vehicle part.
    CONSTRAINT fk_indent_line_vehicle_part
        FOREIGN KEY (vehicle_part_id) REFERENCES vehicle_part (id),

    -- Rule: Quantity cannot be negative.
    CONSTRAINT ck_indent_line_quantity
        CHECK (quantity >= 0)
);

-- Indexes on FK columns to support joins and lookups.
CREATE INDEX ix_indent_line_indent_id       ON indent_line (indent_id);
CREATE INDEX ix_indent_line_vehicle_part_id ON indent_line (vehicle_part_id);