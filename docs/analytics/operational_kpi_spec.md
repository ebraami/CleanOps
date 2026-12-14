# CleanOps Operational KPI Specification

| Field | Value |
|---|---|
| Document ID | CLEANOPS-DA-2-KPI-SPEC |
| Version | 1.0 |
| Status | Verified against the CleanOps development database |
| Date | 14 December 2026 |
| Project | CleanOps, AI-Driven Decision Support System for Municipal Waste Management (Team 21, EELU) |
| Package | Package 07, AI Inference Verification and Training Dataset Analytics |
| Task | DA-2, Operational KPI Dictionary, Calculation Logic and Verified PostgreSQL Queries |
| Companion files | `kpi_queries.sql`, `kpi_verification.json`, `query_results/seed_expected_outputs.json`, `assets/` (all under `docs/analytics/`) |

---

## 1. Document Overview

This specification is the single source of truth for the three KPI dashboards of the CleanOps REST API:

| Endpoint | Consumer screen (Flutter) | Role | Parameter |
|---|---|---|---|
| `GET /api/v1/stats/area` | `/citizen/home` | CITIZEN (ACTIVE) | `:area_id` |
| `GET /api/v1/stats/operations` | `/ops/dashboard` | OPERATIONS_MANAGER (ACTIVE) | `:ops_manager_id` |
| `GET /api/v1/stats/company` | `/company/dashboard` | COMPANY_MANAGER (ACTIVE) | `:company_id` |

The OpenAPI contract (`docs/LLD/14_REST_API_Contract/cleanops-api-openapi.yaml`, lines 297 to 300) declares the three routes and states only that they return `Metrics`. It defines no KPI name, no formula, no response schema and no edge-case rule. Flutter (`docs/LLD/17_Flutter_Navigation_and_Screen_API_Mapping/Flutter_Navigation_and_Screen_API_Mapping.docx`) maps the three routes to the three dashboards above but likewise names no field. This document fills that gap so that the Java backend and the Flutter client implement identical numbers.

Every KPI in this document is defined three ways that cannot drift apart:

1. A business definition in words, for product owners and reviewers.
2. A mathematical formula, for verification.
3. A parameterised PostgreSQL query in `docs/analytics/kpi_queries.sql`, executed against the real schema and the real seeded data.

The queries were executed, not merely reviewed. Section 17 records the execution result of every statement and Section 13 reproduces the actual returned values.

### 1.1 How to read this document

- Sections 2 to 5 are common rules. Read them before any endpoint.
- Sections 6 to 8 define the three endpoints and their response shapes.
- Section 9 is the KPI dictionary: one block per KPI with all thirteen required attributes.
- Sections 10 and 11 hold the edge-case and double-counting rules that are the hardest part of the task.
- Sections 12 to 14 connect the definitions to the SQL, the verified outputs and the JSON payloads.
- Sections 15 to 18 cover charts, privacy, verification and open issues.

### 1.2 Data basis

| Item | Value |
|---|---|
| Schema | `backend/migrations/01_schema.sql`, 12 tables |
| Seed | `backend/migrations/02_seed.sql`, 1 company, 2 teams, 2 areas, 3 reports, 2 assignments, 1 proof, 2 tickets |
| Database server | PostgreSQL 18.7, `CleanOps_db` on the Neon dev branch, read-only session |
| Verification harness | `scripts/analytics/verify_kpi_queries.py`, output `docs/analytics/kpi_verification.json` |
| Executed query results | `docs/analytics/query_results/seed_expected_outputs.json`, one entry per query with its execution timestamp and database |
| Raw execution log | `docs/analytics/kpi_verification.json`, the run record the executed-results file is projected from |
| Chart builder | `scripts/analytics/build_kpi_charts.py` |
| Document builder | `scripts/analytics/build_kpi_spec.py` |

Every value this document reports as verified was returned by the dev database during that read-only run. None of them was read out of `02_seed.sql` or worked out from the seed by hand: the seed is the fixture the queries read, not the source of the answers. Two files carry the evidence, and Section 12.3 says how to reproduce both.

The dev dataset is a demonstration fixture, not production volume. Where a metric is defined correctly but the seed is too small to exercise it, this document says so instead of inventing a number. Section 18 lists those cases.

---

## 2. Scope and Objectives

### 2.1 In scope

- The three dashboard endpoints listed above and every KPI field they return.
- The exact SQL that produces each KPI, written with named bind parameters.
- Status, role and enum values as they exist in the schema and the seed.
- Empty-state behaviour, NULL handling, zero-denominator handling and rounding.
- The rule that keeps report-level counts correct when a report has several assignment rows.
- Sample JSON responses for each endpoint, including an empty-state example.
- Verified output for every query, recorded from the live database.

### 2.2 Out of scope

- `GET /admin/stats/platform`, which belongs to the Platform Admin dashboard and a different package.
- Write paths: assignment dispatch, proof review, ticket lifecycle. This document reads their results.
- Any change to the schema, the migrations, the seed, the OpenAPI contract or the Flutter code. This task is documentation and read-only analysis only.
- Charting or forecasting over time. No KPI in this document buckets by day, week or month, because the schema stores no history table for report status transitions.

### 2.3 Objectives

| # | Objective | How it is met |
|---|---|---|
| O1 | One definition per KPI, shared by backend and client | Section 9, one block per KPI with formula and JSON type |
| O2 | No fabricated numbers | Section 13 reproduces live query output; Section 17 records each execution |
| O3 | No double counting | Section 11 states the rule, `kpi_queries.sql` implements it, Section 17 proves it |
| O4 | No crashes on empty or partial data | Section 10, plus ten zero-match executions recorded in Section 13 |
| O5 | Zero PII on the citizen endpoint | Section 16 |
| O6 | Reproducible build | Two scripts, `DATABASE_URL` from the environment, no secrets in output |

---

## 3. Database Schema and Relationships

The schema is authoritative. Where this document and the brief disagree, the schema wins and the disagreement is recorded in Section 18.

### 3.1 The twelve tables

| # | Table | Purpose | Columns used by the KPI queries |
|---|---|---|---|
| 1 | `users` | Unified role supertype | `id`, `role`, `account_status`, `company_id`, `team_id` |
| 2 | `applications` | Company registration applications | not used by any KPI |
| 3 | `companies` | Approved tenant organisation | `id`, `name`, `region_name`, `max_ops_managers`, `max_team_members`, `active` |
| 4 | `teams` | Cleaning team, led by one Ops Manager | `id`, `company_id`, `ops_manager_id`, `name`, `active` |
| 5 | `areas` | Geographic zone, paired 1:1 with a team | `id`, `company_id`, `team_id`, `name`, `zone_code`, `active` |
| 6 | `locations` | Pinned incident location | `id`, `area_id` |
| 7 | `categories` | Waste taxonomy (YOLOv8 classes) | `id`, `name` |
| 8 | `images` | Citizen BEFORE photo | not used by any KPI |
| 9 | `reports` | Waste incident | `id`, `status`, `category_id`, `severity_level`, `priority`, `created_at`, `resolved_at`, `location_id` |
| 10 | `assignments` | One dispatch cycle | `id`, `report_id`, `team_id`, `ops_manager_id`, `status`, `assigned_at`, `started_at`, `completed_at` |
| 11 | `proofs` | AFTER photo plus review verdict | `id`, `assignment_id`, `report_id`, `review_status`, `submitted_at`, `reviewed_at` |
| 12 | `tickets` | Dual-track support ticket | `id`, `report_id`, `ticket_type`, `status`, `created_at`, `resolved_at` |

### 3.2 Relationship map

```text
companies 1---N teams            teams.ops_manager_id -> users (UNIQUE: one team per Ops Manager)
teams     1---1 areas            areas.team_id UNIQUE: a team owns exactly one area
areas     1---N locations
locations 1---1 reports          reports.location_id UNIQUE
reports   1---N assignments      no uniqueness: several dispatch cycles are legal
assignments 1---N proofs         proofs.assignment_id NOT NULL
reports   1---N proofs           proofs.report_id, guarded by FK (assignment_id, report_id)
reports   1---N tickets          tickets.report_id nullable (GENERAL_APP_FEEDBACK has none)
users     N---1 companies        staff membership; users.team_id only for TEAM_MEMBER
```

### 3.3 Cardinalities that decide the KPI logic

| Cardinality | Schema evidence | Consequence for KPIs |
|---|---|---|
| One report has exactly one location | `reports.location_id UUID NOT NULL UNIQUE` | `reports JOIN locations` cannot fan out. Area scope is safe on this join. |
| One area belongs to exactly one team, and one team to one area | `areas.team_id UUID NOT NULL UNIQUE` | Area scope and team scope are interchangeable through `areas.team_id`. |
| One Ops Manager leads at most one team | `teams.ops_manager_id UUID NOT NULL UNIQUE` | An Ops Manager's territory is exactly one area in the current schema. The queries are written to survive a future relaxation to many teams. |
| One report can have many assignments | no unique index on `assignments(report_id)`; only a partial unique index `uq_active_assignment_per_report` for active states | Report-level counts must never join `assignments` directly. This is the core of Section 11. |
| One assignment can have many proofs | `uq_pending_proof_per_assignment` limits only PENDING rows | Proof counts aggregate from `proofs`, never through a report join. |
| One report can have many tickets | `idx_tickets_report_id`, no unique constraint | Ticket counts are ticket-level and must not be added to report counts. |

### 3.4 Status and enum values in force

| Column | Allowed values (CHECK constraint) | KPI treatment |
|---|---|---|
| `reports.status` | `SUBMITTED`, `ANALYZED`, `PENDING_AI`, `ASSIGNED`, `IN_PROGRESS`, `PENDING_REVIEW`, `RESOLVED`, `REOPENED`, `CANCELLED` | `RESOLVED` counts as resolved; seven values form the active set; `CANCELLED` is excluded from every report-level denominator |
| `assignments.status` | `ASSIGNED`, `IN_PROGRESS`, `PENDING_REVIEW`, `COMPLETED`, `CANCELLED` | `COMPLETED` feeds field-work duration; `CANCELLED` cycles are dispatch history only |
| `proofs.review_status` | `PENDING`, `APPROVED`, `REJECTED` | `PENDING` is excluded from the rejection-rate denominator |
| `tickets.status` | `OPEN`, `IN_REVIEW`, `ESCALATED`, `RESOLVED`, `CLOSED`, `CANCELLED` | first three are open; last three terminal |
| `tickets.ticket_type` | `REPORT_ISSUE`, `GENERAL_APP_FEEDBACK` | only `REPORT_ISSUE` belongs to a company dashboard |
| `users.role` | `CITIZEN`, `COMPANY_MANAGER`, `OPERATIONS_MANAGER`, `TEAM_MEMBER`, `PLATFORM_ADMIN` | utilization counts `OPERATIONS_MANAGER` and `TEAM_MEMBER` |
| `users.account_status` | `PENDING_APPROVAL`, `ACTIVE`, `REJECTED`, `SUSPENDED`, `DELETED` | utilization counts `ACTIVE` and `PENDING_APPROVAL` |
| `reports.severity_level` | `LOW`, `MEDIUM`, `HIGH`, `CRITICAL`, nullable | NULL is legal only while `status = 'PENDING_AI'` |
| `reports.priority` | `LOW`, `NORMAL`, `HIGH`, `URGENT`, nullable | same rule |

Two CHECK constraints shape the data more than any business rule:

- `chk_reports_pending_ai_nullable` forces `category_id`, `severity_score`, `severity_level` and `priority` to be NULL while a report is `PENDING_AI`. Every distribution KPI therefore needs a NULL bucket, not a `WHERE ... IS NOT NULL` filter.
- `chk_users_team_member_only` forces `users.team_id` to NULL for everyone except `TEAM_MEMBER`. An Ops Manager's area can therefore never be found through `users.team_id`; it is found through `teams.ops_manager_id -> areas.team_id`.

### 3.5 Verified table inventory

| Table | Rows in the dev database |
|---|---|
| applications | 2 |
| areas | 2 |
| assignments | 2 |
| categories | 5 |
| companies | 1 |
| images | 3 |
| locations | 3 |
| proofs | 1 |
| reports | 3 |
| teams | 2 |
| tickets | 2 |
| users | 12 |

---

## 4. KPI Naming Conventions

### 4.1 Naming rules

| Rule | Example | Rationale |
|---|---|---|
| JSON uses lowerCamelCase, SQL uses snake_case | `resolutionRatePct` in JSON, `resolution_rate_pct` in SQL | Java and Dart both consume lowerCamelCase; PostgreSQL folds unquoted identifiers to lower case |
| A count ends in `Count` / `_count` | `openBacklogCount` | Distinguishes a count from a rate |
| A ratio of two quantities ends in `Pct` / `_pct` and is expressed in percent, 0 to 100 | `reopenRatePct` | Never a 0 to 1 fraction, never a mixed convention |
| A duration ends in `Hours` / `_hours` | `avgFieldWorkHours` | Hours, not minutes or seconds |
| A mean starts with `avg` | `avgDispatchLagHours` | Distinguishes a mean from a total |
| A breakdown field is a plural noun holding an array | `topCategories`, `severityDistribution` | The array carries its own element names |
| Boolean or state flags read as assertions | `areaActive` | No `is` prefix, matching the existing OpenAPI style |
| No abbreviations beyond `avg`, `pct`, `id` | `resolutionRatePct` not `resRt` | One vocabulary across three codebases |

### 4.2 Type conventions

| Concept | JSON type | SQL type | Rounding |
|---|---|---|---|
| A count | integer | `bigint` from `count(*)` | none |
| A percentage | number | `numeric` | 2 decimals |
| A duration in hours | number | `numeric` | 2 decimals |
| A timestamp | string, ISO 8601 | `timestamptz` | not returned by these KPIs |
| An identifier | string, UUID | `uuid` | not applicable |
| A missing scalar that must still be a number | `0` | `COALESCE(..., 0)` | same as its type |
| A genuinely unknown scalar in a scalar query | `null` | `NULL` | not applicable |

The last two rows are deliberate and are the most common source of client bugs. Section 5.4 states when each applies.

---

## 5. Global Calculation Rules

These rules apply to every KPI. They are numbered so a review comment can cite them.

### G1. Scope resolution

Each endpoint resolves one identifier into a set of reports and a set of assignments.

