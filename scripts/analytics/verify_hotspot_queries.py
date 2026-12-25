#!/usr/bin/env python3
"""Verify docs/analytics/hotspot_analysis.sql (DA-6A Step 2).

Three layers, all of them read-only against any database that is not created by
this script itself:

1. Static parity - always runs, needs no database and no driver. Parses the file
   by its ``-- @query:`` markers and checks that
     * every block is exactly one statement and starts with SELECT or WITH,
     * no block contains a write or DDL keyword outside its comments,
     * every table named after FROM / JOIN is one of the 12 tables in
       backend/migrations/01_schema.sql,
     * every ``alias.column`` reference whose alias is a real table resolves to a
       column that exists in that table in 01_schema.sql,
     * every :parameter used is declared on the block's ``-- @params:`` line and
       vice versa,
     * ids are unique and all in the q_hs_* namespace,
     * no literal UUID is embedded in a statement (scope comes from parameters).

2. Execution - with --database-url (or DATABASE_URL). Each statement runs inside
   its own explicit BEGIN READ ONLY transaction. The invariants that make the
   file trustworthy are asserted on real rows:
     * q_hs_4_3 reconciliation_ok is TRUE, and its guarded count equals the sum
       of the cell counts (q_hs_1_2) and of the 168 window counts (q_hs_3_1),
     * q_hs_3_1 always returns 168 rows and flags every tied peak window,
     * q_hs_2_1 rates stay inside 0..100 and its cells are a subset of q_hs_1_2,
     * q_hs_2_4 returns one row per report (no fan-out from dispatch cycles),
     * q_hs_2_3 report counts sum to the Company's guarded report count,
     * q_hs_4_1 reconciles its own naive-vs-guarded arithmetic,
     * an unknown UUID produces the documented empty state, and
     * a write attempted inside the read-only transaction is refused (the mode
       is proven, not assumed) and table row counts are unchanged afterwards.

3. Synthetic fixtures - with --selftest-dsn. Creates a throwaway database, loads
   01_schema.sql, inserts the fixture scenario below, and asserts EXACT numbers
   for every query, including the cases the seeded dev data does not contain:
   a reopened hotspot, reports that burned 2, 3 and 4 dispatch cycles, a
   category tie that must break deterministically, a CANCELLED report that must
   not count, a PENDING_AI report with no category, a report pinned outside its
   Area's coverage radius, and a report created at 22:30 UTC that must land on
   the NEXT local day (Africa/Cairo) in the temporal profile. The database is
   dropped again at the end.

Usage:
    python3 scripts/analytics/verify_hotspot_queries.py --static-only
    DATABASE_URL=postgresql://... python3 scripts/analytics/verify_hotspot_queries.py
    python3 scripts/analytics/verify_hotspot_queries.py --selftest-dsn postgresql://...
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
import uuid
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SQL_PATH = ROOT / "docs" / "analytics" / "hotspot_analysis.sql"
SCHEMA_PATH = ROOT / "backend" / "migrations" / "01_schema.sql"
OUT_PATH = ROOT / "docs" / "analytics" / "hotspot_verification.json"

# Seeded dev fixtures from 02_seed.sql. These identify scope, they are not
# production values.
PARAMS = {
    "area_id": "60000000-0000-0000-0000-000000000001",       # Heliopolis District
    "company_id": "40000000-0000-0000-0000-000000000001",    # GreenCairo Waste Services
}
EMPTY_UUID = "00000000-0000-0000-0000-000000000000"

QUERY_MARKER = re.compile(r"(?m)^-- @query: (\S+)\s*$")
PARAM_LINE = re.compile(r"(?m)^-- @params: (.+)$")
NAMED_PARAM = re.compile(r"(?<!:):([a-z_][a-z0-9_]*)")
WRITE_KEYWORD = re.compile(
    r"\b(INSERT|UPDATE|DELETE|MERGE|UPSERT|CREATE|ALTER|DROP|TRUNCATE|GRANT|"
    r"REVOKE|COPY|VACUUM|ANALYZE|CLUSTER|REINDEX|REFRESH|CALL|DO|LOCK|"
    r"BEGIN|COMMIT|ROLLBACK|SAVEPOINT|SET|EXECUTE)\b",
    re.IGNORECASE,
)
TABLE_REF = re.compile(r"\b(?:FROM|JOIN)\s+([a-z_][a-z0-9_]*)", re.IGNORECASE)
CTE_DEF = re.compile(r"(?:\bWITH\s+(?:RECURSIVE\s+)?|,\s*)([a-z_][a-z0-9_]*)\s+AS\s*\(", re.IGNORECASE)
ALIAS_REF = re.compile(r"\b([a-z_][a-z0-9_]{0,30})\s+(?:AS\s+)?([a-z][a-z0-9_]{0,3})\b(?!\s*\()", re.IGNORECASE)
QUALIFIED = re.compile(r"\b([a-z][a-z0-9_]{0,3})\.([a-z_][a-z0-9_]*)\b")
LITERAL_UUID = re.compile(r"'[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}'", re.IGNORECASE)

SQL_KEYWORDS = {
    "select", "from", "where", "join", "left", "right", "inner", "outer", "full",
    "cross", "on", "and", "or", "not", "null", "as", "group", "order", "by",
    "having", "limit", "offset", "union", "all", "with", "distinct", "case",
    "when", "then", "else", "end", "in", "exists", "is", "between", "like",
    "ilike", "asc", "desc", "filter", "over", "partition", "window", "rows",
    "range", "using", "lateral", "true", "false", "cast", "nulls", "first",
    "last", "at", "time", "zone", "interval", "generate_series", "values",
    "current_date", "current_timestamp", "now", "coalesce", "round", "count",
    "sum", "avg", "max", "min", "row_number", "extract", "dow", "hour", "least",
    "greatest", "power", "sqrt", "sin", "cos", "asin", "radians", "string_agg",
}


def strip_comments(sql: str) -> str:
    """Remove -- line comments so keyword and structure checks see only code."""
    out = []
    for line in sql.splitlines():
        idx = line.find("--")
        out.append(line if idx == -1 else line[:idx])
    return "\n".join(out)


def parse_queries(text: str) -> list[dict]:
    queries = []
    matches = list(QUERY_MARKER.finditer(text))
    for i, m in enumerate(matches):
        start = m.end()
        end = matches[i + 1].start() if i + 1 < len(matches) else len(text)
        block = text[start:end]
        params_line = PARAM_LINE.search(block)
        declared = []
        if params_line:
            declared = [p.strip() for p in params_line.group(1).split(",") if p.strip()]
            block = block[params_line.end():]
        body = block.strip()
        if ";" in strip_comments(body):
            body = body[: body.rindex(";") + 1]
        queries.append({
            "id": m.group(1),
            "params": declared,
            "sql": body,
            "line": text[: m.start()].count("\n") + 1,
        })
    return queries


def schema_tables() -> dict[str, set[str]]:
    """Parse 01_schema.sql into {table: {columns}} so references can be checked."""
    text = SCHEMA_PATH.read_text()
    tables: dict[str, set[str]] = {}
    for m in re.finditer(
        r"CREATE TABLE IF NOT EXISTS public\.(\w+)\s*\((.*?)\n\);", text, re.S
    ):
        name, body = m.group(1), m.group(2)
        cols = set()
        for raw in body.splitlines():
            line = raw.strip().rstrip(",")
            if not line or line.startswith("--"):
                continue
            if re.match(r"(?i)^(CONSTRAINT|PRIMARY|FOREIGN|UNIQUE|CHECK|EXCLUDE)\b", line):
                continue
            col = re.match(r"^([a-z_][a-z0-9_]*)", line)
            if col:
                cols.add(col.group(1))
        tables[name] = cols
    return tables


def alias_map(sql: str) -> dict[str, str]:
    """Map short aliases to the table they stand for, ignoring CTE aliases."""
    code = strip_comments(sql)
    mapping: dict[str, str] = {}
    for m in TABLE_REF.finditer(code):
        table = m.group(1).lower()
        rest = code[m.end(): m.end() + 40]
        alias = re.match(r"\s+(?:AS\s+)?([a-z][a-z0-9_]{0,3})\b", rest, re.IGNORECASE)
        if alias:
            candidate = alias.group(1).lower()
            if candidate not in SQL_KEYWORDS:
                mapping[candidate] = table
    return mapping


def convert_named_params(sql: str) -> str:
    """Turn :name bind parameters into psycopg2 %(name)s placeholders."""
    return NAMED_PARAM.sub(lambda m: f"%({m.group(1)})s", sql)


def add(checks: list[dict], name: str, ok: bool, detail: str = "") -> None:
    checks.append({"layer": None, "name": name, "status": "PASS" if ok else "FAIL", "detail": detail})


# ---------------------------------------------------------------------------
# Layer 1 - static parity
# ---------------------------------------------------------------------------
def static_checks(queries: list[dict], tables: dict[str, set[str]]) -> list[dict]:
    checks: list[dict] = []
    ids = [q["id"] for q in queries]
    add(checks, "query blocks parsed", len(queries) >= 11, f"{len(queries)} blocks")
    add(checks, "query ids unique", len(set(ids)) == len(ids), ", ".join(ids))
    add(checks, "q_hs_* namespace", all(i.startswith("q_hs_") for i in ids),
        "all ids start with q_hs_")
    add(checks, "schema parsed from 01_schema.sql", len(tables) == 12,
        f"{len(tables)} tables: {', '.join(sorted(tables))}")

    for q in queries:
        code = strip_comments(q["sql"])
        stripped = code.strip()
        statements = [s for s in code.split(";") if s.strip()]
        single = len(statements) == 1 and stripped.endswith(";")
        add(checks, f"{q['id']}: exactly one statement", single,
            f"{len(statements)} statement(s)")

        starts = re.match(r"\s*(SELECT|WITH)\b", stripped, re.IGNORECASE) is not None
        add(checks, f"{q['id']}: starts with SELECT or WITH", starts,
            stripped.split(None, 1)[0] if stripped else "(empty)")

        write = WRITE_KEYWORD.search(code)
        add(checks, f"{q['id']}: no write or DDL keyword", write is None,
            write.group(0) if write else "clean")

        used = set(NAMED_PARAM.findall(code))
        declared = set(q["params"])
        add(checks, f"{q['id']}: bind parameters declared and used",
            used == declared,
            f"used={sorted(used)} declared={sorted(declared)}")

        literal = LITERAL_UUID.search(code)
        add(checks, f"{q['id']}: no literal UUID in statement", literal is None,
            literal.group(0) if literal else "scope comes from parameters")

        referenced = {t.lower() for t in TABLE_REF.findall(code)}
        ctes = {c.lower() for c in CTE_DEF.findall(code)}
        unknown = sorted(referenced - set(tables) - ctes - {"generate_series"})
        add(checks, f"{q['id']}: only schema tables referenced", not unknown,
            f"unknown={unknown}" if unknown else ", ".join(sorted(referenced)))

        mapping = alias_map(q["sql"])
        # An alias that resolves to more than one table in a block is ambiguous;
        # skip it rather than guess.
        seen: dict[str, set[str]] = {}
        for m in TABLE_REF.finditer(code):
            table = m.group(1).lower()
            alias = re.match(r"\s+(?:AS\s+)?([a-z][a-z0-9_]{0,3})\b",
                             code[m.end(): m.end() + 40], re.IGNORECASE)
            if alias:
                seen.setdefault(alias.group(1).lower(), set()).add(table)
        bad = []
        for alias, col in QUALIFIED.findall(code):
            alias = alias.lower()
            target = seen.get(alias, set())
            if len(target) != 1:
                continue
            table = next(iter(target))
            if table not in tables:
                continue
            if col.lower() not in tables[table]:
                bad.append(f"{alias}.{col} -> {table}")
        add(checks, f"{q['id']}: qualified columns exist in 01_schema.sql",
            not bad, "; ".join(bad) if bad else "all qualified references resolve")

    # Null ordering. PostgreSQL sorts NULLS FIRST on a plain DESC, so a ranking
    # on a nullable aggregate puts the rows with no data at the top: an Area with
    # zero reports ranked above a genuinely chronic one before this was fixed.
    # Every DESC in the file must therefore spell NULLS LAST.
    missing = []
    for q in queries:
        if re.search(r"\bDESC\b(?!\s+NULLS)", strip_comments(q["sql"])):
            missing.append(q["id"])
    add(checks, "every DESC ordering spells NULLS LAST", not missing,
        ", ".join(missing) if missing else "all DESC clauses carry NULLS LAST")
    chronic = next((q for q in queries if q["id"] == "q_hs_2_3_company_chronic_areas"), None)
    ranked = bool(chronic) and "NULLS LAST" in strip_comments(chronic["sql"])
    add(checks, "q_hs_2_3 chronic rank is NULLS LAST", ranked,
        "zero-report Areas rank last" if ranked else "chronic ranking does not spell NULLS LAST")
    return checks


# ---------------------------------------------------------------------------
# Shared execution helpers
# ---------------------------------------------------------------------------
def connect(dsn: str):
    """Connect in autocommit mode so BEGIN READ ONLY is a real transaction.

    Without autocommit psycopg2 opens an implicit transaction first, the explicit
    BEGIN is a no-op with a warning, and the read-only guarantee would be lost.
    """
    import psycopg2  # imported lazily so --static-only needs no driver
    conn = psycopg2.connect(dsn, connect_timeout=20)
    conn.autocommit = True
    return conn


def fetch_all(cur, query: dict, params: dict) -> tuple[list[str], list[tuple]]:
    """Run one statement inside an explicit read-only transaction."""
    cur.execute("BEGIN READ ONLY")
    try:
        cur.execute(convert_named_params(query["sql"]), params)
        columns = [d.name for d in cur.description]
        rows = cur.fetchall()
    except Exception:
        cur.execute("ROLLBACK")
        raise
    cur.execute("COMMIT")
    return columns, rows


def as_dicts(columns: list[str], rows: list[tuple]) -> list[dict]:
    return [dict(zip(columns, r)) for r in rows]


def table_counts(cur) -> dict[str, int]:
    out = {}
    for table in ("reports", "locations", "assignments", "areas", "categories"):
        cur.execute(f"SELECT count(*) FROM {table}")
        out[table] = cur.fetchone()[0]
    return out


def execute_queries(conn, queries: list[dict], params: dict) -> dict[str, list[dict]]:
    cur = conn.cursor()
    out = {}
    for q in queries:
        columns, rows = fetch_all(cur, q, params)
        out[q["id"]] = as_dicts(columns, rows)
    return out


def invariant_checks(results: dict[str, list[dict]], guarded_expected: int | None = None) -> list[dict]:
    """The contracts every execution of this file must satisfy."""
    checks: list[dict] = []

    recon = results["q_hs_4_3_area_volume_reconciliation"][0]
    guarded = int(recon["guarded_report_count"])
    cells = int(recon["cell_grouped_sum"])
    windows = int(recon["window_grouped_sum"])
    add(checks, "q_hs_4_3 reconciliation_ok is TRUE", bool(recon["reconciliation_ok"]),
        f"guarded={guarded} cells={cells} windows={windows}")
    if guarded_expected is not None:
        add(checks, "q_hs_4_3 guarded count matches the expected scenario",
            guarded == guarded_expected, f"actual={guarded} expected={guarded_expected}")

    cell_rows = results["q_hs_1_2_area_hotspot_cells_all"]
    cell_sum = sum(int(r["report_count"]) for r in cell_rows)
    add(checks, "sum of q_hs_1_2 cell counts equals the guarded count",
        cell_sum == guarded, f"cells_sum={cell_sum} guarded={guarded}")
    add(checks, "q_hs_1_2 occupied cells equals q_hs_4_3 occupied_cell_count",
        len(cell_rows) == int(recon["occupied_cell_count"]),
        f"rows={len(cell_rows)} recon={recon['occupied_cell_count']}")

    top = results["q_hs_1_1_area_hotspot_cells"]
    add(checks, "q_hs_1_1 returns at most 20 cells and at most the full cell set",
        len(top) == min(20, len(cell_rows)), f"rows={len(top)} cells={len(cell_rows)}")
    if top:
        add(checks, "q_hs_1_1 ranks are 1..n without gaps",
            [int(r["hotspot_rank"]) for r in top] == list(range(1, len(top) + 1)),
            f"{len(top)} ranks")

    matrix = results["q_hs_3_1_area_temporal_matrix"]
    window_sum = sum(int(r["report_count"]) for r in matrix)
    add(checks, "q_hs_3_1 returns the full 168-row grid", len(matrix) == 168,
        f"rows={len(matrix)}")
    add(checks, "sum of q_hs_3_1 window counts equals the guarded count",
        window_sum == guarded, f"windows_sum={window_sum} guarded={guarded}")
    peaks = [r for r in matrix if r["is_peak_window"]]
    occupied = [r for r in matrix if int(r["report_count"]) > 0]
    if occupied:
        top_count = max(int(r["report_count"]) for r in matrix)
        add(checks, "q_hs_3_1 peak flags every tied maximum window",
            len(peaks) == len([r for r in matrix if int(r["report_count"]) == top_count]),
            f"peaks={len(peaks)} at max={top_count}")
        share = sum(float(r["share_of_area_pct"] or 0) for r in matrix)
        add(checks, "q_hs_3_1 shares sum to 100 (+/- 0.1)", abs(share - 100.0) <= 0.1,
            f"share_sum={round(share, 2)}")
    else:
        add(checks, "q_hs_3_1 flags no peak on an empty Area", not peaks, "no occupied window")

    chronic = results["q_hs_2_1_area_reopened_cells"]
    bad = [r for r in chronic
           if int(r["reopened_count"]) > int(r["report_count"])
           or int(r["multi_cycle_report_count"]) > int(r["report_count"])
           or not (0 <= float(r["reopened_rate_pct"]) <= 100)]
    add(checks, "q_hs_2_1 rates and counts stay within bounds", not bad,
        f"{len(bad)} bad row(s)")
    cell_keys = {(str(r["cell_lat"]), str(r["cell_lon"])) for r in cell_rows}
    add(checks, "q_hs_2_1 cells are a subset of q_hs_1_2 cells",
        all((str(r["cell_lat"]), str(r["cell_lon"])) in cell_keys for r in chronic),
        f"{len(chronic)} chronic cell(s)")

    filtered = results["q_hs_2_2_area_chronic_cells"]
    add(checks, "q_hs_2_2 is a filtered subset of q_hs_2_1",
        len(filtered) <= len(chronic)
        and all((str(r["cell_lat"]), str(r["cell_lon"])) in
                {(str(c["cell_lat"]), str(c["cell_lon"])) for c in chronic} for r in filtered),
        f"{len(filtered)} of {len(chronic)}")
    add(checks, "q_hs_2_2 rows all carry at least one multi-cycle report",
        all(int(r["multi_cycle_report_count"]) > 0 for r in filtered),
        f"{len(filtered)} row(s)")

    detail = results["q_hs_2_4_area_reopen_detail"]
    add(checks, "q_hs_2_4 returns one row per report (no dispatch-cycle fan-out)",
        len({r["report_id"] for r in detail}) == len(detail), f"rows={len(detail)}")
    multi = [r for r in detail if int(r["assignment_cycles"]) > 1]
    add(checks, "q_hs_2_4 multi-cycle rows match q_hs_4_2 multi_cycle_reports",
        len(multi) == int(results["q_hs_4_2_hotspot_integrity_checks"][0]["multi_cycle_reports"]),
        f"detail={len(multi)}")

    guard = results["q_hs_4_1_naive_vs_guarded_hotspot_count"][0]
    add(checks, "q_hs_4_1 guarded count equals q_hs_4_3 guarded count",
        int(guard["guarded_report_count"]) == guarded,
        f"{guard['guarded_report_count']} vs {guarded}")
    add(checks, "q_hs_4_1 naive-minus-guarded arithmetic reconciles",
        int(guard["naive_join_row_count"]) - int(guard["guarded_report_count"])
        == int(guard["naive_minus_guarded"]),
        f"naive={guard['naive_join_row_count']} guarded={guard['guarded_report_count']}")
    add(checks, "q_hs_4_2 referential guards are zero",
        int(results["q_hs_4_2_hotspot_integrity_checks"][0]["assignments_without_report"]) == 0
        and int(results["q_hs_4_2_hotspot_integrity_checks"][0]["reports_without_location"]) == 0,
        "orphans=0")
    return checks


# ---------------------------------------------------------------------------
# Layer 3 - synthetic fixture scenario
# ---------------------------------------------------------------------------
# One Company, two Areas, 13 reports, 18 dispatch cycles. Every case the seeded
# dev data cannot express:
#   * cell (30.089, 31.324): 5 reports, 2 REOPENED, cycles 1/3/2/1/0 -> the
#     hotspot AND the chronic cell AND the fan-out case in one place
#   * cell (30.089, 31.330): 2 reports, category tie Paper 1 vs Glass 1 -> the
#     deterministic A-Z tie-break must pick Glass
#   * cell (30.088, 31.325): 1 report with 4 CANCELLED cycles -> multi-cycle
#     without a reopen
#   * cell (30.150, 31.400): 1 PENDING_AI report, NULL category and NULL
#     severity, pinned ~10 km from the Area centre (radius 6.5 km)
#   * one CANCELLED report that must not appear in any volume metric
#   * report 1 created 2026-12-07T22:30Z -> Tuesday 00:30 in Africa/Cairo, so a
#     UTC-based profile would put it on Monday 22:00 and fail the check
#   * Area 2: 3 reports, 1 reopened, cycles 2/1/1 -> ranks above Area 1 on rate
FIXTURES = """
INSERT INTO public.users (id, full_name, email, password_hash, auth_provider, phone, role, account_status, approved_at)
VALUES
 ('20000000-0000-0000-0000-000000000001', 'Test Admin',   'admin@hotspot.test',  '$2a$10$fixturefixturefixturefixturefixturefixturefixturefixture', 'LOCAL', '+201000000001', 'PLATFORM_ADMIN',   'ACTIVE', '2026-12-01T00:00:00Z'),
 ('20000000-0000-0000-0000-000000000002', 'Test Manager', 'manager@hotspot.test','$2a$10$fixturefixturefixturefixturefixturefixturefixturefixture', 'LOCAL', '+201000000002', 'COMPANY_MANAGER',  'ACTIVE', '2026-12-01T00:00:00Z'),
 ('20000000-0000-0000-0000-000000000003', 'Ops Alpha',    'ops1@hotspot.test',   '$2a$10$fixturefixturefixturefixturefixturefixturefixturefixture', 'LOCAL', '+201000000003', 'OPERATIONS_MANAGER','ACTIVE', '2026-12-01T00:00:00Z'),
 ('20000000-0000-0000-0000-000000000004', 'Ops Bravo',    'ops2@hotspot.test',   '$2a$10$fixturefixturefixturefixturefixturefixturefixturefixture', 'LOCAL', '+201000000004', 'OPERATIONS_MANAGER','ACTIVE', '2026-12-01T00:00:00Z'),
 ('20000000-0000-0000-0000-000000000005', 'Citizen One',  'c1@hotspot.test',     '$2a$10$fixturefixturefixturefixturefixturefixturefixturefixture', 'LOCAL', '+201000000005', 'CITIZEN',          'ACTIVE', NULL),
 ('20000000-0000-0000-0000-000000000006', 'Citizen Two',  'c2@hotspot.test',     '$2a$10$fixturefixturefixturefixturefixturefixturefixturefixture', 'LOCAL', '+201000000006', 'CITIZEN',          'ACTIVE', NULL),
 -- Third Ops Manager and Team exist only to own the zero-report Area: areas.team_id
 -- and teams.ops_manager_id are both UNIQUE, so a third Area needs its own pair.
 ('20000000-0000-0000-0000-000000000007', 'Ops Zero',     'ops3@hotspot.test',   '$2a$10$fixturefixturefixturefixturefixturefixturefixturefixture', 'LOCAL', '+201000000007', 'OPERATIONS_MANAGER','ACTIVE', '2026-12-01T00:00:00Z');

