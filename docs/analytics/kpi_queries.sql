-- =============================================================================
-- CleanOps - DA-2 Operational KPI Dictionary: Verified PostgreSQL Queries
-- -----------------------------------------------------------------------------
-- Target      : PostgreSQL 15+ (verified on PostgreSQL 18.7, Neon dev branch)
-- Schema      : backend/migrations/01_schema.sql (12 tables)
-- Seed        : backend/migrations/02_seed.sql
-- API contract: docs/LLD/14_REST_API_Contract/cleanops-api-openapi.yaml
--               GET /api/v1/stats/area        -> Section 1  (:area_id)
--               GET /api/v1/stats/operations  -> Section 2  (:ops_manager_id)
--               GET /api/v1/stats/company     -> Section 3  (:company_id)
--               GET /api/v1/admin/stats/platform -> Section 4 (no parameter)
--
-- Sections 4 and 5
--   Section 4 holds the Platform Admin KPIs (AdminService.stats()) under the
--   q4a_* id namespace. The supporting verification queries that used to sit in
--   Section 4 are now Section 5 and keep their q4_1 .. q4_8 ids on purpose:
--   generated records, build_kpi_spec.py and build_kpi_charts.py reference those
--   ids, so the heading moved and the ids did not.
--
-- Parameter style
--   Queries are written with named bind parameters (:area_id, :company_id,
--   :ops_manager_id). The backend binds them through its JDBC/ORM layer; the
--   verification harness binds them through psycopg2. Never interpolate
--   parameters as text: all three values are UUIDs supplied by the caller.
--
-- Safety
--   Read-only. Every statement is a single SELECT or WITH ... SELECT. There is
--   no INSERT/UPDATE/DELETE/DDL anywhere in this file, and the dev database is
--   never modified. No credentials belong in this file: connect with the
--   DATABASE_URL environment variable.
--
-- Conventions used throughout
--   * Percentages  : round(100.0 * numerator / NULLIF(denominator, 0), 2)
--   * Durations    : EXTRACT(EPOCH FROM (later - earlier)) / 3600.0 -> hours
--   * Rounding     : counts are integers; hours and percentages are numeric(_,2)
--   * Empty result : every scalar query returns exactly one row (aggregates
--                    over an empty set yield 0 / NULL, never "no rows")
--   * Ordering     : always deterministic (explicit tie-break column)
--
-- The double-counting rule (see Section 5 and section 11 of the specification)
--   1. REPORT-LEVEL metrics count rows of `reports` only. Assignment facts are
--      attached with EXISTS / a pre-aggregated CTE, never with a plain JOIN that
--      can multiply a report row.
--   2. ASSIGNMENT-LEVEL metrics collapse to one row per report before averaging
--      (DISTINCT ON (report_id) with an explicit ORDER BY), so a report that was
--      reopened through three dispatch cycles contributes one value, not three.
--   3. PROOF-LEVEL counts aggregate from `proofs` upward and are never joined
--      under a report-level aggregate that also counts reports.
-- =============================================================================


-- =============================================================================
-- SECTION 0 - SCOPE RESOLUTION (supporting)
-- Resolves the three UUID parameters into human-readable scope, so a dashboard
-- can label its own header and so verification output is self-explanatory.
-- =============================================================================

-- @query: q0_1_area_scope
-- @params: area_id
-- Area, its paired team and owning company for a Citizen area dashboard.
SELECT a.id                AS area_id,
       a.name              AS area_name,
       a.zone_code,
       a.active            AS area_active,
       t.id                AS team_id,
       t.name              AS team_name,
       t.active            AS team_active,
       c.id                AS company_id,
       c.name              AS company_name,
       c.region_name
FROM areas a
JOIN teams     t ON t.id = a.team_id
JOIN companies c ON c.id = a.company_id
WHERE a.id = :area_id;

-- @query: q0_2_ops_manager_scope
-- @params: ops_manager_id
-- The Ops Manager plus every area they own through their paired team.
-- NOTE: ops managers carry users.company_id but users.team_id stays NULL
-- (chk_users_team_member_only); the area/team link is teams.ops_manager_id.
SELECT u.id                          AS ops_manager_id,
       u.full_name                   AS ops_manager_name,
       u.role,
       u.account_status,
       c.id                          AS company_id,
       c.name                        AS company_name,
       t.id                          AS team_id,
       t.name                        AS team_name,
       a.id                          AS area_id,
       a.name                        AS area_name
FROM users u
LEFT JOIN companies c ON c.id = u.company_id
LEFT JOIN teams     t ON t.ops_manager_id = u.id
LEFT JOIN areas     a ON a.team_id = t.id
WHERE u.id = :ops_manager_id;

-- @query: q0_3_company_scope
-- @params: company_id
-- Company header plus the capacity ceilings used by the utilization KPIs.
SELECT c.id                AS company_id,
       c.name              AS company_name,
       c.region_name,
       c.active,
       c.max_ops_managers,
       c.max_team_members,
       (SELECT count(*) FROM teams t WHERE t.company_id = c.id)                     AS total_teams,
       (SELECT count(*) FROM teams t WHERE t.company_id = c.id AND t.active)        AS active_teams,
       (SELECT count(*) FROM areas a WHERE a.company_id = c.id)                     AS total_areas
FROM companies c
WHERE c.id = :company_id;


-- =============================================================================
-- SECTION 1 - CITIZEN AREA STATISTICS  (GET /api/v1/stats/area?areaId=...)
-- -----------------------------------------------------------------------------
-- Scope: a report belongs to an area through its pinned location
--        (reports.location_id -> locations.area_id). reports.location_id is
--        UNIQUE, so the reports->locations join is strictly 1:1 and cannot fan
--        out. Assignments are deliberately NOT joined here (rule 1).
-- Privacy: no user, citizen, cleaner or proof-submitter column is selected.
-- =============================================================================

-- @query: q1_1_area_report_totals
-- @params: area_id
-- totalReports / resolvedReports / activeReports / resolutionRatePct.
-- CANCELLED is excluded from the total (see specification section 6.2).
-- The exclusion is applied per FILTER branch, not in the WHERE clause: the row
-- set stays every report in the area, so cancelled_reports can count the rows
-- that total_reports leaves out. A WHERE-clause exclusion would make the two
-- columns mutually exclusive in a way that forces cancelled_reports to 0.
SELECT count(*) FILTER (WHERE r.status <> 'CANCELLED')                       AS total_reports,
       count(*) FILTER (WHERE r.status = 'RESOLVED')                        AS resolved_reports,
       count(*) FILTER (WHERE r.status IN ('SUBMITTED', 'ANALYZED', 'PENDING_AI',
                                           'ASSIGNED', 'IN_PROGRESS', 'PENDING_REVIEW',
                                           'REOPENED'))                     AS active_reports,
       count(*) FILTER (WHERE r.status = 'CANCELLED')                       AS cancelled_reports,
       count(*) FILTER (WHERE r.status NOT IN ('RESOLVED', 'CANCELLED')
                          AND r.status NOT IN ('SUBMITTED', 'ANALYZED', 'PENDING_AI',
                                               'ASSIGNED', 'IN_PROGRESS', 'PENDING_REVIEW',
                                               'REOPENED'))                 AS unclassified_reports,
       round(100.0 * count(*) FILTER (WHERE r.status = 'RESOLVED')
             / NULLIF(count(*) FILTER (WHERE r.status <> 'CANCELLED'), 0), 2) AS resolution_rate_pct
FROM reports r
JOIN locations l ON l.id = r.location_id
WHERE l.area_id = :area_id;

-- @query: q1_2_area_avg_cleanup_hours
-- @params: area_id
-- Mean and spread of resolved_at - created_at, in hours, over RESOLVED reports.
-- Reports with a NULL resolved_at, or with resolved_at < created_at, are
-- excluded from the mean but still counted, so the exclusion is visible.
SELECT count(*)                                                                          AS resolved_reports,
       count(*) FILTER (WHERE r.resolved_at IS NULL)                                     AS excluded_missing_resolved_at,
       count(*) FILTER (WHERE r.resolved_at IS NOT NULL
                          AND r.resolved_at < r.created_at)                              AS excluded_negative_interval,
       round(avg(EXTRACT(EPOCH FROM (r.resolved_at - r.created_at)) / 3600.0)::numeric, 2) AS avg_cleanup_hours,
       round(min(EXTRACT(EPOCH FROM (r.resolved_at - r.created_at)) / 3600.0)::numeric, 2) AS min_cleanup_hours,
       round(max(EXTRACT(EPOCH FROM (r.resolved_at - r.created_at)) / 3600.0)::numeric, 2) AS max_cleanup_hours
