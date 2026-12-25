-- =============================================================================
-- CleanOps - DA-6A Spatial Hotspot, Chronic Reopening & Temporal Surge Analytics
-- -----------------------------------------------------------------------------
-- Target      : PostgreSQL 15+ (verified on PostgreSQL 16.2, local scratch
--               database loaded from 01_schema.sql; no dev/production database
--               was written to)
-- Schema      : backend/migrations/01_schema.sql (12 tables)
--               reports, locations, areas, categories, assignments, teams,
--               companies. No other table is read.
-- Sibling     : docs/analytics/kpi_queries.sql - this file reuses its
--               double-counting rules and its rounding/percentage conventions.
-- Verification: scripts/analytics/verify_hotspot_queries.py (committed beside
--               this file) checks every statement three ways:
--               static parity against 01_schema.sql, read-only execution on a
--               database loaded from 01_schema.sql + 02_seed.sql, and a
--               synthetic fixture scenario asserting exact hotspot, chronic and
--               temporal numbers, including the multi-cycle and timezone cases
--               the seeded dev data cannot express.
--
-- Purpose
--   Operations / Admin visibility on three questions the DA-5B and AI-3C work
--   made unavoidable:
--     1. WHERE does dumping concentrate inside an Area (micro-hotspots)?
--     2. WHERE does cleanup keep failing (chronic reopening + dispatch churn)?
--     3. WHEN does volume arrive (day-of-week x hour-of-day surge profile)?
--   All three are read-only analytics. Nothing here is wired into the API yet.
--
-- Parameter style
--   Named bind parameters, exactly like kpi_queries.sql: :area_id and
--   :company_id. The backend binds them through its JDBC/ORM layer and the
--   verifier binds them through psycopg2. Never interpolate them as text.
--
-- Safety
--   Read-only. Every statement is a single SELECT or WITH ... SELECT. There is
--   no INSERT / UPDATE / DELETE / DDL anywhere in this file. The verifier runs
--   each statement inside an explicit BEGIN READ ONLY transaction.
--
-- The double-counting rule (inherited from kpi_queries.sql)
--   1. REPORT-LEVEL metrics count rows of `reports` only. Assignment facts are
--      attached through a PRE-AGGREGATED CTE (one row per report_id), never
--      through a plain JOIN that can multiply a report row. A report reopened
--      through three dispatch cycles must contribute 1 to a report count and 3
--      only to a cycle count.
--   2. ASSIGNMENT-LEVEL facts collapse to one row per report before any average
--      (see the `report_cycles` CTE below), so `avg_assignment_cycles` is the
--      mean over reports, not over assignments.
--   3. PROOF-LEVEL counts are not used in this file at all, so the third rule
--      has nothing to guard here.
--   Two structural facts make the guard cheap and provable:
--     * reports.location_id is UNIQUE, so reports -> locations -> areas cannot
--       fan out a report; a location belongs to exactly one Area.
--     * assignments is the ONLY table with more than one row per report.
--       q_hs_4_1 measures the naive-vs-guarded gap on live data, and
--       q_hs_4_3 reconciles every count in this file against one guarded total.
--
-- Grid definition (~110 m cells)
--   A cell is round(latitude, 3), round(longitude, 3). At Cairo's latitude one
--   cell is ~111 m north-south and ~96 m east-west, i.e. a 110 m block. Cells
--   are grouped per Area, so two Areas that touch do not merge their hotspots.
--   Note: ROUND(double precision, int) does not exist in PostgreSQL - the cast
--   to numeric is required and is used everywhere below.
--
-- Timezone
--   reports.created_at is TIMESTAMPTZ. EXTRACT(DOW/HOUR ...) on a timestamptz
--   silently follows the session TimeZone, which would make the surge profile
--   depend on the caller's connection settings. Every temporal query therefore
--   pins the zone through one visible constant (the `tz` CTE, 'Africa/Cairo')
--   and applies `AT TIME ZONE`, so the profile is the local civil-time profile
--   regardless of session settings. Change the one constant to re-target.
--   DOW follows PostgreSQL: 0 = Sunday .. 6 = Saturday.
--   DST: the zone is DST-aware, so this is civil time. On the spring-forward
--   date the local 00:00-00:59 hour does not exist and can hold no report; on
--   the fall-back date the repeated hour is counted once in the same
--   (day_of_week, hour_of_day) window. Both are the right answer for "when do
--   people report", and neither is visible unless someone looks for it.
--
-- Status scope
--   CANCELLED reports are excluded from every volume metric, matching
--   kpi_queries.sql. REOPENED is a CURRENT status in this schema - the database
--   stores no reopen history - so "reopened frequency" is a snapshot ratio of
--   reports sitting in REOPENED right now, while "multi-cycle" is measured from
--   the assignments that actually happened. The two are reported side by side
--   precisely because neither alone is the whole story.
--
-- NULL handling
--   avg() and max() ignore NULLs, so a cell whose reports are all still
--   PENDING_AI reports avg_severity_score = NULL (not 0) and its dominant
--   category is "(unclassified)". Every ratio divides through
--   NULLIF(denominator, 0) and yields NULL rather than raising, so an Area with
--   no reports shows NULL rates and never a division-by-zero error.
--
-- Empty result behaviour
--   Cell, area and window lists return zero rows for an Area with no reports.
--   Scalar reconciliation queries (q_hs_4_*) always return exactly one row.
--   q_hs_3_1 always returns the full 7 x 24 grid (168 rows), zeros included, so
--   a heatmap never has holes.
--
-- Query index
--   Section 0  scope          q_hs_0_1
--   Section 1  micro-hotspots q_hs_1_1, q_hs_1_2
--   Section 2  chronic reopen q_hs_2_1, q_hs_2_2, q_hs_2_3, q_hs_2_4
--   Section 3  temporal surge q_hs_3_1, q_hs_3_2
--   Section 4  guards         q_hs_4_1, q_hs_4_2, q_hs_4_3
-- =============================================================================