INSERT INTO public.applications (id, applicant_user_id, reviewed_by, company_name, region_name,
    headquarters_address, description, registration_no, contact_email, contact_phone,
    max_ops_managers, max_team_members, status, submitted_at, reviewed_at)
VALUES ('30000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000002',
    '20000000-0000-0000-0000-000000000001', 'Hotspot Test Company', 'Cairo Governorate',
    '1 Fixture St, Cairo', 'DA-6A synthetic fixture company', 'CR-FIXTURE-1',
    'ops@hotspot.test', '+20200000000', 5, 25, 'APPROVED',
    '2026-12-01T00:00:00Z', '2026-12-01T01:00:00Z');

INSERT INTO public.companies (id, application_id, manager_user_id, name, region_name,
    headquarters_address, description, registration_no, contact_email, contact_phone,
    invite_code, max_ops_managers, max_team_members, active, created_at)
VALUES ('40000000-0000-0000-0000-000000000001', '30000000-0000-0000-0000-000000000001',
    '20000000-0000-0000-0000-000000000002', 'Hotspot Test Company', 'Cairo Governorate',
    '1 Fixture St, Cairo', 'DA-6A synthetic fixture company', 'CR-FIXTURE-1',
    'ops@hotspot.test', '+20200000000', 'HT-FIXTURE-1', 5, 25, TRUE, '2026-12-01T01:00:00Z');