| Endpoint | Report scope | Assignment scope |
|---|---|---|
| `/stats/area` | `reports r JOIN locations l ON l.id = r.location_id WHERE l.area_id = :area_id` | not used |
| `/stats/operations` | reports whose `locations.area_id` is an area paired with a team led by `:ops_manager_id` | `assignments.team_id` in the teams led by `:ops_manager_id` |
| `/stats/company` | reports whose `locations.area_id` belongs to `:company_id` | not used |

The two scopes on the Ops Manager endpoint differ by design. A report can move between areas through re-routing while its earlier assignments stay on the previous team. Section 11.4 documents the consequence with a real seeded example.

### G2. CANCELLED reports

`reports.status = 'CANCELLED'` is a withdrawn incident. It is excluded from every report-level count and from every denominator, but it is still returned by the status-distribution KPI so the dashboard can show the excluded volume. The rule is applied in SQL, never by a filter in the client, in one of two equivalent forms. In most report-level queries `AND r.status <> 'CANCELLED'` sits in the `WHERE` clause, so cancelled rows never enter the row set at all. In the three queries that also report the cancelled volume next to their totals (`q1_1_area_report_totals`, `q2_2_ops_report_counts`, `q3_1_company_resolution`) the exclusion is a `FILTER (WHERE r.status <> 'CANCELLED')` on each count instead, because a `WHERE` exclusion leaves `cancelled_reports` counting an already-empty set and it reads `0` even when cancelled reports exist. In those three queries `totalReports + cancelledReports` is every report in scope.

### G3. Zero denominator

Every ratio is written as `100.0 * numerator / NULLIF(denominator, 0)`. A zero denominator yields SQL `NULL`, never a division error. Whether the client sees `0` or `null` is decided per field by G4.

### G4. NULL versus zero

Two behaviours exist and both are intentional:

- **Scalar KPI queries** (Sections 6 to 8, one row per call) return `NULL` for an undefined rate or mean. This is the honest answer: a mean cleanup time over zero resolved reports is undefined, not zero.
- **Assembled JSON payloads** (`q1_5`, `q2_9`, `q3_7`) wrap those values in `COALESCE(..., 0)` because the Flutter charts and cards cannot render `null` for a numeric axis.

The backend must keep the distinction in its own DTOs: a rate is `BigDecimal`, nullable, and the response mapper applies `COALESCE` exactly where this document shows it.

### G5. Durations

A duration is always `EXTRACT(EPOCH FROM (later - earlier)) / 3600.0`, giving hours as a numeric with fractional part. Both columns are `timestamptz`, so the difference is an exact interval and is independent of the session time zone. Negative intervals are excluded from means and counted separately, because a negative value means bad data, not a fast cleanup.

### G6. NULL enum buckets

`reports.severity_level`, `reports.priority` and `reports.category_id` are nullable. Distributions report them under `UNSPECIFIED` rather than dropping the rows, because dropping them would make the shares add up to less than 100 percent.

### G7. Deterministic ordering

Every ordered result ends with a unique tie-break (`... DESC, name ASC`). Two reports with the same count can never swap places between two calls, so pagination and screenshot comparison stay stable.

### G8. Report level versus assignment level

A report-level KPI counts rows of `reports`. An assignment-level KPI counts rows of `assignments` or `proofs` and, when it produces a per-report measure, collapses to one row per report before averaging. A query never mixes the two levels in one aggregate. Section 11 is the full rule.

### G9. Privacy

No KPI selects `users.full_name`, `users.email`, `users.phone`, `users.id`, `citizen_id`, `submitted_by` or `reviewed_by`. Section 16 lists the rules per endpoint.

### G10. Rounding

Counts are integers. Percentages and hours are rounded to two decimals with `round(value::numeric, 2)`. The rounding happens in SQL so the client, the dashboard and this document show the same figure. Percentages are not re-rounded in the client.

### G11. Parameter binding

`:area_id`, `:company_id` and `:ops_manager_id` are UUIDs supplied by the caller and validated by the backend before the query runs. They are bound as parameters, never concatenated into the SQL text. The verification harness binds them through psycopg2 named parameters.

### G12. Read-only

Every statement in `kpi_queries.sql` is a `SELECT` or a `WITH ... SELECT`. The verification harness opens the session with `readonly=True`. No KPI computation writes to the database, and no dashboard call may mutate state as a side effect.

---

## 6. Endpoint 1 - Citizen Area Statistics

### 6.1 Purpose

`GET /api/v1/stats/area` backs `/citizen/home`, where a citizen sees anonymised cleanup activity for their area before filing a report. The screen needs four numbers and one list, and it must never reveal who filed or cleaned anything.

### 6.2 Report scope and the CANCELLED rule

A report belongs to an area through its pinned location. `reports.location_id` is `UNIQUE` and `NOT NULL`, so the join to `locations` is 1:1 and an area's report set is exact.

`totalReports` counts reports whose status is anything except `CANCELLED`. The choice matters for the citizen: a cancelled report is one the platform withdrew (duplicate, out of zone, withdrawn by the citizen), so counting it would make the area look busier than it is and would depress the resolution rate with reports nobody was ever meant to clean. `q1_4_area_status_breakdown` still returns the cancelled count so the number is auditable, and `q1_1_area_report_totals` exposes it as `cancelled_reports` next to the total. That column is a real count, not a placeholder. `q1_1_area_report_totals` keeps the whole report set of the area in scope and applies the exclusion as `FILTER (WHERE r.status <> 'CANCELLED')` on `total_reports` and on the denominator of `resolution_rate_pct`, while `cancelled_reports` is `count(*) FILTER (WHERE r.status = 'CANCELLED')`. So `total_reports + cancelled_reports` is every report pinned in the area, and `cancelled_reports` equals the `CANCELLED` row of `q1_4_area_status_breakdown`. `q2_2_ops_report_counts` and `q3_1_company_resolution` use the same shape for the territory and company scopes. The verified dev dataset happens to hold no `CANCELLED` report at all (its three reports are `RESOLVED`, `PENDING_AI` and `ANALYZED`), so the `cancelled_reports` value in Section 17 is `0` because the data has no cancelled row, not because the branch cannot count one. On a dataset that contains cancelled reports the column returns their true count, and `total_reports` does not change.

### 6.3 KPI set

| KPI | Type | Meaning |
|---|---|---|
| `totalReports` | integer | Non-cancelled reports in the area |
| `resolvedReports` | integer | Reports in status `RESOLVED` |
| `activeReports` | integer | Reports in one of the seven active statuses |
| `resolutionRatePct` | number | `resolvedReports / totalReports * 100` |
| `avgCleanupHours` | number | Mean hours from `created_at` to `resolved_at` over resolved reports |
| `topCategories` | array | Category name, count and share, ordered by count |

The seven active statuses are `SUBMITTED`, `ANALYZED`, `PENDING_AI`, `ASSIGNED`, `IN_PROGRESS`, `PENDING_REVIEW` and `REOPENED`. `RESOLVED` and `CANCELLED` are the only non-active values, so `activeReports = totalReports - resolvedReports` holds whenever no row carries an unexpected status. `q1_1_area_report_totals` returns `unclassified_reports` to prove that identity holds rather than assuming it.

### 6.4 Response shape

```json
{
  "areaId": "uuid",
  "areaName": "string",
  "totalReports": 0,
  "resolvedReports": 0,
  "activeReports": 0,
  "resolutionRatePct": 0.0,
  "avgCleanupHours": 0.0,
  "topCategories": [
    { "categoryName": "string", "reportCount": 0, "sharePct": 0.0 }
  ]
}
```

The OpenAPI contract defines no schema for this route, so this shape is proposed by this document. It is additive: it does not modify `cleanops-api-openapi.yaml`.

### 6.5 Zero-PII requirement

The endpoint returns aggregates only. `q1_1`, `q1_2`, `q1_3`, `q1_4` and `q1_5` select no column from `users`, no `citizen_id`, no proof submitter and no proof reviewer. `topCategories` carries a category name, never a report description or an address. Section 16 restates this as a review checklist.

### 6.6 Empty-area behaviour

An area with no reports, or an identifier that matches no area, returns zeros, not an error and not a 500:

- `q1_1`: one row, all counts `0`, `resolution_rate_pct` `NULL` (G4).
- `q1_2`: one row, counts `0`, means `NULL`.
- `q1_3`: zero rows; the payload mapper emits `[]`.
- `q1_5`: one row with every scalar `0`, `topCategories` `[]`, and `areaName` `null` because the area does not exist.

The backend should distinguish "area exists with no reports" from "area id unknown" using `q0_1_area_scope` and return 404 in the second case while still returning a zero payload for the first.

---

## 7. Endpoint 2 - Operations Manager Statistics

### 7.1 Purpose

`GET /api/v1/stats/operations` backs `/ops/dashboard`, the Ops Manager's working view: how much is waiting, how fast the team is dispatched, how long field work takes, and how the proof review is going.

### 7.2 Scope

The Ops Manager is identified by the JWT subject, passed to the query layer as `:ops_manager_id`. The territory is resolved through `teams.ops_manager_id` and `areas.team_id`:

```sql
SELECT a.id AS area_id
FROM teams t
JOIN areas a ON a.team_id = t.id
WHERE t.ops_manager_id = :ops_manager_id
```

An Ops Manager's `users.team_id` is always NULL (`chk_users_team_member_only`), so this join is the only correct way to reach the territory. `q0_2_ops_manager_scope` returns the resolved team and area for the response header.

### 7.3 KPI set

| KPI | Type | Level |
|---|---|---|
| `openBacklogCount` | integer | report |
| `pendingAiCount` | integer | report |
| `reopenedCount` | integer | report |
| `reopenRatePct` | number | report |
| `avgDispatchLagHours` | number | report (first assignment cycle) |
| `avgFieldWorkHours` | number | report (latest completed cycle) |
| `proofRejectionRatePct` | number | proof |
| `openReportIssueTickets` | integer | ticket |
| `severityDistribution` | array | report |
| `priorityDistribution` | array | report |

### 7.4 Response shape

```json
{
  "opsManagerId": "uuid",
  "scopeAreas": [{ "areaId": "uuid" }],
  "openBacklogCount": 0,
  "pendingAiCount": 0,
  "reopenedCount": 0,
  "reopenRatePct": 0.0,
  "avgDispatchLagHours": 0.0,
  "avgFieldWorkHours": 0.0,
  "proofRejectionRatePct": 0.0,
  "openReportIssueTickets": 0,
  "severityDistribution": [{ "severityLevel": "string", "reportCount": 0, "sharePct": 0.0 }],
  "priorityDistribution": [{ "priority": "string", "reportCount": 0, "sharePct": 0.0 }]
}
```

### 7.5 Two scopes on one endpoint

Backlog, AI, reopen, severity and priority describe the territory: they read reports whose location sits in the Ops Manager's area. Dispatch lag, field-work duration and proof review describe dispatch history: they read assignments whose `team_id` is the Ops Manager's team. The seeded data contains a case where the two disagree, and Section 11.4 uses it to show why the distinction is not academic.

### 7.6 Reopen rate denominator

`reopenRatePct = reopenedCount / totalReports * 100`, where `totalReports` is the non-cancelled report count in the same scope as `reopenedCount`. Cancelled reports are excluded from the denominator because a cancelled report was withdrawn rather than reopened. Using assignments as the denominator would be wrong: one reopened report can carry three assignment rows and would inflate the rate by 300 percent.

---

## 8. Endpoint 3 - Company Manager Statistics

### 8.1 Purpose

`GET /api/v1/stats/company` backs `/company/dashboard`. The Company Manager needs company-wide health, a per-area comparison, and the two capacity gauges that decide whether new staff can be hired. The Flutter mapping states that this screen shows a Setup Mode alert when the active team count is zero, which is why `activeTeamsCount` and `totalTeamsCount` are separate fields rather than one ratio.

### 8.2 Scope

Report scope is `reports -> locations -> areas -> companies`. Capacity and team counts are read from `companies`, `users` and `teams` directly, always filtered by `company_id`, never by `team_id` alone, so a second tenant can never leak in.

### 8.3 KPI set

| KPI | Type | Meaning |
|---|---|---|
| `resolutionRatePct` (company) | number | Resolved over non-cancelled reports |
| `areas[]` | array | Per-area volume, resolved, backlog and rate |
| `opsManagerUtilizationPct` | number | Counted Ops Managers over `max_ops_managers` |
| `teamMemberUtilizationPct` | number | Counted team members over `max_team_members` |
| `activeTeamsCount` | integer | `teams.active = TRUE` |
| `totalTeamsCount` | integer | all teams of the company |
| `escalatedTicketsCount` | integer | `REPORT_ISSUE` tickets in `ESCALATED` |

### 8.4 Utilization semantics

Both utilization KPIs count `ACTIVE` and `PENDING_APPROVAL` accounts. A pending staff member already occupies a capacity slot: `chk_users_*` capacity is enforced by the backend against `max_ops_managers` and `max_team_members` at registration time, and a pending applicant is a reserved slot. Counting only `ACTIVE` would show a company at 3 of 5 while a fourth application is already waiting and a fifth would be rejected. `REJECTED`, `SUSPENDED` and `DELETED` accounts never count.

The counters read `users.company_id` and `users.role`, not team membership, because a staff member can be approved before being assigned to a team (`users.team_id` is nullable) and would otherwise vanish from the gauge. `q3_3_company_ops_manager_utilization` also counts Ops Managers through `teams.ops_manager_id`; the two counts must agree, and Section 13 shows both values for the seed.

### 8.5 Area comparison

`q3_2_company_area_comparison` drives from `areas` with a `LEFT JOIN` onto a pre-aggregated report CTE. An area with zero reports still appears with zeros, which is what the Company Manager needs to see: an activated zone with no citizen activity is a different problem from a zone that does not exist. Ordering is total reports, then backlog, then name.

### 8.6 Escalated tickets

`escalatedTicketsCount` counts `DISTINCT tickets.id` where `ticket_type = 'REPORT_ISSUE'` and `status = 'ESCALATED'` for reports in the company. `chk_tickets_escalate_report_only` already forbids an escalated `GENERAL_APP_FEEDBACK`, and the explicit `ticket_type` filter keeps the intent visible in the SQL. The ticket is counted once even when a report carries several tickets; `escalated_reports` is returned alongside so the two numbers can be compared.

### 8.7 Response shape