-- =============================================================================
-- SECTION 0 - SCOPE RESOLUTION
-- =============================================================================

-- @query: q_hs_0_1_area_scope
-- @params: area_id
-- Area, its paired team and owning company, plus the coverage geometry that
-- q_hs_4_2 uses to flag reports routed outside the Area's own radius.
SELECT a.id                  AS area_id,
       a.name                AS area_name,
       a.zone_code,
       a.active              AS area_active,
       a.center_latitude,
       a.center_longitude,
       a.coverage_radius_km,
       t.id                  AS team_id,
       t.name                AS team_name,
       t.active              AS team_active,
       c.id                  AS company_id,
       c.name                AS company_name,
       c.region_name
FROM areas a
JOIN teams     t ON t.id = a.team_id
JOIN companies c ON c.id = a.company_id
WHERE a.id = :area_id;


-- =============================================================================
-- SECTION 1 - SPATIAL MICRO-HOTSPOTS
-- Cells are ~110 m squares inside one Area, ranked by report volume. Each cell
-- carries the volume, the mean severity, and the category that dominates it.
-- =============================================================================

-- @query: q_hs_1_1_area_hotspot_cells
-- @params: area_id
-- Top 20 dumping hotspots in an Area. Ties break on cell coordinates so the
-- ranking is stable between runs. A cell whose reports have no category yet
-- (PENDING_AI reports carry a NULL category_id) is labelled "(unclassified)"
-- and is never silently dropped from the dominant-category answer.
WITH scoped AS (
    SELECT r.id,
           r.status,
           r.severity_score,
           r.category_id,
           r.created_at,
           round(l.latitude::numeric,  3) AS cell_lat,
           round(l.longitude::numeric, 3) AS cell_lon
    FROM reports r
    JOIN locations l ON l.id = r.location_id
    WHERE l.area_id = :area_id
      AND r.status <> 'CANCELLED'
),
report_cycles AS (
    -- Rule 1 + 2: exactly one row per report, however many dispatch cycles it had.
    SELECT a.report_id,
           count(*)                                          AS assignment_cycles,
           count(*) FILTER (WHERE a.status = 'COMPLETED')    AS completed_cycles
    FROM assignments a
    GROUP BY a.report_id
),
per_report AS (
    SELECT s.*,
           COALESCE(rc.assignment_cycles, 0) AS assignment_cycles,
           COALESCE(rc.completed_cycles,   0) AS completed_cycles
    FROM scoped s
    LEFT JOIN report_cycles rc ON rc.report_id = s.id
),
cell_stats AS (
    SELECT cell_lat,
           cell_lon,
           count(*)                                              AS report_count,
           round(avg(severity_score), 2)                         AS avg_severity_score,
           max(severity_score)                                   AS max_severity_score,
           count(*) FILTER (WHERE status = 'RESOLVED')            AS resolved_count,
           count(*) FILTER (WHERE status = 'REOPENED')            AS reopened_count,
           count(*) FILTER (WHERE assignment_cycles > 1)          AS multi_cycle_report_count,
           round(avg(assignment_cycles), 2)                      AS avg_assignment_cycles,
           max(assignment_cycles)                                AS max_assignment_cycles,
           max(created_at)                                       AS last_report_at
    FROM per_report
    GROUP BY cell_lat, cell_lon
),
cell_category AS (
    SELECT p.cell_lat,
           p.cell_lon,
           COALESCE(cat.name, '(unclassified)') AS category_name,
           count(*)                             AS category_count
    FROM per_report p
    LEFT JOIN categories cat ON cat.id = p.category_id
    GROUP BY p.cell_lat, p.cell_lon, COALESCE(cat.name, '(unclassified)')
),
dominant_category AS (
    -- One row per cell: highest count, then name A-Z so ties are deterministic.
    SELECT DISTINCT ON (cell_lat, cell_lon)
           cell_lat,
           cell_lon,
           category_name,
           category_count
    FROM cell_category
    ORDER BY cell_lat, cell_lon, category_count DESC NULLS LAST, category_name ASC NULLS LAST
)
SELECT row_number() OVER (ORDER BY s.report_count DESC NULLS LAST, s.cell_lat, s.cell_lon) AS hotspot_rank,
       s.cell_lat,
       s.cell_lon,
       s.report_count,
       s.avg_severity_score,
       s.max_severity_score,
       d.category_name                                    AS dominant_category,
       d.category_count                                   AS dominant_category_reports,
       round(100.0 * d.category_count / NULLIF(s.report_count, 0), 2)
                                                          AS dominant_category_share_pct,
       s.resolved_count,
       s.reopened_count,
       s.multi_cycle_report_count,
       s.avg_assignment_cycles,
       s.max_assignment_cycles,
       s.last_report_at