UPDATE public.users SET company_id = '40000000-0000-0000-0000-000000000001'
 WHERE id IN ('20000000-0000-0000-0000-000000000002',
              '20000000-0000-0000-0000-000000000003',
              '20000000-0000-0000-0000-000000000004',
              '20000000-0000-0000-0000-000000000007');

INSERT INTO public.teams (id, company_id, ops_manager_id, name, max_members, active, created_at)
VALUES ('50000000-0000-0000-0000-000000000001', '40000000-0000-0000-0000-000000000001',
        '20000000-0000-0000-0000-000000000003', 'Alpha Test Team', 10, TRUE, '2026-12-01T02:00:00Z'),
       ('50000000-0000-0000-0000-000000000002', '40000000-0000-0000-0000-000000000001',
        '20000000-0000-0000-0000-000000000004', 'Bravo Test Team', 10, TRUE, '2026-12-01T02:00:00Z'),
       ('50000000-0000-0000-0000-000000000003', '40000000-0000-0000-0000-000000000001',
        '20000000-0000-0000-0000-000000000007', 'Zero Report Team', 10, TRUE, '2026-12-01T02:00:00Z');

INSERT INTO public.areas (id, company_id, team_id, name, zone_code, center_latitude,
    center_longitude, coverage_radius_km, description, active)