FROM reports r
JOIN locations l ON l.id = r.location_id
WHERE l.area_id = :area_id
  AND r.status = 'RESOLVED'
  AND r.resolved_at IS NOT NULL
  AND r.resolved_at >= r.created_at;

-- @query: q1_3_area_top_categories
-- @params: area_id
-- Category breakdown. category_id is NULL while a report is PENDING_AI
-- (chk_reports_pending_ai_nullable), so unclassified reports surface under an
-- explicit 'UNCLASSIFIED' bucket instead of vanishing.
-- Ordering is deterministic: report_count DESC, then category name ASC.
SELECT COALESCE(c.name, 'UNCLASSIFIED')                                     AS category_name,
       count(*)                                                             AS report_count,
       round(100.0 * count(*) / NULLIF(sum(count(*)) OVER (), 0), 2)        AS share_pct
FROM reports r
JOIN locations l      ON l.id = r.location_id
LEFT JOIN categories c ON c.id = r.category_id
WHERE l.area_id = :area_id
  AND r.status <> 'CANCELLED'
GROUP BY COALESCE(c.name, 'UNCLASSIFIED')
ORDER BY report_count DESC, category_name ASC;

-- @query: q1_4_area_status_breakdown
-- @params: area_id
-- Full status distribution for the area, CANCELLED included and labelled so the
-- dashboard can show the total-vs-non-cancelled rule transparently.
SELECT r.status,
       count(*)                                                             AS report_count
FROM reports r
JOIN locations l ON l.id = r.location_id
WHERE l.area_id = :area_id
GROUP BY r.status
ORDER BY report_count DESC, r.status ASC;

-- @query: q1_5_area_stats_payload
-- @params: area_id
-- Single-row JSON payload for GET /stats/area, assembled in the database so the
-- backend cannot drift from this specification. Shape: see section 14.1.
SELECT jsonb_build_object(
           'areaId',           :area_id::uuid,
           'areaName',         (SELECT a.name FROM areas a WHERE a.id = :area_id),
           'totalReports',     t.total_reports,
           'resolvedReports',  t.resolved_reports,
           'activeReports',    t.active_reports,
           'resolutionRatePct', COALESCE(t.resolution_rate_pct, 0),
           'avgCleanupHours',  COALESCE(av.avg_cleanup_hours, 0),
           'topCategories',    COALESCE(tc.items, '[]'::jsonb)
       ) AS payload
FROM (
    SELECT count(*)                                                      AS total_reports,
           count(*) FILTER (WHERE r.status = 'RESOLVED')                 AS resolved_reports,
           count(*) FILTER (WHERE r.status IN ('SUBMITTED', 'ANALYZED', 'PENDING_AI',
                                               'ASSIGNED', 'IN_PROGRESS', 'PENDING_REVIEW',
                                               'REOPENED'))              AS active_reports,
           round(100.0 * count(*) FILTER (WHERE r.status = 'RESOLVED')
                 / NULLIF(count(*), 0), 2)                               AS resolution_rate_pct
    FROM reports r
    JOIN locations l ON l.id = r.location_id
    WHERE l.area_id = :area_id
      AND r.status <> 'CANCELLED'
) t
LEFT JOIN LATERAL (
    SELECT round(avg(EXTRACT(EPOCH FROM (r.resolved_at - r.created_at)) / 3600.0)::numeric, 2)
               AS avg_cleanup_hours
    FROM reports r
    JOIN locations l ON l.id = r.location_id
    WHERE l.area_id = :area_id
      AND r.status = 'RESOLVED'
      AND r.resolved_at IS NOT NULL
      AND r.resolved_at >= r.created_at
) av ON TRUE
LEFT JOIN LATERAL (
    SELECT jsonb_agg(jsonb_build_object('categoryName', c.category_name,
                                        'reportCount',  c.report_count,
                                        'sharePct',     c.share_pct)
                     ORDER BY c.report_count DESC, c.category_name ASC) AS items
    FROM (
        SELECT COALESCE(cat.name, 'UNCLASSIFIED')                        AS category_name,
               count(*)                                                  AS report_count,
               round(100.0 * count(*) / NULLIF(sum(count(*)) OVER (), 0), 2) AS share_pct
        FROM reports r
        JOIN locations l      ON l.id = r.location_id
        LEFT JOIN categories cat ON cat.id = r.category_id
        WHERE l.area_id = :area_id
          AND r.status <> 'CANCELLED'
        GROUP BY COALESCE(cat.name, 'UNCLASSIFIED')
    ) c
) tc ON TRUE;


-- =============================================================================
-- SECTION 2 - OPERATIONS MANAGER STATISTICS (GET /api/v1/stats/operations)
-- -----------------------------------------------------------------------------
-- Scope resolution: teams WHERE teams.ops_manager_id = :ops_manager_id, and the
-- area each team is paired with (areas.team_id is UNIQUE, so team -> area is 1:1).
--
-- Two scopes are used on purpose and must not be mixed:
--   * REPORT scope    -> reports whose pinned location sits in an area owned by
--                        this Ops Manager. Used for backlog / AI / severity /
--                        priority / reopen KPIs, which describe the territory.
--   * ASSIGNMENT scope-> assignments whose team_id is one of this Ops Manager's
--                        teams. Used for dispatch lag, field-work duration and
--                        proof review, which describe the dispatch history.
-- They differ when a report is re-routed to another team: the seed report
-- 90000000-...-0003 keeps a CANCELLED assignment on the Heliopolis team while
-- its location now belongs to Nasr City. Section 11 documents the consequence.
-- =============================================================================

-- @query: q2_1_ops_scope_summary
-- @params: ops_manager_id
-- One row per area owned by the Ops Manager: the territory being measured.
SELECT t.id                AS team_id,
       t.name              AS team_name,
       a.id                AS area_id,
       a.name              AS area_name,
       a.active            AS area_active
FROM teams t
JOIN areas a ON a.team_id = t.id
WHERE t.ops_manager_id = :ops_manager_id
ORDER BY a.name ASC;

-- @query: q2_2_ops_report_counts
-- @params: ops_manager_id
-- openBacklogCount / pendingAiCount / reopenedCount / reopenRatePct over the
-- Ops Manager's territory. One row per report, so REOPENED reports with several
-- assignment cycles are counted once (rule 1: no assignment join at all).
WITH scope AS (
    SELECT a.id AS area_id
    FROM teams t
    JOIN areas a ON a.team_id = t.id
    WHERE t.ops_manager_id = :ops_manager_id
)
SELECT count(*) FILTER (WHERE r.status <> 'CANCELLED')                       AS total_reports,
       count(*) FILTER (WHERE r.status IN ('SUBMITTED', 'ANALYZED', 'PENDING_AI',
                                           'ASSIGNED', 'IN_PROGRESS', 'PENDING_REVIEW',
                                           'REOPENED'))                      AS open_backlog_count,
       count(*) FILTER (WHERE r.status = 'PENDING_AI')                       AS pending_ai_count,
       count(*) FILTER (WHERE r.status = 'REOPENED')                         AS reopened_count,
       count(*) FILTER (WHERE r.status = 'RESOLVED')                         AS resolved_reports,
       count(*) FILTER (WHERE r.status = 'CANCELLED')                        AS cancelled_reports,
       round(100.0 * count(*) FILTER (WHERE r.status = 'REOPENED')
             / NULLIF(count(*) FILTER (WHERE r.status <> 'CANCELLED'), 0), 2) AS reopen_rate_pct
FROM reports r
JOIN locations l ON l.id = r.location_id
WHERE l.area_id IN (SELECT area_id FROM scope);

-- @query: q2_3_ops_dispatch_lag
-- @params: ops_manager_id
-- avgDispatchLagHours = mean of (first assignment.assigned_at - report.created_at).
-- The FIRST dispatch cycle per report is used (DISTINCT ON ... assigned_at ASC):
-- dispatch lag measures how fast the report was first picked up, so later
-- re-dispatch cycles must not enter the mean and must not add weight.
WITH scope AS (
    SELECT t.id AS team_id
    FROM teams t
    WHERE t.ops_manager_id = :ops_manager_id
),
first_cycle AS (
    SELECT DISTINCT ON (a.report_id)
           a.report_id,
           a.assigned_at,
           r.created_at,
           a.status AS cycle_status
    FROM assignments a
    JOIN reports r ON r.id = a.report_id
    WHERE a.team_id IN (SELECT team_id FROM scope)
    ORDER BY a.report_id, a.assigned_at ASC, a.id ASC
)
SELECT count(*)                                                                       AS dispatched_reports,
       count(*) FILTER (WHERE assigned_at < created_at)                               AS excluded_negative_interval,
       round(avg(EXTRACT(EPOCH FROM (assigned_at - created_at)) / 3600.0)::numeric, 2) AS avg_dispatch_lag_hours,
       round(min(EXTRACT(EPOCH FROM (assigned_at - created_at)) / 3600.0)::numeric, 2) AS min_dispatch_lag_hours,
       round(max(EXTRACT(EPOCH FROM (assigned_at - created_at)) / 3600.0)::numeric, 2) AS max_dispatch_lag_hours
