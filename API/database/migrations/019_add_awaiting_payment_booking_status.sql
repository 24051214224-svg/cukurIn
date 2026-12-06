ALTER TABLE bookings
    DROP CONSTRAINT IF EXISTS bookings_status_check;

ALTER TABLE bookings
    ADD CONSTRAINT bookings_status_check
    CHECK (status IN (
        'pending',
        'confirmed',
        'in_progress',
        'awaiting_payment',
        'completed',
        'cancelled',
        'no_show'
    ));
