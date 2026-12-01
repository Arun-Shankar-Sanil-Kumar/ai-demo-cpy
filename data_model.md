# Data Model

## Summary

The domain is a **Dealer Indent** system for vehicle parts. A **Dealer** creates an **Indent** (a request for vehicle parts) that is composed of one or more **Indent Lines**, each referencing a **Vehicle Part** and a requested quantity. An indent moves through a status lifecycle: it starts as a draft that the owning dealer can edit, and once submitted it becomes read-only and is sent for processing. Dealers may only view and edit their own indents, and an indent can only be submitted when it contains at least one line with a quantity greater than zero.

## Entities

### Dealer
- **Purpose:** Represents the logged-in dealer who owns indents. Used to scope visibility and edit rights.
- **Primary key:** id (uuid)
- **Attributes:**

  | Attribute | Type | Nullable | Notes |
  |-----------|------|----------|-------|
  | id | uuid | No | Primary key |
  | name | varchar(200) | No | Dealer display name |
  | email | varchar(255) | No | Unique login identifier |
  | created_at | timestamptz | No | Row creation timestamp |

### Vehicle Part
- **Purpose:** A catalog item that can be requested on an indent line. Provides the part name shown in the indent table.
- **Primary key:** id (uuid)
- **Attributes:**

  | Attribute | Type | Nullable | Notes |
  |-----------|------|----------|-------|
  | id | uuid | No | Primary key |
  | part_name | varchar(200) | No | Name shown in the indent table |
  | part_code | varchar(50) | No | Unique catalog code |
  | created_at | timestamptz | No | Row creation timestamp |

### Indent
- **Purpose:** A dealer's request for vehicle parts. Header record that owns its lines and carries the status lifecycle.
- **Primary key:** id (uuid)
- **Attributes:**

  | Attribute | Type | Nullable | Notes |
  |-----------|------|----------|-------|
  | id | uuid | No | Primary key |
  | dealer_id | uuid | No | FK to Dealer; enforces ownership scoping |
  | status | varchar(20) | No | Enum: draft, submitted; default `draft` |
  | submitted_at | timestamptz | Yes | Set when status becomes `submitted`; null while draft |
  | created_at | timestamptz | No | Row creation timestamp |
  | updated_at | timestamptz | No | Last modification timestamp |

### Indent Line
- **Purpose:** A single vehicle part request within an indent, holding the requested quantity.
- **Primary key:** id (uuid)
- **Attributes:**

  | Attribute | Type | Nullable | Notes |
  |-----------|------|----------|-------|
  | id | uuid | No | Primary key |
  | indent_id | uuid | No | FK to Indent; cascade delete with parent |
  | vehicle_part_id | uuid | No | FK to Vehicle Part |
  | quantity | integer | No | Requested quantity; must be >= 0 |
  | created_at | timestamptz | No | Row creation timestamp |
  | updated_at | timestamptz | No | Last modification timestamp |

## Relationships

| From | To | Cardinality | FK |
|------|----|-------------|----|
| Dealer | Indent | 1:N | indent.dealer_id → dealer.id |
| Indent | Indent Line | 1:N | indent_line.indent_id → indent.id |
| Vehicle Part | Indent Line | 1:N | indent_line.vehicle_part_id → vehicle_part.id |

A Dealer has many Indents; each Indent belongs to exactly one Dealer.
An Indent has many Indent Lines; each Indent Line belongs to exactly one Indent.
A Vehicle Part can appear on many Indent Lines; each Indent Line references exactly one Vehicle Part.

### Entity-Relationship Diagram

```mermaid
erDiagram
    DEALER ||--o{ INDENT : "owns"
    INDENT ||--|{ INDENT_LINE : "contains"
    VEHICLE_PART ||--o{ INDENT_LINE : "referenced by"

    DEALER {
        uuid id PK
        varchar name
        varchar email
        timestamptz created_at
    }
    VEHICLE_PART {
        uuid id PK
        varchar part_name
        varchar part_code
        timestamptz created_at
    }
    INDENT {
        uuid id PK
        uuid dealer_id FK
        varchar status
        timestamptz submitted_at
        timestamptz created_at
        timestamptz updated_at
    }
    INDENT_LINE {
        uuid id PK
        uuid indent_id FK
        uuid vehicle_part_id FK
        integer quantity
        timestamptz created_at
        timestamptz updated_at
    }
```

## Status Enumeration / Lifecycle

| Status | Meaning | Editable? | Set by |
|--------|---------|-----------|--------|
| draft | Indent created but not yet submitted | Yes | Default on creation |
| submitted | Indent sent for processing | No (read-only) | Submit action |

Lifecycle: `draft` → `submitted` (one-way transition; no transition back to draft is described in the story).

## Business Rules

| Rule | Enforcement |
|------|-------------|
| A dealer sees only their own indents (ownership scoping). | application (filter by `indent.dealer_id = logged-in dealer`) |
| Each indent belongs to exactly one dealer. | NOT NULL on `indent.dealer_id` + FK to `dealer.id` |
| Each indent line belongs to exactly one indent. | NOT NULL on `indent_line.indent_id` + FK to `indent.id` |
| Each indent line references exactly one vehicle part. | NOT NULL on `indent_line.vehicle_part_id` + FK to `vehicle_part.id` |
| Status is limited to the defined lifecycle values. | CHECK (`status IN ('draft','submitted')`) |
| New indents start as draft. | DEFAULT `'draft'` on `indent.status` |
| Submitted indents cannot be edited (read-only). | application (reject edits when `status = 'submitted'`) |
| Submission requires at least one line with quantity > 0. | application (validate before setting status to submitted) |
| Quantity cannot be negative. | CHECK (`quantity >= 0`) |
| Dealer email is unique. | UNIQUE on `dealer.email` |
| Vehicle part code is unique. | UNIQUE on `vehicle_part.part_code` |
| `submitted_at` is populated when the indent is submitted. | application (set on submit) |

## Assumptions

- The story references a "logged-in dealer"; authentication/identity is assumed to exist outside this model, and the dealer's `id` is available to the application for scoping.
- An indent may contain multiple lines (the story mentions "at least one vehicle part line"), so Indent Line is modeled as a separate entity.
- Quantity is an integer; the story only requires "greater than zero" for submission, so zero is allowed on a draft line but blocks submission.
- The status lifecycle contains only `draft` and `submitted`, as these are the only states named in the story.
- Vehicle Part is a shared catalog entity (not dealer-specific), since the story treats part name as a lookup value.
- Timestamps (`created_at`, `updated_at`, `submitted_at`) are assumed standard audit fields; the story does not name them explicitly.
- No delete/withdraw behavior is described, so no additional statuses (e.g. cancelled) are modeled.