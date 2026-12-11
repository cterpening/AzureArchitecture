CREATE TABLE IF NOT EXISTS sensor_readings (
    sensor_id text NOT NULL,
    event_id uuid NOT NULL,
    event_at timestamptz NOT NULL,
    temperature numeric NOT NULL,
    PRIMARY KEY(sensor_id, event_id)
);
CREATE TABLE IF NOT EXISTS sensor_offsets (
    topic text NOT NULL,
    partition integer NOT NULL,
    next_offset bigint NOT NULL,
    PRIMARY KEY(topic, partition)
);
CREATE TABLE IF NOT EXISTS sensor_conflicts (
    topic text NOT NULL,
    partition integer NOT NULL,
    broker_offset bigint NOT NULL,
    body text NOT NULL,
    reason text NOT NULL,
    PRIMARY KEY(topic, partition, broker_offset)
);
CREATE OR REPLACE VIEW sensor_minute AS
SELECT sensor_id, date_trunc('minute', event_at AT TIME ZONE 'UTC') AS minute_utc,
       count(*) AS observations, min(temperature) AS minimum, max(temperature) AS maximum, avg(temperature) AS average
FROM sensor_readings GROUP BY 1, 2;