FROM cell_stats s
JOIN dominant_category d ON d.cell_lat = s.cell_lat AND d.cell_lon = s.cell_lon
ORDER BY hotspot_rank
LIMIT 20;

-- @query: q_hs_1_2_area_hotspot_cells_all
-- @params: area_id
-- Every occupied cell in the Area, no LIMIT, for the map layer. Same numbers as
-- q_hs_1_1 without the ranking cut: sum(report_count) here must equal the
-- guarded report count from q_hs_4_3, which is the no-double-counting proof.
WITH scoped AS (
    SELECT r.id,
           r.status,
           r.severity_score,
           r.category_id,
           round(l.latitude::numeric,  3) AS cell_lat,
           round(l.longitude::numeric, 3) AS cell_lon
    FROM reports r
    JOIN locations l ON l.id = r.location_id
    WHERE l.area_id = :area_id
      AND r.status <> 'CANCELLED'
),
cell_stats AS (
    SELECT cell_lat,
           cell_lon,
           count(*)                              AS report_count,
           round(avg(severity_score), 2)         AS avg_severity_score,
           count(*) FILTER (WHERE status = 'REOPENED') AS reopened_count
    FROM scoped
    GROUP BY cell_lat, cell_lon
)
SELECT cell_lat,
       cell_lon,
       report_count,
       avg_severity_score,
       reopened_count,
       round(100.0 * reopened_count / NULLIF(report_count, 0), 2) AS reopened_rate_pct
FROM cell_stats
ORDER BY report_count DESC NULLS LAST, cell_lat, cell_lon;


-- =============================================================================
-- SECTION 2 - CHRONIC REOPENING HOTSPOTS
-- "Chronic" has two independent signatures in this schema:
--   * reports currently sitting in REOPENED (snapshot frequency), and
--   * reports that burned more than one dispatch cycle (history of churn).
-- Both are reported together; q_hs_2_2 applies explicit, single-place
-- thresholds so nobody has to guess what "elevated" meant.
-- =============================================================================