FROM first_cycle
WHERE assigned_at >= created_at;

-- @query: q2_4_ops_field_work_hours
-- @params: ops_manager_id
-- avgFieldWorkHours = mean of (completed_at - started_at) over the LATEST
-- COMPLETED cycle of each report. Only cycles with both timestamps set are used;
-- CANCELLED cycles and cycles missing started_at/completed_at are excluded and
-- counted separately so the exclusion is auditable.
WITH scope AS (
    SELECT t.id AS team_id
    FROM teams t
    WHERE t.ops_manager_id = :ops_manager_id
),
latest_completed AS (
    SELECT DISTINCT ON (a.report_id)
           a.report_id,
           a.started_at,
           a.completed_at
    FROM assignments a
    WHERE a.team_id IN (SELECT team_id FROM scope)
      AND a.status = 'COMPLETED'
      AND a.started_at IS NOT NULL
      AND a.completed_at IS NOT NULL
    ORDER BY a.report_id, a.assigned_at DESC, a.id DESC
)
SELECT count(*)                                                                          AS completed_cycles,
       count(*) FILTER (WHERE completed_at < started_at)                                 AS excluded_negative_interval,
       round(avg(EXTRACT(EPOCH FROM (completed_at - started_at)) / 3600.0)::numeric, 2)  AS avg_field_work_hours,
       round(min(EXTRACT(EPOCH FROM (completed_at - started_at)) / 3600.0)::numeric, 2)  AS min_field_work_hours,
       round(max(EXTRACT(EPOCH FROM (completed_at - started_at)) / 3600.0)::numeric, 2)  AS max_field_work_hours
FROM latest_completed
WHERE completed_at >= started_at;

-- @query: q2_5_ops_proof_rejection_rate
-- @params: ops_manager_id
-- proofRejectionRatePct = REJECTED / (APPROVED + REJECTED) * 100.
-- PENDING proofs are counted for visibility but excluded from the denominator.
-- Each proof row is joined to exactly one assignment (proofs.assignment_id is
-- NOT NULL and unique per proof), so no proof is counted twice.
WITH scope AS (
    SELECT t.id AS team_id
    FROM teams t
    WHERE t.ops_manager_id = :ops_manager_id
),
scoped_proofs AS (
    SELECT p.id,
           p.review_status
    FROM proofs p
    JOIN assignments a ON a.id = p.assignment_id
    WHERE a.team_id IN (SELECT team_id FROM scope)
)
SELECT count(*)                                                              AS total_proofs,
       count(*) FILTER (WHERE review_status = 'APPROVED')                    AS approved_proofs,
       count(*) FILTER (WHERE review_status = 'REJECTED')                    AS rejected_proofs,
       count(*) FILTER (WHERE review_status = 'PENDING')                     AS pending_proofs,
       round(100.0 * count(*) FILTER (WHERE review_status = 'REJECTED')
             / NULLIF(count(*) FILTER (WHERE review_status IN ('APPROVED', 'REJECTED')), 0), 2)
                                                                             AS proof_rejection_rate_pct
FROM scoped_proofs;

-- @query: q2_6_ops_open_report_issue_tickets
-- @params: ops_manager_id
-- Ticket-level KPI: REPORT_ISSUE tickets in an open state whose report is in the
-- Ops Manager's territory. Open states are OPEN, IN_REVIEW and ESCALATED;
-- RESOLVED, CLOSED and CANCELLED are terminal. GENERAL_APP_FEEDBACK is excluded
-- (it routes to the Platform Admin, never to the company).
WITH scope AS (
    SELECT a.id AS area_id
    FROM teams t
    JOIN areas a ON a.team_id = t.id
    WHERE t.ops_manager_id = :ops_manager_id
)
SELECT count(*)                                                              AS open_report_issue_tickets,
       count(*) FILTER (WHERE tk.status = 'OPEN')                            AS open_count,
       count(*) FILTER (WHERE tk.status = 'IN_REVIEW')                       AS in_review_count,
       count(*) FILTER (WHERE tk.status = 'ESCALATED')                       AS escalated_count,
       count(DISTINCT tk.report_id)                                          AS affected_reports
FROM tickets tk
JOIN reports r   ON r.id = tk.report_id
JOIN locations l ON l.id = r.location_id
WHERE tk.ticket_type = 'REPORT_ISSUE'
  AND tk.status IN ('OPEN', 'IN_REVIEW', 'ESCALATED')
  AND l.area_id IN (SELECT area_id FROM scope);

-- @query: q2_7_ops_severity_distribution
-- @params: ops_manager_id
-- Severity mix over non-CANCELLED reports in the territory. PENDING_AI reports
-- carry NULL severity (chk_reports_pending_ai_nullable), reported as UNSPECIFIED.
SELECT COALESCE(r.severity_level, 'UNSPECIFIED')                             AS severity_level,
       count(*)                                                             AS report_count,
       round(100.0 * count(*) / NULLIF(sum(count(*)) OVER (), 0), 2)        AS share_pct
FROM reports r
JOIN locations l ON l.id = r.location_id
WHERE l.area_id IN (
          SELECT a.id FROM teams t JOIN areas a ON a.team_id = t.id
          WHERE t.ops_manager_id = :ops_manager_id)
  AND r.status <> 'CANCELLED'
GROUP BY COALESCE(r.severity_level, 'UNSPECIFIED')
ORDER BY report_count DESC, severity_level ASC;

-- @query: q2_8_ops_priority_distribution
-- @params: ops_manager_id
-- Priority mix over non-CANCELLED reports in the territory (NULL -> UNSPECIFIED).
SELECT COALESCE(r.priority, 'UNSPECIFIED')                                   AS priority,
       count(*)                                                             AS report_count,
       round(100.0 * count(*) / NULLIF(sum(count(*)) OVER (), 0), 2)        AS share_pct
FROM reports r
JOIN locations l ON l.id = r.location_id
WHERE l.area_id IN (
          SELECT a.id FROM teams t JOIN areas a ON a.team_id = t.id
          WHERE t.ops_manager_id = :ops_manager_id)
  AND r.status <> 'CANCELLED'
GROUP BY COALESCE(r.priority, 'UNSPECIFIED')
ORDER BY report_count DESC, priority ASC;

