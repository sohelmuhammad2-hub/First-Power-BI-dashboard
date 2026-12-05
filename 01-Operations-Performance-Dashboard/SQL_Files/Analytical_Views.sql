-- Analytical views for the Operations Performance Dashboard.
-- Run after loading and validating the source tables.

-- 1. Enriched fact view.
-- Target join uses BOTH team_id and year_month to avoid duplicating
-- each operational row across all months of a team's targets.
CREATE OR REPLACE VIEW vw_operations_enriched AS
SELECT
    f.*,
    TO_CHAR(f.date, 'YYYY-MM') AS year_month,
    a.agent_name,
    a.tenure_band,
    a.employment_status,
    t.team_name,
    t.site,
    t.country,
    t.site_type,
    t.manager_id,
    dt.aht_target_sec,
    dt.sla_target_pct,
    dt.csat_target,
    dt.quality_target_pct,
    dt.contacts_per_productive_hour_target
FROM fact_operations f
LEFT JOIN dim_agent a
       ON f.agent_id = a.agent_id
LEFT JOIN dim_team t
       ON f.team_id = t.team_id
LEFT JOIN dim_targets dt
       ON f.team_id = dt.team_id
      AND TO_CHAR(f.date, 'YYYY-MM') = dt.year_month;


-- 2. Monthly team KPI view.
-- AHT is weighted by handled contacts, not a simple average of daily AHT.
-- SLA is calculated from counts: met / eligible.
-- CSAT and quality are simple averages of the available agent-day scores,
-- because survey-response and audit counts are not present in this dataset.
CREATE OR REPLACE VIEW vw_monthly_team_kpis AS
SELECT
    TO_CHAR(date, 'YYYY-MM') AS year_month,
    team_id,
    COUNT(*) AS agent_day_records,
    SUM(total_contacts) AS total_contacts,
    SUM(handled_contacts) AS handled_contacts,
    SUM(handled_contacts * average_handle_time_sec)
        / NULLIF(SUM(handled_contacts), 0) AS weighted_aht_sec,
    SUM(sla_met_contacts)::NUMERIC
        / NULLIF(SUM(sla_eligible_contacts), 0) AS sla_pct,
    AVG(csat_average) AS average_csat,
    AVG(quality_score_pct) AS average_quality_pct,
    SUM(repeat_contacts) AS total_repeat_contacts,
    SUM(repeat_contacts)::NUMERIC
        / NULLIF(SUM(handled_contacts), 0) AS repeat_contact_rate,
    SUM(escalations) AS total_escalations,
    SUM(escalations)::NUMERIC
        / NULLIF(SUM(handled_contacts), 0) AS escalation_rate,
    SUM(productive_hours) AS total_productive_hours,
    SUM(handled_contacts)::NUMERIC
        / NULLIF(SUM(productive_hours), 0) AS contacts_per_productive_hour
FROM fact_operations
GROUP BY TO_CHAR(date, 'YYYY-MM'), team_id;


-- 3. Monthly team target performance view.
-- SLA target is stored as a proportion (for example, 0.90).
-- SLA actual is also stored as a proportion in this view.
CREATE OR REPLACE VIEW vw_team_target_performance AS
SELECT
    k.year_month,
    k.team_id,
    t.team_name,
    t.site,
    k.total_contacts,
    k.handled_contacts,
    k.weighted_aht_sec,
    dt.aht_target_sec,
    k.weighted_aht_sec - dt.aht_target_sec AS aht_variance_sec,
    k.sla_pct,
    dt.sla_target_pct,
    k.sla_pct - dt.sla_target_pct AS sla_variance,
    k.average_csat,
    dt.csat_target,
    k.average_csat - dt.csat_target AS csat_variance,
    k.average_quality_pct,
    dt.quality_target_pct,
    k.average_quality_pct - dt.quality_target_pct AS quality_variance_pct,
    k.contacts_per_productive_hour,
    dt.contacts_per_productive_hour_target,
    k.contacts_per_productive_hour
        - dt.contacts_per_productive_hour_target AS productivity_variance
FROM vw_monthly_team_kpis k
JOIN dim_team t
  ON k.team_id = t.team_id
LEFT JOIN dim_targets dt
  ON k.team_id = dt.team_id
 AND k.year_month = dt.year_month;


-- 4. Optional monthly site KPI view.
CREATE OR REPLACE VIEW vw_monthly_site_kpis AS
SELECT
    TO_CHAR(f.date, 'YYYY-MM') AS year_month,
    t.site,
    t.site_type,
    SUM(f.total_contacts) AS total_contacts,
    SUM(f.handled_contacts) AS handled_contacts,
    SUM(f.handled_contacts * f.average_handle_time_sec)
        / NULLIF(SUM(f.handled_contacts), 0) AS weighted_aht_sec,
    SUM(f.sla_met_contacts)::NUMERIC
        / NULLIF(SUM(f.sla_eligible_contacts), 0) AS sla_pct,
    AVG(f.csat_average) AS average_csat,
    AVG(f.quality_score_pct) AS average_quality_pct,
    SUM(f.handled_contacts)::NUMERIC
        / NULLIF(SUM(f.productive_hours), 0) AS contacts_per_productive_hour
FROM fact_operations f
JOIN dim_team t ON f.team_id = t.team_id
GROUP BY TO_CHAR(f.date, 'YYYY-MM'), t.site, t.site_type;
