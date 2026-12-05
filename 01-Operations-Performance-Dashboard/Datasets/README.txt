OPERATIONS PERFORMANCE DASHBOARD — SYNTHETIC DATASET
========================================================

All records in this package are synthetic and generated for learning/portfolio use.
They are NOT real company, employee, customer, or Amazon data.

DATA PERIOD
-----------
2025-01-01 through 2025-12-31

FILES
-----
1. Fact_Operations.csv (100,000 rows)
   Grain: one agent per date (unique Agent_ID + Date).
   Includes contacts, AHT, SLA counts, CSAT, quality, repeat contacts,
   escalations, productive hours, and a hypothetical intervention marker.

2. Dim_Agent.csv (500 rows)
   One row per agent. Contains team, manager, hire date and tenure band.

3. Dim_Team.csv (15 rows)
   One row per team. Contains site, country, site type, primary channel and manager.

4. Dim_Date.csv (365 rows)
   One row per calendar date, with calendar attributes.

5. Dim_Targets.csv (180 rows)
   One row per team per month, with illustrative operational targets.

RECOMMENDED POWER BI RELATIONSHIPS
----------------------------------
Dim_Date[Date]       1 --> * Fact_Operations[Date]
Dim_Agent[Agent_ID]  1 --> * Fact_Operations[Agent_ID]
Dim_Team[Team_ID]    1 --> * Fact_Operations[Team_ID]

For targets, use a Year_Month + Team_ID composite key (or create a bridge/
monthly team dimension) rather than joining targets on Team_ID alone.
A simple approach is to add Year_Month to Fact_Operations in Power Query
or create a monthly team key in both tables.

IMPORTANT METRIC NOTES
----------------------
- Average_Handle_Time_Sec is a daily agent-level average in seconds.
  Aggregate it weighted by Handled_Contacts (or Total_Contacts, if that is
  the agreed business definition), not with a simple average of row averages.
- SLA % = SUM(SLA_Met_Contacts) / SUM(SLA_Eligible_Contacts).
- CSAT_Average is an agent-day average score from 1 to 5. For a portfolio
  dashboard, average it by row or weight by survey response counts if you
  later add survey-volume data. No survey-count field is included here.
- Contacts per productive hour = SUM(Handled_Contacts) / SUM(Productive_Hours).
- Targets are illustrative and should be treated as monthly team targets.
- Team T002 is intentionally modelled with weaker SLA/CSAT and elevated AHT.
- Team T008 has a hypothetical improvement from July 2025. These are
  designed patterns for analytical practice, not causal evidence.

SUGGESTED FIRST CHECKS
----------------------
- Confirm row counts and unique keys.
- Check for nulls and invalid ranges.
- Verify every Fact_Operations Agent_ID and Team_ID exists in its dimension.
- Check that SLA_Met_Contacts <= SLA_Eligible_Contacts.
- Check that Handled_Contacts <= Total_Contacts.