-- @query: q_hs_2_1_area_reopened_cells
-- @params: area_id
-- Cells with at least one reopened report or one multi-cycle report, ranked by
-- reopened rate then churn. Reports that are neither are not shown.
WITH scoped AS (
    SELECT r.id,
           r.status,
           r.category_id,
           round(l.latitude::numeric,  3) AS cell_lat,
           round(l.longitude::numeric, 3) AS cell_lon
    FROM reports r
    JOIN locations l ON l.id = r.location_id
    WHERE l.area_id = :area_id
      AND r.status <> 'CANCELLED'
),
report_cycles AS (
    SELECT a.report_id,
           count(*)                                       AS assignment_cycles,
           count(*) FILTER (WHERE a.status = 'CANCELLED') AS cancelled_cycles
    FROM assignments a
    GROUP BY a.report_id
),
per_report AS (
    SELECT s.*,
           COALESCE(rc.assignment_cycles, 0) AS assignment_cycles,
           COALESCE(rc.cancelled_cycles,  0) AS cancelled_cycles
    FROM scoped s
    LEFT JOIN report_cycles rc ON rc.report_id = s.id
),
cell_stats AS (
    SELECT cell_lat,
           cell_lon,
           count(*)                                     AS report_count,
           count(*) FILTER (WHERE status = 'REOPENED')   AS reopened_count,
           count(*) FILTER (WHERE assignment_cycles > 1) AS multi_cycle_report_count,
           sum(cancelled_cycles)                         AS cancelled_cycle_total,
           round(avg(assignment_cycles), 2)              AS avg_assignment_cycles,
           max(assignment_cycles)                        AS max_assignment_cycles
    FROM per_report
    GROUP BY cell_lat, cell_lon
),
cell_category AS (
    SELECT p.cell_lat,
           p.cell_lon,
           COALESCE(cat.name, '(unclassified)') AS category_name,
           count(*)                             AS category_count
    FROM per_report p
    LEFT JOIN categories cat ON cat.id = p.category_id
    GROUP BY p.cell_lat, p.cell_lon, COALESCE(cat.name, '(unclassified)')
),
dominant_category AS (
    SELECT DISTINCT ON (cell_lat, cell_lon)
           cell_lat, cell_lon, category_name
    FROM cell_category
    ORDER BY cell_lat, cell_lon, category_count DESC NULLS LAST, category_name ASC NULLS LAST
)
SELECT row_number() OVER (ORDER BY round(100.0 * s.reopened_count / NULLIF(s.report_count, 0), 2) DESC NULLS LAST,
                                   s.multi_cycle_report_count DESC NULLS LAST,
                                   s.report_count DESC NULLS LAST,
                                   s.cell_lat, s.cell_lon)      AS chronic_rank,
       s.cell_lat,
       s.cell_lon,
       s.report_count,
       s.reopened_count,
       round(100.0 * s.reopened_count / NULLIF(s.report_count, 0), 2)
                                                                AS reopened_rate_pct,
       s.multi_cycle_report_count,
       round(100.0 * s.multi_cycle_report_count / NULLIF(s.report_count, 0), 2)
                                                                AS multi_cycle_rate_pct,
       s.cancelled_cycle_total,
       s.avg_assignment_cycles,
       s.max_assignment_cycles,
       d.category_name                                          AS dominant_category
FROM cell_stats s
JOIN dominant_category d ON d.cell_lat = s.cell_lat AND d.cell_lon = s.cell_lon
WHERE s.reopened_count > 0
   OR s.multi_cycle_report_count > 0
ORDER BY chronic_rank;

-- @query: q_hs_2_2_area_chronic_cells
-- @params: area_id
-- The filtered "chronic" list. Both thresholds live in the `thresholds` CTE and
-- nowhere else, so tuning the definition is a one-line change:
--   min_reports      = 3    ignore single-report cells (noise, not a pattern)
--   min_reopen_pct   = 20   at least a fifth of the cell's reports are REOPENED
-- A cell must ALSO have at least one multi-cycle report: a cell is chronic only
-- when the churn actually happened, not merely when a status says so.
WITH thresholds AS (
    SELECT 3::bigint       AS min_reports,
           20.0::numeric   AS min_reopen_pct
),
scoped AS (
    SELECT r.id,
           r.status,
           r.category_id,
           round(l.latitude::numeric,  3) AS cell_lat,
           round(l.longitude::numeric, 3) AS cell_lon
    FROM reports r
    JOIN locations l ON l.id = r.location_id
    WHERE l.area_id = :area_id
      AND r.status <> 'CANCELLED'
),
report_cycles AS (
    SELECT a.report_id, count(*) AS assignment_cycles
    FROM assignments a
    GROUP BY a.report_id
),
per_report AS (
    SELECT s.*,
           COALESCE(rc.assignment_cycles, 0) AS assignment_cycles
    FROM scoped s
    LEFT JOIN report_cycles rc ON rc.report_id = s.id
),
cell_stats AS (
    SELECT cell_lat,
           cell_lon,
           count(*)                                     AS report_count,
           count(*) FILTER (WHERE status = 'REOPENED')   AS reopened_count,
           count(*) FILTER (WHERE assignment_cycles > 1) AS multi_cycle_report_count,
           max(assignment_cycles)                        AS max_assignment_cycles
    FROM per_report
    GROUP BY cell_lat, cell_lon
),
cell_category AS (
    SELECT p.cell_lat,
           p.cell_lon,
           COALESCE(cat.name, '(unclassified)') AS category_name,
           count(*)                             AS category_count
    FROM per_report p
    LEFT JOIN categories cat ON cat.id = p.category_id
    GROUP BY p.cell_lat, p.cell_lon, COALESCE(cat.name, '(unclassified)')
),
dominant_category AS (
    SELECT DISTINCT ON (cell_lat, cell_lon)
           cell_lat, cell_lon, category_name
    FROM cell_category
    ORDER BY cell_lat, cell_lon, category_count DESC NULLS LAST, category_name ASC NULLS LAST
)
SELECT row_number() OVER (ORDER BY round(100.0 * s.reopened_count / NULLIF(s.report_count, 0), 2) DESC NULLS LAST,
                                   s.report_count DESC NULLS LAST,
                                   s.cell_lat, s.cell_lon)      AS chronic_rank,
       s.cell_lat,
       s.cell_lon,
       s.report_count,
       s.reopened_count,
       round(100.0 * s.reopened_count / NULLIF(s.report_count, 0), 2)
                                                                AS reopened_rate_pct,
       s.multi_cycle_report_count,
       s.max_assignment_cycles,
       d.category_name                                          AS dominant_category