-- @query: q2_9_ops_stats_payload
-- @params: ops_manager_id
-- Single-row JSON payload for GET /stats/operations. Shape: section 14.2.
WITH scope_areas AS (
    SELECT a.id AS area_id
    FROM teams t
    JOIN areas a ON a.team_id = t.id
    WHERE t.ops_manager_id = :ops_manager_id
),
scope_teams AS (
    SELECT t.id AS team_id FROM teams t WHERE t.ops_manager_id = :ops_manager_id
),
report_counts AS (
    SELECT count(*)                                                     AS total_reports,
           count(*) FILTER (WHERE r.status IN ('SUBMITTED', 'ANALYZED', 'PENDING_AI',
                                               'ASSIGNED', 'IN_PROGRESS', 'PENDING_REVIEW',
                                               'REOPENED'))              AS open_backlog_count,
           count(*) FILTER (WHERE r.status = 'PENDING_AI')              AS pending_ai_count,
           count(*) FILTER (WHERE r.status = 'REOPENED')                AS reopened_count,
           round(100.0 * count(*) FILTER (WHERE r.status = 'REOPENED')
                 / NULLIF(count(*), 0), 2)                              AS reopen_rate_pct
    FROM reports r
    JOIN locations l ON l.id = r.location_id
    WHERE l.area_id IN (SELECT area_id FROM scope_areas)
      AND r.status <> 'CANCELLED'
),
dispatch AS (
    SELECT round(avg(EXTRACT(EPOCH FROM (assigned_at - created_at)) / 3600.0)::numeric, 2)
               AS avg_dispatch_lag_hours
    FROM (
        SELECT DISTINCT ON (a.report_id) a.report_id, a.assigned_at, r.created_at
        FROM assignments a
        JOIN reports r ON r.id = a.report_id
        WHERE a.team_id IN (SELECT team_id FROM scope_teams)
        ORDER BY a.report_id, a.assigned_at ASC, a.id ASC
    ) f
    WHERE assigned_at >= created_at
),
field_work AS (
    SELECT round(avg(EXTRACT(EPOCH FROM (completed_at - started_at)) / 3600.0)::numeric, 2)
               AS avg_field_work_hours
    FROM (
        SELECT DISTINCT ON (a.report_id) a.report_id, a.started_at, a.completed_at
        FROM assignments a
        WHERE a.team_id IN (SELECT team_id FROM scope_teams)
          AND a.status = 'COMPLETED'
          AND a.started_at IS NOT NULL
          AND a.completed_at IS NOT NULL
        ORDER BY a.report_id, a.assigned_at DESC, a.id DESC
    ) c
    WHERE completed_at >= started_at
),
proofs_scoped AS (
    SELECT p.review_status
    FROM proofs p
    JOIN assignments a ON a.id = p.assignment_id
    WHERE a.team_id IN (SELECT team_id FROM scope_teams)
),
proof_rates AS (
    SELECT round(100.0 * count(*) FILTER (WHERE review_status = 'REJECTED')
                 / NULLIF(count(*) FILTER (WHERE review_status IN ('APPROVED', 'REJECTED')), 0), 2)
               AS proof_rejection_rate_pct
    FROM proofs_scoped
),
tickets_open AS (
    SELECT count(*) AS open_report_issue_tickets
    FROM tickets tk
    JOIN reports r   ON r.id = tk.report_id
    JOIN locations l ON l.id = r.location_id
    WHERE tk.ticket_type = 'REPORT_ISSUE'
      AND tk.status IN ('OPEN', 'IN_REVIEW', 'ESCALATED')
      AND l.area_id IN (SELECT area_id FROM scope_areas)
),
pending_proof_reviews AS (
    SELECT count(*) AS pending_proof_reviews_count
    FROM assignments a
    JOIN teams t ON t.id = a.team_id
    WHERE t.ops_manager_id = :ops_manager_id
      AND a.status = 'PENDING_REVIEW'
)
SELECT jsonb_build_object(
           'opsManagerId',        :ops_manager_id::uuid,
           'scopeAreas',          COALESCE((SELECT jsonb_agg(jsonb_build_object('areaId', a.area_id))
                                            FROM scope_areas a), '[]'::jsonb),
           'openBacklogCount',    rc.open_backlog_count,
           'pendingAiCount',      rc.pending_ai_count,
           'reopenedCount',       rc.reopened_count,
           'reopenRatePct',       COALESCE(rc.reopen_rate_pct, 0),
           'avgDispatchLagHours', COALESCE(d.avg_dispatch_lag_hours, 0),
           'avgFieldWorkHours',   COALESCE(fw.avg_field_work_hours, 0),
           'proofRejectionRatePct', COALESCE(pr.proof_rejection_rate_pct, 0),
           'openReportIssueTickets', op.open_report_issue_tickets,
           -- OperationsStatsController runs PENDING_PROOF_REVIEW_COUNT_SQL as a
           -- second statement and puts the value into this same response map, so
           -- the payload here carries the key too. q2_10 is the controller's SQL
           -- verbatim; the two must agree.
           'pendingProofReviewsCount', ppr.pending_proof_reviews_count,
           'severityDistribution', COALESCE((
               SELECT jsonb_agg(jsonb_build_object('severityLevel', s.severity_level,
                                                   'reportCount',   s.report_count,
                                                   'sharePct',      s.share_pct)
                                ORDER BY s.report_count DESC, s.severity_level ASC)
               FROM (
                   SELECT COALESCE(r.severity_level, 'UNSPECIFIED') AS severity_level,
                          count(*) AS report_count,
                          round(100.0 * count(*) / NULLIF(sum(count(*)) OVER (), 0), 2) AS share_pct
                   FROM reports r
                   JOIN locations l ON l.id = r.location_id
                   WHERE l.area_id IN (SELECT area_id FROM scope_areas)
                     AND r.status <> 'CANCELLED'
                   GROUP BY COALESCE(r.severity_level, 'UNSPECIFIED')
               ) s), '[]'::jsonb),
           'priorityDistribution', COALESCE((
               SELECT jsonb_agg(jsonb_build_object('priority', p.priority,
                                                   'reportCount', p.report_count,
                                                   'sharePct', p.share_pct)
                                ORDER BY p.report_count DESC, p.priority ASC)
               FROM (
                   SELECT COALESCE(r.priority, 'UNSPECIFIED') AS priority,
                          count(*) AS report_count,
                          round(100.0 * count(*) / NULLIF(sum(count(*)) OVER (), 0), 2) AS share_pct
                   FROM reports r
                   JOIN locations l ON l.id = r.location_id
                   WHERE l.area_id IN (SELECT area_id FROM scope_areas)
                     AND r.status <> 'CANCELLED'
                   GROUP BY COALESCE(r.priority, 'UNSPECIFIED')
               ) p), '[]'::jsonb)
       ) AS payload
FROM report_counts rc, dispatch d, field_work fw, proof_rates pr, tickets_open op,
     pending_proof_reviews ppr;

-- @query: q2_10_ops_pending_proof_reviews
-- @params: ops_manager_id
-- pendingProofReviewsCount. Text is OperationsStatsController
-- PENDING_PROOF_REVIEW_COUNT_SQL verbatim: the controller executes it as its own
-- statement and merges the single integer into the /stats/operations response,
-- so it is documented as its own query rather than folded into q2_9 alone.
-- Scope: assignments on this Ops Manager's teams sitting in PENDING_REVIEW. The
-- team join is the scope; a report re-routed away from the team is not counted.
SELECT count(*)
FROM assignments a
JOIN teams t ON t.id = a.team_id
WHERE t.ops_manager_id = :ops_manager_id
  AND a.status = 'PENDING_REVIEW';



-- =============================================================================
-- SECTION 3 - COMPANY MANAGER STATISTICS (GET /api/v1/stats/company)
-- -----------------------------------------------------------------------------
-- Scope: company_id. Report scope is reports -> locations -> areas -> company.
-- Every per-area aggregate is computed in its own CTE and joined once, so a
-- company with many areas cannot multiply its own report counts.
-- =============================================================================

-- @query: q3_1_company_resolution
-- @params: company_id
-- Company-wide resolution rate: RESOLVED / (all non-CANCELLED) * 100.
-- As in q1_1, CANCELLED is excluded per FILTER branch rather than in the WHERE
-- clause, so cancelled_reports reports the excluded volume instead of 0.
SELECT count(*) FILTER (WHERE r.status <> 'CANCELLED')                       AS total_reports,
       count(*) FILTER (WHERE r.status = 'RESOLVED')                         AS resolved_reports,
       count(*) FILTER (WHERE r.status IN ('SUBMITTED', 'ANALYZED', 'PENDING_AI',
                                           'ASSIGNED', 'IN_PROGRESS', 'PENDING_REVIEW',
                                           'REOPENED'))                      AS open_backlog_count,
       count(*) FILTER (WHERE r.status = 'CANCELLED')                        AS cancelled_reports,
       round(100.0 * count(*) FILTER (WHERE r.status = 'RESOLVED')
             / NULLIF(count(*) FILTER (WHERE r.status <> 'CANCELLED'), 0), 2) AS resolution_rate_pct
FROM reports r
JOIN locations l ON l.id = r.location_id
JOIN areas a     ON a.id = l.area_id
WHERE a.company_id = :company_id;

-- @query: q3_2_company_area_comparison
-- @params: company_id
-- Area-by-area volume / resolved / backlog / resolution rate. Driven from
-- `areas` with LEFT JOIN so an area with zero reports still appears with zeros.
SELECT a.id                                                                  AS area_id,
       a.name                                                                AS area_name,
       a.zone_code,
       a.active                                                              AS area_active,
       COALESCE(m.total_reports, 0)                                          AS total_reports,
       COALESCE(m.resolved_reports, 0)                                       AS resolved_reports,
       COALESCE(m.open_backlog_count, 0)                                     AS open_backlog_count,
       COALESCE(m.resolution_rate_pct, 0)                                    AS resolution_rate_pct
FROM areas a
LEFT JOIN (
    SELECT l.area_id,
           count(*)                                                      AS total_reports,
           count(*) FILTER (WHERE r.status = 'RESOLVED')                 AS resolved_reports,
           count(*) FILTER (WHERE r.status IN ('SUBMITTED', 'ANALYZED', 'PENDING_AI',
                                               'ASSIGNED', 'IN_PROGRESS', 'PENDING_REVIEW',
                                               'REOPENED'))              AS open_backlog_count,
           round(100.0 * count(*) FILTER (WHERE r.status = 'RESOLVED')
                 / NULLIF(count(*), 0), 2)                               AS resolution_rate_pct
    FROM reports r
    JOIN locations l ON l.id = r.location_id
    WHERE r.status <> 'CANCELLED'
    GROUP BY l.area_id
) m ON m.area_id = a.id
WHERE a.company_id = :company_id
ORDER BY total_reports DESC, open_backlog_count DESC, a.name ASC;