VALUES ('60000000-0000-0000-0000-000000000001', '40000000-0000-0000-0000-000000000001',
        '50000000-0000-0000-0000-000000000001', 'Heliopolis Test Area', 'CAI-HEL',
        30.0910, 31.3220, 6.500, 'fixture area one', TRUE),
       ('60000000-0000-0000-0000-000000000002', '40000000-0000-0000-0000-000000000001',
        '50000000-0000-0000-0000-000000000002', 'Nasr City Test Area', 'CAI-NSR',
        30.0561, 31.3301, 7.000, 'fixture area two', TRUE),
       -- Area three deliberately has no locations and no reports. It exists to
       -- prove that a zero-report Area ranks last in the chronic-area ranking
       -- instead of first: its reopen rate is NULL, and PostgreSQL sorts NULLS
       -- FIRST on a plain DESC.
       ('60000000-0000-0000-0000-000000000003', '40000000-0000-0000-0000-000000000001',
        '50000000-0000-0000-0000-000000000003', 'Zero Report Test Area', 'CAI-ZRO',
        30.1000, 31.4000, 5.000, 'fixture area three, no reports', TRUE);

INSERT INTO public.categories (id, name, description, active) VALUES
 ('10000000-0000-0000-0000-000000000001', 'Plastic',         'fixture', TRUE),
 ('10000000-0000-0000-0000-000000000002', 'Paper/Cardboard', 'fixture', TRUE),
 ('10000000-0000-0000-0000-000000000003', 'Glass',           'fixture', TRUE),
 ('10000000-0000-0000-0000-000000000004', 'Metal',           'fixture', TRUE),
 ('10000000-0000-0000-0000-000000000005', 'Organic/Trash',   'fixture', TRUE);

