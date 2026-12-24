CREATE TABLE company_settings (
    id SMALLINT PRIMARY KEY DEFAULT 1
        CHECK (id = 1),

    company_name VARCHAR(200) NOT NULL,

    currency_code CHAR(3) NOT NULL
        CHECK (currency_code ~ '^[A-Z]{3}$'),

    created_at TIMESTAMPTZ NOT NULL
        DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ NOT NULL
        DEFAULT CURRENT_TIMESTAMP
);