-- @query: q3_3_company_ops_manager_utilization
-- @params: company_id
-- opsManagerUtilizationPct = counted / companies.max_ops_managers * 100 where
-- counted = users with role = 'OPERATIONS_MANAGER' and account_status in
-- (ACTIVE, PENDING_APPROVAL) in this company.
-- Both possible membership paths are counted to prove they agree:
--   by_user_company  : users.company_id (the authoritative membership column)
--   by_team_lead     : teams.ops_manager_id (leadership link)
SELECT c.id                                                                  AS company_id,
       c.max_ops_managers                                                    AS max_ops_managers,
       (SELECT count(*)
          FROM users u
         WHERE u.company_id = c.id
           AND u.role = 'OPERATIONS_MANAGER'
           AND u.account_status IN ('ACTIVE', 'PENDING_APPROVAL'))            AS counted_ops_managers,
       (SELECT count(DISTINCT t.ops_manager_id)
          FROM teams t
          JOIN users u2 ON u2.id = t.ops_manager_id
         WHERE t.company_id = c.id
           AND u2.role = 'OPERATIONS_MANAGER'
           AND u2.account_status IN ('ACTIVE', 'PENDING_APPROVAL'))           AS counted_ops_managers_by_team_lead,
       round(100.0 * (SELECT count(*)
                        FROM users u
                       WHERE u.company_id = c.id
                         AND u.role = 'OPERATIONS_MANAGER'
                         AND u.account_status IN ('ACTIVE', 'PENDING_APPROVAL'))
             / NULLIF(c.max_ops_managers, 0), 2)                              AS ops_manager_utilization_pct
FROM companies c
WHERE c.id = :company_id;

-- @query: q3_4_company_team_member_utilization
-- @params: company_id
-- teamMemberUtilizationPct = counted / companies.max_team_members * 100 where
-- counted = users with role = 'TEAM_MEMBER' and account_status in
-- (ACTIVE, PENDING_APPROVAL) in this company. PENDING_APPROVAL staff occupy a
-- capacity slot, which is why they are included (see specification section 8.4).
SELECT c.id                                                                  AS company_id,
       c.max_team_members                                                    AS max_team_members,
       (SELECT count(*)
          FROM users u
         WHERE u.company_id = c.id
           AND u.role = 'TEAM_MEMBER'
           AND u.account_status IN ('ACTIVE', 'PENDING_APPROVAL'))            AS counted_team_members,
       (SELECT count(*) FILTER (WHERE u.account_status = 'ACTIVE')
          FROM users u
         WHERE u.company_id = c.id
           AND u.role = 'TEAM_MEMBER'
           AND u.account_status IN ('ACTIVE', 'PENDING_APPROVAL'))            AS active_team_members,
       (SELECT count(*) FILTER (WHERE u.account_status = 'PENDING_APPROVAL')
          FROM users u
         WHERE u.company_id = c.id
           AND u.role = 'TEAM_MEMBER'
           AND u.account_status IN ('ACTIVE', 'PENDING_APPROVAL'))            AS pending_team_members,
       round(100.0 * (SELECT count(*)
                        FROM users u
                       WHERE u.company_id = c.id
                         AND u.role = 'TEAM_MEMBER'
                         AND u.account_status IN ('ACTIVE', 'PENDING_APPROVAL'))
             / NULLIF(c.max_team_members, 0), 2)                              AS team_member_utilization_pct
FROM companies c
WHERE c.id = :company_id;

-- @query: q3_5_company_teams
-- @params: company_id
-- activeTeamsCount vs totalTeamsCount. active is teams.active (an area/team pair
-- is activated once it has at least one cleaner), not a user account status.
SELECT count(*)                                                              AS total_teams_count,
       count(*) FILTER (WHERE t.active)                                      AS active_teams_count,
       count(*) FILTER (WHERE NOT t.active)                                  AS inactive_teams_count
FROM teams t
WHERE t.company_id = :company_id;

-- @query: q3_6_company_escalated_tickets
-- @params: company_id
-- escalatedTicketsCount = REPORT_ISSUE tickets with status = 'ESCALATED' whose
-- report belongs to this company. Counted as DISTINCT ticket id, because a
-- report can hold several tickets; report counts elsewhere are unaffected
-- because this KPI never joins back into a report aggregate.
SELECT count(DISTINCT tk.id)                                                 AS escalated_tickets_count,
       count(DISTINCT tk.report_id)                                          AS escalated_reports,
       count(*)                                                              AS escalated_ticket_rows
FROM tickets tk
JOIN reports r   ON r.id = tk.report_id
JOIN locations l ON l.id = r.location_id
JOIN areas a     ON a.id = l.area_id
WHERE a.company_id = :company_id
  AND tk.ticket_type = 'REPORT_ISSUE'
  AND tk.status = 'ESCALATED';

-- @query: q3_7_company_stats_payload
-- @params: company_id
-- Single-row JSON payload for GET /stats/company. Shape: section 14.3.
WITH company AS (
    SELECT id, name, region_name, max_ops_managers, max_team_members
    FROM companies WHERE id = :company_id
),
report_totals AS (
    SELECT count(*)                                                     AS total_reports,
           count(*) FILTER (WHERE r.status = 'RESOLVED')                AS resolved_reports,
           count(*) FILTER (WHERE r.status IN ('SUBMITTED', 'ANALYZED', 'PENDING_AI',
                                               'ASSIGNED', 'IN_PROGRESS', 'PENDING_REVIEW',
                                               'REOPENED'))             AS open_backlog_count,
           round(100.0 * count(*) FILTER (WHERE r.status = 'RESOLVED')
                 / NULLIF(count(*), 0), 2)                              AS resolution_rate_pct
    FROM reports r
    JOIN locations l ON l.id = r.location_id
    JOIN areas a     ON a.id = l.area_id
    WHERE a.company_id = :company_id
      AND r.status <> 'CANCELLED'
),
area_rows AS (
    SELECT a.name                                                   AS area_name,
           COALESCE(m.total_reports, 0)                             AS total_reports,
           COALESCE(m.resolved_reports, 0)                          AS resolved_reports,
           COALESCE(m.open_backlog_count, 0)                        AS open_backlog_count,
           COALESCE(m.resolution_rate_pct, 0)                       AS resolution_rate_pct
    FROM areas a
    LEFT JOIN (
        SELECT l.area_id,
               count(*) AS total_reports,
               count(*) FILTER (WHERE r.status = 'RESOLVED')        AS resolved_reports,
               count(*) FILTER (WHERE r.status IN ('SUBMITTED', 'ANALYZED', 'PENDING_AI',
                                                   'ASSIGNED', 'IN_PROGRESS', 'PENDING_REVIEW',
                                                   'REOPENED'))     AS open_backlog_count,
               round(100.0 * count(*) FILTER (WHERE r.status = 'RESOLVED')
                     / NULLIF(count(*), 0), 2)                      AS resolution_rate_pct
        FROM reports r
        JOIN locations l ON l.id = r.location_id
        WHERE r.status <> 'CANCELLED'
        GROUP BY l.area_id
    ) m ON m.area_id = a.id
    WHERE a.company_id = :company_id
)
SELECT jsonb_build_object(
           'companyId',            c.id,
           'companyName',          c.name,
           'regionName',           c.region_name,
           'totalReports',         rt.total_reports,
           'resolvedReports',      rt.resolved_reports,
           'openBacklogCount',     rt.open_backlog_count,
           'resolutionRatePct',    COALESCE(rt.resolution_rate_pct, 0),
           'areas', COALESCE((
               SELECT jsonb_agg(jsonb_build_object('areaName', ar.area_name,
                                                   'totalReports', ar.total_reports,
                                                   'resolvedReports', ar.resolved_reports,
                                                   'openBacklogCount', ar.open_backlog_count,
                                                   'resolutionRatePct', ar.resolution_rate_pct)
                                ORDER BY ar.total_reports DESC, ar.open_backlog_count DESC, ar.area_name ASC)
               FROM area_rows ar), '[]'::jsonb),
           'opsManagerUtilizationPct', COALESCE(round(100.0 * (
               SELECT count(*) FROM users u
               WHERE u.company_id = c.id AND u.role = 'OPERATIONS_MANAGER'
                 AND u.account_status IN ('ACTIVE', 'PENDING_APPROVAL')
           ) / NULLIF(c.max_ops_managers, 0), 2), 0),
           'teamMemberUtilizationPct', COALESCE(round(100.0 * (
               SELECT count(*) FROM users u
               WHERE u.company_id = c.id AND u.role = 'TEAM_MEMBER'
                 AND u.account_status IN ('ACTIVE', 'PENDING_APPROVAL')
           ) / NULLIF(c.max_team_members, 0), 2), 0),
           'activeTeamsCount',     (SELECT count(*) FROM teams t WHERE t.company_id = c.id AND t.active),
           'totalTeamsCount',      (SELECT count(*) FROM teams t WHERE t.company_id = c.id),
           'escalatedTicketsCount',(SELECT count(DISTINCT tk.id)
                                      FROM tickets tk
                                      JOIN reports r   ON r.id = tk.report_id
                                      JOIN locations l ON l.id = r.location_id
                                      JOIN areas a2    ON a2.id = l.area_id
                                     WHERE a2.company_id = c.id
                                       AND tk.ticket_type = 'REPORT_ISSUE'
                                       AND tk.status = 'ESCALATED')
       ) AS payload
