-- Data validation checks for the Operations Performance Dashboard.
-- Run after importing all CSV files.
-- These queries report potential issues; review the results before proceeding.

-- 1. Row counts: expected dataset sizes are noted in comments.
SELECT 'fact_operations' AS table_name, COUNT(*) AS row_count FROM fact_operations
UNION ALL
SELECT 'dim_agent', COUNT(*) FROM dim_agent
UNION ALL
SELECT 'dim_team', COUNT(*) FROM dim_team
UNION ALL
SELECT 'dim_date', COUNT(*) FROM dim_date
UNION ALL
SELECT 'dim_targets', COUNT(*) FROM dim_targets;
-- Expected: fact_operations 100000; dim_agent 500; dim_team 15;
-- dim_date 365; dim_targets 180.

-- 2. Duplicate fact grain (expected one row per Agent_ID + Date).
SELECT date, agent_id, COUNT(*) AS duplicate_count
FROM fact_operations
GROUP BY date, agent_id
HAVING COUNT(*) > 1;

-- 3. Fact rows without matching dimension records.
SELECT COUNT(*) AS missing_agent_matches
FROM fact_operations f
LEFT JOIN dim_agent a ON f.agent_id = a.agent_id
WHERE a.agent_id IS NULL;

SELECT COUNT(*) AS missing_team_matches
FROM fact_operations f
LEFT JOIN dim_team t ON f.team_id = t.team_id
WHERE t.team_id IS NULL;

SELECT COUNT(*) AS missing_date_matches
FROM fact_operations f
LEFT JOIN dim_date d ON f.date = d.date
WHERE d.date IS NULL;

-- 4. Agent/team consistency: investigate if an agent's fact team
-- differs from the team currently recorded in dim_agent.
SELECT f.agent_id, f.team_id AS fact_team_id, a.team_id AS dimension_team_id,
       COUNT(*) AS affected_rows
FROM fact_operations f
JOIN dim_agent a ON f.agent_id = a.agent_id
WHERE f.team_id <> a.team_id
GROUP BY f.agent_id, f.team_id, a.team_id;

-- 5. Invalid or unusual operational values.
SELECT *
FROM fact_operations
WHERE total_contacts < 0
   OR handled_contacts < 0
   OR handled_contacts > total_contacts
   OR sla_eligible_contacts < 0
   OR sla_met_contacts < 0
   OR sla_met_contacts > sla_eligible_contacts
   OR (csat_average IS NOT NULL AND csat_average NOT BETWEEN 1 AND 5)
   OR (quality_score_pct IS NOT NULL AND quality_score_pct NOT BETWEEN 0 AND 100)
   OR repeat_contacts < 0
   OR escalations < 0
   OR productive_hours < 0;

-- 6. Check monthly target coverage: expected 12 months x 15 teams = 180.
SELECT year_month, COUNT(*) AS teams_with_targets
FROM dim_targets
GROUP BY year_month
ORDER BY year_month;

-- 7. Find missing team/month target combinations.
WITH months AS (
    SELECT DISTINCT year_month FROM dim_targets
),
teams AS (
    SELECT team_id FROM dim_team
)
SELECT m.year_month, t.team_id
FROM months m
CROSS JOIN teams t
LEFT JOIN dim_targets dt
       ON dt.year_month = m.year_month
      AND dt.team_id = t.team_id
WHERE dt.team_id IS NULL
ORDER BY m.year_month, t.team_id;

-- 8. Check fact dates outside the date dimension's coverage.
SELECT MIN(date) AS min_fact_date,
       MAX(date) AS max_fact_date,
       COUNT(*) AS fact_rows
FROM fact_operations;

-- 9. Check nulls in key measures.
SELECT
    COUNT(*) FILTER (WHERE total_contacts IS NULL) AS null_total_contacts,
    COUNT(*) FILTER (WHERE handled_contacts IS NULL) AS null_handled_contacts,
    COUNT(*) FILTER (WHERE average_handle_time_sec IS NULL) AS null_aht,
    COUNT(*) FILTER (WHERE sla_eligible_contacts IS NULL) AS null_sla_eligible,
    COUNT(*) FILTER (WHERE sla_met_contacts IS NULL) AS null_sla_met,
    COUNT(*) FILTER (WHERE csat_average IS NULL) AS null_csat,
    COUNT(*) FILTER (WHERE quality_score_pct IS NULL) AS null_quality,
    COUNT(*) FILTER (WHERE productive_hours IS NULL) AS null_productive_hours
FROM fact_operations;

-- 10. Check whether daily agent records map to one team per agent.
SELECT agent_id, COUNT(DISTINCT team_id) AS distinct_teams
FROM fact_operations
GROUP BY agent_id
HAVING COUNT(DISTINCT team_id) > 1;