```json
{
  "companyId": "uuid",
  "companyName": "string",
  "regionName": "string",
  "totalReports": 0,
  "resolvedReports": 0,
  "openBacklogCount": 0,
  "resolutionRatePct": 0.0,
  "areas": [
    { "areaName": "string", "totalReports": 0, "resolvedReports": 0,
      "openBacklogCount": 0, "resolutionRatePct": 0.0 }
  ],
  "opsManagerUtilizationPct": 0.0,
  "teamMemberUtilizationPct": 0.0,
  "activeTeamsCount": 0,
  "totalTeamsCount": 0,
  "escalatedTicketsCount": 0
}
```

### 8.8 Unknown company

`q3_7_company_stats_payload` returns no row when `:company_id` matches no company, because the payload is anchored on the company row. Verified behaviour, recorded in Section 13: zero rows. The backend maps that to 404, and `q0_3_company_scope` provides the same signal for an explicit existence check.

---

## 9. KPI Mathematical Dictionary

Twenty-four KPIs are defined. Each block carries the thirteen required attributes. Where a block cites a value from the dev database, that value is what the query returned when it was executed, reproduced in Section 13; it is a measured result, not a figure derived from the seed file.

Notation: `r` is a row of `reports`, `a` of `assignments`, `p` of `proofs`, `t` of `tickets`, `u` of `users`. `loc(r)` is the location of `r`, `area(r) = loc(r).area_id`. `S_active = {SUBMITTED, ANALYZED, PENDING_AI, ASSIGNED, IN_PROGRESS, PENDING_REVIEW, REOPENED}`. `#X` is a count.

### 9.1 Endpoint 1 KPIs

#### K-01 totalReports

| Attribute | Value |
|---|---|
| Business definition | How many waste incidents are on record for the area, excluding withdrawn ones. Shown on the citizen home card as the local activity figure. |
| Mathematical formula | `totalReports = #{ r : area(r) = :area_id ∧ status(r) ≠ 'CANCELLED' }` |
| SQL reference | `q1_1_area_report_totals.total_reports`; embedded in `q1_5_area_stats_payload` |
| Aggregation level | Report level, area scope |
| Included statuses | All nine values except `CANCELLED` |
| Excluded statuses | `CANCELLED` |
| Filtering rules | `reports r JOIN locations l ON l.id = r.location_id WHERE l.area_id = :area_id`; the join is 1:1 because `reports.location_id` is UNIQUE; `CANCELLED` is excluded by `FILTER (WHERE r.status <> 'CANCELLED')` on the count, not by the `WHERE` clause, so `cancelled_reports` can count the excluded rows |
| NULL handling | Counts are NULL-free by definition |
| Zero-denominator handling | Not a ratio |
| Rounding precision | None, integer |
| Example calculation | Heliopolis District: reports `90000000-...-0001` (RESOLVED) and `...-0002` (PENDING_AI) are in the area, neither is cancelled, so `totalReports = 2` |
| Expected JSON type | integer |

#### K-02 resolvedReports

| Attribute | Value |
|---|---|
| Business definition | How many incidents in the area reached the verified closed state. |
| Mathematical formula | `resolvedReports = #{ r : area(r) = :area_id ∧ status(r) = 'RESOLVED' }` |
| SQL reference | `q1_1_area_report_totals.resolved_reports`; `q1_5_area_stats_payload` |
| Aggregation level | Report level, area scope |
| Included statuses | `RESOLVED` only |
| Excluded statuses | All others, including `PENDING_REVIEW` (work submitted but not yet approved) |
| Filtering rules | Same area scope as K-01 |
| NULL handling | Not applicable |
| Zero-denominator handling | Not a ratio |
| Rounding precision | None, integer |
| Example calculation | One report in Heliopolis carries `status = 'RESOLVED'` with `resolved_at = 2026-12-05T14:30:00Z`, so `resolvedReports = 1` |
| Expected JSON type | integer |

#### K-03 activeReports

| Attribute | Value |
|---|---|
| Business definition | How many incidents in the area are still somewhere in the operational pipeline. This is the number a citizen reads as "still being handled". |
| Mathematical formula | `activeReports = #{ r : area(r) = :area_id ∧ status(r) ∈ S_active }` |
| SQL reference | `q1_1_area_report_totals.active_reports`; `q1_5_area_stats_payload` |
| Aggregation level | Report level, area scope |
| Included statuses | `SUBMITTED`, `ANALYZED`, `PENDING_AI`, `ASSIGNED`, `IN_PROGRESS`, `PENDING_REVIEW`, `REOPENED` |
| Excluded statuses | `RESOLVED`, `CANCELLED` |
| Filtering rules | Same area scope as K-01 |
| NULL handling | Not applicable |
| Zero-denominator handling | Not a ratio |
| Rounding precision | None, integer |
| Example calculation | The Heliopolis `PENDING_AI` report is in `S_active`, so `activeReports = 1`, and `1 + 1 = 2 = totalReports` |
| Expected JSON type | integer |

#### K-04 resolutionRatePct

| Attribute | Value |
|---|---|
| Business definition | Share of the area's incidents that were verified as resolved. The headline quality figure for the area. |
| Mathematical formula | `resolutionRatePct = 100 × resolvedReports / totalReports` |
| SQL reference | `q1_1_area_report_totals.resolution_rate_pct`; `q1_5_area_stats_payload` |
| Aggregation level | Ratio of two report-level counts, area scope |
| Included statuses | Numerator `RESOLVED`; denominator all except `CANCELLED` |
| Excluded statuses | `CANCELLED` from both numerator and denominator |
| Filtering rules | Both terms come from the same filtered set, so the ratio can never exceed 100 percent |
| NULL handling | If the numerator or denominator is NULL the result is NULL; the payload maps that to `0` (G4) |
| Zero-denominator handling | `NULLIF(count(*) FILTER (WHERE r.status <> 'CANCELLED'), 0)` returns SQL `NULL`, so an empty area yields `0` in JSON rather than a division error |
| Rounding precision | 2 decimals, computed in SQL |
| Example calculation | `100 × 1 / 2 = 50.00` for Heliopolis |
| Expected JSON type | number |

#### K-05 avgCleanupHours

| Attribute | Value |
|---|---|
| Business definition | Average wall-clock time from a citizen filing the report to the platform recording it as resolved, over resolved incidents in the area. |
| Mathematical formula | `avgCleanupHours = mean( EXTRACT(EPOCH FROM (resolved_at − created_at)) / 3600 )` over `{ r : area(r) = :area_id ∧ status(r) = 'RESOLVED' ∧ resolved_at IS NOT NULL ∧ resolved_at ≥ created_at }` |
| SQL reference | `q1_2_area_avg_cleanup_hours.avg_cleanup_hours`; `q1_5_area_stats_payload` |
| Aggregation level | Report level, mean over the area |
| Included statuses | `RESOLVED` only |
| Excluded statuses | All others; `CANCELLED` never has a resolved timestamp anyway |
| Filtering rules | Rows with `resolved_at IS NULL` or `resolved_at < created_at` are excluded and counted in `excluded_missing_resolved_at` / `excluded_negative_interval` |
| NULL handling | Mean over an empty set is `NULL`; the payload maps it to `0` |
| Zero-denominator handling | `avg()` over zero rows returns `NULL`, never an error |
| Rounding precision | 2 decimals |
| Example calculation | Report `...-0001`: created `2026-12-05T09:00:05Z`, resolved `2026-12-05T14:30:00Z`, difference `19,795 s = 5.4986 h`, rounded `5.50`. With one row, min = max = `5.50` |
| Expected JSON type | number |

#### K-06 topCategories

| Attribute | Value |
|---|---|
| Business definition | Which waste categories dominate the area, so a citizen sees what the local problem is and the platform can plan collection types. |
| Mathematical formula | For each category `c`: `reportCount(c) = #{ r : area(r) = :area_id ∧ status(r) ≠ 'CANCELLED' ∧ category(r) = c }`, `sharePct(c) = 100 × reportCount(c) / totalReports` |
| SQL reference | `q1_3_area_top_categories`; `q1_5_area_stats_payload` |
| Aggregation level | Category level within the area |
| Included statuses | All except `CANCELLED` |
| Excluded statuses | `CANCELLED` |
| Filtering rules | `LEFT JOIN categories` so a NULL `category_id` becomes the bucket `UNCLASSIFIED`; ordered by `report_count DESC, category_name ASC` |
| NULL handling | `COALESCE(c.name, 'UNCLASSIFIED')`; the NULL bucket is kept so shares total 100 percent |
| Zero-denominator handling | `NULLIF(sum(count(*)) OVER (), 0)` guards the window total |
| Rounding precision | `sharePct` 2 decimals |
| Example calculation | Heliopolis: `Plastic` 1 (50.00 percent) and `UNCLASSIFIED` 1 (50.00 percent), because the `PENDING_AI` report has no category by constraint |
| Expected JSON type | array of `{categoryName: string, reportCount: integer, sharePct: number}` |

The query returns every category present in the area, already ordered. The client renders the first five by default; truncation is a presentation choice and is not applied in SQL, so the API stays complete for other consumers.

### 9.2 Endpoint 2 KPIs

#### K-07 openBacklogCount

| Attribute | Value |
|---|---|
| Business definition | How many incidents in the Ops Manager's territory still need action. The queue length behind the dispatch decision. |
| Mathematical formula | `openBacklogCount = #{ r : area(r) ∈ territory(:ops_manager_id) ∧ status(r) ∈ S_active }` |
| SQL reference | `q2_2_ops_report_counts.open_backlog_count`; `q2_9_ops_stats_payload` |
| Aggregation level | Report level, territory scope |
| Included statuses | The seven active statuses |
| Excluded statuses | `RESOLVED` (done), `CANCELLED` (withdrawn) |
| Filtering rules | `l.area_id IN (SELECT area_id FROM scope)` where scope is the Ops Manager's paired areas; the active-status `FILTER` cannot match `CANCELLED`, and `total_reports` carries `FILTER (WHERE r.status <> 'CANCELLED')` |
| NULL handling | Not applicable |
| Zero-denominator handling | Not a ratio |
| Rounding precision | None, integer |
| Example calculation | Omar Sherif's territory is Heliopolis. Its `PENDING_AI` report is active and its `RESOLVED` report is not, so `openBacklogCount = 1` |
| Expected JSON type | integer |

#### K-08 pendingAiCount

| Attribute | Value |
|---|---|
| Business definition | Incidents whose automatic classification failed or is still queued, and which therefore need a manual AI retry before they can be dispatched. |
| Mathematical formula | `pendingAiCount = #{ r : area(r) ∈ territory ∧ status(r) = 'PENDING_AI' }` |
| SQL reference | `q2_2_ops_report_counts.pending_ai_count`; `q2_9_ops_stats_payload` |
| Aggregation level | Report level, territory scope |
| Included statuses | `PENDING_AI` |
| Excluded statuses | All others |
| Filtering rules | Same territory scope as K-07; `status = 'PENDING_AI'` cannot match `CANCELLED`, so this branch needs no separate exclusion |
| NULL handling | While `PENDING_AI`, category, severity and priority are NULL by constraint; this KPI does not read them |
| Zero-denominator handling | Not a ratio |
| Rounding precision | None, integer |
| Example calculation | One seeded report in Heliopolis is `PENDING_AI`, so `pendingAiCount = 1` |
| Expected JSON type | integer |

#### K-09 reopenedCount

| Attribute | Value |
|---|---|
| Business definition | Incidents that came back after a resolution attempt and are open again in the territory. |
| Mathematical formula | `reopenedCount = #{ r : area(r) ∈ territory ∧ status(r) = 'REOPENED' }` |
| SQL reference | `q2_2_ops_report_counts.reopened_count`; `q2_9_ops_stats_payload` |
| Aggregation level | Report level, territory scope, one row per report |
| Included statuses | `REOPENED` |
| Excluded statuses | All others |
| Filtering rules | Report status only; assignments are never joined, so a report with three cycles is still one |
| NULL handling | Not applicable |
| Zero-denominator handling | Not a ratio |
| Rounding precision | None, integer |
| Example calculation | No seeded report currently sits in `REOPENED`, so `reopenedCount = 0` |
| Expected JSON type | integer |

Limitation: the schema stores only the current status. There is no status-history table, so "how many reports were ever reopened" cannot be computed. This KPI measures reports that are reopened now. Section 18 records the gap.

#### K-10 reopenRatePct

| Attribute | Value |
|---|---|
| Business definition | Share of the territory's incidents that are currently reopened. A quality signal on first-time resolution. |
| Mathematical formula | `reopenRatePct = 100 × reopenedCount / totalReports`, both over the same non-cancelled territory set |
| SQL reference | `q2_2_ops_report_counts.reopen_rate_pct`; `q2_9_ops_stats_payload` |
| Aggregation level | Ratio of two report-level counts |
| Included statuses | Numerator `REOPENED`; denominator all except `CANCELLED` |
| Excluded statuses | `CANCELLED` from the denominator |
| Filtering rules | Numerator and denominator share one `FROM` clause, so they cannot diverge |
| NULL handling | NULL when the denominator is zero; payload maps to `0` |
| Zero-denominator handling | `NULLIF(count(*) FILTER (WHERE r.status <> 'CANCELLED'), 0)` |
| Rounding precision | 2 decimals |
| Example calculation | `100 × 0 / 2 = 0.00` for Heliopolis |
| Expected JSON type | number |

#### K-11 avgDispatchLagHours

| Attribute | Value |
|---|---|
| Business definition | How quickly a filed incident got its first team dispatched. Measures the intake-to-dispatch handoff, not field work. |
| Mathematical formula | For each report, `lag = first_assignment.assigned_at − report.created_at`; `avgDispatchLagHours = mean(lag / 3600)` over reports whose first assignment exists and `assigned_at ≥ created_at` |
| SQL reference | `q2_3_ops_dispatch_lag.avg_dispatch_lag_hours`; `q2_9_ops_stats_payload` |
| Aggregation level | Report level after collapsing cycles: `DISTINCT ON (a.report_id) ... ORDER BY a.report_id, a.assigned_at ASC, a.id ASC` |
| Included statuses | Any assignment status, because even a cancelled cycle records that a dispatch happened |
| Excluded statuses | None by assignment status; reports with no assignment at all are absent |
| Filtering rules | `a.team_id IN (SELECT team_id FROM scope)`; negative lags excluded and counted |
| NULL handling | Reports without an assignment contribute no row; the mean over zero rows is `NULL` |
| Zero-denominator handling | `avg()` over an empty set returns `NULL` |
| Rounding precision | 2 decimals |
| Example calculation | Report `...-0001`: created `09:00:05Z`, first assigned `10:00:00Z`, lag `0.9986 h` = `1.00`. Report `...-0003`: created `14:10:04Z`, assigned `14:30:00Z`, lag `0.3322 h` = `0.33`. Mean of `1.00` and `0.33` = `0.67` |
| Expected JSON type | number |

