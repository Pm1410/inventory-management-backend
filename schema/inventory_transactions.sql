CREATE TABLE inventory_transactions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    operation_id UUID NOT NULL
        REFERENCES inventory_operations(id) ON DELETE RESTRICT,

    inventory_id UUID NOT NULL
        REFERENCES inventory(id) ON DELETE RESTRICT,

    quantity_change NUMERIC(20,6) NOT NULL
        CHECK (quantity_change <> 0),

    unit_price NUMERIC(14,4)
        CHECK (unit_price IS NULL OR unit_price >= 0),

    original_transaction_id UUID
        REFERENCES inventory_transactions(id) ON DELETE RESTRICT,

    transfer_line_id UUID
        REFERENCES warehouse_transfer_lines(id) ON DELETE RESTRICT,

    transfer_leg VARCHAR(15)
        CHECK (
            transfer_leg IS NULL
            OR transfer_leg IN ('source', 'destination')
        ),

    exception_authorized_by UUID
        REFERENCES users(id) ON DELETE RESTRICT,

    exception_reason TEXT,

    transaction_at TIMESTAMPTZ NOT NULL
        DEFAULT CURRENT_TIMESTAMP,

    recorded_at TIMESTAMPTZ NOT NULL
        DEFAULT clock_timestamp(),

    CONSTRAINT chk_transfer_reference
        CHECK (
            (transfer_line_id IS NULL AND transfer_leg IS NULL)
            OR
            (transfer_line_id IS NOT NULL AND transfer_leg IS NOT NULL)
        ),

    CONSTRAINT chk_exception_details
        CHECK (
            (exception_authorized_by IS NULL AND exception_reason IS NULL)
            OR
            (
                exception_authorized_by IS NOT NULL
                AND exception_reason IS NOT NULL
                AND LENGTH(TRIM(exception_reason)) > 0
            )
        ),

    CONSTRAINT uq_transfer_line_leg
        UNIQUE (transfer_line_id, transfer_leg)
);