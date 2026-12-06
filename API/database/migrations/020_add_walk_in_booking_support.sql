ALTER TABLE bookings
    ALTER COLUMN customer_id DROP NOT NULL,
    ADD COLUMN IF NOT EXISTS source VARCHAR(20) NOT NULL DEFAULT 'online',
    ADD COLUMN IF NOT EXISTS guest_customer_name VARCHAR(100),
    ADD COLUMN IF NOT EXISTS guest_phone_number VARCHAR(20);

ALTER TABLE bookings
    ADD CONSTRAINT chk_bookings_source_customer
    CHECK (
        (source = 'online' AND customer_id IS NOT NULL)
        OR
        (source = 'walk_in'
            AND customer_id IS NULL
            AND guest_customer_name IS NOT NULL
            AND length(trim(guest_customer_name)) > 0)
    );

ALTER TABLE bookings
    ADD CONSTRAINT chk_bookings_source_value
    CHECK (source IN ('online', 'walk_in'));

CREATE INDEX IF NOT EXISTS idx_bookings_source
ON bookings(source, start_at);