#### K-12 avgFieldWorkHours

| Attribute | Value |
|---|---|
| Business definition | How long the crew is actually on site for a completed cycle, from start to completion. Separates field productivity from dispatch delay. |
| Mathematical formula | For each report, `work = latest_completed_cycle.completed_at − latest_completed_cycle.started_at`; `avgFieldWorkHours = mean(work / 3600)` over reports having such a cycle with `completed_at ≥ started_at` |
| SQL reference | `q2_4_ops_field_work_hours.avg_field_work_hours`; `q2_9_ops_stats_payload` |
| Aggregation level | Report level after collapsing cycles: latest `COMPLETED` cycle per report |
| Included statuses | Assignment status `COMPLETED` with both timestamps set |
| Excluded statuses | `CANCELLED`, `ASSIGNED`, `IN_PROGRESS`, `PENDING_REVIEW`, and completed rows missing a timestamp |
| Filtering rules | `a.team_id IN (SELECT team_id FROM scope)`; negative durations excluded and counted |
| NULL handling | `started_at IS NULL OR completed_at IS NULL` rows are dropped before the mean |
| Zero-denominator handling | `avg()` over an empty set returns `NULL` |
| Rounding precision | 2 decimals |
| Example calculation | Report `...-0001` completed cycle: started `11:00:00Z`, completed `14:30:00Z`, `3.5 h`, so `avgFieldWorkHours = 3.50` over one cycle |
| Expected JSON type | number |

#### K-13 proofRejectionRatePct

| Attribute | Value |
|---|---|
| Business definition | Of the proofs the team submitted that a reviewer has judged, what share was rejected. A direct measure of cleanup quality and photo discipline. |
| Mathematical formula | `proofRejectionRatePct = 100 × #{p : review_status = 'REJECTED'} / (#{p : APPROVED} + #{p : REJECTED})`, over proofs whose assignment belongs to the territory |
| SQL reference | `q2_5_ops_proof_rejection_rate.proof_rejection_rate_pct`; `q2_9_ops_stats_payload` |
| Aggregation level | Proof level; one row per proof, joined to exactly one assignment |
| Included statuses | `APPROVED` and `REJECTED` in the denominator |
| Excluded statuses | `PENDING` excluded from the denominator, still counted in `pending_proofs` |
| Filtering rules | `proofs p JOIN assignments a ON a.id = p.assignment_id WHERE a.team_id IN scope` |
| NULL handling | No decided proof gives a zero denominator, hence `NULL` |
| Zero-denominator handling | `NULLIF(approved + rejected, 0)` |
| Rounding precision | 2 decimals |
| Example calculation | One approved proof and no rejected proof gives `100 × 0 / 1 = 0.00` |
| Expected JSON type | number |

#### K-14 openReportIssueTickets

| Attribute | Value |
|---|---|
| Business definition | Problems citizens or crew reported about a specific incident that are still unresolved, and that the company must answer. |
| Mathematical formula | `openReportIssueTickets = #{ t : ticket_type = 'REPORT_ISSUE' ∧ status(t) ∈ {OPEN, IN_REVIEW, ESCALATED} ∧ area(report(t)) ∈ territory }` |
| SQL reference | `q2_6_ops_open_report_issue_tickets.open_report_issue_tickets`; `q2_9_ops_stats_payload` |
| Aggregation level | Ticket level |
| Included statuses | `OPEN`, `IN_REVIEW`, `ESCALATED` |
| Excluded statuses | `RESOLVED`, `CLOSED`, `CANCELLED`, and every `GENERAL_APP_FEEDBACK` ticket |
| Filtering rules | Ticket joins its report and that report's location; `ticket_type` filter is explicit even though the schema already routes feedback to the Platform Admin |
| NULL handling | `tickets.report_id` is NULL for feedback tickets, which the type filter removes before the join |
| Zero-denominator handling | Not a ratio |
| Rounding precision | None, integer |
| Example calculation | The seeded `REPORT_ISSUE` ticket on report `...-0001` is `ESCALATED`, so `openReportIssueTickets = 1` |
| Expected JSON type | integer |

#### K-15 severityDistribution

| Attribute | Value |
|---|---|
| Business definition | How the territory's open and closed incidents are distributed across the four severity levels, so the Ops Manager can see whether the load is critical or routine. |
| Mathematical formula | For each level `s`: `reportCount(s) = #{ r : area(r) ∈ territory ∧ status(r) ≠ 'CANCELLED' ∧ COALESCE(severity_level, 'UNSPECIFIED') = s }`, `sharePct(s) = 100 × reportCount(s) / total` |
| SQL reference | `q2_7_ops_severity_distribution`; `q2_9_ops_stats_payload` |
| Aggregation level | Severity bucket within the territory |
| Included statuses | All except `CANCELLED` |
| Excluded statuses | `CANCELLED` |
| Filtering rules | Ordered `report_count DESC, severity_level ASC`; every present bucket returned |
| NULL handling | `COALESCE(severity_level, 'UNSPECIFIED')`; unavoidable for `PENDING_AI` reports by constraint |
| Zero-denominator handling | `NULLIF(sum(count(*)) OVER (), 0)` |
| Rounding precision | `sharePct` 2 decimals |
| Example calculation | Heliopolis has one `HIGH` and one `UNSPECIFIED`, so each is `1` and `50.00` |
| Expected JSON type | array of `{severityLevel: string, reportCount: integer, sharePct: number}` |

#### K-16 priorityDistribution

| Attribute | Value |
|---|---|
| Business definition | How the territory's incidents are distributed across dispatch priorities, which drives the order in which the team works. |
| Mathematical formula | For each priority `p`: `reportCount(p) = #{ r : area(r) ∈ territory ∧ status(r) ≠ 'CANCELLED' ∧ COALESCE(priority, 'UNSPECIFIED') = p }`, `sharePct(p) = 100 × reportCount(p) / total` |
| SQL reference | `q2_8_ops_priority_distribution`; `q2_9_ops_stats_payload` |
| Aggregation level | Priority bucket within the territory |
| Included statuses | All except `CANCELLED` |
| Excluded statuses | `CANCELLED` |
| Filtering rules | Ordered `report_count DESC, priority ASC` |
| NULL handling | `COALESCE(priority, 'UNSPECIFIED')` |
| Zero-denominator handling | `NULLIF(sum(count(*)) OVER (), 0)` |
| Rounding precision | `sharePct` 2 decimals |
| Example calculation | Heliopolis has one `HIGH` and one `UNSPECIFIED`, so each is `1` and `50.00` |
| Expected JSON type | array of `{priority: string, reportCount: integer, sharePct: number}` |

### 9.3 Endpoint 3 KPIs

#### K-17 companyResolutionRatePct

| Attribute | Value |
|---|---|
| Business definition | Share of all the company's incidents that were verified as resolved, across every area it operates. |
| Mathematical formula | `resolutionRatePct = 100 × #{ r : company(area(r)) = :company_id ∧ status(r) = 'RESOLVED' } / #{ r : company(area(r)) = :company_id ∧ status(r) ≠ 'CANCELLED' }` |
| SQL reference | `q3_1_company_resolution`; `q3_7_company_stats_payload` |
| Aggregation level | Report level, company scope |
| Included statuses | Numerator `RESOLVED`; denominator all except `CANCELLED` |
| Excluded statuses | `CANCELLED` from both |
| Filtering rules | `reports -> locations -> areas` with `areas.company_id = :company_id`; each report has exactly one location, so no fan-out; `CANCELLED` is excluded by `FILTER (WHERE r.status <> 'CANCELLED')` on the counts, not by the `WHERE` clause |
| NULL handling | NULL when the company has no reports; payload maps to `0` |
| Zero-denominator handling | `NULLIF(count(*) FILTER (WHERE r.status <> 'CANCELLED'), 0)` |
| Rounding precision | 2 decimals |
| Example calculation | GreenCairo has 3 non-cancelled reports and 1 resolved, so `100 × 1 / 3 = 33.33` |
| Expected JSON type | number |

`q3_1_company_resolution` also returns `totalReports`, `resolvedReports`, `openBacklogCount` (K-24) and `cancelled_reports` so the payload needs no second round trip.

#### K-18 areaComparison (areas array)

| Attribute | Value |
|---|---|
| Business definition | Per-area volume, resolved count, backlog and rate, so the Company Manager can compare zones and spot the one that is falling behind. |
| Mathematical formula | For each area `A` of the company: `totalReports(A)`, `resolvedReports(A)`, `openBacklogCount(A)`, `resolutionRatePct(A) = 100 × resolvedReports(A) / totalReports(A)` |
| SQL reference | `q3_2_company_area_comparison`; `q3_7_company_stats_payload` |
| Aggregation level | Area level, one row per area of the company |
| Included statuses | Per-area counts use all except `CANCELLED` |
| Excluded statuses | `CANCELLED` |
| Filtering rules | Driven from `areas` with `LEFT JOIN` onto a pre-aggregated report CTE; an area with no reports appears with zeros; ordered `total_reports DESC, open_backlog_count DESC, name ASC` |
| NULL handling | `COALESCE(..., 0)` for an area with no report rows |
| Zero-denominator handling | `NULLIF(count(*), 0)` inside the per-area aggregate |
| Rounding precision | 2 decimals for the rate |
| Example calculation | Heliopolis `2 / 1 / 1 / 50.00`; Nasr City `1 / 0 / 1 / 0.00` |
| Expected JSON type | array of `{areaName: string, totalReports: integer, resolvedReports: integer, openBacklogCount: integer, resolutionRatePct: number}` |

#### K-19 opsManagerUtilizationPct

| Attribute | Value |
|---|---|
| Business definition | How much of the company's contracted Ops Manager capacity is taken, counting approved and pending accounts. Drives the capacity guard on hiring. |
| Mathematical formula | `opsManagerUtilizationPct = 100 × #{ u : u.company_id = :company_id ∧ u.role = 'OPERATIONS_MANAGER' ∧ u.account_status ∈ {ACTIVE, PENDING_APPROVAL} } / companies.max_ops_managers` |
| SQL reference | `q3_3_company_ops_manager_utilization`; `q3_7_company_stats_payload` |
| Aggregation level | Company level |
| Included statuses | `ACTIVE`, `PENDING_APPROVAL` |
| Excluded statuses | `REJECTED`, `SUSPENDED`, `DELETED`, and every non-Ops-Manager role |
| Filtering rules | `users.company_id` is the membership key; `q3_3` also counts through `teams.ops_manager_id` and both counts must agree |
| NULL handling | `max_ops_managers` is `NOT NULL` in the schema; `NULLIF` is still applied for defence |
| Zero-denominator handling | `NULLIF(c.max_ops_managers, 0)`; payload maps to `0` |
| Rounding precision | 2 decimals |
| Example calculation | 2 Ops Managers against `max_ops_managers = 5` gives `100 × 2 / 5 = 40.00` |
| Expected JSON type | number |

#### K-20 teamMemberUtilizationPct

| Attribute | Value |
|---|---|
| Business definition | How much of the company's cleaner capacity is taken, counting approved and pending accounts. |
| Mathematical formula | `teamMemberUtilizationPct = 100 × #{ u : u.company_id = :company_id ∧ u.role = 'TEAM_MEMBER' ∧ u.account_status ∈ {ACTIVE, PENDING_APPROVAL} } / companies.max_team_members` |
| SQL reference | `q3_4_company_team_member_utilization`; `q3_7_company_stats_payload` |
| Aggregation level | Company level |
| Included statuses | `ACTIVE`, `PENDING_APPROVAL` |
| Excluded statuses | `REJECTED`, `SUSPENDED`, `DELETED` |
| Filtering rules | Role is exactly `TEAM_MEMBER`; `COMPANY_MANAGER` and `OPERATIONS_MANAGER` are excluded even though they are staff |
| NULL handling | `max_team_members` is `NOT NULL`; `NULLIF` applied anyway |
| Zero-denominator handling | `NULLIF(c.max_team_members, 0)` |
| Rounding precision | 2 decimals |
| Example calculation | 4 counted members (3 `ACTIVE` + 1 `PENDING_APPROVAL`) against `max_team_members = 25` gives `16.00` |
| Expected JSON type | number |

#### K-21 activeTeamsCount

| Attribute | Value |
|---|---|
| Business definition | How many operational zones the company has activated. Zero triggers the Setup Mode banner on the company dashboard. |
| Mathematical formula | `activeTeamsCount = #{ t : t.company_id = :company_id ∧ t.active = TRUE }` |
| SQL reference | `q3_5_company_teams.active_teams_count`; `q3_7_company_stats_payload` |
| Aggregation level | Team level, company scope |
| Included statuses | `teams.active = TRUE` (a team/area pair that has at least one cleaner) |
| Excluded statuses | `teams.active = FALSE` |
| Filtering rules | `WHERE t.company_id = :company_id` |
| NULL handling | `active` is `NOT NULL DEFAULT FALSE` |
| Zero-denominator handling | Not a ratio |
| Rounding precision | None, integer |
| Example calculation | Both seeded teams are active, so `activeTeamsCount = 2` |
| Expected JSON type | integer |

#### K-22 totalTeamsCount

| Attribute | Value |
|---|---|
| Business definition | How many teams exist in the company, active or not. Read together with K-21 to distinguish "no zones" from "zones still being set up". |
| Mathematical formula | `totalTeamsCount = #{ t : t.company_id = :company_id }` |
| SQL reference | `q3_5_company_teams.total_teams_count`; `q3_7_company_stats_payload` |
| Aggregation level | Team level, company scope |
| Included statuses | Every team row |
| Excluded statuses | None |
| Filtering rules | `WHERE t.company_id = :company_id` |
| NULL handling | Not applicable |
| Zero-denominator handling | Not a ratio |
| Rounding precision | None, integer |
| Example calculation | Two seeded teams give `totalTeamsCount = 2` |
| Expected JSON type | integer |

#### K-23 escalatedTicketsCount