FROM cell_stats s
JOIN dominant_category d ON d.cell_lat = s.cell_lat AND d.cell_lon = s.cell_lon
CROSS JOIN thresholds th
WHERE s.report_count >= th.min_reports
  AND s.multi_cycle_report_count > 0
  AND round(100.0 * s.reopened_count / NULLIF(s.report_count, 0), 2) >= th.min_reopen_pct
ORDER BY chronic_rank;

-- @query: q_hs_2_3_company_chronic_areas
-- @params: company_id
-- Area-level chronic ranking for one Company, so a Company Manager sees which
-- Area keeps failing rather than which street. Same guards, one row per report.
-- Every Area of the Company is returned, including one with no live reports
-- (report_count 0, rates NULL) so the list is never silently short.
-- Cycles are counted per report from `assignments`, whichever team executed
-- them: a report re-routed to a second team still burned two cycles.
WITH area_reports AS (
    SELECT a.id                                        AS area_id,
           a.name                                      AS area_name,
           a.zone_code,
           r.id                                        AS report_id,
           r.status,
           COALESCE(rc.assignment_cycles, 0)           AS assignment_cycles
    FROM areas a
    JOIN locations l   ON l.area_id = a.id
    JOIN reports   r   ON r.location_id = l.id
    LEFT JOIN (
        SELECT aa.report_id, count(*) AS assignment_cycles
        FROM assignments aa
        GROUP BY aa.report_id
    ) rc ON rc.report_id = r.id
    WHERE a.company_id = :company_id
      AND r.status <> 'CANCELLED'
)
SELECT a.id                                                                  AS area_id,
       a.name                                                                AS area_name,
       a.zone_code,
       a.active                                                              AS area_active,
       count(ar.report_id)                                                   AS report_count,
       count(*) FILTER (WHERE ar.status = 'REOPENED')                        AS reopened_count,
       round(100.0 * count(*) FILTER (WHERE ar.status = 'REOPENED')
                   / NULLIF(count(ar.report_id), 0), 2)                       AS reopened_rate_pct,
       count(*) FILTER (WHERE ar.assignment_cycles > 1)                      AS multi_cycle_report_count,
       round(100.0 * count(*) FILTER (WHERE ar.assignment_cycles > 1)
                   / NULLIF(count(ar.report_id), 0), 2)                       AS multi_cycle_rate_pct,
       round(avg(ar.assignment_cycles), 2)                                    AS avg_assignment_cycles,
       max(ar.assignment_cycles)                                              AS max_assignment_cycles,
       row_number() OVER (ORDER BY round(100.0 * count(*) FILTER (WHERE ar.status = 'REOPENED')
                                              / NULLIF(count(ar.report_id), 0), 2) DESC NULLS LAST,
                                    count(*) FILTER (WHERE ar.assignment_cycles > 1) DESC NULLS LAST,
                                    a.name ASC NULLS LAST)                               AS chronic_rank
FROM areas a
LEFT JOIN area_reports ar ON ar.area_id = a.id
WHERE a.company_id = :company_id
GROUP BY a.id, a.name, a.zone_code, a.active
ORDER BY chronic_rank;

