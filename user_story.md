# Dealer Indent User Stories

## 1. Dealer Indent Log View

As a dealer, I want to see a table of my vehicle part indents, so that I can track what I have requested.

**Acceptance Criteria**
- Table lists all indents for the logged-in dealer.
- Each row shows the vehicle part name, quantity, and status.
- Table shows only the dealer's own indents.

## 2. Dealer Indent Edit

As a dealer, I want to edit and save the values of an indent, so that I can correct or update my request before it is submitted.

**Acceptance Criteria**
- Editable fields can be changed and saved.
- Saved changes appear in the indent table.
- Submitted indents cannot be edited.

## 3. Indent Submit

As a dealer, I want to submit my indent, so that it is sent for processing.

**Acceptance Criteria**
- Submit sends the indent for processing and sets its status to submitted.
- Submission requires at least one vehicle part line with a quantity greater than zero.
- After submission, the indent becomes read-only.