| Attribute | Value |
|---|---|
| Business definition | Incident complaints escalated to the Company Manager and still awaiting resolution. The oldest escalation is the one that hurts the citizen relationship most. |
| Mathematical formula | `escalatedTicketsCount = #{ t : t.ticket_type = 'REPORT_ISSUE' ∧ t.status = 'ESCALATED' ∧ company(report(t)) = :company_id }` |
| SQL reference | `q3_6_company_escalated_tickets`; `q3_7_company_stats_payload` |
| Aggregation level | Ticket level, counted `DISTINCT tickets.id` |
| Included statuses | `ESCALATED` only |
| Excluded statuses | `OPEN`, `IN_REVIEW`, `RESOLVED`, `CLOSED`, `CANCELLED`, and all `GENERAL_APP_FEEDBACK` |
| Filtering rules | Ticket to report to location to area to company; `chk_tickets_escalate_report_only` already forbids escalated feedback tickets |
| NULL handling | Feedback tickets have `report_id IS NULL` and cannot reach the join |
| Zero-denominator handling | Not a ratio |
| Rounding precision | None, integer |
| Example calculation | The single escalated `REPORT_ISSUE` ticket on report `...-0001` gives `1` |
| Expected JSON type | integer |

#### K-24 companyOpenBacklogCount

| Attribute | Value |
|---|---|
| Business definition | How many incidents across the whole company still need action. The company-level counterpart of K-07. |
| Mathematical formula | `openBacklogCount = #{ r : company(area(r)) = :company_id ∧ status(r) ∈ S_active }` |
| SQL reference | `q3_1_company_resolution.open_backlog_count`; `q3_7_company_stats_payload` |
| Aggregation level | Report level, company scope |
| Included statuses | The seven active statuses |
| Excluded statuses | `RESOLVED`, `CANCELLED` |
| Filtering rules | Same company scope as K-17 |
| NULL handling | Not applicable |
| Zero-denominator handling | Not a ratio |
| Rounding precision | None, integer |
| Example calculation | `ANALYZED` and `PENDING_AI` reports are active, so `openBacklogCount = 2` |
| Expected JSON type | integer |

---

## 10. Edge Cases and Business Rules

Each row names the condition, the required behaviour, and where the behaviour is implemented or proven. "Verified" means the case was executed against the database and the output is in Section 13.

| # | Condition | Required behaviour | Implementation | Evidence |
|---|---|---|---|---|
| E1 | Area with zero reports | Return one row of zeros; rates `0` in the payload, `NULL` in the scalar query; category list `[]` | `NULLIF` + `COALESCE` in `q1_1`, `q1_2`, `q1_5` | Verified with a zero-match identifier, Section 13.2 |
| E2 | Area identifier that matches no area | Same zero payload, `areaName: null`; backend returns 404 after `q0_1_area_scope` returns no row | `q0_1`, `q1_5` | Verified, Section 13.2 |
| E3 | Report resolved with `resolved_at IS NULL` | Excluded from the mean, counted in `excluded_missing_resolved_at` | `q1_2` | Constraint `chk_reports_resolved_after_created` permits it, so the guard is required; integrity check reports 0 such rows today |
| E4 | `resolved_at < created_at` | Excluded from the mean, counted in `excluded_negative_interval` | `q1_2`, `q2_3`, `q2_4` | Integrity query `q4_5` reports 0 |
| E5 | Report with `category_id IS NULL` (`PENDING_AI`) | Counted under `UNCLASSIFIED`, never dropped | `COALESCE(c.name, 'UNCLASSIFIED')` in `q1_3`, `q1_5` | Verified: Heliopolis returns an `UNCLASSIFIED` row with 1 report |
| E6 | Report with NULL severity or priority | Counted under `UNSPECIFIED` in the distribution | `COALESCE` in `q2_7`, `q2_8`, `q2_9` | Verified: `UNSPECIFIED` 1, share 50.00 |
| E7 | Report with no assignment at all | Counted in report-level KPIs, absent from dispatch KPIs | report queries never join `assignments`; `q2_3` reads assignments only | Verified: `q4_3` reports `reports_without_assignment = 1` |
| E8 | Report with several assignment cycles | Counted once in report-level KPIs; one duration value in assignment-level KPIs | `DISTINCT ON (report_id)` in `q2_3`, `q2_4`; Section 11 | Verified on a synthetic fixture, `q4_7`, Section 13.4 |
| E9 | Assignment with NULL `started_at` or `completed_at` | Excluded from field-work duration | `WHERE started_at IS NOT NULL AND completed_at IS NOT NULL` in `q2_4` | Verified: only one of two seeded assignments qualifies |
| E10 | Proof still `PENDING` | Excluded from the rejection-rate denominator, still counted in `pending_proofs` | `NULLIF(approved + rejected, 0)` in `q2_5` | Verified: 0 pending today; the guard is still exercised by the empty-state run |
| E11 | Report with no proofs | Contributes nothing to the proof rate; no division by zero | `q2_5` aggregates proofs only | Verified: `q2_5` returns 1 total proof with no error |
| E12 | Zero decided proofs in scope | `proofRejectionRatePct` is `NULL` in SQL, `0` in the payload | `NULLIF` in `q2_5`, `COALESCE` in `q2_9` | Verified with zero-match identifier |
| E13 | Company with no reports | Zeros for counts, `0` for rates, empty `areas` handling per area rows | `COALESCE` in `q3_1`, `q3_7` | Verified, Section 13.3 |
| E14 | Company identifier that matches no company | Payload query returns no row; backend returns 404 | `q3_7` anchored on the company CTE | Verified: zero rows returned |
| E15 | Area of the company with zero reports | Appears in `areas[]` with zeros | `LEFT JOIN` in `q3_2`, `q3_7` | Verified: both seeded areas appear with their real counts |
| E16 | Capacity ceiling of zero | Rate `NULL` in SQL, `0` in payload | `NULLIF(c.max_ops_managers, 0)` | Guard present; schema forbids a zero ceiling (`CHECK >= 1`) |
| E17 | Staff member approved but not yet in a team | Still counted in utilization | Counters read `users.company_id`, not `users.team_id` | Verified: 4 counted members, 3 of them assigned to teams |
| E18 | Ticket on a report outside the territory | Not counted | Ticket queries join through the report's location | Verified: only 1 of 2 seeded tickets is a company `REPORT_ISSUE` |
| E19 | `GENERAL_APP_FEEDBACK` ticket | Never counted on a company dashboard | Explicit `ticket_type = 'REPORT_ISSUE'` filter | Verified: `q4_6` shows 1 feedback ticket that no company KPI counts |
| E20 | Empty operational dataset | Every aggregate query returns one row of zeros or NULLs, never zero rows | Aggregate-only `SELECT` without `GROUP BY` | Verified with zero-match identifiers |

### 10.1 Rules that are easy to get wrong

1. `PENDING_REVIEW` is active, not resolved. Work submitted but not approved is still open (E7 in the backlog set). Only `RESOLVED` counts.
2. `CANCELLED` is excluded from the denominator, not from the status chart. A dashboard that hides cancelled reports entirely makes the totals unauditable.
3. `proofs.review_status = 'PENDING'` must not enter the rejection rate. A pending proof is not a rejection, and including it as a non-rejection silently improves the rate.
4. `users.team_id` is not a scope key for an Ops Manager. The CHECK constraint keeps it NULL, so a naive `WHERE u.team_id = :team_id` returns nothing at all.
5. `areas.team_id` is `UNIQUE`, so a team cannot own two areas. Any query that assumes a team may have several areas will over-join the day the schema changes.

---

## 11. Assignment and Double-Counting Prevention

This is the part of the task that decides whether the numbers are true. A reopened report can carry several assignment rows, and a careless join turns one incident into three.

### 11.1 Why the risk is structural

`assignments` has no unique constraint on `report_id`. The only uniqueness the schema enforces is partial:

```sql
CREATE UNIQUE INDEX uq_active_assignment_per_report
    ON public.assignments(report_id)
    WHERE status IN ('ASSIGNED', 'IN_PROGRESS', 'PENDING_REVIEW');
```

So a report may hold at most one *active* assignment, and any number of historical ones: `CANCELLED` cycles from a re-route, and `COMPLETED` cycles from earlier resolutions that were later reopened. The business flow guarantees this: an Ops Manager cancels an assignment, the report returns to the pool and is re-routed to a second-optimal area, and later the citizen may reopen a resolved report, creating yet another cycle.

### 11.2 The three rules

**R1. Report-level metrics read `reports` as the driving table.** Assignment facts are attached with `EXISTS` or a pre-aggregated CTE, never with a plain `JOIN` that can multiply a report row.

```sql
-- correct: one row per report, assignment only tested for existence
SELECT count(*) FROM reports r
JOIN locations l ON l.id = r.location_id
WHERE l.area_id = :area_id
  AND EXISTS (SELECT 1 FROM assignments a WHERE a.report_id = r.id);

-- wrong: one row per assignment cycle
SELECT count(*) FROM reports r
JOIN locations l ON l.id = r.location_id
JOIN assignments a ON a.report_id = r.id
WHERE l.area_id = :area_id;
```

The wrong version fails in both directions, and the live seed proves it. `q4_3_naive_vs_guarded_area_count` returns `naive_join_row_count = 1` against `guarded_report_count = 2` for Heliopolis, because the area has one report with an assignment and one report with none. The naive join loses the unassigned `PENDING_AI` report entirely. Add a second cycle to the first report and the same query over-counts instead. Under-count and over-count in the same expression is why this rule is written down rather than left to care.

**R2. Assignment-level metrics collapse to one row per report before averaging.** A report that went through three cycles must contribute one value, not three, or a frequently re-dispatched report silently dominates the mean.

```sql
first_cycle AS (
    SELECT DISTINCT ON (a.report_id) a.report_id, a.assigned_at, r.created_at
    FROM assignments a JOIN reports r ON r.id = a.report_id
    WHERE a.team_id IN (SELECT team_id FROM scope)
    ORDER BY a.report_id, a.assigned_at ASC, a.id ASC   -- deterministic tie-break
)
```

`DISTINCT ON` without the tie-break on `a.id` would be non-deterministic when two cycles share a timestamp, which is why the ORDER BY carries it.

**R3. Proof-level metrics aggregate from `proofs` upward.** A proof belongs to exactly one assignment, so counting `proofs` joined to `assignments` is safe. Counting `proofs` joined to `reports` *while also* joining `assignments` is not: each proof would repeat once per cycle.

```sql
-- correct: one row per proof
FROM proofs p JOIN assignments a ON a.id = p.assignment_id

-- wrong: proof repeated once per assignment cycle of the report
FROM reports r
JOIN assignments a ON a.report_id = r.id
JOIN proofs p      ON p.report_id = r.id
```

The composite foreign key `fk_proofs_assignment_report_match (assignment_id, report_id) REFERENCES assignments(id, report_id)` is what makes the safe join safe: a proof's `report_id` is guaranteed to be the report of its assignment, so joining through the assignment can never attach a proof to the wrong incident.

### 11.3 Which cycle each duration metric uses

| Metric | Cycle chosen | Reason |
|---|---|---|
| `avgDispatchLagHours` | First cycle (`assigned_at ASC`) | The KPI measures how fast the incident was first picked up. A later cycle measures recovery, not dispatch. |
| `avgFieldWorkHours` | Latest `COMPLETED` cycle (`assigned_at DESC`) | The KPI measures how long the crew that actually finished the job was on site. An earlier abandoned cycle would measure a different question. |

Both choices are stated in the SQL comments next to the `DISTINCT ON`, so a future change is a visible decision rather than a silent one.

### 11.4 The seeded case where the two scopes disagree

Report `90000000-0000-0000-0000-000000000003` is the re-route scenario. Its only assignment is `a0000000-...-0002`, status `CANCELLED`, on the Heliopolis team, while its location now belongs to Nasr City District. Verified consequences:

- Territory backlog for Omar Sherif (Heliopolis) counts 2 reports, and this report is not one of them.
- Dispatch lag for the same Ops Manager counts 2 dispatched reports, and this report *is* one of them, with a lag of `0.33 h`.

Both are correct under the definitions in Section 7.5. The report sits in Nasr City now, so it is not part of the Heliopolis backlog; but a Heliopolis crew was once dispatched to it, so the dispatch history is Heliopolis history. A dashboard that showed the same number in both places would have to misreport one of them. The consequence for review: never sum `openBacklogCount` and `avgDispatchLagHours` coverage and expect them to reconcile, and never re-scope dispatch history to the current area, because the historical team is the only team that acted.

### 11.5 Proof of the guard

Two independent checks, both executed:

1. **Live data.** `q4_3_naive_vs_guarded_area_count` on Heliopolis returns naive `1`, guarded `2`, with `reports_without_assignment = 1`. The failure mode here is under-count.
2. **Synthetic multi-cycle fixture.** The dev seed has no report with more than one cycle, so `q4_7_synthetic_multicycle_guard` builds a fixture inside a single `SELECT` (nothing is written). It contains `R-1` with three cycles (one cancelled, two completed at 2.0 h and 4.0 h) and three proofs, and `R-2` with one cycle and one proof.

| Measure | Naive | Guarded | Reading |
|---|---|---|---|
| Report rows for two reports | 4 | 2 | The plain join inflates each report once per cycle |
| Proof rows for four proofs | 10 | 4 | Proofs repeat once per cycle of their report |
| Mean cycle duration (hours) | 2.33 | 2.00 | Averaging cycles weights the re-dispatched report 3:1 against the single-cycle report |

The third row is the one that hides in production: nothing crashes, the number simply drifts toward whichever reports were dispatched most often.

### 11.6 Review checklist

- Does any report-level query join `assignments` without `DISTINCT` or a pre-aggregate? Reject it.
- Does every duration KPI collapse to one row per report before `avg()`? Check the `DISTINCT ON` and its tie-break.
- Are proofs counted through `assignments`, not through `reports`? Check the join key.
- Is any ticket count added to a report count? They are different units.
- Does the KPI name still describe the level it measures after the change?

---

## 12. SQL Implementation References

### 12.1 Query index

