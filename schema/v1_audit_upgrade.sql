
BEGIN;

-- Add actual database recording timestamp.
ALTER TABLE inventory_transactions
ADD COLUMN recorded_at TIMESTAMPTZ NOT NULL
DEFAULT clock_timestamp();

-- Create the new audit table.
CREATE TABLE inventory_transaction_overrides (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    transaction_id UUID NOT NULL UNIQUE
        REFERENCES inventory_transactions(id)
        ON DELETE RESTRICT,

    original_unit_price NUMERIC(14,4),
    overridden_unit_price NUMERIC(14,4),
    price_override_reason TEXT,

    original_transaction_at TIMESTAMPTZ,
    overridden_transaction_at TIMESTAMPTZ,
    timestamp_override_reason TEXT,

    authorized_by UUID NOT NULL
        REFERENCES users(id)
        ON DELETE RESTRICT,

    created_at TIMESTAMPTZ NOT NULL
        DEFAULT clock_timestamp(),

    CONSTRAINT chk_price_override_pair
        CHECK (
            (
                original_unit_price IS NULL
                AND overridden_unit_price IS NULL
                AND price_override_reason IS NULL
            )
            OR
            (
                original_unit_price IS NOT NULL
                AND overridden_unit_price IS NOT NULL
                AND original_unit_price >= 0
                AND overridden_unit_price >= 0
                AND original_unit_price <> overridden_unit_price
                AND price_override_reason IS NOT NULL
                AND LENGTH(TRIM(price_override_reason)) > 0
            )
        ),

    CONSTRAINT chk_timestamp_override_pair
        CHECK (
            (
                original_transaction_at IS NULL
                AND overridden_transaction_at IS NULL
                AND timestamp_override_reason IS NULL
            )
            OR
            (
                original_transaction_at IS NOT NULL
                AND overridden_transaction_at IS NOT NULL
                AND original_transaction_at <> overridden_transaction_at
                AND timestamp_override_reason IS NOT NULL
                AND LENGTH(TRIM(timestamp_override_reason)) > 0
            )
        ),

    CONSTRAINT chk_at_least_one_override
        CHECK (
            original_unit_price IS NOT NULL
            OR original_transaction_at IS NOT NULL
        )
);

CREATE INDEX idx_transaction_overrides_authorized_by
    ON inventory_transaction_overrides(authorized_by);

-- Prevent modification or deletion of historical records.
CREATE OR REPLACE FUNCTION prevent_transaction_history_modification()
RETURNS TRIGGER AS $$
BEGIN
    RAISE EXCEPTION
        'Historical transaction records cannot be updated or deleted.';
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_immutable_inventory_transactions
BEFORE UPDATE OR DELETE
ON inventory_transactions
FOR EACH ROW
EXECUTE FUNCTION prevent_transaction_history_modification();

CREATE TRIGGER trg_immutable_transaction_overrides
BEFORE UPDATE OR DELETE
ON inventory_transaction_overrides
FOR EACH ROW
EXECUTE FUNCTION prevent_transaction_history_modification();

COMMIT;
