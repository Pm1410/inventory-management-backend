CREATE TABLE warehouse_transfer_lines (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    operation_id UUID NOT NULL
        REFERENCES inventory_operations(id) ON DELETE RESTRICT,

    source_inventory_id UUID NOT NULL
        REFERENCES inventory(id) ON DELETE RESTRICT,

    destination_inventory_id UUID NOT NULL
        REFERENCES inventory(id) ON DELETE RESTRICT,

    quantity NUMERIC(20,6) NOT NULL
        CHECK (quantity > 0),

    created_at TIMESTAMPTZ NOT NULL
        DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT chk_different_inventory_balances
        CHECK (source_inventory_id <> destination_inventory_id)
);