| Query id | Section | Endpoint | Purpose | Parameters |
|---|---|---|---|---|
| `q0_1_area_scope` | 0 | area | Resolve area, team and company header | `area_id` |
| `q0_2_ops_manager_scope` | 0 | operations | Resolve Ops Manager, team and area | `ops_manager_id` |
| `q0_3_company_scope` | 0 | company | Resolve company header and capacity | `company_id` |
| `q1_1_area_report_totals` | 1 | area | K-01, K-02, K-03, K-04 | `area_id` |
| `q1_2_area_avg_cleanup_hours` | 1 | area | K-05 | `area_id` |
| `q1_3_area_top_categories` | 1 | area | K-06 | `area_id` |
| `q1_4_area_status_breakdown` | 1 | area | Audit the CANCELLED rule | `area_id` |
| `q1_5_area_stats_payload` | 1 | area | Whole response payload | `area_id` |
| `q2_1_ops_scope_summary` | 2 | operations | Territory header | `ops_manager_id` |
| `q2_2_ops_report_counts` | 2 | operations | K-07, K-08, K-09, K-10 | `ops_manager_id` |
| `q2_3_ops_dispatch_lag` | 2 | operations | K-11 | `ops_manager_id` |
| `q2_4_ops_field_work_hours` | 2 | operations | K-12 | `ops_manager_id` |
| `q2_5_ops_proof_rejection_rate` | 2 | operations | K-13 | `ops_manager_id` |
| `q2_6_ops_open_report_issue_tickets` | 2 | operations | K-14 | `ops_manager_id` |
| `q2_7_ops_severity_distribution` | 2 | operations | K-15 | `ops_manager_id` |
| `q2_8_ops_priority_distribution` | 2 | operations | K-16 | `ops_manager_id` |
| `q2_9_ops_stats_payload` | 2 | operations | Whole response payload | `ops_manager_id` |
| `q3_1_company_resolution` | 3 | company | K-17, K-24 | `company_id` |
| `q3_2_company_area_comparison` | 3 | company | K-18 | `company_id` |
| `q3_3_company_ops_manager_utilization` | 3 | company | K-19 | `company_id` |
| `q3_4_company_team_member_utilization` | 3 | company | K-20 | `company_id` |
| `q3_5_company_teams` | 3 | company | K-21, K-22 | `company_id` |
| `q3_6_company_escalated_tickets` | 3 | company | K-23 | `company_id` |
| `q3_7_company_stats_payload` | 3 | company | Whole response payload | `company_id` |
| `q4_1_table_inventory` | 4 | support | Row counts of all 12 tables | none |
| `q4_2_assignment_cycles_per_report` | 4 | support | Cycles per report | none |
| `q4_3_naive_vs_guarded_area_count` | 4 | support | Double-count demonstration on live data | `area_id` |
| `q4_4_proof_fanout_check` | 4 | support | Proof counting proof | `ops_manager_id` |
| `q4_5_integrity_checks` | 4 | support | Ten referential and temporal invariants | none |
| `q4_6_enum_and_role_inventory` | 4 | support | Enum values present in the data | none |
| `q4_7_synthetic_multicycle_guard` | 4 | support | Multi-cycle fixture, nothing written | none |
| `q4_8_company_status_distribution` | 4 | support | Status mix for the chart | `company_id` |

### 12.2 Parameter binding per consumer

| Consumer | Binding style | Note |
|---|---|---|
| PostgreSQL `psql` | `\set area_id 'uuid'` then `:area_id` | Interactive verification only; `psql` substitutes textually, so never use it with untrusted input |
| Spring Data JPA native query | `:area_id` | Native named parameters match this file verbatim, which is why the `:name` style was chosen |
| psycopg2 harness | `%(area_id)s` with a parameter dictionary | The harness rewrites `:name` to `%(name)s`; the documented interface stays `:name` |
| JDBC `PreparedStatement` | `?` with positional binding | Translate in order; do not interpolate |

### 12.3 Running the verification yourself

```bash
export DATABASE_URL='postgresql://<user>:<password>@<host>/CleanOps_db?sslmode=require'
python3 scripts/analytics/verify_kpi_queries.py
python3 scripts/analytics/build_kpi_charts.py
python3 scripts/analytics/build_kpi_spec.py
```

The scripts read `DATABASE_URL` from the environment and never print it. The verification session is opened read-only, so an accidental write would be rejected by the server rather than executed.

---

## 13. Verified Query Outputs (executed on the dev database)

### 13.1 How these outputs were captured

`scripts/analytics/verify_kpi_queries.py` parses `kpi_queries.sql` by its `-- @query:` markers, binds the documented parameters, executes each statement in a read-only session against `CleanOps_db`, and records the column names, the returned rows, the row count and the execution time in `docs/analytics/kpi_verification.json`. Everything in this section is copied from that file by `scripts/analytics/build_kpi_spec.py`. Nothing here is typed by hand, and nothing here was produced by a database other than the dev branch named in Section 1.2.

The same execution is written out a second way, per query, in `docs/analytics/query_results/seed_expected_outputs.json`: one entry per statement, carrying the query name, the execution timestamp, the database and the rows the server returned. That file states in its header that the entries are executed results and not expectations. Both files are the reviewable trail for this section. Neither was generated by reading `02_seed.sql`; the only thing the seed supplies is the fixture rows the queries aggregate.

Scope identifiers used. These are the seeded dev fixtures, so the queries have rows to read; they identify which fixture the run targeted and supply no returned value:

| Parameter | Value | Entity |
|---|---|---|
| `area_id` | `60000000-0000-0000-0000-000000000001` | Heliopolis District (CAI-HEL) |
| `company_id` | `40000000-0000-0000-0000-000000000001` | GreenCairo Waste Services |
| `ops_manager_id` | `20000000-0000-0000-0000-000000000007` | Omar Sherif, Heliopolis Alpha Team |

### 13.2 Endpoint 1 outputs

#### `q0_1_area_scope`

Executed OK in 66.5 ms; 1 row returned; `area_id` = `60000000-0000-0000-0000-000000000001`.

| area_id | area_name | zone_code | area_active | team_id | team_name | team_active | company_id | company_name | region_name |
|---|---|---|---|---|---|---|---|---|---|
| 60000000-0000-0000-0000-000000000001 | Heliopolis District | CAI-HEL | TRUE | 50000000-0000-0000-0000-000000000001 | Heliopolis Alpha Team | TRUE | 40000000-0000-0000-0000-000000000001 | GreenCairo Waste Services | Cairo Governorate |

#### `q1_1_area_report_totals`

Executed OK in 66.6 ms; 1 row returned; `area_id` = `60000000-0000-0000-0000-000000000001`.

| total_reports | resolved_reports | active_reports | cancelled_reports | unclassified_reports | resolution_rate_pct |
|---|---|---|---|---|---|
| 2 | 1 | 1 | 0 | 0 | 50.00 |

#### `q1_2_area_avg_cleanup_hours`

Executed OK in 66.6 ms; 1 row returned; `area_id` = `60000000-0000-0000-0000-000000000001`.

| resolved_reports | excluded_missing_resolved_at | excluded_negative_interval | avg_cleanup_hours | min_cleanup_hours | max_cleanup_hours |
|---|---|---|---|---|---|
| 1 | 0 | 0 | 5.50 | 5.50 | 5.50 |

#### `q1_3_area_top_categories`

Executed OK in 67.3 ms; 2 rows returned; `area_id` = `60000000-0000-0000-0000-000000000001`.

| category_name | report_count | share_pct |
|---|---|---|
| Plastic | 1 | 50.00 |
| UNCLASSIFIED | 1 | 50.00 |

#### `q1_4_area_status_breakdown`

Executed OK in 66.5 ms; 2 rows returned; `area_id` = `60000000-0000-0000-0000-000000000001`.

| status | report_count |
|---|---|
| PENDING_AI | 1 |
| RESOLVED | 1 |

#### `q1_5_area_stats_payload`

Executed OK in 67.2 ms; 1 row returned; `area_id` = `60000000-0000-0000-0000-000000000001`.

```json
{
  "areaId": "60000000-0000-0000-0000-000000000001",
  "areaName": "Heliopolis District",
  "totalReports": 2,
  "activeReports": 1,
  "topCategories": [
    {
      "sharePct": 50.0,
      "reportCount": 1,
      "categoryName": "Plastic"
    },
    {
      "sharePct": 50.0,
      "reportCount": 1,
      "categoryName": "UNCLASSIFIED"
    }
  ],
  "avgCleanupHours": 5.5,
  "resolvedReports": 1,
  "resolutionRatePct": 50.0
}
```

### 13.3 Endpoint 2 outputs

#### `q0_2_ops_manager_scope`

Executed OK in 66.8 ms; 1 row returned; `ops_manager_id` = `20000000-0000-0000-0000-000000000007`.

| ops_manager_id | ops_manager_name | role | account_status | company_id | company_name | team_id | team_name | area_id | area_name |
|---|---|---|---|---|---|---|---|---|---|
| 20000000-0000-0000-0000-000000000007 | Omar Sherif | OPERATIONS_MANAGER | ACTIVE | 40000000-0000-0000-0000-000000000001 | GreenCairo Waste Services | 50000000-0000-0000-0000-000000000001 | Heliopolis Alpha Team | 60000000-0000-0000-0000-000000000001 | Heliopolis District |

#### `q2_1_ops_scope_summary`

Executed OK in 66.4 ms; 1 row returned; `ops_manager_id` = `20000000-0000-0000-0000-000000000007`.

| team_id | team_name | area_id | area_name | area_active |
|---|---|---|---|---|
| 50000000-0000-0000-0000-000000000001 | Heliopolis Alpha Team | 60000000-0000-0000-0000-000000000001 | Heliopolis District | TRUE |

#### `q2_2_ops_report_counts`

Executed OK in 67.0 ms; 1 row returned; `ops_manager_id` = `20000000-0000-0000-0000-000000000007`.

| total_reports | open_backlog_count | pending_ai_count | reopened_count | resolved_reports | cancelled_reports | reopen_rate_pct |
|---|---|---|---|---|---|---|
| 2 | 1 | 1 | 0 | 1 | 0 | 0.00 |

#### `q2_3_ops_dispatch_lag`

Executed OK in 66.9 ms; 1 row returned; `ops_manager_id` = `20000000-0000-0000-0000-000000000007`.

| dispatched_reports | excluded_negative_interval | avg_dispatch_lag_hours | min_dispatch_lag_hours | max_dispatch_lag_hours |
|---|---|---|---|---|
| 2 | 0 | 0.67 | 0.33 | 1.00 |

#### `q2_4_ops_field_work_hours`

Executed OK in 67.8 ms; 1 row returned; `ops_manager_id` = `20000000-0000-0000-0000-000000000007`.

| completed_cycles | excluded_negative_interval | avg_field_work_hours | min_field_work_hours | max_field_work_hours |
|---|---|---|---|---|
| 1 | 0 | 3.50 | 3.50 | 3.50 |

#### `q2_5_ops_proof_rejection_rate`

Executed OK in 66.8 ms; 1 row returned; `ops_manager_id` = `20000000-0000-0000-0000-000000000007`.

| total_proofs | approved_proofs | rejected_proofs | pending_proofs | proof_rejection_rate_pct |
|---|---|---|---|---|
| 1 | 1 | 0 | 0 | 0.00 |

#### `q2_6_ops_open_report_issue_tickets`

Executed OK in 66.9 ms; 1 row returned; `ops_manager_id` = `20000000-0000-0000-0000-000000000007`.

| open_report_issue_tickets | open_count | in_review_count | escalated_count | affected_reports |
|---|---|---|---|---|
| 1 | 0 | 0 | 1 | 1 |

#### `q2_7_ops_severity_distribution`

Executed OK in 66.9 ms; 2 rows returned; `ops_manager_id` = `20000000-0000-0000-0000-000000000007`.

| severity_level | report_count | share_pct |
|---|---|---|
| HIGH | 1 | 50.00 |
| UNSPECIFIED | 1 | 50.00 |

#### `q2_8_ops_priority_distribution`

Executed OK in 66.7 ms; 2 rows returned; `ops_manager_id` = `20000000-0000-0000-0000-000000000007`.

| priority | report_count | share_pct |
|---|---|---|
| HIGH | 1 | 50.00 |
| UNSPECIFIED | 1 | 50.00 |

#### `q2_9_ops_stats_payload`

Executed OK in 70.2 ms; 1 row returned; `ops_manager_id` = `20000000-0000-0000-0000-000000000007`.

```json
{
  "scopeAreas": [
    {
      "areaId": "60000000-0000-0000-0000-000000000001"
    }
  ],
  "opsManagerId": "20000000-0000-0000-0000-000000000007",
  "reopenRatePct": 0.0,
  "reopenedCount": 0,
  "pendingAiCount": 1,
  "openBacklogCount": 1,
  "avgFieldWorkHours": 3.5,
  "avgDispatchLagHours": 0.67,
  "priorityDistribution": [
    {
      "priority": "HIGH",
      "sharePct": 50.0,
      "reportCount": 1
    },
    {
      "priority": "UNSPECIFIED",
      "sharePct": 50.0,
      "reportCount": 1
    }
  ],
  "severityDistribution": [
    {
      "sharePct": 50.0,
      "reportCount": 1,
      "severityLevel": "HIGH"
    },
    {
      "sharePct": 50.0,
      "reportCount": 1,
      "severityLevel": "UNSPECIFIED"
    }
  ],
  "proofRejectionRatePct": 0.0,
  "openReportIssueTickets": 1
}
```

### 13.4 Endpoint 3 outputs

#### `q0_3_company_scope`

Executed OK in 67.0 ms; 1 row returned; `company_id` = `40000000-0000-0000-0000-000000000001`.

| company_id | company_name | region_name | active | max_ops_managers | max_team_members | total_teams | active_teams | total_areas |
|---|---|---|---|---|---|---|---|---|
| 40000000-0000-0000-0000-000000000001 | GreenCairo Waste Services | Cairo Governorate | TRUE | 5 | 25 | 2 | 2 | 2 |

#### `q3_1_company_resolution`

Executed OK in 66.7 ms; 1 row returned; `company_id` = `40000000-0000-0000-0000-000000000001`.

| total_reports | resolved_reports | open_backlog_count | cancelled_reports | resolution_rate_pct |
|---|---|---|---|---|
| 3 | 1 | 2 | 0 | 33.33 |

#### `q3_2_company_area_comparison`

Executed OK in 67.1 ms; 2 rows returned; `company_id` = `40000000-0000-0000-0000-000000000001`.

| area_id | area_name | zone_code | area_active | total_reports | resolved_reports | open_backlog_count | resolution_rate_pct |
|---|---|---|---|---|---|---|---|
| 60000000-0000-0000-0000-000000000001 | Heliopolis District | CAI-HEL | TRUE | 2 | 1 | 1 | 50.00 |
| 60000000-0000-0000-0000-000000000002 | Nasr City District | CAI-NSR | TRUE | 1 | 0 | 1 | 0.00 |

#### `q3_3_company_ops_manager_utilization`

Executed OK in 66.8 ms; 1 row returned; `company_id` = `40000000-0000-0000-0000-000000000001`.

