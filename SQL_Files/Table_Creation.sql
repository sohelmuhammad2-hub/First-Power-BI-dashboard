-- Operations Performance & Customer Experience Dashboard
-- Database: PostgreSQL
-- Dataset: Synthetic contact-centre operations data (2025)
-- Run this script before importing CSV files.
--
-- Import CSV files with headers enabled (HEADER TRUE).
-- Recommended import order:
-- 1. dim_team
-- 2. dim_agent
-- 3. dim_date
-- 4. dim_targets
-- 5. fact_operations

CREATE TABLE IF NOT EXISTS dim_team (
    team_id          VARCHAR(10) PRIMARY KEY,
    team_name        VARCHAR(100) NOT NULL,
    site             VARCHAR(100),
    country          VARCHAR(50),
    site_type        VARCHAR(50),
    primary_channel  VARCHAR(50),
    manager_id       VARCHAR(20)
);

CREATE TABLE IF NOT EXISTS dim_agent (
    agent_id           VARCHAR(20) PRIMARY KEY,
    agent_name         VARCHAR(100),
    team_id            VARCHAR(10) NOT NULL REFERENCES dim_team(team_id),
    manager_id         VARCHAR(20),
    hire_date          DATE,
    tenure_band        VARCHAR(30),
    employment_status  VARCHAR(30)
);

CREATE TABLE IF NOT EXISTS dim_date (
    date          DATE PRIMARY KEY,
    year          INTEGER,
    quarter       VARCHAR(2),
    month_number  INTEGER,
    month_name    VARCHAR(20),
    year_month    VARCHAR(7),
    week_number   INTEGER,
    day_name      VARCHAR(15),
    is_weekend    BOOLEAN
);

CREATE TABLE IF NOT EXISTS dim_targets (
    year_month                              VARCHAR(7) NOT NULL,
    team_id                                 VARCHAR(10) NOT NULL REFERENCES dim_team(team_id),
    aht_target_sec                          NUMERIC(12,2),
    sla_target_pct                          NUMERIC(8,5),
    csat_target                             NUMERIC(5,2),
    quality_target_pct                      NUMERIC(8,2),
    contacts_per_productive_hour_target     NUMERIC(12,2),
    PRIMARY KEY (year_month, team_id)
);

CREATE TABLE IF NOT EXISTS fact_operations (
    date                       DATE NOT NULL REFERENCES dim_date(date),
    agent_id                   VARCHAR(20) NOT NULL REFERENCES dim_agent(agent_id),
    team_id                    VARCHAR(10) NOT NULL REFERENCES dim_team(team_id),
    channel                    VARCHAR(50),
    total_contacts              INTEGER,
    handled_contacts            INTEGER,
    average_handle_time_sec     NUMERIC(12,2),
    sla_eligible_contacts       INTEGER,
    sla_met_contacts           INTEGER,
    csat_average               NUMERIC(5,2),
    quality_score_pct          NUMERIC(8,2),
    repeat_contacts            INTEGER,
    escalations                INTEGER,
    productive_hours           NUMERIC(12,2),
    intervention_period        VARCHAR(30),
    PRIMARY KEY (date, agent_id),

    CONSTRAINT chk_contacts_nonnegative
        CHECK (total_contacts >= 0 AND handled_contacts >= 0),
    CONSTRAINT chk_handled_not_above_total
        CHECK (handled_contacts <= total_contacts),
    CONSTRAINT chk_sla_counts
        CHECK (sla_eligible_contacts >= 0
           AND sla_met_contacts >= 0
           AND sla_met_contacts <= sla_eligible_contacts),
    CONSTRAINT chk_csat_range
        CHECK (csat_average IS NULL OR csat_average BETWEEN 1 AND 5),
    CONSTRAINT chk_quality_range
        CHECK (quality_score_pct IS NULL OR quality_score_pct BETWEEN 0 AND 100),
    CONSTRAINT chk_repeat_nonnegative
        CHECK (repeat_contacts >= 0),
    CONSTRAINT chk_escalations_nonnegative
        CHECK (escalations >= 0),
    CONSTRAINT chk_productive_hours_nonnegative
        CHECK (productive_hours >= 0)
);

-- Helpful indexes for common joins and filters.
CREATE INDEX IF NOT EXISTS idx_fact_operations_team_date
    ON fact_operations (team_id, date);

CREATE INDEX IF NOT EXISTS idx_fact_operations_agent_date
    ON fact_operations (agent_id, date);

CREATE INDEX IF NOT EXISTS idx_fact_operations_channel
    ON fact_operations (channel);

CREATE INDEX IF NOT EXISTS idx_dim_targets_team_month
    ON dim_targets (team_id, year_month);
