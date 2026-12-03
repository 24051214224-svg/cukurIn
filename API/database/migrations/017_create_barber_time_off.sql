CREATE TABLE IF NOT EXISTS barber_time_off (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    barber_id UUID NOT NULL,
    leave_date DATE NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_barber_time_off_barber
        FOREIGN KEY (barber_id)
        REFERENCES barbers(id)
        ON DELETE RESTRICT,

    CONSTRAINT uq_barber_time_off_date
        UNIQUE (barber_id, leave_date)
);