| company_id | max_ops_managers | counted_ops_managers | counted_ops_managers_by_team_lead | ops_manager_utilization_pct |
|---|---|---|---|---|
| 40000000-0000-0000-0000-000000000001 | 5 | 2 | 2 | 40.00 |

#### `q3_4_company_team_member_utilization`

Executed OK in 67.0 ms; 1 row returned; `company_id` = `40000000-0000-0000-0000-000000000001`.

| company_id | max_team_members | counted_team_members | active_team_members | pending_team_members | team_member_utilization_pct |
|---|---|---|---|---|---|
| 40000000-0000-0000-0000-000000000001 | 25 | 4 | 3 | 1 | 16.00 |

#### `q3_5_company_teams`

Executed OK in 66.4 ms; 1 row returned; `company_id` = `40000000-0000-0000-0000-000000000001`.

| total_teams_count | active_teams_count | inactive_teams_count |
|---|---|---|
| 2 | 2 | 0 |

#### `q3_6_company_escalated_tickets`

Executed OK in 66.8 ms; 1 row returned; `company_id` = `40000000-0000-0000-0000-000000000001`.

| escalated_tickets_count | escalated_reports | escalated_ticket_rows |
|---|---|---|
| 1 | 1 | 1 |

#### `q3_7_company_stats_payload`

Executed OK in 68.2 ms; 1 row returned; `company_id` = `40000000-0000-0000-0000-000000000001`.

```json
{
  "areas": [
    {
      "areaName": "Heliopolis District",
      "totalReports": 2,
      "resolvedReports": 1,
      "openBacklogCount": 1,
      "resolutionRatePct": 50.0
    },
    {
      "areaName": "Nasr City District",
      "totalReports": 1,
      "resolvedReports": 0,
      "openBacklogCount": 1,
      "resolutionRatePct": 0.0
    }
  ],
  "companyId": "40000000-0000-0000-0000-000000000001",
  "regionName": "Cairo Governorate",
  "companyName": "GreenCairo Waste Services",
  "totalReports": 3,
  "resolvedReports": 1,
  "totalTeamsCount": 2,
  "activeTeamsCount": 2,
  "openBacklogCount": 2,
  "resolutionRatePct": 33.33,
  "escalatedTicketsCount": 1,
  "opsManagerUtilizationPct": 40.0,
  "teamMemberUtilizationPct": 16.0
}
```

### 13.5 Supporting verification outputs

#### `q4_1_table_inventory`

Executed OK in 67.0 ms; 12 rows returned; no parameters.

| table_name | row_count |
|---|---|
| applications | 2 |
| areas | 2 |
| assignments | 2 |
| categories | 5 |
| companies | 1 |
| images | 3 |
| locations | 3 |
| proofs | 1 |
| reports | 3 |
| teams | 2 |
| tickets | 2 |
| users | 12 |

#### `q4_2_assignment_cycles_per_report`

Executed OK in 67.0 ms; 3 rows returned; no parameters.

| report_id | report_status | assignment_cycles | cancelled_cycles | completed_cycles | cycle_statuses | last_assigned_at |
|---|---|---|---|---|---|---|
| 90000000-0000-0000-0000-000000000003 | ANALYZED | 1 | 1 | 0 | CANCELLED | 2026-12-07 14:30:00+00:00 |
| 90000000-0000-0000-0000-000000000001 | RESOLVED | 1 | 0 | 1 | COMPLETED | 2026-12-05 10:00:00+00:00 |
| 90000000-0000-0000-0000-000000000002 | PENDING_AI | 0 | 0 | 0 | NULL | NULL |

#### `q4_3_naive_vs_guarded_area_count`

Executed OK in 67.0 ms; 1 row returned; `area_id` = `60000000-0000-0000-0000-000000000001`.

| naive_join_row_count | guarded_report_count | reports_with_any_assignment | reports_without_assignment |
|---|---|---|---|
| 1 | 2 | 1 | 1 |

#### `q4_4_proof_fanout_check`

Executed OK in 67.2 ms; 1 row returned; `ops_manager_id` = `20000000-0000-0000-0000-000000000007`.

| proofs_direct_count | proofs_through_report_join | proofs_distinct_through_join |
|---|---|---|
| 1 | 1 | 1 |

#### `q4_5_integrity_checks`

Executed OK in 67.1 ms; 1 row returned; no parameters.

| orphan_proofs | proof_report_mismatch | orphan_reports | orphan_locations | orphan_areas | assignment_before_report | start_before_assignment | completion_before_assignment | resolved_without_timestamp | unresolved_with_timestamp |
|---|---|---|---|---|---|---|---|---|---|
| 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |

#### `q4_6_enum_and_role_inventory`

Executed OK in 67.0 ms; 24 rows returned; no parameters.

| column_name | value | row_count |
|---|---|---|
| assignments.status | CANCELLED | 1 |
| assignments.status | COMPLETED | 1 |
| proofs.review_status | APPROVED | 1 |
| reports.priority | HIGH | 1 |
| reports.priority | NULL | 1 |
| reports.priority | URGENT | 1 |
| reports.severity_level | CRITICAL | 1 |
| reports.severity_level | HIGH | 1 |
| reports.severity_level | NULL | 1 |
| reports.status | ANALYZED | 1 |
| reports.status | PENDING_AI | 1 |
| reports.status | RESOLVED | 1 |
| tickets.status | ESCALATED | 1 |
| tickets.status | IN_REVIEW | 1 |
| tickets.ticket_type | GENERAL_APP_FEEDBACK | 1 |
| tickets.ticket_type | REPORT_ISSUE | 1 |
| users.account_status | ACTIVE | 9 |
| users.account_status | PENDING_APPROVAL | 2 |
| users.account_status | DELETED | 1 |
| users.role | TEAM_MEMBER | 4 |
| users.role | CITIZEN | 3 |
| users.role | COMPANY_MANAGER | 2 |
| users.role | OPERATIONS_MANAGER | 2 |
| users.role | PLATFORM_ADMIN | 1 |

#### `q4_7_synthetic_multicycle_guard`

Executed OK in 67.9 ms; 1 row returned; no parameters.

| naive_report_rows | guarded_report_count | naive_proof_rows | guarded_proof_count | cycles_average_hours | report_average_hours |
|---|---|---|---|---|---|
| 4 | 2 | 10 | 4 | 2.33 | 2.00 |

#### `q4_8_company_status_distribution`

Executed OK in 66.8 ms; 3 rows returned; `company_id` = `40000000-0000-0000-0000-000000000001`.

| status | report_count | share_pct |
|---|---|---|
| ANALYZED | 1 | 33.33 |
| PENDING_AI | 1 | 33.33 |
| RESOLVED | 1 | 33.33 |

### 13.6 Empty-state executions

Each query below was executed a second time with an identifier that matches no row (`00000000-0000-0000-0000-000000000000`), to prove the zero-denominator and empty-result behaviour on the real server rather than by reading the code.

#### `q1_1_area_report_totals` (zero-match identifier)

| total_reports | resolved_reports | active_reports | cancelled_reports | unclassified_reports | resolution_rate_pct |
|---|---|---|---|---|---|
| 0 | 0 | 0 | 0 | 0 | NULL |

#### `q1_2_area_avg_cleanup_hours` (zero-match identifier)

| resolved_reports | excluded_missing_resolved_at | excluded_negative_interval | avg_cleanup_hours | min_cleanup_hours | max_cleanup_hours |
|---|---|---|---|---|---|
| 0 | 0 | 0 | NULL | NULL | NULL |

#### `q1_3_area_top_categories` (zero-match identifier)

No rows returned, which is the verified empty-state behaviour.

#### `q1_5_area_stats_payload` (zero-match identifier)

```json
{
  "areaId": "00000000-0000-0000-0000-000000000000",
  "areaName": null,
  "totalReports": 0,
  "activeReports": 0,
  "topCategories": [],
  "avgCleanupHours": 0,
  "resolvedReports": 0,
  "resolutionRatePct": 0
}
```

#### `q2_2_ops_report_counts` (zero-match identifier)

| total_reports | open_backlog_count | pending_ai_count | reopened_count | resolved_reports | cancelled_reports | reopen_rate_pct |
|---|---|---|---|---|---|---|
| 0 | 0 | 0 | 0 | 0 | 0 | NULL |

#### `q2_3_ops_dispatch_lag` (zero-match identifier)

| dispatched_reports | excluded_negative_interval | avg_dispatch_lag_hours | min_dispatch_lag_hours | max_dispatch_lag_hours |
|---|---|---|---|---|
| 0 | 0 | NULL | NULL | NULL |

#### `q2_5_ops_proof_rejection_rate` (zero-match identifier)

| total_proofs | approved_proofs | rejected_proofs | pending_proofs | proof_rejection_rate_pct |
|---|---|---|---|---|
| 0 | 0 | 0 | 0 | NULL |

#### `q3_1_company_resolution` (zero-match identifier)

| total_reports | resolved_reports | open_backlog_count | cancelled_reports | resolution_rate_pct |
|---|---|---|---|---|
| 0 | 0 | 0 | 0 | NULL |

#### `q3_5_company_teams` (zero-match identifier)

| total_teams_count | active_teams_count | inactive_teams_count |
|---|---|---|
| 0 | 0 | 0 |

#### `q3_7_company_stats_payload` (zero-match identifier)

No rows returned, which is the verified empty-state behaviour.

Two behaviours deserve a note:

- `q1_5_area_stats_payload` still returns one row with zeros and `areaName: null`, because its aggregate CTE always yields a row.
- `q3_7_company_stats_payload` returns **no row**, because the payload is anchored on the company row. That is the correct signal for a 404 and is recorded here as verified behaviour, not as a defect.

### 13.7 What could not be verified on live data

The dev seed contains no report with more than one assignment cycle (`q4_2_assignment_cycles_per_report`: 1, 1 and 0 cycles). The multi-cycle guard is therefore proved two ways instead of one: by the live under-count in `q4_3`, and by the synthetic fixture in `q4_7`, which is clearly labelled as constructed. No production-shaped multi-cycle volume exists to measure, and no such number is claimed anywhere in this document.

---

## 14. Sample JSON Responses

All three payloads below were produced by the payload queries in `kpi_queries.sql` and reformatted for readability. The values are the verified dev values, not examples.

### 14.1 `GET /api/v1/stats/area`

```json
{
  "areaId": "60000000-0000-0000-0000-000000000001",
  "areaName": "Heliopolis District",
  "totalReports": 2,
  "activeReports": 1,
  "topCategories": [
    {
      "sharePct": 50.0,
      "reportCount": 1,
      "categoryName": "Plastic"
    },
    {
      "sharePct": 50.0,
      "reportCount": 1,
      "categoryName": "UNCLASSIFIED"
    }
  ],
  "avgCleanupHours": 5.5,
  "resolvedReports": 1,
  "resolutionRatePct": 50.0
}
```

### 14.2 `GET /api/v1/stats/operations`

```json
{
  "scopeAreas": [
    {
      "areaId": "60000000-0000-0000-0000-000000000001"
    }
  ],
  "opsManagerId": "20000000-0000-0000-0000-000000000007",
  "reopenRatePct": 0.0,
  "reopenedCount": 0,
  "pendingAiCount": 1,
  "openBacklogCount": 1,
  "avgFieldWorkHours": 3.5,
  "avgDispatchLagHours": 0.67,
  "priorityDistribution": [
    {
      "priority": "HIGH",
      "sharePct": 50.0,
      "reportCount": 1
    },
    {
      "priority": "UNSPECIFIED",
      "sharePct": 50.0,
      "reportCount": 1
    }
  ],
  "severityDistribution": [
    {
      "sharePct": 50.0,
      "reportCount": 1,
      "severityLevel": "HIGH"
    },
    {
      "sharePct": 50.0,
      "reportCount": 1,
      "severityLevel": "UNSPECIFIED"
    }
  ],
  "proofRejectionRatePct": 0.0,
  "openReportIssueTickets": 1
}
```

### 14.3 `GET /api/v1/stats/company`

```json
{
  "areas": [
    {
      "areaName": "Heliopolis District",
      "totalReports": 2,
      "resolvedReports": 1,
      "openBacklogCount": 1,
      "resolutionRatePct": 50.0
    },
    {
      "areaName": "Nasr City District",
      "totalReports": 1,
      "resolvedReports": 0,
      "openBacklogCount": 1,
      "resolutionRatePct": 0.0
    }
  ],
  "companyId": "40000000-0000-0000-0000-000000000001",
  "regionName": "Cairo Governorate",
  "companyName": "GreenCairo Waste Services",
  "totalReports": 3,
  "resolvedReports": 1,
  "totalTeamsCount": 2,
  "activeTeamsCount": 2,
  "openBacklogCount": 2,
  "resolutionRatePct": 33.33,
  "escalatedTicketsCount": 1,
  "opsManagerUtilizationPct": 40.0,
  "teamMemberUtilizationPct": 16.0
}
```

### 14.4 Empty-state responses

Area with no reports, or an unknown area identifier (verified output):

```json
{
  "areaId": "00000000-0000-0000-0000-000000000000",
  "areaName": null,
  "totalReports": 0,
  "activeReports": 0,
  "topCategories": [],
  "avgCleanupHours": 0,
  "resolvedReports": 0,
  "resolutionRatePct": 0
}
```

Operations for an Ops Manager with no territory, as returned by the scalar queries (verified output):

Assembled from the verified zero-match scalar rows for `q2_2`, `q2_3` and `q2_5`, with the `COALESCE(..., 0)` mapping that Section 5.4 (G4) requires:

```json
{
  "opsManagerId": "00000000-0000-0000-0000-000000000000",
  "scopeAreas": [],
  "openBacklogCount": 0,
  "pendingAiCount": 0,
  "reopenedCount": 0,
  "reopenRatePct": 0,
  "avgDispatchLagHours": 0,
  "avgFieldWorkHours": 0,
  "proofRejectionRatePct": 0,
  "openReportIssueTickets": 0,
  "severityDistribution": [],
  "priorityDistribution": []
}
```

Unknown company identifier: the payload query returns no row, so the endpoint returns HTTP 404 with the standard `ProblemDetail` body defined in the OpenAPI contract. For a company that exists but has no reports, the response is the shape in 14.3 with counts `0`, rates `0.0`, every area of that company listed with zeros, and the capacity figures unchanged. That second case cannot be produced on the dev seed because the only seeded company has reports; the shape is stated from the definitions and is not presented as a captured output.

