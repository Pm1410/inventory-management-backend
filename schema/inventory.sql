CREATE TABLE inventory (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    product_id UUID NOT NULL
        REFERENCES products(id) ON DELETE RESTRICT,

    warehouse_id UUID NOT NULL
        REFERENCES warehouses(id) ON DELETE RESTRICT,

    condition VARCHAR(30) NOT NULL
        CHECK (
            condition IN (
                'saleable',
                'inspection',
                'damaged',
                'expired'
            )
        ),

    quantity NUMERIC(20,6) NOT NULL DEFAULT 0
        CHECK (quantity >= 0),

    created_at TIMESTAMPTZ NOT NULL
        DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ NOT NULL
        DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT uq_inventory_product_warehouse_condition
        UNIQUE (product_id, warehouse_id, condition)
);

CREATE INDEX idx_inventory_warehouse_condition
    ON inventory(warehouse_id, condition);