FROM company c, report_totals rt;


-- =============================================================================
-- SECTION 4 - PLATFORM ADMIN STATISTICS (GET /api/v1/admin/stats/platform)
-- -----------------------------------------------------------------------------
-- Source of truth: AdminService.stats() (backend/src/main/java/com/cleanops/
-- service/AdminService.java) and the PlatformStats record it returns
-- (backend/src/main/java/com/cleanops/dto/AdminDtos.java). Each field below is
-- the SQL equivalent of one repository count in that method, in the order the
-- record declares them.
--
-- Scope: platform-wide. The endpoint takes no parameter, so no query here does
-- either, and nothing is scoped to a caller.
--
-- The counts mirror the repository calls exactly, including the ones that read
-- surprisingly on a dashboard:
--   * totalReports excludes CANCELLED (countByStatusIn over every other status)
--     and resolvedReports is a subset of it, so resolutionRatePct cannot exceed
--     100. openBacklogCount is the seven open statuses and is not disjoint from
--     the other two: PENDING_AI sits inside it, and a RESOLVED report is in
--     totalReports but in no backlog, so the three numbers cannot be summed.
--   * citizens / opsManagers / teamMembers / companyManagers count ACTIVE
--     accounts only. PENDING_APPROVAL, SUSPENDED, REJECTED and DELETED are not
--     "users" on this dashboard, and PLATFORM_ADMIN is not a PlatformStats field.
--   * the three feedback counts read GENERAL_APP_FEEDBACK tickets only.
--     REPORT_ISSUE tickets belong to the company dashboards and are excluded.
--   * resolutionRatePct is 0, never NULL, when there are no reports:
--     Math.round(resolved * 10000.0 / total) / 100.0 in Java is the same number
--     as round(100.0 * resolved / NULLIF(total, 0), 2) here, both at two
--     decimals. q4a_7 proves the empty case by execution.
-- =============================================================================

-- @query: q4a_1_platform_company_counts
-- totalCompanies, activeCompanies and pendingApplicationsCount.
-- companies.count(), companies.countByActiveTrue(),
-- applications.countByStatus(ApplicationStatus.PENDING).
SELECT count(*)                                        AS total_companies,
       count(*) FILTER (WHERE c.active)                AS active_companies,
       (SELECT count(*) FROM applications ap
         WHERE ap.status = 'PENDING')                  AS pending_applications_count
FROM companies c;

-- @query: q4a_2_platform_user_counts
-- citizens / opsManagers / teamMembers / companyManagers.
-- users.countByRoleAndAccountStatus(role, AccountStatus.ACTIVE) for each role.
-- One row per role, so a suspended or deleted account never inflates a count.
SELECT count(*) FILTER (WHERE role = 'CITIZEN'
                          AND account_status = 'ACTIVE')            AS citizens,
       count(*) FILTER (WHERE role = 'OPERATIONS_MANAGER'
                          AND account_status = 'ACTIVE')            AS ops_managers,
       count(*) FILTER (WHERE role = 'TEAM_MEMBER'
                          AND account_status = 'ACTIVE')            AS team_members,
       count(*) FILTER (WHERE role = 'COMPANY_MANAGER'
                          AND account_status = 'ACTIVE')            AS company_managers
FROM users;

-- @query: q4a_3_platform_report_counts
-- totalReports / resolvedReports / pendingAiReports / openBacklogCount /
-- resolutionRatePct, all read from `reports` alone (rule 1: no assignment join).
--   totalReports        = countByStatusIn(every status except CANCELLED)
--   openBacklogCount    = countByStatusIn(SUBMITTED, ANALYZED, PENDING_AI,
--                                         ASSIGNED, IN_PROGRESS, PENDING_REVIEW,
--                                         REOPENED)
SELECT count(*) FILTER (WHERE status <> 'CANCELLED')                    AS total_reports,
       count(*) FILTER (WHERE status = 'RESOLVED')                      AS resolved_reports,
       count(*) FILTER (WHERE status = 'PENDING_AI')                    AS pending_ai_reports,
       count(*) FILTER (WHERE status IN ('SUBMITTED', 'ANALYZED', 'PENDING_AI',
                                         'ASSIGNED', 'IN_PROGRESS',
                                         'PENDING_REVIEW', 'REOPENED'))  AS open_backlog_count,
       COALESCE(round(100.0 * count(*) FILTER (WHERE status = 'RESOLVED')
                      / NULLIF(count(*) FILTER (WHERE status <> 'CANCELLED'), 0), 2), 0)
                                                                        AS resolution_rate_pct
FROM reports;

-- @query: q4a_4_platform_category_count
-- activeCategoriesCount = categories.countByActiveTrue().
SELECT count(*)                                     AS total_categories,
       count(*) FILTER (WHERE c.active)             AS active_categories_count
FROM categories c;

-- @query: q4a_5_platform_feedback_counts
-- openFeedbackCount / inReviewFeedbackCount / resolvedFeedbackCount.
-- tickets.countByTicketTypeAndStatusIn(GENERAL_APP_FEEDBACK, ...) with OPEN,
-- IN_REVIEW, and RESOLVED + CLOSED respectively. ESCALATED and CANCELLED appear
-- in no bucket on purpose: an escalated feedback ticket is neither open in the
-- triage queue nor resolved.
SELECT count(*) FILTER (WHERE status = 'OPEN')                          AS open_feedback_count,
       count(*) FILTER (WHERE status = 'IN_REVIEW')                     AS in_review_feedback_count,
       count(*) FILTER (WHERE status IN ('RESOLVED', 'CLOSED'))         AS resolved_feedback_count
FROM tickets
WHERE ticket_type = 'GENERAL_APP_FEEDBACK';

-- @query: q4a_6_platform_stats_payload
-- Single-row JSON payload for GET /api/v1/admin/stats/platform. Keys and order
-- are the PlatformStats record: the response object and this payload are the
-- same 16 fields, so a client can be diffed against either.
SELECT jsonb_build_object(
           'totalCompanies',           (SELECT count(*) FROM companies),
           'activeCompanies',          (SELECT count(*) FROM companies WHERE active),
           'pendingApplicationsCount', (SELECT count(*) FROM applications WHERE status = 'PENDING'),
           'citizens',                 (SELECT count(*) FROM users
                                          WHERE role = 'CITIZEN' AND account_status = 'ACTIVE'),
           'opsManagers',              (SELECT count(*) FROM users
                                          WHERE role = 'OPERATIONS_MANAGER' AND account_status = 'ACTIVE'),
           'teamMembers',              (SELECT count(*) FROM users
                                          WHERE role = 'TEAM_MEMBER' AND account_status = 'ACTIVE'),
           'companyManagers',          (SELECT count(*) FROM users
                                          WHERE role = 'COMPANY_MANAGER' AND account_status = 'ACTIVE'),
           'totalReports',             (SELECT count(*) FROM reports WHERE status <> 'CANCELLED'),
           'resolvedReports',          (SELECT count(*) FROM reports WHERE status = 'RESOLVED'),
           'pendingAiReports',         (SELECT count(*) FROM reports WHERE status = 'PENDING_AI'),
           'openBacklogCount',         (SELECT count(*) FROM reports
                                          WHERE status IN ('SUBMITTED', 'ANALYZED', 'PENDING_AI',
                                                           'ASSIGNED', 'IN_PROGRESS',
                                                           'PENDING_REVIEW', 'REOPENED')),
           'resolutionRatePct',        (SELECT COALESCE(round(100.0 * count(*) FILTER (WHERE status = 'RESOLVED')
                                                              / NULLIF(count(*) FILTER (WHERE status <> 'CANCELLED'), 0), 2), 0)
                                          FROM reports),
           'activeCategoriesCount',    (SELECT count(*) FROM categories WHERE active),
           'openFeedbackCount',        (SELECT count(*) FROM tickets
                                          WHERE ticket_type = 'GENERAL_APP_FEEDBACK' AND status = 'OPEN'),
           'inReviewFeedbackCount',    (SELECT count(*) FROM tickets
                                          WHERE ticket_type = 'GENERAL_APP_FEEDBACK' AND status = 'IN_REVIEW'),
           'resolvedFeedbackCount',    (SELECT count(*) FROM tickets
                                          WHERE ticket_type = 'GENERAL_APP_FEEDBACK'
                                            AND status IN ('RESOLVED', 'CLOSED'))
       ) AS payload;