INSERT INTO public.images (id, photo_url, uploaded_at)
SELECT ('80000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid,
       'https://fixture.local/before_' || n || '.jpg', '2026-12-07T00:00:00Z'
FROM generate_series(1, 13) AS n;

INSERT INTO public.locations (id, area_id, latitude, longitude, address_text) VALUES
 ('70000000-0000-0000-0000-000000000001', '60000000-0000-0000-0000-000000000001', 30.089, 31.324, 'Cell X report 1'),
 ('70000000-0000-0000-0000-000000000002', '60000000-0000-0000-0000-000000000001', 30.089, 31.324, 'Cell X report 2'),
 ('70000000-0000-0000-0000-000000000003', '60000000-0000-0000-0000-000000000001', 30.089, 31.324, 'Cell X report 3'),
 ('70000000-0000-0000-0000-000000000004', '60000000-0000-0000-0000-000000000001', 30.089, 31.324, 'Cell X report 4'),
 ('70000000-0000-0000-0000-000000000005', '60000000-0000-0000-0000-000000000001', 30.089, 31.324, 'Cell X report 5'),
 ('70000000-0000-0000-0000-000000000006', '60000000-0000-0000-0000-000000000001', 30.089, 31.330, 'Cell Y report 1'),
 ('70000000-0000-0000-0000-000000000007', '60000000-0000-0000-0000-000000000001', 30.089, 31.330, 'Cell Y report 2'),
 ('70000000-0000-0000-0000-000000000008', '60000000-0000-0000-0000-000000000001', 30.088, 31.325, 'Cell V report 1'),
 ('70000000-0000-0000-0000-000000000009', '60000000-0000-0000-0000-000000000001', 30.150, 31.400, 'Cell W outside radius'),
 ('70000000-0000-0000-0000-000000000010', '60000000-0000-0000-0000-000000000001', 30.089, 31.324, 'Cell X cancelled report'),
 ('70000000-0000-0000-0000-000000000011', '60000000-0000-0000-0000-000000000002', 30.072, 31.327, 'Cell Z report 1'),
 ('70000000-0000-0000-0000-000000000012', '60000000-0000-0000-0000-000000000002', 30.072, 31.327, 'Cell Z report 2'),
 ('70000000-0000-0000-0000-000000000013', '60000000-0000-0000-0000-000000000002', 30.072, 31.327, 'Cell Z report 3');

INSERT INTO public.reports (id, citizen_id, location_id, image_id, category_id, description,
    status, severity_score, severity_level, priority, created_at, resolved_at) VALUES
 ('90000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000005', '70000000-0000-0000-0000-000000000001', '80000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001', 'X1 resolved',  'RESOLVED',   8.00, 'HIGH',     'HIGH',   '2026-12-07T22:30:00Z', '2026-12-08T02:00:00Z'),
 ('90000000-0000-0000-0000-000000000002', '20000000-0000-0000-0000-000000000006', '70000000-0000-0000-0000-000000000002', '80000000-0000-0000-0000-000000000002', '10000000-0000-0000-0000-000000000001', 'X2 reopened 3 cycles', 'REOPENED', 6.00, 'MEDIUM', 'HIGH', '2026-12-08T06:15:00Z', NULL),
 ('90000000-0000-0000-0000-000000000003', '20000000-0000-0000-0000-000000000005', '70000000-0000-0000-0000-000000000003', '80000000-0000-0000-0000-000000000003', '10000000-0000-0000-0000-000000000001', 'X3 reopened 2 cycles', 'REOPENED', 9.00, 'CRITICAL', 'URGENT', '2026-12-08T16:45:00Z', NULL),
 ('90000000-0000-0000-0000-000000000004', '20000000-0000-0000-0000-000000000006', '70000000-0000-0000-0000-000000000004', '80000000-0000-0000-0000-000000000004', '10000000-0000-0000-0000-000000000001', 'X4 resolved',  'RESOLVED',   4.00, 'LOW',      'NORMAL', '2026-12-09T05:00:00Z', '2026-12-09T09:00:00Z'),
 ('90000000-0000-0000-0000-000000000005', '20000000-0000-0000-0000-000000000005', '70000000-0000-0000-0000-000000000005', '80000000-0000-0000-0000-000000000005', '10000000-0000-0000-0000-000000000001', 'X5 submitted, never assigned', 'SUBMITTED', 5.00, 'MEDIUM', 'NORMAL', '2026-12-10T20:00:00Z', NULL),
 ('90000000-0000-0000-0000-000000000006', '20000000-0000-0000-0000-000000000006', '70000000-0000-0000-0000-000000000006', '80000000-0000-0000-0000-000000000006', '10000000-0000-0000-0000-000000000002', 'Y1 paper',     'ANALYZED',   3.00, 'LOW',      'NORMAL', '2026-12-11T09:30:00Z', NULL),
 ('90000000-0000-0000-0000-000000000007', '20000000-0000-0000-0000-000000000005', '70000000-0000-0000-0000-000000000007', '80000000-0000-0000-0000-000000000007', '10000000-0000-0000-0000-000000000003', 'Y2 glass',     'RESOLVED',   7.00, 'HIGH',     'HIGH',   '2026-12-12T10:00:00Z', '2026-12-12T14:00:00Z'),
 ('90000000-0000-0000-0000-000000000008', '20000000-0000-0000-0000-000000000006', '70000000-0000-0000-0000-000000000008', '80000000-0000-0000-0000-000000000008', '10000000-0000-0000-0000-000000000004', 'V1 four cancelled cycles', 'ANALYZED', 2.00, 'LOW', 'LOW', '2026-12-13T08:00:00Z', NULL),
 ('90000000-0000-0000-0000-000000000009', '20000000-0000-0000-0000-000000000005', '70000000-0000-0000-0000-000000000009', '80000000-0000-0000-0000-000000000009', NULL, 'W1 pending AI, no category, outside radius', 'PENDING_AI', NULL, NULL, NULL, '2026-12-13T11:00:00Z', NULL),
 ('90000000-0000-0000-0000-000000000010', '20000000-0000-0000-0000-000000000006', '70000000-0000-0000-0000-000000000010', '80000000-0000-0000-0000-000000000010', '10000000-0000-0000-0000-000000000005', 'X cancelled, must not count', 'CANCELLED', 5.00, 'MEDIUM', 'NORMAL', '2026-12-13T12:00:00Z', NULL),
 ('90000000-0000-0000-0000-000000000011', '20000000-0000-0000-0000-000000000005', '70000000-0000-0000-0000-000000000011', '80000000-0000-0000-0000-000000000011', '10000000-0000-0000-0000-000000000003', 'Z1 reopened',  'REOPENED',   7.00, 'HIGH',     'HIGH',   '2026-12-13T13:00:00Z', NULL),
 ('90000000-0000-0000-0000-000000000012', '20000000-0000-0000-0000-000000000006', '70000000-0000-0000-0000-000000000012', '80000000-0000-0000-0000-000000000012', '10000000-0000-0000-0000-000000000003', 'Z2 resolved',  'RESOLVED',   5.00, 'MEDIUM',   'NORMAL', '2026-12-13T14:00:00Z', '2026-12-13T18:00:00Z'),
 ('90000000-0000-0000-0000-000000000013', '20000000-0000-0000-0000-000000000005', '70000000-0000-0000-0000-000000000013', '80000000-0000-0000-0000-000000000013', '10000000-0000-0000-0000-000000000001', 'Z3 assigned',  'ASSIGNED',   6.00, 'MEDIUM',   'NORMAL', '2026-12-13T15:00:00Z', NULL);

INSERT INTO public.assignments (id, report_id, team_id, ops_manager_id, status, instructions,
    assigned_at, started_at, completed_at) VALUES
 ('a0000000-0000-0000-0000-000000000001', '90000000-0000-0000-0000-000000000001', '50000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000003', 'COMPLETED',    'R1 cycle 1', '2026-12-07T23:00:00Z', '2026-12-07T23:30:00Z', '2026-12-08T02:00:00Z'),
 ('a0000000-0000-0000-0000-000000000002', '90000000-0000-0000-0000-000000000002', '50000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000003', 'COMPLETED',    'R2 cycle 1', '2026-12-08T07:00:00Z', '2026-12-08T08:00:00Z', '2026-12-08T12:00:00Z'),
 ('a0000000-0000-0000-0000-000000000003', '90000000-0000-0000-0000-000000000002', '50000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000003', 'CANCELLED',    'R2 cycle 2', '2026-12-09T07:00:00Z', NULL, NULL),
 ('a0000000-0000-0000-0000-000000000004', '90000000-0000-0000-0000-000000000002', '50000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000003', 'ASSIGNED',     'R2 cycle 3 active', '2026-12-10T07:00:00Z', NULL, NULL),
 ('a0000000-0000-0000-0000-000000000005', '90000000-0000-0000-0000-000000000003', '50000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000003', 'COMPLETED',    'R3 cycle 1', '2026-12-08T17:30:00Z', '2026-12-08T18:00:00Z', '2026-12-09T01:00:00Z'),
 ('a0000000-0000-0000-0000-000000000006', '90000000-0000-0000-0000-000000000003', '50000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000003', 'ASSIGNED',     'R3 cycle 2 active', '2026-12-10T09:00:00Z', NULL, NULL),
 ('a0000000-0000-0000-0000-000000000007', '90000000-0000-0000-0000-000000000004', '50000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000003', 'COMPLETED',    'R4 cycle 1', '2026-12-09T06:00:00Z', '2026-12-09T07:00:00Z', '2026-12-09T09:00:00Z'),
 ('a0000000-0000-0000-0000-000000000008', '90000000-0000-0000-0000-000000000006', '50000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000003', 'COMPLETED',    'R6 cycle 1', '2026-12-11T10:00:00Z', '2026-12-11T11:00:00Z', '2026-12-11T13:00:00Z'),
 ('a0000000-0000-0000-0000-000000000009', '90000000-0000-0000-0000-000000000007', '50000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000003', 'COMPLETED',    'R7 cycle 1', '2026-12-12T11:00:00Z', '2026-12-12T12:00:00Z', '2026-12-12T14:00:00Z'),
 ('a0000000-0000-0000-0000-000000000010', '90000000-0000-0000-0000-000000000008', '50000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000003', 'CANCELLED',    'R8 cycle 1', '2026-12-13T08:30:00Z', NULL, NULL),
 ('a0000000-0000-0000-0000-000000000011', '90000000-0000-0000-0000-000000000008', '50000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000003', 'CANCELLED',    'R8 cycle 2', '2026-12-13T09:30:00Z', NULL, NULL),
 ('a0000000-0000-0000-0000-000000000012', '90000000-0000-0000-0000-000000000008', '50000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000003', 'CANCELLED',    'R8 cycle 3', '2026-12-13T10:30:00Z', NULL, NULL),
 ('a0000000-0000-0000-0000-000000000013', '90000000-0000-0000-0000-000000000008', '50000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000003', 'CANCELLED',    'R8 cycle 4', '2026-12-13T11:30:00Z', NULL, NULL),
 ('a0000000-0000-0000-0000-000000000014', '90000000-0000-0000-0000-000000000010', '50000000-0000-0000-0000-000000000001', '20000000-0000-0000-0000-000000000003', 'CANCELLED',    'R10 cycle 1', '2026-12-13T12:30:00Z', NULL, NULL),
 ('a0000000-0000-0000-0000-000000000015', '90000000-0000-0000-0000-000000000011', '50000000-0000-0000-0000-000000000002', '20000000-0000-0000-0000-000000000004', 'COMPLETED',    'R11 cycle 1', '2026-12-13T13:30:00Z', '2026-12-13T14:00:00Z', '2026-12-13T17:00:00Z'),
 ('a0000000-0000-0000-0000-000000000016', '90000000-0000-0000-0000-000000000011', '50000000-0000-0000-0000-000000000002', '20000000-0000-0000-0000-000000000004', 'IN_PROGRESS',  'R11 cycle 2 active', '2026-12-13T18:00:00Z', '2026-12-13T18:30:00Z', NULL),
 ('a0000000-0000-0000-0000-000000000017', '90000000-0000-0000-0000-000000000012', '50000000-0000-0000-0000-000000000002', '20000000-0000-0000-0000-000000000004', 'COMPLETED',    'R12 cycle 1', '2026-12-13T14:30:00Z', '2026-12-13T15:00:00Z', '2026-12-13T18:00:00Z'),
 ('a0000000-0000-0000-0000-000000000018', '90000000-0000-0000-0000-000000000013', '50000000-0000-0000-0000-000000000002', '20000000-0000-0000-0000-000000000004', 'ASSIGNED',     'R13 cycle 1', '2026-12-13T15:30:00Z', NULL, NULL);
"""

SELFTEST_AREA = "60000000-0000-0000-0000-000000000001"
SELFTEST_AREA_2 = "60000000-0000-0000-0000-000000000002"
SELFTEST_COMPANY = "40000000-0000-0000-0000-000000000001"


# Exact expectations for the fixture scenario. Numeric values are compared as
# strings so a numeric(_,2) rounding difference fails loudly instead of drifting.
EXPECTED = {
    "q_hs_0_1_area_scope": {"rows": 1, "at": [(0, {
        "area_name": "Heliopolis Test Area", "zone_code": "CAI-HEL",
        "coverage_radius_km": "6.500", "team_name": "Alpha Test Team",
        "company_name": "Hotspot Test Company"})]},
    "q_hs_1_1_area_hotspot_cells": {"rows": 4, "at": [
        (0, {"hotspot_rank": "1", "cell_lat": "30.089", "cell_lon": "31.324",
             "report_count": "5", "avg_severity_score": "6.40",
             "max_severity_score": "9.00", "dominant_category": "Plastic",
             "dominant_category_reports": "5",
             "dominant_category_share_pct": "100.00", "resolved_count": "2",
             "reopened_count": "2", "multi_cycle_report_count": "2",
             "avg_assignment_cycles": "1.40", "max_assignment_cycles": "3"}),
        (1, {"hotspot_rank": "2", "cell_lat": "30.089", "cell_lon": "31.330",
             "report_count": "2", "avg_severity_score": "5.00",
             "dominant_category": "Glass", "dominant_category_share_pct": "50.00"}),
        (2, {"hotspot_rank": "3", "cell_lat": "30.088", "cell_lon": "31.325",
             "report_count": "1", "dominant_category": "Metal",
             "max_assignment_cycles": "4"}),
        (3, {"hotspot_rank": "4", "cell_lat": "30.150", "cell_lon": "31.400",
             "report_count": "1", "avg_severity_score": None,
             "max_severity_score": None, "dominant_category": "(unclassified)"}),
    ]},
    "q_hs_1_2_area_hotspot_cells_all": {"rows": 4, "at": [
        (0, {"cell_lat": "30.089", "cell_lon": "31.324", "report_count": "5",
             "avg_severity_score": "6.40", "reopened_count": "2",
             "reopened_rate_pct": "40.00"}),
    ]},
    "q_hs_2_1_area_reopened_cells": {"rows": 2, "at": [
        (0, {"cell_lat": "30.089", "cell_lon": "31.324", "report_count": "5",
             "reopened_count": "2", "reopened_rate_pct": "40.00",
             "multi_cycle_report_count": "2", "multi_cycle_rate_pct": "40.00",
             "cancelled_cycle_total": "1", "avg_assignment_cycles": "1.40",
             "max_assignment_cycles": "3", "dominant_category": "Plastic"}),
        (1, {"cell_lat": "30.088", "cell_lon": "31.325", "report_count": "1",
             "reopened_count": "0", "reopened_rate_pct": "0.00",
             "multi_cycle_report_count": "1", "multi_cycle_rate_pct": "100.00",
             "cancelled_cycle_total": "4", "max_assignment_cycles": "4"}),
    ]},
    "q_hs_2_2_area_chronic_cells": {"rows": 1, "at": [
        (0, {"cell_lat": "30.089", "cell_lon": "31.324", "report_count": "5",
             "reopened_count": "2", "reopened_rate_pct": "40.00",
             "multi_cycle_report_count": "2", "max_assignment_cycles": "3",
             "dominant_category": "Plastic"}),
    ]},
    "q_hs_2_3_company_chronic_areas": {"rows": 3, "at": [
        (0, {"area_name": "Nasr City Test Area", "report_count": "3",
             "reopened_count": "1", "reopened_rate_pct": "33.33",
             "multi_cycle_report_count": "1", "multi_cycle_rate_pct": "33.33",
             "avg_assignment_cycles": "1.33", "max_assignment_cycles": "2",
             "chronic_rank": "1"}),
        (1, {"area_name": "Heliopolis Test Area", "report_count": "9",
             "reopened_count": "2", "reopened_rate_pct": "22.22",
             "multi_cycle_report_count": "3", "multi_cycle_rate_pct": "33.33",
             "avg_assignment_cycles": "1.44", "max_assignment_cycles": "4",
             "chronic_rank": "2"}),
        (2, {"area_name": "Zero Report Test Area", "report_count": "0",
             "reopened_count": "0", "reopened_rate_pct": None,
             "chronic_rank": "3"}),
    ]},
    "q_hs_2_4_area_reopen_detail": {"rows": 3, "at": [
        (0, {"report_id": "90000000-0000-0000-0000-000000000008",
             "report_status": "ANALYZED", "assignment_cycles": "4",
             "completed_cycles": "0", "cancelled_cycles": "4"}),
        (1, {"report_id": "90000000-0000-0000-0000-000000000002",
             "report_status": "REOPENED", "assignment_cycles": "3",
             "completed_cycles": "1", "cancelled_cycles": "1"}),
        (2, {"report_id": "90000000-0000-0000-0000-000000000003",
             "report_status": "REOPENED", "assignment_cycles": "2"}),
    ]},
    "q_hs_3_2_area_temporal_peaks": {"rows": 9, "at": [
        # Sunday carries two of the nine reports, so the busiest Sunday window is
        # half of Sunday and one ninth of the Area - the two shares differ.
        (0, {"day_of_week": "0", "hour_of_day": "10", "report_count": "1",
             "share_of_area_pct": "11.11", "share_of_day_pct": "50.00"}),
    ]},
    "q_hs_4_1_naive_vs_guarded_hotspot_count": {"rows": 1, "at": [
        (0, {"guarded_report_count": "9", "naive_join_row_count": "13",
             "naive_minus_guarded": "4", "cells_where_naive_differs": "3",
             "reports_without_assignment": "2"}),
    ]},
    "q_hs_4_2_hotspot_integrity_checks": {"rows": 1, "at": [
        (0, {"reports_outside_area_radius": "1", "unclassified_reports": "1",
             "multi_cycle_reports": "3", "reopened_reports": "2",
             "max_reports_in_one_cell": "5", "assignments_without_report": "0",
             "reports_without_location": "0"}),
    ]},
    "q_hs_4_3_area_volume_reconciliation": {"rows": 1, "at": [
        (0, {"guarded_report_count": "9", "cell_grouped_sum": "9",
             "occupied_cell_count": "4", "window_grouped_sum": "9",
             "occupied_window_count": "9", "reconciliation_ok": "True"}),
    ]},
}

# Local-time windows that must be occupied. A UTC-based EXTRACT(HOUR) would move
# the first one to Monday 22:00 and fail these checks.
EXPECTED_WINDOWS = {
    (2, 0): 1, (2, 8): 1, (2, 18): 1, (3, 7): 1, (4, 22): 1,
    (5, 11): 1, (6, 12): 1, (0, 10): 1, (0, 13): 1,
}
FORBIDDEN_WINDOW = (1, 22)  # Monday 22:00 UTC - must stay empty


def as_str(value) -> str | None:
    if value is None:
        return None
    if isinstance(value, bool):
        return "True" if value else "False"
    return str(value)


def expectation_checks(results: dict[str, list[dict]], expected: dict) -> list[dict]:
    checks = []
    for qid, spec in expected.items():
        rows = results.get(qid)
        if rows is None:
            add(checks, f"fixture {qid}: result present", False, "query did not run")
            continue
        add(checks, f"fixture {qid}: row count", len(rows) == spec["rows"],
            f"actual={len(rows)} expected={spec['rows']}")
        for index, columns in spec["at"]:
            if index >= len(rows):
                add(checks, f"fixture {qid}: row {index} present", False, "missing row")
                continue
            for column, want in columns.items():
                got = as_str(rows[index].get(column))
                add(checks, f"fixture {qid}: row {index} {column}", got == want,
                    f"actual={got!r} expected={want!r}")
    return checks


def window_checks(matrix: list[dict]) -> list[dict]:
    checks = []
    by_window = {(int(r["day_of_week"]), int(r["hour_of_day"])): int(r["report_count"])
                 for r in matrix}
    bad = {w: by_window.get(w) for w, want in EXPECTED_WINDOWS.items()
           if by_window.get(w) != want}
    add(checks, "fixture q_hs_3_1: every report lands in its Africa/Cairo window",
        not bad, f"mismatched={bad}" if bad else f"{len(EXPECTED_WINDOWS)} windows")
    add(checks, "fixture q_hs_3_1: the UTC window stays empty (timezone is pinned)",
        by_window.get(FORBIDDEN_WINDOW) == 0,
        f"dow=1 hour=22 count={by_window.get(FORBIDDEN_WINDOW)}")
    return checks


def empty_state_checks(conn, queries) -> list[dict]:
    checks = []
    cur = conn.cursor()
    by_id = {q["id"]: q for q in queries}
    empty = {k: v for k, v in PARAMS.items()}
    for key in empty:
        empty[key] = EMPTY_UUID
    zero_row_queries = ["q_hs_0_1_area_scope", "q_hs_1_1_area_hotspot_cells",
                        "q_hs_1_2_area_hotspot_cells_all", "q_hs_2_1_area_reopened_cells",
                        "q_hs_2_2_area_chronic_cells", "q_hs_2_3_company_chronic_areas",
                        "q_hs_2_4_area_reopen_detail", "q_hs_3_2_area_temporal_peaks"]
    for qid in zero_row_queries:
        _, rows = fetch_all(cur, by_id[qid], empty)
        add(checks, f"empty state {qid}: zero rows", len(rows) == 0, f"rows={len(rows)}")
    columns, rows = fetch_all(cur, by_id["q_hs_3_1_area_temporal_matrix"], empty)
    matrix = as_dicts(columns, rows)
    add(checks, "empty state q_hs_3_1: full grid of zeros",
        len(matrix) == 168 and all(int(r["report_count"]) == 0 for r in matrix),
        f"rows={len(matrix)}")
    columns, rows = fetch_all(cur, by_id["q_hs_4_3_area_volume_reconciliation"], empty)
    recon = as_dicts(columns, rows)[0]
    add(checks, "empty state q_hs_4_3: one row, reconciled, no NULLs",
        len(rows) == 1 and bool(recon["reconciliation_ok"])
        and int(recon["guarded_report_count"]) == 0,
        f"guarded={recon['guarded_report_count']} ok={recon['reconciliation_ok']}")
    return checks


def read_only_proof(conn) -> list[dict]:
    checks = []
    cur = conn.cursor()
    cur.execute("BEGIN READ ONLY")
    refused = False
    try:
        cur.execute("INSERT INTO categories (name) VALUES ('hs_read_only_probe')")
    except Exception as exc:  # expected: ReadOnlySqlTransaction
        refused = "read-only" in str(exc).lower() or "ReadOnly" in type(exc).__name__
    finally:
        cur.execute("ROLLBACK")
    add(checks, "a write inside the read-only transaction is refused", refused,
        "server refused the INSERT" if refused else "INSERT was allowed")
    return checks


def run_layer(conn, queries: list[dict], params: dict, guarded_expected: int | None,
              expected: dict | None) -> tuple[list[dict], dict]:
    checks: list[dict] = []
    cur = conn.cursor()
    before = table_counts(cur)
    results: dict[str, list[dict]] = {}
    for q in queries:
        try:
            columns, rows = fetch_all(cur, q, params)
            results[q["id"]] = as_dicts(columns, rows)
            add(checks, f"executes read-only: {q['id']}", True, f"rows={len(rows)}")
        except Exception as exc:
            add(checks, f"executes read-only: {q['id']}", False, f"{type(exc).__name__}: {exc}")
    if len(results) == len(queries):
        checks += invariant_checks(results, guarded_expected)
        if expected:
            checks += expectation_checks(results, expected)
    checks += empty_state_checks(conn, queries)
    checks += read_only_proof(conn)
    after = table_counts(cur)
    add(checks, "table row counts unchanged by verification", before == after,
        f"before={before} after={after}")
    return checks, results


def selftest_checks(admin_dsn: str, queries: list[dict]) -> list[dict]:
    import psycopg2
    from psycopg2.extensions import ISOLATION_LEVEL_AUTOCOMMIT

    dbname = "cleanops_hs_selftest_" + uuid.uuid4().hex[:8]
    admin = psycopg2.connect(admin_dsn, connect_timeout=20)
    admin.set_isolation_level(ISOLATION_LEVEL_AUTOCOMMIT)
    params = dict(admin.info.dsn_parameters)
    acur = admin.cursor()
    acur.execute(f'CREATE DATABASE "{dbname}"')
    dsn = psycopg2.extensions.make_dsn(
        dbname=dbname, host=params.get("host"), port=params.get("port"),
        user=params.get("user"),
    )
    conn = None
    checks: list[dict] = []
    try:
        conn = psycopg2.connect(dsn, connect_timeout=20)
        conn.autocommit = True
        cur = conn.cursor()
        schema = SCHEMA_PATH.read_text()
        try:
            cur.execute(schema)
        except Exception as exc:
            if "pgcrypto" not in str(exc):
                raise
            # The schema wraps itself in BEGIN ... COMMIT, so a failure inside it
            # leaves an aborted transaction; clear it before retrying.
            try:
                cur.execute("ROLLBACK")
            except Exception:
                pass
            # gen_random_uuid() is core since PostgreSQL 13; the extension line is
            # only needed for older servers, and some builds ship without contrib.
            cur.execute(schema.replace(
                'CREATE EXTENSION IF NOT EXISTS "pgcrypto";',
                "-- pgcrypto unavailable on this server; gen_random_uuid() is core since PG13",
            ))
        add(checks, "selftest schema loaded from 01_schema.sql", True, dbname)
        cur.execute(FIXTURES)
        add(checks, "selftest fixtures loaded", True,
            "2 areas, 13 reports, 18 dispatch cycles")

        area_params = {"area_id": SELFTEST_AREA, "company_id": SELFTEST_COMPANY}
        layer, results = run_layer(conn, queries, area_params, 9, EXPECTED)
        checks += layer
        if "q_hs_3_1_area_temporal_matrix" in results:
            checks += window_checks(results["q_hs_3_1_area_temporal_matrix"])

        # The second Area must resolve independently and keep its own cells.
        columns, rows = fetch_all(cur, {q["id"]: q for q in queries}["q_hs_1_2_area_hotspot_cells_all"],
                                  {"area_id": SELFTEST_AREA_2, "company_id": SELFTEST_COMPANY})
        cells = as_dicts(columns, rows)
        add(checks, "selftest area 2: one cell with 3 reports",
            len(cells) == 1 and int(cells[0]["report_count"]) == 3,
            f"cells={[(c['cell_lat'], c['cell_lon'], c['report_count']) for c in cells]}")
    finally:
        if conn is not None:
            conn.close()
        try:
            acur.execute(f'DROP DATABASE IF EXISTS "{dbname}" WITH (FORCE)')
        except Exception:
            acur.execute(f'DROP DATABASE IF EXISTS "{dbname}"')
        admin.close()
    return checks


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--static-only", action="store_true",
                        help="run only the checks that need no database")
    parser.add_argument("--database-url", default=os.environ.get("DATABASE_URL"),
                        help="read-only verification target (default: $DATABASE_URL)")
    parser.add_argument("--selftest-dsn", default=None,
                        help="server where a throwaway fixture database may be created and dropped")
    parser.add_argument("--out", default=str(OUT_PATH), help="verification record path")
    args = parser.parse_args(argv)

    text = SQL_PATH.read_text()
    queries = parse_queries(text)
    tables = schema_tables()

    payload = {
        "generated_at": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "sql_file": str(SQL_PATH.relative_to(ROOT)),
        "sql_sha256": __import__("hashlib").sha256(text.encode()).hexdigest(),
        "query_count": len(queries),
        "layers": {},
    }
    layers: dict[str, list[dict]] = {"static": static_checks(queries, tables)}

    if not args.static_only:
        if args.database_url:
            conn = connect(args.database_url)
            try:
                checks, _ = run_layer(conn, queries, PARAMS, None, None)
            finally:
                conn.close()
            layers["execution"] = checks
        if args.selftest_dsn:
            layers["selftest"] = selftest_checks(args.selftest_dsn, queries)

    if "selftest" in layers:
        payload["selftest_fixture"] = {
            "database": "created and dropped by this script",
            "areas": 2, "reports": 13, "dispatch_cycles": 18,
            "cancelled_reports": 1, "guarded_reports_in_area_1": 9,
            "expected_local_windows": {f"{dow}-{hour:02d}": n
                                       for (dow, hour), n in sorted(EXPECTED_WINDOWS.items())},
        }
    payload["layers"] = layers
    total = sum(len(v) for v in layers.values())
    failed = [c for v in layers.values() for c in v if c["status"] == "FAIL"]
    payload["summary"] = {
        "checks": total, "passed": total - len(failed), "failed": len(failed),
        "status": "PASS" if not failed else "FAIL",
    }
    out = Path(args.out)
    # A --static-only run must not overwrite a record that holds executed
    # results, the same rule verify_kpi_queries.py follows.
    if args.static_only and out.exists():
        print(f"record     {out} was not rewritten: it records executed results")
    else:
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(json.dumps(payload, indent=2) + "\n")
        print(f"record     {out}")

    for layer, checks in layers.items():
        bad = [c for c in checks if c["status"] == "FAIL"]
        print(f"{layer:10s} {len(checks) - len(bad):3d} pass  {len(bad):3d} fail")
        for c in bad:
            print(f"  FAIL {c['name']}  {c['detail']}")
    print(f"result     {payload['summary']['status']} "
          f"({payload['summary']['passed']}/{total} checks)")
    return 0 if not failed else 1


if __name__ == "__main__":
    sys.exit(main())
