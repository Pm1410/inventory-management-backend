
CREATE TABLE inventory_transaction_overrides (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    transaction_id UUID NOT NULL UNIQUE
        REFERENCES inventory_transactions(id)
        ON DELETE RESTRICT,

    -- Price override information
    original_unit_price NUMERIC(14,4),

    overridden_unit_price NUMERIC(14,4),

    price_override_reason TEXT,

    -- Timestamp override information
    original_transaction_at TIMESTAMPTZ,

    overridden_transaction_at TIMESTAMPTZ,

    timestamp_override_reason TEXT,

    -- User who authorised the override
    authorized_by UUID NOT NULL
        REFERENCES users(id)
        ON DELETE RESTRICT,

    -- Actual time when the audit record was created
    created_at TIMESTAMPTZ NOT NULL
        DEFAULT clock_timestamp(),

    -- Both price values must be supplied together,
    -- with a valid reason, and must actually differ.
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

    -- Both timestamp values must be supplied together,
    -- with a valid reason, and must actually differ.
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

    -- At least one type of override must exist.
    CONSTRAINT chk_at_least_one_override
        CHECK (
            original_unit_price IS NOT NULL
            OR original_transaction_at IS NOT NULL
        )
);

-- Useful for retrieving override records by author.
CREATE INDEX idx_transaction_overrides_authorized_by
    ON inventory_transaction_overrides(authorized_by);