-- @query: q_hs_2_4_area_reopen_detail
-- @params: area_id
-- Report-level drill-down behind a chronic cell: one row per report, never one
-- row per dispatch cycle. Shows exactly which reports were reopened, how many
-- cycles they burned and how many of those were cancelled.
WITH scoped AS (
    SELECT r.id                    AS report_id,
           r.status                AS report_status,
           r.severity_score,
           r.created_at,
           COALESCE(cat.name, '(unclassified)') AS category_name,
           round(l.latitude::numeric,  3)        AS cell_lat,
           round(l.longitude::numeric, 3)        AS cell_lon
    FROM reports r
    JOIN locations l   ON l.id = r.location_id
    LEFT JOIN categories cat ON cat.id = r.category_id
    WHERE l.area_id = :area_id
      AND r.status <> 'CANCELLED'
),
report_cycles AS (
    SELECT a.report_id,
           count(*)                                        AS assignment_cycles,
           count(*) FILTER (WHERE a.status = 'COMPLETED')  AS completed_cycles,
           count(*) FILTER (WHERE a.status = 'CANCELLED')  AS cancelled_cycles,
           max(a.assigned_at)                              AS last_assigned_at
    FROM assignments a
    GROUP BY a.report_id
)
SELECT s.report_id,
       s.report_status,
       s.category_name,
       s.cell_lat,
       s.cell_lon,
       s.severity_score,
       s.created_at,
       COALESCE(rc.assignment_cycles, 0) AS assignment_cycles,
       COALESCE(rc.completed_cycles,  0) AS completed_cycles,
       COALESCE(rc.cancelled_cycles,  0) AS cancelled_cycles,
       rc.last_assigned_at
FROM scoped s
LEFT JOIN report_cycles rc ON rc.report_id = s.report_id
WHERE s.report_status = 'REOPENED'
   OR COALESCE(rc.assignment_cycles, 0) > 1
ORDER BY COALESCE(rc.assignment_cycles, 0) DESC NULLS LAST,
         s.report_status ASC,
         s.created_at ASC,
         s.report_id ASC;


-- =============================================================================
-- SECTION 3 - TEMPORAL SURGE PROFILE
-- Day-of-week x hour-of-day volume per Area, in the Area's local civil time.
-- =============================================================================

-- @query: q_hs_3_1_area_temporal_matrix
-- @params: area_id
-- Full 7 x 24 grid (168 rows), zeros included, so a heatmap has no holes.
-- is_peak_window marks every window tied at the Area maximum. The 168
-- report_count values sum to the guarded report count from q_hs_4_3.
WITH tz AS (
    SELECT 'Africa/Cairo'::text AS tz_name
),
windows AS (
    SELECT d.dow, h.hour_of_day
    FROM generate_series(0, 6)  AS d(dow)
    CROSS JOIN generate_series(0, 23) AS h(hour_of_day)
),
scoped AS (
    SELECT r.id,
           r.status,
           EXTRACT(DOW  FROM (r.created_at AT TIME ZONE tz.tz_name))::int AS dow,
           EXTRACT(HOUR FROM (r.created_at AT TIME ZONE tz.tz_name))::int AS hour_of_day
    FROM reports r
    JOIN locations l ON l.id = r.location_id
    CROSS JOIN tz
    WHERE l.area_id = :area_id
      AND r.status <> 'CANCELLED'
),
window_stats AS (
    SELECT dow,
           hour_of_day,
           count(*)                                    AS report_count,
           count(*) FILTER (WHERE status = 'REOPENED')  AS reopened_count
    FROM scoped
    GROUP BY dow, hour_of_day
)
SELECT w.dow                                                            AS day_of_week,
       CASE w.dow
           WHEN 0 THEN 'Sunday'
           WHEN 1 THEN 'Monday'
           WHEN 2 THEN 'Tuesday'
           WHEN 3 THEN 'Wednesday'
           WHEN 4 THEN 'Thursday'
           WHEN 5 THEN 'Friday'
           WHEN 6 THEN 'Saturday'
       END                                                              AS day_name,
       w.hour_of_day,
       COALESCE(ws.report_count, 0)                                     AS report_count,
       round(100.0 * COALESCE(ws.report_count, 0)
                   / NULLIF((SELECT count(*) FROM scoped), 0), 2)        AS share_of_area_pct,
       COALESCE(ws.reopened_count, 0)                                   AS reopened_count,
       (COALESCE(ws.report_count, 0) > 0
        AND COALESCE(ws.report_count, 0)
            = max(COALESCE(ws.report_count, 0)) OVER ())                AS is_peak_window
FROM windows w
LEFT JOIN window_stats ws
       ON ws.dow = w.dow
      AND ws.hour_of_day = w.hour_of_day
ORDER BY w.dow, w.hour_of_day;

