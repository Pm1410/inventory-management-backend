CREATE TABLE product_price_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    product_id UUID NOT NULL
        REFERENCES products(id) ON DELETE RESTRICT,

    price_type VARCHAR(20) NOT NULL
        CHECK (price_type IN ('purchase', 'selling')),

    old_price NUMERIC(14,2) NOT NULL
        CHECK (old_price >= 0),

    new_price NUMERIC(14,2) NOT NULL
        CHECK (new_price >= 0),

    changed_by UUID NOT NULL
        REFERENCES users(id) ON DELETE RESTRICT,

    changed_at TIMESTAMPTZ NOT NULL
        DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT chk_price_actually_changed
        CHECK (old_price <> new_price)
);

CREATE INDEX idx_product_price_history_product_time
    ON product_price_history(product_id, changed_at);