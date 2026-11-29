-- Business analysis queries for the Operations Performance Dashboard.
-- These queries are intended to support investigation and storytelling.
-- Dataset is synthetic. Findings must not be represented as actual company results.

-- 1. Team monthly scorecard with target performance.
SELECT
    year_month,
    team_id,
    team_name,
    site,
    total_contacts,
    handled_contacts,
    ROUND(weighted_aht_sec, 2) AS weighted_aht_sec,
    ROUND((sla_pct * 100)::NUMERIC, 2) AS sla_pct,
    ROUND(average_csat, 2) AS average_csat,
    ROUND(average_quality_pct, 2) AS average_quality_pct,
    ROUND(contacts_per_productive_hour, 2) AS contacts_per_productive_hour,
    ROUND((sla_variance * 100)::NUMERIC, 2) AS sla_variance_percentage_points
FROM vw_team_target_performance
ORDER BY year_month, team_id;


-- 2. Site comparison across the full dataset.
SELECT
    t.site,
    t.site_type,
    SUM(f.total_contacts) AS total_contacts,
    SUM(f.handled_contacts) AS handled_contacts,
    ROUND((
        SUM(f.handled_contacts * f.average_handle_time_sec)
        / NULLIF(SUM(f.handled_contacts), 0)
    )::NUMERIC, 2) AS weighted_aht_sec,
    ROUND((
        100.0 * SUM(f.sla_met_contacts)
        / NULLIF(SUM(f.sla_eligible_contacts), 0)
    )::NUMERIC, 2) AS sla_pct,
    ROUND(AVG(f.csat_average)::NUMERIC, 2) AS average_csat,
    ROUND(AVG(f.quality_score_pct)::NUMERIC, 2) AS average_quality_pct
FROM fact_operations f
JOIN dim_team t ON f.team_id = t.team_id
GROUP BY t.site, t.site_type
ORDER BY total_contacts DESC;


-- 3. Team performance gaps: teams below one or more monthly targets.
SELECT
    year_month,
    team_id,
    team_name,
    site,
    ROUND(weighted_aht_sec, 2) AS weighted_aht_sec,
    aht_target_sec,
    ROUND((sla_pct * 100)::NUMERIC, 2) AS sla_pct,
    ROUND((sla_target_pct * 100)::NUMERIC, 2) AS sla_target_pct,
    ROUND(average_csat, 2) AS average_csat,
    csat_target,
    ROUND(average_quality_pct, 2) AS average_quality_pct,
    quality_target_pct
FROM vw_team_target_performance
WHERE (weighted_aht_sec > aht_target_sec)
   OR (sla_pct < sla_target_pct)
   OR (average_csat < csat_target)
   OR (average_quality_pct < quality_target_pct)
ORDER BY year_month, team_id;


-- 4. AHT and CSAT relationship by team.
-- This is descriptive correlation, not evidence of causation.
SELECT
    team_id,
    t.team_name,
    ROUND((
        SUM(f.handled_contacts * f.average_handle_time_sec)
        / NULLIF(SUM(f.handled_contacts), 0)
    )::NUMERIC, 2) AS weighted_aht_sec,
    ROUND(AVG(f.csat_average)::NUMERIC, 2) AS average_csat,
    COUNT(*) AS agent_day_records
FROM fact_operations f
JOIN dim_team t ON f.team_id = t.team_id
GROUP BY team_id, t.team_name
ORDER BY weighted_aht_sec;


-- 5. T008 before/after July 2025 comparison.
-- The comparison is observational. Do not claim the intervention caused
-- any change without a suitable causal evaluation.
SELECT
    CASE
        WHEN date < DATE '2025-07-01' THEN 'Before July 2025'
        ELSE 'July 2025 onward'
    END AS period,
    COUNT(*) AS agent_day_records,
    SUM(handled_contacts) AS handled_contacts,
    ROUND((
        SUM(handled_contacts * average_handle_time_sec)
        / NULLIF(SUM(handled_contacts), 0)
    )::NUMERIC, 2) AS weighted_aht_sec,
    ROUND((
        100.0 * SUM(sla_met_contacts)
        / NULLIF(SUM(sla_eligible_contacts), 0)
    )::NUMERIC, 2) AS sla_pct,
    ROUND(AVG(csat_average)::NUMERIC, 2) AS average_csat,
    ROUND(AVG(quality_score_pct)::NUMERIC, 2) AS average_quality_pct
FROM fact_operations
WHERE team_id = 'T008'
GROUP BY
    CASE
        WHEN date < DATE '2025-07-01' THEN 'Before July 2025'
        ELSE 'July 2025 onward'
    END
ORDER BY period;


-- 6. Channel-level customer and operational performance.
SELECT
    channel,
    SUM(total_contacts) AS total_contacts,
    SUM(handled_contacts) AS handled_contacts,
    ROUND((
        SUM(handled_contacts * average_handle_time_sec)
        / NULLIF(SUM(handled_contacts), 0)
    )::NUMERIC, 2) AS weighted_aht_sec,
    ROUND((
        100.0 * SUM(sla_met_contacts)
        / NULLIF(SUM(sla_eligible_contacts), 0)
    )::NUMERIC, 2) AS sla_pct,
    ROUND(AVG(csat_average)::NUMERIC, 2) AS average_csat,
    SUM(repeat_contacts) AS repeat_contacts,
    ROUND((
        100.0 * SUM(repeat_contacts)
        / NULLIF(SUM(handled_contacts), 0)
    )::NUMERIC, 2) AS repeat_contact_rate_pct,
    SUM(escalations) AS escalations
FROM fact_operations
GROUP BY channel
ORDER BY total_contacts DESC;


-- 7. Monthly trend across the full operation.
SELECT
    TO_CHAR(date, 'YYYY-MM') AS year_month,
    SUM(total_contacts) AS total_contacts,
    SUM(handled_contacts) AS handled_contacts,
    ROUND((
        SUM(handled_contacts * average_handle_time_sec)
        / NULLIF(SUM(handled_contacts), 0)
    )::NUMERIC, 2) AS weighted_aht_sec,
    ROUND((
        100.0 * SUM(sla_met_contacts)
        / NULLIF(SUM(sla_eligible_contacts), 0)
    )::NUMERIC, 2) AS sla_pct,
    ROUND(AVG(csat_average)::NUMERIC, 2) AS average_csat,
    ROUND(AVG(quality_score_pct)::NUMERIC, 2) AS average_quality_pct
FROM fact_operations
GROUP BY TO_CHAR(date, 'YYYY-MM')
ORDER BY year_month;


-- 8. Agent productivity distribution (overall).
SELECT
    a.tenure_band,
    COUNT(DISTINCT f.agent_id) AS agent_count,
    SUM(f.handled_contacts) AS handled_contacts,
    ROUND((
        SUM(f.handled_contacts)::NUMERIC
        / NULLIF(SUM(f.productive_hours), 0)
    ), 2) AS contacts_per_productive_hour,
    ROUND((
        SUM(f.handled_contacts * f.average_handle_time_sec)
        / NULLIF(SUM(f.handled_contacts), 0)
    )::NUMERIC, 2) AS weighted_aht_sec
FROM fact_operations f
JOIN dim_agent a ON f.agent_id = a.agent_id
GROUP BY a.tenure_band
ORDER BY contacts_per_productive_hour DESC;