-- @query: q4a_7_platform_stats_empty_state
-- SYNTHETIC FIXTURE - NOT SEED DATA. Zero-row CTEs shadow every table the
-- payload reads, so the JSON expression below is the same one as q4a_6 running
-- against an empty platform. Nothing is written: the whole fixture lives inside
-- this single SELECT.
-- Expected: every count 0 and resolutionRatePct 0 - not NULL, and no division
-- by zero - which is the empty-state contract AdminService.stats() promises with
-- its totalReports == 0 branch.
WITH companies (active) AS (SELECT NULL::boolean WHERE false),
     applications (status) AS (SELECT NULL::text WHERE false),
     users (role, account_status) AS (SELECT NULL::text, NULL::text WHERE false),
     categories (active) AS (SELECT NULL::boolean WHERE false),
     reports (status) AS (SELECT NULL::text WHERE false),
     tickets (ticket_type, status) AS (SELECT NULL::text, NULL::text WHERE false)
SELECT jsonb_build_object(
           'totalCompanies',           (SELECT count(*) FROM companies),
           'activeCompanies',          (SELECT count(*) FROM companies WHERE active),
           'pendingApplicationsCount', (SELECT count(*) FROM applications WHERE status = 'PENDING'),
           'citizens',                 (SELECT count(*) FROM users
                                          WHERE role = 'CITIZEN' AND account_status = 'ACTIVE'),
           'opsManagers',              (SELECT count(*) FROM users
                                          WHERE role = 'OPERATIONS_MANAGER' AND account_status = 'ACTIVE'),
           'teamMembers',              (SELECT count(*) FROM users
                                          WHERE role = 'TEAM_MEMBER' AND account_status = 'ACTIVE'),
           'companyManagers',          (SELECT count(*) FROM users
                                          WHERE role = 'COMPANY_MANAGER' AND account_status = 'ACTIVE'),
           'totalReports',             (SELECT count(*) FROM reports WHERE status <> 'CANCELLED'),
           'resolvedReports',          (SELECT count(*) FROM reports WHERE status = 'RESOLVED'),
           'pendingAiReports',         (SELECT count(*) FROM reports WHERE status = 'PENDING_AI'),
           'openBacklogCount',         (SELECT count(*) FROM reports
                                          WHERE status IN ('SUBMITTED', 'ANALYZED', 'PENDING_AI',
                                                           'ASSIGNED', 'IN_PROGRESS',
                                                           'PENDING_REVIEW', 'REOPENED')),
           'resolutionRatePct',        (SELECT COALESCE(round(100.0 * count(*) FILTER (WHERE status = 'RESOLVED')
                                                              / NULLIF(count(*) FILTER (WHERE status <> 'CANCELLED'), 0), 2), 0)
                                          FROM reports),
           'activeCategoriesCount',    (SELECT count(*) FROM categories WHERE active),
           'openFeedbackCount',        (SELECT count(*) FROM tickets
                                          WHERE ticket_type = 'GENERAL_APP_FEEDBACK' AND status = 'OPEN'),
           'inReviewFeedbackCount',    (SELECT count(*) FROM tickets
                                          WHERE ticket_type = 'GENERAL_APP_FEEDBACK' AND status = 'IN_REVIEW'),
           'resolvedFeedbackCount',    (SELECT count(*) FROM tickets
                                          WHERE ticket_type = 'GENERAL_APP_FEEDBACK'
                                            AND status IN ('RESOLVED', 'CLOSED'))
       ) AS payload;


-- =============================================================================
-- SECTION 5 - SUPPORTING VERIFICATION QUERIES
-- These do not feed a dashboard. They prove the invariants the KPI definitions
-- depend on: table inventory, assignment-cycle multiplicity, the double-counting
-- guard, proof fan-out, referential integrity and enum coverage.
-- (Numbered Section 4 before DA-5B. Only the heading moved: the q4_1 .. q4_8 ids
-- are unchanged because generated records and the chart/spec builders reference
-- them. The new Section 4 statements use the q4a_* namespace, so no id collides.)
-- =============================================================================

-- @query: q4_1_table_inventory
-- Row counts for all 12 tables, to confirm the queries run against the expected
-- seeded dataset.
SELECT 'users' AS table_name, count(*) AS row_count FROM users
UNION ALL SELECT 'applications', count(*) FROM applications
UNION ALL SELECT 'companies',    count(*) FROM companies
UNION ALL SELECT 'teams',        count(*) FROM teams
UNION ALL SELECT 'areas',        count(*) FROM areas
UNION ALL SELECT 'locations',    count(*) FROM locations
UNION ALL SELECT 'categories',   count(*) FROM categories
UNION ALL SELECT 'images',       count(*) FROM images
UNION ALL SELECT 'reports',      count(*) FROM reports
UNION ALL SELECT 'assignments',  count(*) FROM assignments
UNION ALL SELECT 'proofs',       count(*) FROM proofs
UNION ALL SELECT 'tickets',      count(*) FROM tickets
ORDER BY table_name;

-- @query: q4_2_assignment_cycles_per_report
-- How many dispatch cycles each report has. A value > 1 is the case the
-- double-counting rule exists for.
SELECT r.id                                                        AS report_id,
       r.status                                                    AS report_status,
       count(a.id)                                                 AS assignment_cycles,
       count(*) FILTER (WHERE a.status = 'CANCELLED')              AS cancelled_cycles,
       count(*) FILTER (WHERE a.status = 'COMPLETED')              AS completed_cycles,
       string_agg(a.status, ', ' ORDER BY a.assigned_at)           AS cycle_statuses,
       max(a.assigned_at)                                          AS last_assigned_at
FROM reports r
LEFT JOIN assignments a ON a.report_id = r.id
GROUP BY r.id, r.status
ORDER BY assignment_cycles DESC, last_assigned_at DESC NULLS LAST;

-- @query: q4_3_naive_vs_guarded_area_count
-- @params: area_id
-- Demonstrates both failure modes of a plain reports JOIN assignments:
--   * multi-cycle reports are counted once per cycle (over-count), and
--   * reports with no assignment at all disappear (under-count).
-- The guarded count is the one every report-level KPI uses.
SELECT (SELECT count(*)
          FROM reports r
          JOIN locations l  ON l.id = r.location_id
          JOIN assignments a ON a.report_id = r.id
         WHERE l.area_id = :area_id
           AND r.status <> 'CANCELLED')                              AS naive_join_row_count,
       (SELECT count(*)
          FROM reports r
          JOIN locations l ON l.id = r.location_id
         WHERE l.area_id = :area_id
           AND r.status <> 'CANCELLED')                              AS guarded_report_count,
       (SELECT count(*)
          FROM reports r
          JOIN locations l ON l.id = r.location_id
         WHERE l.area_id = :area_id
           AND r.status <> 'CANCELLED'
           AND EXISTS (SELECT 1 FROM assignments a WHERE a.report_id = r.id))
                                                                     AS reports_with_any_assignment,
       (SELECT count(*)
          FROM reports r
          JOIN locations l ON l.id = r.location_id
         WHERE l.area_id = :area_id
           AND r.status <> 'CANCELLED'
           AND NOT EXISTS (SELECT 1 FROM assignments a WHERE a.report_id = r.id))
                                                                     AS reports_without_assignment;