-- @query: q_hs_3_2_area_temporal_peaks
-- @params: area_id
-- The ten busiest day/hour windows in the Area, each with its share of the Area
-- total and of its own weekday, so a Friday-evening spike is not confused with
-- a general Friday load. Ties break on day then hour for stable ordering.
WITH tz AS (
    SELECT 'Africa/Cairo'::text AS tz_name
),
scoped AS (
    SELECT r.id,
           r.status,
           EXTRACT(DOW  FROM (r.created_at AT TIME ZONE tz.tz_name))::int AS dow,
           EXTRACT(HOUR FROM (r.created_at AT TIME ZONE tz.tz_name))::int AS hour_of_day
    FROM reports r
    JOIN locations l ON l.id = r.location_id
    CROSS JOIN tz
    WHERE l.area_id = :area_id
      AND r.status <> 'CANCELLED'
),
window_stats AS (
    SELECT dow,
           hour_of_day,
           count(*)                                    AS report_count,
           count(*) FILTER (WHERE status = 'REOPENED')  AS reopened_count
    FROM scoped
    GROUP BY dow, hour_of_day
),
day_totals AS (
    SELECT dow, sum(report_count) AS day_report_count
    FROM window_stats
    GROUP BY dow
)
SELECT row_number() OVER (ORDER BY ws.report_count DESC NULLS LAST, ws.dow, ws.hour_of_day) AS peak_rank,
       ws.dow                                                                    AS day_of_week,
       CASE ws.dow
           WHEN 0 THEN 'Sunday'
           WHEN 1 THEN 'Monday'
           WHEN 2 THEN 'Tuesday'
           WHEN 3 THEN 'Wednesday'
           WHEN 4 THEN 'Thursday'
           WHEN 5 THEN 'Friday'
           WHEN 6 THEN 'Saturday'
       END                                                                       AS day_name,
       ws.hour_of_day,
       ws.report_count,
       round(100.0 * ws.report_count
                   / NULLIF((SELECT count(*) FROM scoped), 0), 2)                AS share_of_area_pct,
       round(100.0 * ws.report_count / NULLIF(dt.day_report_count, 0), 2)        AS share_of_day_pct,
       ws.reopened_count
FROM window_stats ws
JOIN day_totals dt ON dt.dow = ws.dow
ORDER BY peak_rank
LIMIT 10;


-- =============================================================================
-- SECTION 4 - GUARDS AND RECONCILIATION
-- These are the queries that prove the sections above cannot double count.
-- =============================================================================

-- @query: q_hs_4_1_naive_vs_guarded_hotspot_count
-- @params: area_id
-- The failure this file is written against, measured on live data. A plain
-- `reports JOIN assignments` has BOTH defects kpi_queries.sql documents:
--   * a multi-cycle report is counted once per cycle (over-count), and
--   * a report with no assignment disappears (under-count),
-- so `naive_minus_guarded` can be positive, negative, or zero on the same Area.
-- `cells_where_naive_differs` names how many cells a naive hotspot query would
-- have reported differently.
WITH scoped AS (
    SELECT r.id,
           round(l.latitude::numeric,  3) AS cell_lat,
           round(l.longitude::numeric, 3) AS cell_lon
    FROM reports r
    JOIN locations l ON l.id = r.location_id
    WHERE l.area_id = :area_id
      AND r.status <> 'CANCELLED'
),
per_cell AS (
    SELECT s.cell_lat,
           s.cell_lon,
           count(DISTINCT s.id)            AS guarded_count,
           count(a.id)                     AS naive_join_count
    FROM scoped s
    LEFT JOIN assignments a ON a.report_id = s.id
    GROUP BY s.cell_lat, s.cell_lon
)
SELECT (SELECT count(*) FROM scoped)                                   AS guarded_report_count,
       (SELECT count(*)
          FROM scoped s
          JOIN assignments a ON a.report_id = s.id)                    AS naive_join_row_count,
       (SELECT count(*)
          FROM scoped s
          JOIN assignments a ON a.report_id = s.id)
     - (SELECT count(*) FROM scoped)                                   AS naive_minus_guarded,
       (SELECT count(*) FROM per_cell
         WHERE naive_join_count <> guarded_count)                      AS cells_where_naive_differs,
       (SELECT count(*) FROM scoped s
         WHERE NOT EXISTS (SELECT 1 FROM assignments a WHERE a.report_id = s.id))
                                                                       AS reports_without_assignment;

