CREATE TABLE inventory_operations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    operation_type VARCHAR(40) NOT NULL
        CHECK (
            operation_type IN (
                'opening_stock',
                'purchase_receipt',
                'sale_dispatch',
                'customer_return',
                'warehouse_transfer',
                'stock_adjustment',
                'condition_change',
                'write_off',
                'promotional_issue'
            )
        ),

    created_by UUID NOT NULL
        REFERENCES users(id) ON DELETE RESTRICT,

    reason TEXT NOT NULL
        CHECK (LENGTH(TRIM(reason)) > 0),

    created_at TIMESTAMPTZ NOT NULL
        DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_inventory_operations_created_by_created_at
    ON inventory_operations(created_by, created_at);

CREATE INDEX idx_inventory_operations_created_at
    ON inventory_operations(created_at);