### 14.5 Contract note

`cleanops-api-openapi.yaml` declares these three routes with `responses: { "200": { description: Metrics } }` and no schema. This document proposes the payload shapes above. Adding them to the contract is a separate change and was deliberately not made here, because the task forbids modifying the OpenAPI definition.

---

## 15. Charts and Visualizations

Both charts are rendered by `scripts/analytics/build_kpi_charts.py` from the verified query output in `docs/analytics/kpi_verification.json`. No value in either chart was typed in.

### 15.1 Area report volume versus open backlog

![Report volume versus open backlog by area](assets/area_report_volume_vs_backlog.png)

Source: `q3_2_company_area_comparison` for GreenCairo Waste Services. Three series per area: total non-cancelled reports, resolved reports, and open backlog. Heliopolis shows 2 total, 1 resolved, 1 backlog. Nasr City shows 1 total, 0 resolved, 1 backlog. The chart makes the one thing a Company Manager needs to see at a glance: Nasr City has a backlog and has closed nothing yet.

### 15.2 Report status distribution

![Report status distribution company-wide](assets/report_status_distribution.png)

Source: `q4_8_company_status_distribution` for the same company. Every report currently in the seeded dataset is counted, `CANCELLED` included, and the seed happens to contain none. The three seeded reports sit in three different statuses, one each: `ANALYZED`, `PENDING_AI`, `RESOLVED`, so each bar is 1 report and 33.33 percent.

### 15.3 Limits of these charts

The seed holds three reports across two areas. These charts document the calculation and the rendering path; they are not evidence of operational trends. A production dashboard built on three rows would be misleading, and the caption on each chart states the data basis so a reader cannot mistake it for volume. When the dataset grows, both charts re-render from the same queries with no code change.

---

## 16. Security and Zero-PII Rules

### 16.1 What these KPIs may never return

| Prohibited field | Where it lives | Why |
|---|---|---|
| Citizen identity | `reports.citizen_id`, `users.*` | A citizen dashboard must not reveal who filed what |
| Cleaner identity | `proofs.submitted_by`, `users.*` | AC-11 in the LLD hides cleaner PII from citizens |
| Reviewer identity | `proofs.reviewed_by`, `tickets.reviewed_by` | Internal accountability, not dashboard content |
| Contact details | `users.email`, `users.phone` | Not needed by any KPI |
| Free text | `reports.description`, `proofs.completion_notes`, `tickets.description` | May contain addresses or names |
| Exact coordinates | `locations.latitude`, `locations.longitude` | The area aggregate is sufficient and less revealing |
| Photo URLs | `images.photo_url`, `proofs.photo_url` | Signed URLs are issued per authenticated request, not cached in a KPI |

### 16.2 Enforcement in the SQL

Every KPI query selects aggregates, enum values, category names and area names. None selects a user column, a coordinate, a free-text field or a photo URL. The only identifiers returned are `areaId`, `companyId` and `opsManagerId`, and each is already the caller's own scope, taken from the JWT claim or the request parameter.

### 16.3 Row-level scope

| Endpoint | How the caller's scope is established | Failure mode if skipped |
|---|---|---|
| area | `:area_id` from the request, validated as a UUID | A citizen could read any area's totals; these are public-style aggregates, but the parameter must still be a real area |
| operations | `:ops_manager_id` from the JWT subject, never from the request body | An Ops Manager could read another manager's territory |
| company | `:company_id` from the JWT claim, never from the request | Cross-tenant disclosure of company health |

The queries trust the bound parameter; the backend owns the mapping from JWT to parameter. That split is deliberate: one place resolves identity, and the SQL only measures.

### 16.4 Credentials

No credential, connection string, host name or password appears in `kpi_queries.sql`, in this document, in the JSON artefacts or in any chart. The harness reads `DATABASE_URL` from the environment, and the verification session is read-only.

---

## 17. Verification Results

### 17.1 Summary

- Statements in `kpi_queries.sql`: **32**.
- Executed successfully: **32** of 32.
- Failed: **0**.
- Empty-state (zero-match identifier) executions: **10** of 10 succeeded.
- Total successful executions: **42**.
- Server: PostgreSQL 18.7 (1a43115), database `CleanOps_db`, read-only session.
- Verification record generated at 2026-12-14T20:41:35+00:00 (UTC).

No statement returned a syntax error, a type error or a division error. No statement was left unverified.

The reviewable trail for these numbers is two files under `docs/analytics/`. `kpi_verification.json` is the raw run record: every statement with its parameter values, column names, returned rows, row count and execution time. `query_results/seed_expected_outputs.json` is the same execution laid out per query, with the execution timestamp and database on each entry and a header stating that the entries are executed results, not expectations derived from the seed file. Section 12.3 reproduces both from the repository.

### 17.2 Per-query result

| Query | Section | Status | Rows | ms | Error |
|---|---|---|---|---|---|
| `q0_1_area_scope` | 0 | OK | 1 | 66.5 | none |
| `q0_2_ops_manager_scope` | 0 | OK | 1 | 66.8 | none |
| `q0_3_company_scope` | 0 | OK | 1 | 67.0 | none |
| `q1_1_area_report_totals` | 1 | OK | 1 | 66.6 | none |
| `q1_2_area_avg_cleanup_hours` | 1 | OK | 1 | 66.6 | none |
| `q1_3_area_top_categories` | 1 | OK | 2 | 67.3 | none |
| `q1_4_area_status_breakdown` | 1 | OK | 2 | 66.5 | none |
| `q1_5_area_stats_payload` | 1 | OK | 1 | 67.2 | none |
| `q2_1_ops_scope_summary` | 2 | OK | 1 | 66.4 | none |
| `q2_2_ops_report_counts` | 2 | OK | 1 | 67.0 | none |
| `q2_3_ops_dispatch_lag` | 2 | OK | 1 | 66.9 | none |
| `q2_4_ops_field_work_hours` | 2 | OK | 1 | 67.8 | none |
| `q2_5_ops_proof_rejection_rate` | 2 | OK | 1 | 66.8 | none |
| `q2_6_ops_open_report_issue_tickets` | 2 | OK | 1 | 66.9 | none |
| `q2_7_ops_severity_distribution` | 2 | OK | 2 | 66.9 | none |
| `q2_8_ops_priority_distribution` | 2 | OK | 2 | 66.7 | none |
| `q2_9_ops_stats_payload` | 2 | OK | 1 | 70.2 | none |
| `q3_1_company_resolution` | 3 | OK | 1 | 66.7 | none |
| `q3_2_company_area_comparison` | 3 | OK | 2 | 67.1 | none |
| `q3_3_company_ops_manager_utilization` | 3 | OK | 1 | 66.8 | none |
| `q3_4_company_team_member_utilization` | 3 | OK | 1 | 67.0 | none |
| `q3_5_company_teams` | 3 | OK | 1 | 66.4 | none |
| `q3_6_company_escalated_tickets` | 3 | OK | 1 | 66.8 | none |
| `q3_7_company_stats_payload` | 3 | OK | 1 | 68.2 | none |
| `q4_1_table_inventory` | 4 | OK | 12 | 67.0 | none |
| `q4_2_assignment_cycles_per_report` | 4 | OK | 3 | 67.0 | none |
| `q4_3_naive_vs_guarded_area_count` | 4 | OK | 1 | 67.0 | none |
| `q4_4_proof_fanout_check` | 4 | OK | 1 | 67.2 | none |
| `q4_5_integrity_checks` | 4 | OK | 1 | 67.1 | none |
| `q4_6_enum_and_role_inventory` | 4 | OK | 24 | 67.0 | none |
| `q4_7_synthetic_multicycle_guard` | 4 | OK | 1 | 67.9 | none |
| `q4_8_company_status_distribution` | 4 | OK | 3 | 66.8 | none |

### 17.3 What the verification establishes

| Check | Result |
|---|---|
| Every statement executes without a syntax or type error | 32 of 32 |
| Column names match the documented KPI names | Confirmed per query in 13.2 to 13.5 |
| Data types are as specified (counts integer, rates and hours numeric 2dp) | Confirmed in the returned rows |
| Area and company scoping returns only in-scope rows | Confirmed: Heliopolis 2 reports, company 3 reports, Nasr City 1 report |
| Empty state returns zeros, not errors | 10 of 10 zero-match executions succeeded |
| Zero-denominator behaviour | `NULL` in scalar queries, `0` in payloads, both observed |
| Double counting | Guarded counts verified; naive comparison returns a different number on live data |
| Proof fan-out | Direct and joined counts agree on live data (1 = 1 = 1) |
| Referential integrity | All ten invariants return 0 |
| No records or schema modified | Read-only session; no write statement exists in the file |

### 17.4 Task acceptance checklist

| Requirement from the brief | Status | Where |
|---|---|---|
| All three endpoints fully documented | Done | Sections 6 to 8 |
| All requested KPIs implemented | Done, 24 KPIs | Section 9 |
| Every KPI has a mathematical definition | Done | Section 9, formula row per KPI |
| All edge cases documented | Done, 20 cases | Section 10 |
| SQL matches the actual schema | Done | Section 3, verified executions |
| Every executable query tested or marked unverified | 32 executed, 0 unverified | Section 13, 17.2 |
| No SQL syntax or type errors in verified queries | Confirmed | 17.1 |
| Multiple assignment cycles do not duplicate report counts | Guard implemented and proved | Section 11 |
| Company and area scoping correct | Confirmed on the dev database | 13.2 to 13.4 |
| Zero-PII rules respected | Confirmed by column audit | Section 16 |
| Sample JSON responses included | Done, plus empty states | Section 14 |
| Executed query outputs included | Done, from a read-only run | Section 13, `query_results/seed_expected_outputs.json` |
| Charts use actual verified data | Done, two charts | Section 15 |
| Markdown documentation complete | This file | `docs/analytics/operational_kpi_spec.md` |
| PDF generated and visually inspected | Done | `docs/analytics/CleanOps_Operational_KPI_Spec.pdf` |
| Files organised as specified | Done | `docs/analytics/` with `assets/` and `query_results/` |
| No credentials or secrets included | Confirmed | Section 16.4 |
| No database records or schema modified | Confirmed | Read-only session |

---

## 18. Assumptions and Outstanding Issues

### 18.1 Assumptions this specification makes

| # | Assumption | Basis | Impact if wrong |
|---|---|---|---|
| A1 | `totalReports` excludes `CANCELLED` | Recommended baseline in the task brief | Every rate denominator shifts; the rule is applied in one place per query, so a change is mechanical |
| A2 | `activeReports` and `openBacklogCount` use the same seven statuses | The brief lists those seven for the area endpoint and asks for a documented backlog definition for operations | Two dashboards would disagree about what "open" means |
| A3 | Dispatch lag uses the first cycle, field work the latest completed cycle | Chosen for meaning, documented in 11.3 | Switching either changes the mean, not the guard |
| A4 | Proof rejection rate uses `APPROVED` + `REJECTED` only | Stated in the brief | Including `PENDING` would inflate the rate downward |
| A5 | Open `REPORT_ISSUE` tickets are `OPEN`, `IN_REVIEW`, `ESCALATED` | The remaining three are terminal by name and by `resolved_at` semantics | A dashboard could count closed work as open |
| A6 | Utilization counts `ACTIVE` and `PENDING_APPROVAL` | Stated in the brief; pending staff hold a reserved capacity slot | The gauge would understate committed capacity |
| A7 | The NULL enum bucket is named `UNSPECIFIED` | This document; the schema has no placeholder value | A client that expects `null` instead of a string would need a mapper change |
| A8 | `topCategories` returns every category, ordered, and the client shows the first five | The brief says "top" without a number | A very wide taxonomy would make a large payload |
| A9 | Percentages are 0 to 100, never 0 to 1 | Consistent with the `Pct` suffix convention | A client multiplying by 100 twice would show 5,000 percent |
| A10 | Durations are hours | Consistent with the `Hours` suffix convention | Unit mismatch in the UI |

### 18.2 Open issues

| # | Issue | Detail | Suggested resolution |
|---|---|---|---|
| I1 | The OpenAPI contract defines no response schema for the three routes | Lines 297 to 300 only say `Metrics` | Add the three schemas from Section 14 in a separate contract change |
| I2 | The brief calls the citizen route `?areaId=...`, but the contract declares no query parameter | A citizen's own area is not stored in `users` (no area column), so it must come from the request or from the citizen's latest report | Decide the source: a query parameter, or derive from the citizen's most recent report location; document the 404 when neither exists |
| I3 | No status-history table | `reopenRatePct` measures reports reopened now, not reports ever reopened | Add a `report_status_history` table if lifetime reopen rate is required |
| I4 | The seed cannot exercise multi-cycle metrics | Three reports, one assignment each | Load a fixture with a reopened report before shipping the dashboard |
| I5 | The seed cannot exercise a company with several areas of real volume | Two areas, three reports | Same as I4 |
| I6 | Charts are demonstrative, not analytical | Two to three data points per series | Re-render after a realistic seed; no code change needed |
| I7 | Proof rejection is measured per assignment team, not per current area | A proof belongs to the crew that submitted it | Confirm this is the intended attribution with the operations owner |
| I8 | `q3_7` returns no row for an unknown company | Correct for 404, but the backend must map it explicitly | Map "no row" to 404 in the controller, not to a 500 |
| I9 | `priority = 'NORMAL'` and `severity_level = 'MEDIUM'` are never used in the seed | Distributions show them only when data exists | No action; the queries handle every enum value |
| I10 | Server version is PostgreSQL 18.7, schema targets 15+ | No 18-only syntax is used: `DISTINCT ON`, `FILTER`, `jsonb_agg ... ORDER BY` are all available in 15 | None |
| I11 | The dev seed contains no `CANCELLED` report | `cancelled_reports` reads `0` in every verified row of Section 17 for that reason alone, so the column is only exercised once a cancelled report exists | Load a cancelled report with the next seed revision before a dashboard depends on that column |

### 18.3 Deliberate exclusions

- `GET /admin/stats/platform` is not covered. It belongs to the Platform Admin dashboard and a different package.
- No KPI buckets by day, week or month. Without a history table, any time series would have to be derived from `created_at` and `resolved_at` only, which measures intake and closure, not workload.
- No write path is proposed. Dispatch, proof review and ticket lifecycle are backend features that these KPIs read.

---

*End of specification. Generated from `docs/analytics/kpi_verification.json` by `scripts/analytics/build_kpi_spec.py`.*