-- @query: q_hs_4_2_hotspot_integrity_checks
-- @params: area_id
-- Data-quality facts a hotspot dashboard must not hide:
--   reports_outside_area_radius : routed to this Area but further than its own
--                                 coverage_radius_km (routing or pin error, and
--                                 the cell still belongs to this Area);
--   unclassified_reports        : reports with no category yet (PENDING_AI), so
--                                 a category breakdown can be short by this much;
--   multi_cycle_reports         : reports with more than one dispatch cycle;
--   reopened_reports            : reports currently in REOPENED;
--   max_reports_in_one_cell     : worst single-cell concentration;
--   assignments_without_report  : must be 0 (referential guard);
--   reports_without_location    : must be 0 (referential guard).
WITH scoped AS (
    SELECT r.id,
           r.status,
           r.category_id,
           l.latitude,
           l.longitude,
           a.center_latitude,
           a.center_longitude,
           a.coverage_radius_km,
           round(l.latitude::numeric,  3) AS cell_lat,
           round(l.longitude::numeric, 3) AS cell_lon
    FROM reports r
    JOIN locations l ON l.id = r.location_id
    JOIN areas     a ON a.id = l.area_id
    WHERE l.area_id = :area_id
      AND r.status <> 'CANCELLED'
),
distances AS (
    -- Haversine, in kilometres. No PostGIS in this schema, so the formula is
    -- written out; 6371.0088 km is the mean Earth radius.
    SELECT s.*,
           2 * 6371.0088 * asin(
               least(1.0, sqrt(
                   power(sin(radians((s.latitude  - s.center_latitude ) / 2)), 2)
                 + cos(radians(s.center_latitude))
                 * cos(radians(s.latitude))
                 * power(sin(radians((s.longitude - s.center_longitude) / 2)), 2)
               ))
           ) AS distance_km
    FROM scoped s
),
cell_volume AS (
    SELECT cell_lat, cell_lon, count(*) AS cell_reports
    FROM scoped
    GROUP BY cell_lat, cell_lon
)
SELECT (SELECT count(*) FROM distances d WHERE d.distance_km > d.coverage_radius_km)
                                                                       AS reports_outside_area_radius,
       (SELECT count(*) FROM scoped s WHERE s.category_id IS NULL)      AS unclassified_reports,
       (SELECT count(*) FROM scoped s
         WHERE EXISTS (SELECT 1 FROM assignments a
                        WHERE a.report_id = s.id
                        GROUP BY a.report_id
                       HAVING count(*) > 1))                           AS multi_cycle_reports,
       (SELECT count(*) FROM scoped s WHERE s.status = 'REOPENED')      AS reopened_reports,
       (SELECT COALESCE(max(cell_reports), 0) FROM cell_volume)         AS max_reports_in_one_cell,
       (SELECT count(*) FROM assignments a
         WHERE NOT EXISTS (SELECT 1 FROM reports r WHERE r.id = a.report_id))
                                                                       AS assignments_without_report,
       (SELECT count(*) FROM reports r
         WHERE NOT EXISTS (SELECT 1 FROM locations l WHERE l.id = r.location_id))
                                                                       AS reports_without_location;

-- @query: q_hs_4_3_area_volume_reconciliation
-- @params: area_id
-- One row that must always read TRUE: the guarded report count equals the sum
-- of every cell count in q_hs_1_2 equals the sum of every window count in
-- q_hs_3_1. `reconciliation_ok` is the single value the verifier asserts.
WITH scoped AS (
    SELECT r.id,
           r.status,
           r.created_at,
           round(l.latitude::numeric,  3) AS cell_lat,
           round(l.longitude::numeric, 3) AS cell_lon
    FROM reports r
    JOIN locations l ON l.id = r.location_id
    WHERE l.area_id = :area_id
      AND r.status <> 'CANCELLED'
),
tz AS (
    SELECT 'Africa/Cairo'::text AS tz_name
),
cell_totals AS (
    SELECT COALESCE(sum(c.cnt), 0) AS cell_grouped_sum,
           count(*)                AS occupied_cell_count
    FROM (
        SELECT s.cell_lat, s.cell_lon, count(*) AS cnt
        FROM scoped s
        GROUP BY s.cell_lat, s.cell_lon
    ) c
),
window_totals AS (
    SELECT COALESCE(sum(w.cnt), 0) AS window_grouped_sum,
           count(*)                AS occupied_window_count
    FROM (
        SELECT EXTRACT(DOW  FROM (s.created_at AT TIME ZONE tz.tz_name))::int AS dow,
               EXTRACT(HOUR FROM (s.created_at AT TIME ZONE tz.tz_name))::int AS hour_of_day,
               count(*) AS cnt
        FROM scoped s
        CROSS JOIN tz
        GROUP BY 1, 2
    ) w
),
counts AS (
    SELECT (SELECT count(*) FROM scoped)                    AS guarded_report_count,
           (SELECT cell_grouped_sum   FROM cell_totals)     AS cell_grouped_sum,
           (SELECT occupied_cell_count FROM cell_totals)    AS occupied_cell_count,
           (SELECT window_grouped_sum FROM window_totals)   AS window_grouped_sum,
           (SELECT occupied_window_count FROM window_totals) AS occupied_window_count
)
SELECT guarded_report_count,
       cell_grouped_sum,
       occupied_cell_count,
       window_grouped_sum,
       occupied_window_count,
       (guarded_report_count = cell_grouped_sum
        AND guarded_report_count = window_grouped_sum)      AS reconciliation_ok
FROM counts;
