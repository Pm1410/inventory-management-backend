CREATE TABLE products (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    sku VARCHAR(100) NOT NULL,

    name VARCHAR(200) NOT NULL,

    description TEXT,

    purchase_price NUMERIC(14,2) NOT NULL
        DEFAULT 0 CHECK (purchase_price >= 0),

    selling_price NUMERIC(14,2) NOT NULL
        DEFAULT 0 CHECK (selling_price >= 0),

    unit VARCHAR(30) NOT NULL,

    allows_fractional_quantity BOOLEAN NOT NULL
        DEFAULT FALSE,

    storage_per_unit NUMERIC(12,6) NOT NULL
        DEFAULT 0 CHECK (storage_per_unit >= 0),

    allow_incoming BOOLEAN NOT NULL DEFAULT TRUE,

    allow_outgoing BOOLEAN NOT NULL DEFAULT TRUE,

    status VARCHAR(20) NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'discontinued', 'archived')),

    created_at TIMESTAMPTZ NOT NULL
        DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ NOT NULL
        DEFAULT CURRENT_TIMESTAMP
);

CREATE UNIQUE INDEX uq_products_sku_lower
    ON products (LOWER(sku));