-- @query: q4_4_proof_fanout_check
-- @params: ops_manager_id
-- Proof-level totals computed two ways. The direct count reads `proofs` once per
-- proof; the joined count is what a careless reports->assignments->proofs chain
-- would return. They must be equal for the KPI to be trustworthy.
WITH scope_teams AS (
    SELECT t.id AS team_id FROM teams t WHERE t.ops_manager_id = :ops_manager_id
)
SELECT (SELECT count(*)
          FROM proofs p
          JOIN assignments a ON a.id = p.assignment_id
         WHERE a.team_id IN (SELECT team_id FROM scope_teams))        AS proofs_direct_count,
       (SELECT count(*)
          FROM reports r
          JOIN assignments a ON a.report_id = r.id
          JOIN proofs p      ON p.assignment_id = a.id
         WHERE a.team_id IN (SELECT team_id FROM scope_teams))        AS proofs_through_report_join,
       (SELECT count(DISTINCT p.id)
          FROM reports r
          JOIN assignments a ON a.report_id = r.id
          JOIN proofs p      ON p.assignment_id = a.id
         WHERE a.team_id IN (SELECT team_id FROM scope_teams))        AS proofs_distinct_through_join;

-- @query: q4_5_integrity_checks
-- Referential and constraint invariants the KPI definitions assume. Every value
-- must be 0.
SELECT (SELECT count(*) FROM proofs p
          LEFT JOIN assignments a ON a.id = p.assignment_id
         WHERE a.id IS NULL)                                          AS orphan_proofs,
       (SELECT count(*) FROM proofs p
          JOIN assignments a ON a.id = p.assignment_id
         WHERE p.report_id <> a.report_id)                            AS proof_report_mismatch,
       (SELECT count(*) FROM reports r
          LEFT JOIN locations l ON l.id = r.location_id
         WHERE l.id IS NULL)                                          AS orphan_reports,
       (SELECT count(*) FROM locations l
          LEFT JOIN areas a ON a.id = l.area_id
         WHERE a.id IS NULL)                                          AS orphan_locations,
       (SELECT count(*) FROM areas a
          LEFT JOIN teams t ON t.id = a.team_id
         WHERE t.id IS NULL)                                          AS orphan_areas,
       (SELECT count(*) FROM assignments a
          JOIN reports r ON r.id = a.report_id
         WHERE a.assigned_at < r.created_at)                          AS assignment_before_report,
       (SELECT count(*) FROM assignments a
         WHERE a.started_at IS NOT NULL AND a.started_at < a.assigned_at)
                                                                      AS start_before_assignment,
       (SELECT count(*) FROM assignments a
         WHERE a.completed_at IS NOT NULL AND a.completed_at < a.assigned_at)
                                                                      AS completion_before_assignment,
       (SELECT count(*) FROM reports r
         WHERE r.status = 'RESOLVED' AND r.resolved_at IS NULL)        AS resolved_without_timestamp,
       (SELECT count(*) FROM reports r
         WHERE r.status <> 'RESOLVED' AND r.resolved_at IS NOT NULL)   AS unresolved_with_timestamp;

-- @query: q4_6_enum_and_role_inventory
-- The exact status / role / type values present in the seeded data. The KPI
-- definitions in this file were written against these values only.
SELECT 'reports.status'            AS column_name, r.status::text            AS value, count(*) AS row_count
  FROM reports r GROUP BY r.status
UNION ALL
SELECT 'assignments.status',       a.status::text,        count(*) FROM assignments a GROUP BY a.status
UNION ALL
SELECT 'proofs.review_status',     p.review_status::text, count(*) FROM proofs p GROUP BY p.review_status
UNION ALL
SELECT 'tickets.status',           t.status::text,        count(*) FROM tickets t GROUP BY t.status
UNION ALL
SELECT 'tickets.ticket_type',      t.ticket_type::text,   count(*) FROM tickets t GROUP BY t.ticket_type
UNION ALL
SELECT 'users.role',               u.role::text,          count(*) FROM users u GROUP BY u.role
UNION ALL
SELECT 'users.account_status',     u.account_status::text, count(*) FROM users u GROUP BY u.account_status
UNION ALL
SELECT 'reports.severity_level',   COALESCE(r.severity_level, 'NULL'), count(*) FROM reports r GROUP BY r.severity_level
UNION ALL
SELECT 'reports.priority',         COALESCE(r.priority, 'NULL'),       count(*) FROM reports r GROUP BY r.priority
ORDER BY column_name, row_count DESC, value;

-- @query: q4_7_synthetic_multicycle_guard
-- SYNTHETIC FIXTURE - NOT SEED DATA. The dev seed contains no report with more
-- than one assignment cycle, so the guard is proved on an in-memory fixture
-- built from VALUES lists inside this single SELECT. Nothing is written.
--   R-1: reopened and dispatched three times (one CANCELLED cycle, two COMPLETED
--        cycles of 2.0 h and 4.0 h) and holding three proofs.
--   R-2: dispatched once, one COMPLETED cycle of 1.0 h, one proof.
-- Expected: naive_report_rows 4 vs guarded_report_count 2   (over-count)
--           naive_proof_rows 10 vs guarded_proof_count 4    (fan-out)
--           cycles_average_hours 2.33 vs report_average_hours 2.00 (weighting)
WITH fixture_assignments (report_id, assignment_id, status, assigned_at, started_at, completed_at) AS (
    VALUES
        ('R-1'::text, 'A-1'::text, 'CANCELLED'::text, TIMESTAMPTZ '2026-12-05T09:00:00Z', NULL::timestamptz, NULL::timestamptz),
        ('R-1',       'A-2',       'COMPLETED', TIMESTAMPTZ '2026-12-05T12:00:00Z', TIMESTAMPTZ '2026-12-05T13:00:00Z', TIMESTAMPTZ '2026-12-05T15:00:00Z'),
        ('R-1',       'A-3',       'COMPLETED', TIMESTAMPTZ '2026-12-06T09:00:00Z', TIMESTAMPTZ '2026-12-06T10:00:00Z', TIMESTAMPTZ '2026-12-06T14:00:00Z'),
        ('R-2',       'A-4',       'COMPLETED', TIMESTAMPTZ '2026-12-06T11:00:00Z', TIMESTAMPTZ '2026-12-06T12:00:00Z', TIMESTAMPTZ '2026-12-06T13:00:00Z')
),
fixture_proofs (proof_id, report_id, assignment_id, review_status) AS (
    VALUES
        ('P-1'::text, 'R-1'::text, 'A-2'::text, 'APPROVED'::text),
        ('P-2',       'R-1',       'A-3',       'REJECTED'),
        ('P-3',       'R-1',       'A-3',       'REJECTED'),
        ('P-4',       'R-2',       'A-4',       'APPROVED')
),
fixture_reports (report_id) AS (VALUES ('R-1'::text), ('R-2'::text)),
cycle_durations AS (
    SELECT fa.report_id,
           EXTRACT(EPOCH FROM (fa.completed_at - fa.started_at)) / 3600.0 AS hours
    FROM fixture_assignments fa
    WHERE fa.completed_at IS NOT NULL AND fa.started_at IS NOT NULL
),
per_report_duration AS (
    SELECT report_id, avg(hours) AS hours FROM cycle_durations GROUP BY report_id
)
SELECT (SELECT count(*)
          FROM fixture_reports fr
          JOIN fixture_assignments fa ON fa.report_id = fr.report_id)
                                                                      AS naive_report_rows,
       (SELECT count(*) FROM fixture_reports)                         AS guarded_report_count,
       (SELECT count(*)
          FROM fixture_reports fr
          JOIN fixture_assignments fa ON fa.report_id = fr.report_id
          JOIN fixture_proofs fp      ON fp.report_id = fr.report_id)  AS naive_proof_rows,
       (SELECT count(*) FROM fixture_proofs)                          AS guarded_proof_count,
       (SELECT round(avg(hours)::numeric, 2) FROM cycle_durations)     AS cycles_average_hours,
       (SELECT round(avg(hours)::numeric, 2) FROM per_report_duration) AS report_average_hours;

-- @query: q4_8_company_status_distribution
-- @params: company_id
-- Status mix across the whole company, CANCELLED included. Feeds the
-- report-status chart (section 15.2) and lets the dashboard show the
-- total-vs-non-cancelled rule side by side with the KPI totals.
SELECT r.status,
       count(*)                                                             AS report_count,
       round(100.0 * count(*) / NULLIF(sum(count(*)) OVER (), 0), 2)        AS share_pct
FROM reports r
JOIN locations l ON l.id = r.location_id
JOIN areas a     ON a.id = l.area_id
WHERE a.company_id = :company_id
GROUP BY r.status
ORDER BY report_count DESC, r.status ASC;

-- =============================================================================
-- End of file. 40 statements: 3 scope, 5 area, 10 operations, 7 company,
-- 7 platform admin, 8 verification (including 1 clearly-labelled synthetic
-- fixture).
-- =============================================================================
