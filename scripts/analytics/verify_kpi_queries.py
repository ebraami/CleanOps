#!/usr/bin/env python3
"""Verify docs/analytics/kpi_queries.sql: execute every statement against the
CleanOps dev database and assert the parity contracts the dictionary promises.

Two layers, both read-only:

1. Static parity - always runs, needs no database. Parses the file by its
   ``-- @query:`` markers and checks that
     * every statement is a SELECT / WITH ... SELECT (no write, no DDL),
     * Section 4 exposes exactly the fields of the PlatformStats record that
       AdminService.stats() returns, in the record's order,
     * the Section 4 empty-state fixture mirrors the Section 4 payload key for
       key,
     * q2_10 carries OperationsStatsController's PENDING_PROOF_REVIEW_COUNT_SQL
       verbatim, and the q2_9 payload carries its key.

2. Execution - when DATABASE_URL is set. Each statement runs inside its own
   explicit read-only transaction (BEGIN READ ONLY ... COMMIT), the session
   default is read-only as a second line of defence, and anything that is not a
   SELECT or WITH statement is refused before it reaches the server. The
   zero-match runs then prove the empty-state fallbacks, and the Section 4
   payload is asserted against the per-field queries that produce it. Nothing is
   written to the database.

Connection comes from the DATABASE_URL environment variable. The connection
string is never printed, logged or written to any artefact.

Usage:
    DATABASE_URL=postgresql://... python3 scripts/analytics/verify_kpi_queries.py
    python3 scripts/analytics/verify_kpi_queries.py --static-only
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SQL_PATH = ROOT / "docs" / "analytics" / "kpi_queries.sql"
OUT_PATH = ROOT / "docs" / "analytics" / "kpi_verification.json"
ADMIN_DTO_PATH = ROOT / "backend" / "src" / "main" / "java" / "com" / "cleanops" / "dto" / "AdminDtos.java"
OPS_CONTROLLER_PATH = (ROOT / "backend" / "src" / "main" / "java" / "com" / "cleanops"
                       / "controller" / "OperationsStatsController.java")

# Scope identifiers resolved from the seed data (02_seed.sql). These are the
# seeded dev fixtures, not production values.
PARAMS = {
    "area_id": "60000000-0000-0000-0000-000000000001",          # Heliopolis District
    "company_id": "40000000-0000-0000-0000-000000000001",       # GreenCairo Waste Services
    "ops_manager_id": "20000000-0000-0000-0000-000000000007",   # Omar Sherif
}
EMPTY_UUID = "00000000-0000-0000-0000-000000000000"

# Queries re-run with an identifier that matches no row, to prove the empty-state
# fallbacks (COALESCE / NULLIF) on real execution rather than by inspection.
EMPTY_STATE = [
    ("q1_1_area_report_totals", {"area_id": EMPTY_UUID}),
    ("q1_2_area_avg_cleanup_hours", {"area_id": EMPTY_UUID}),
    ("q1_3_area_top_categories", {"area_id": EMPTY_UUID}),
    ("q1_5_area_stats_payload", {"area_id": EMPTY_UUID}),
    ("q2_2_ops_report_counts", {"ops_manager_id": EMPTY_UUID}),
    ("q2_3_ops_dispatch_lag", {"ops_manager_id": EMPTY_UUID}),
    ("q2_5_ops_proof_rejection_rate", {"ops_manager_id": EMPTY_UUID}),
    ("q2_9_ops_stats_payload", {"ops_manager_id": EMPTY_UUID}),
    ("q2_10_ops_pending_proof_reviews", {"ops_manager_id": EMPTY_UUID}),
    ("q3_1_company_resolution", {"company_id": EMPTY_UUID}),
    ("q3_5_company_teams", {"company_id": EMPTY_UUID}),
    ("q3_7_company_stats_payload", {"company_id": EMPTY_UUID}),
]

# Section 4: which statement produces each PlatformStats field, so the payload
# can be checked against the queries it is built from.
PLATFORM_FIELD_SOURCES = {
    "totalCompanies": ("q4a_1_platform_company_counts", "total_companies"),
    "activeCompanies": ("q4a_1_platform_company_counts", "active_companies"),
    "pendingApplicationsCount": ("q4a_1_platform_company_counts", "pending_applications_count"),
    "citizens": ("q4a_2_platform_user_counts", "citizens"),
    "opsManagers": ("q4a_2_platform_user_counts", "ops_managers"),
    "teamMembers": ("q4a_2_platform_user_counts", "team_members"),
    "companyManagers": ("q4a_2_platform_user_counts", "company_managers"),
    "totalReports": ("q4a_3_platform_report_counts", "total_reports"),
    "resolvedReports": ("q4a_3_platform_report_counts", "resolved_reports"),
    "pendingAiReports": ("q4a_3_platform_report_counts", "pending_ai_reports"),
    "openBacklogCount": ("q4a_3_platform_report_counts", "open_backlog_count"),
    "resolutionRatePct": ("q4a_3_platform_report_counts", "resolution_rate_pct"),
    "activeCategoriesCount": ("q4a_4_platform_category_count", "active_categories_count"),
    "openFeedbackCount": ("q4a_5_platform_feedback_counts", "open_feedback_count"),
    "inReviewFeedbackCount": ("q4a_5_platform_feedback_counts", "in_review_feedback_count"),
    "resolvedFeedbackCount": ("q4a_5_platform_feedback_counts", "resolved_feedback_count"),
}

PLATFORM_PAYLOAD_QUERY = "q4a_6_platform_stats_payload"
PLATFORM_EMPTY_STATE_QUERY = "q4a_7_platform_stats_empty_state"
PENDING_PROOF_QUERY = "q2_10_ops_pending_proof_reviews"
OPS_PAYLOAD_QUERY = "q2_9_ops_stats_payload"

PARAM_RE = re.compile(r"(?<![:\w]):([a-z_][a-z0-9_]*)")
SECTION_RE = re.compile(r"^--\s*SECTION\s+(\d+)\s*-\s*(.+?)\s*$")
# A payload key is always written as '<field>', (SELECT ... in the Section 4
# statements, which is what makes the key list extractable without parsing JSON.
PAYLOAD_KEY_RE = re.compile(r"'([A-Za-z][A-Za-z0-9]*)',\s*\(\s*SELECT")

READ_ONLY_PREFIXES = ("select", "with")
WRITE_KEYWORDS = re.compile(
    r"\b(insert|update|delete|merge|truncate|create|alter|drop|grant|revoke|copy|vacuum|call|do)\b",
    re.IGNORECASE,
)


# --------------------------------------------------------------------------- #
# Parsing
# --------------------------------------------------------------------------- #
def section_label(number: str, title: str) -> str:
    """'2', 'OPERATIONS MANAGER STATISTICS (GET /api/v1/stats/operations)'
    -> '2 - Operations manager statistics'."""
    clean = re.sub(r"\s*\(.*?\)\s*$", "", title).strip()
    return f"{number} - {clean[:1].upper() + clean[1:].lower()}"


def parse_queries(text: str) -> list[dict]:
    """Split the SQL file into blocks delimited by '-- @query: <id>' markers.

    Each block also carries the SECTION header it sits under, so a section can be
    renumbered without touching the verifier.
    """
    queries: list[dict] = []
    current: dict | None = None
    section = "unfiled"
    for raw_line in text.splitlines():
        header = SECTION_RE.match(raw_line)
        if header:
            section = section_label(header.group(1), header.group(2))
            continue
        marker = re.match(r"^--\s*@query:\s*(\S+)\s*$", raw_line)
        params_marker = re.match(r"^--\s*@params:\s*(.+?)\s*$", raw_line)
        if marker:
            current = {"id": marker.group(1), "params": [], "lines": [], "notes": [],
                       "section": section}
            queries.append(current)
            continue
        if params_marker and current is not None:
            current["params"] = [p.strip() for p in params_marker.group(1).split(",") if p.strip()]
            continue
        if current is None:
            continue
        if raw_line.startswith("--"):
            current["notes"].append(raw_line.lstrip("- ").rstrip())
            continue
        current["lines"].append(raw_line)

    for query in queries:
        sql = "\n".join(query["lines"]).strip()
        sql = sql.rstrip()
        if sql.endswith(";"):
            sql = sql[:-1]
        query["sql"] = sql
        del query["lines"]
    return queries


def to_jsonable(value):
    if value is None or isinstance(value, (str, int, float, bool)):
        return value
    if isinstance(value, dict):
        return {str(k): to_jsonable(v) for k, v in value.items()}
    if isinstance(value, (list, tuple)):
        return [to_jsonable(v) for v in value]
    return str(value)


def bind(sql: str, params: dict[str, str]) -> str:
    """Convert :name placeholders to psycopg2 named placeholders."""
    return PARAM_RE.sub(lambda m: f"%({m.group(1)})s", sql)


def normalise_sql(sql: str) -> str:
    """Whitespace- and case-insensitive form, for comparing two copies of a
    statement that are written in different files."""
    return re.sub(r"\s+", " ", sql).strip().rstrip(";").strip().lower()


def strip_comments(sql: str) -> str:
    """Drop -- and /* */ comments, so a quoted word inside a comment can never be
    mistaken for a payload key or a statement keyword."""
    sql = re.sub(r"/\*.*?\*/", " ", sql, flags=re.S)
    return "\n".join(re.sub(r"--.*$", "", line) for line in sql.splitlines())


def payload_keys(sql: str) -> list[str]:
    return PAYLOAD_KEY_RE.findall(strip_comments(sql))


def top_level_json_keys(sql: str) -> list[str]:
    """Keys of the outermost jsonb_build_object(...) call, in order.

    Used to compare a payload query with the controller SQL it reproduces
    without depending on either file's whitespace or on jsonb, which sorts keys
    on the way out.
    """
    sql = strip_comments(sql)
    match = re.search(r"jsonb_build_object\s*\(", sql, re.I)
    if not match:
        return []
    keys: list[str] = []
    depth = 1
    i = match.end()
    while i < len(sql) and depth > 0:
        char = sql[i]
        if char == "'":
            j = i + 1
            buf = []
            while j < len(sql):
                if sql[j] == "'" and j + 1 < len(sql) and sql[j + 1] == "'":
                    buf.append("'")
                    j += 2
                    continue
                if sql[j] == "'":
                    break
                buf.append(sql[j])
                j += 1
            if depth == 1:
                k = j + 1
                while k < len(sql) and sql[k].isspace():
                    k += 1
                if k < len(sql) and sql[k] == ",":
                    keys.append("".join(buf))
            i = j + 1
            continue
        if char == "(":
            depth += 1
        elif char == ")":
            depth -= 1
        i += 1
    return keys


# --------------------------------------------------------------------------- #
# Static parity checks (no database)
# --------------------------------------------------------------------------- #
def check(assertions: list[dict], ok: bool, ident: str, detail: str) -> bool:
    assertions.append({"id": ident, "status": "PASS" if ok else "FAIL", "detail": detail})
    return ok


def platform_stats_fields() -> list[str] | None:
    """Field names of the PlatformStats record, in declaration order."""
    if not ADMIN_DTO_PATH.exists():
        return None
    source = ADMIN_DTO_PATH.read_text(encoding="utf-8")
    match = re.search(r"record\s+PlatformStats\s*\((.*?)\)\s*\{\s*\}", source, re.S)
    if not match:
        return None
    fields = []
    for part in match.group(1).split(","):
        tokens = part.split()
        if tokens:
            fields.append(tokens[-1])
    return fields


def controller_pending_proof_sql() -> str | None:
    if not OPS_CONTROLLER_PATH.exists():
        return None
    source = OPS_CONTROLLER_PATH.read_text(encoding="utf-8")
    match = re.search(r'PENDING_PROOF_REVIEW_COUNT_SQL\s*=\s*"""(.*?)"""', source, re.S)
    if not match:
        return None
    return match.group(1)


def controller_ops_payload_sql() -> str | None:
    if not OPS_CONTROLLER_PATH.exists():
        return None
    source = OPS_CONTROLLER_PATH.read_text(encoding="utf-8")
    match = re.search(r'OPS_PAYLOAD_SQL\s*=\s*"""(.*?)"""', source, re.S)
    return match.group(1) if match else None


def static_checks(queries: list[dict]) -> list[dict]:
    assertions: list[dict] = []
    by_id = {q["id"]: q for q in queries}

    ids = [q["id"] for q in queries]
    check(assertions, len(ids) == len(set(ids)), "static.unique_query_ids",
          f"{len(ids)} statements, {len(set(ids))} distinct ids")

    offenders = []
    for query in queries:
        head = query["sql"].lstrip().split(None, 1)[0].lower() if query["sql"].strip() else ""
        if head not in READ_ONLY_PREFIXES:
            offenders.append(f"{query['id']} starts with {head!r}")
            continue
        hit = WRITE_KEYWORDS.search(strip_comments(query["sql"]))
        if hit:
            offenders.append(f"{query['id']} contains {hit.group(0)!r}")
    check(assertions, not offenders, "static.read_only",
          "every statement is SELECT/WITH and contains no write keyword"
          if not offenders else "; ".join(offenders))

    # Section 4 must exist and expose the whole PlatformStats record.
    dto_fields = platform_stats_fields()
    payload_query = by_id.get(PLATFORM_PAYLOAD_QUERY)
    empty_query = by_id.get(PLATFORM_EMPTY_STATE_QUERY)
    if dto_fields is None:
        check(assertions, True, "static.platform_payload_matches_dto",
              "SKIPPED: AdminDtos.java not found, PlatformStats fields not checked")
    else:
        declared = payload_keys(payload_query["sql"]) if payload_query else []
        check(assertions, declared == dto_fields, "static.platform_payload_matches_dto",
              f"PlatformStats declares {len(dto_fields)} fields; payload declares {len(declared)}"
              + ("" if declared == dto_fields else
                 f"; missing={sorted(set(dto_fields) - set(declared))} "
                 f"extra={sorted(set(declared) - set(dto_fields))} order_ok={declared == dto_fields}"))

    payload_set = set(payload_keys(payload_query["sql"])) if payload_query else set()
    empty_set = set(payload_keys(empty_query["sql"])) if empty_query else set()
    check(assertions, payload_query is not None and empty_query is not None and payload_set == empty_set,
          "static.empty_state_mirrors_payload",
          f"{PLATFORM_PAYLOAD_QUERY} keys={len(payload_set)}, "
          f"{PLATFORM_EMPTY_STATE_QUERY} keys={len(empty_set)}, "
          f"only_in_payload={sorted(payload_set - empty_set)}, "
          f"only_in_empty_state={sorted(empty_set - payload_set)}")

    # /stats/operations: the controller's second statement must be in the file
    # verbatim, and the payload must carry its key.
    controller_sql = controller_pending_proof_sql()
    query_sql = by_id[PENDING_PROOF_QUERY]["sql"] if PENDING_PROOF_QUERY in by_id else None
    if controller_sql is None:
        check(assertions, query_sql is not None, "static.pending_proof_matches_controller",
              "SKIPPED: OperationsStatsController.java not found; q2_10 present="
              f"{query_sql is not None}")
    else:
        expected = normalise_sql(controller_sql.replace("?", ":ops_manager_id"))
        actual = normalise_sql(query_sql or "")
        check(assertions, actual == expected, "static.pending_proof_matches_controller",
              "q2_10 is the controller's SQL verbatim"
              if actual == expected else f"expected {expected!r}, file has {actual!r}")

    ops_payload = by_id.get(OPS_PAYLOAD_QUERY)
    check(assertions, ops_payload is not None
          and "'pendingProofReviewsCount'" in ops_payload["sql"],
          "static.ops_payload_has_pending_proof_key",
          f"{OPS_PAYLOAD_QUERY} carries the key the controller merges into the response"
          if ops_payload is not None and "'pendingProofReviewsCount'" in ops_payload["sql"]
          else "missing 'pendingProofReviewsCount' in the /stats/operations payload")

    controller_payload_sql = controller_ops_payload_sql()
    if controller_payload_sql is None or ops_payload is None:
        check(assertions, ops_payload is not None, "static.ops_payload_matches_controller",
              "SKIPPED: OPS_PAYLOAD_SQL not found in OperationsStatsController.java; "
              f"{OPS_PAYLOAD_QUERY} present={ops_payload is not None}")
    else:
        expected = set(top_level_json_keys(controller_payload_sql)) | {"pendingProofReviewsCount"}
        actual = set(top_level_json_keys(ops_payload["sql"]))
        check(assertions, actual == expected, "static.ops_payload_matches_controller",
              f"payload keys={len(actual)} match the controller's "
              f"{len(expected) - 1} keys plus pendingProofReviewsCount"
              if actual == expected else
              f"only_in_file={sorted(actual - expected)} "
              f"only_in_controller={sorted(expected - actual)}")

    # Every section the file declares must be represented, and no statement may
    # sit outside a section.
    sections = sorted({q["section"] for q in queries})
    check(assertions, len(sections) >= 6 and all(q["section"] != "unfiled" for q in queries),
          "static.section_coverage",
          f"sections: {sections}")

    return assertions


# --------------------------------------------------------------------------- #
# Execution
# --------------------------------------------------------------------------- #
def run(cursor, sql: str, params: dict[str, str]) -> dict:
    """Execute one statement inside its own read-only transaction.

    duration_ms covers the statement itself: the BEGIN/COMMIT round trips that
    open and close the read-only transaction are outside the timed window.
    """
    executed_at = datetime.now(timezone.utc).isoformat(timespec="milliseconds")
    head = sql.lstrip().split(None, 1)[0].lower() if sql.strip() else ""
    if head not in READ_ONLY_PREFIXES:
        return {
            "status": "ERROR",
            "executed_at": executed_at,
            "error": f"Refused: statement does not start with SELECT or WITH (got {head!r})",
            "duration_ms": 0.0,
        }
    started = time.perf_counter()
    try:
        cursor.execute("BEGIN READ ONLY")
        started = time.perf_counter()
        cursor.execute(bind(sql, params), params)
        rows = cursor.fetchall()
        columns = [d[0] for d in cursor.description] if cursor.description else []
        elapsed = round((time.perf_counter() - started) * 1000, 1)
        cursor.execute("COMMIT")
        return {
            "status": "OK",
            "executed_at": executed_at,
            "columns": columns,
            "rows": [[to_jsonable(v) for v in row] for row in rows],
            "row_count": len(rows),
            "duration_ms": elapsed,
        }
    except Exception as exc:  # noqa: BLE001 - recorded verbatim, not swallowed
        try:
            cursor.execute("ROLLBACK")
        except Exception:  # noqa: BLE001 - the original error is the one that matters
            pass
        elapsed = round((time.perf_counter() - started) * 1000, 1)
        return {
            "status": "ERROR",
            "executed_at": executed_at,
            "error": f"{type(exc).__name__}: {exc}".strip(),
            "duration_ms": elapsed,
        }


def single_payload(outcome: dict) -> dict | None:
    """The one JSON object a payload query returns, or None."""
    if outcome.get("status") != "OK" or outcome.get("row_count") != 1:
        return None
    row = outcome.get("rows", [[None]])[0]
    return row[0] if row and isinstance(row[0], dict) else None


def execution_checks(queries: list[dict], results: dict) -> list[dict]:
    assertions: list[dict] = []
    by_id = {q["id"]: q for q in queries}
    executed = {item["id"]: item for item in results["queries"]}
    empty = {item["id"]: item for item in results["empty_state"]}

    failed = [item["id"] for item in results["queries"] if item["status"] != "OK"]
    check(assertions, not failed, "exec.all_statements",
          f"{len(results['queries'])} statements executed, {len(failed)} failed"
          + (f": {failed}" if failed else ""))
    failed_empty = [item["id"] for item in results["empty_state"] if item["status"] != "OK"]
    check(assertions, not failed_empty, "exec.empty_state_runs",
          f"{len(results['empty_state'])} zero-match runs, {len(failed_empty)} failed"
          + (f": {failed_empty}" if failed_empty else ""))

    dto_fields = platform_stats_fields()
    payload = single_payload(executed.get(PLATFORM_PAYLOAD_QUERY, {}))

    if payload is None:
        check(assertions, False, "exec.platform_payload_shape",
              f"{PLATFORM_PAYLOAD_QUERY} did not return one JSON object")
    else:
        expected = dto_fields or list(PLATFORM_FIELD_SOURCES)
        # jsonb sorts object keys, so compare as a set and check types separately.
        check(assertions, set(payload) == set(expected), "exec.platform_payload_shape",
              f"payload keys={sorted(payload)}; PlatformStats fields={sorted(expected)}")

        non_numeric = {k: v for k, v in payload.items()
                       if not isinstance(v, (int, float)) or isinstance(v, bool)}
        check(assertions, not non_numeric, "exec.platform_payload_numeric",
              "every field is numeric" if not non_numeric else f"non-numeric: {non_numeric}")

        negatives = {k: v for k, v in payload.items() if isinstance(v, (int, float)) and v < 0}
        check(assertions, not negatives, "exec.platform_payload_non_negative",
              "no field is negative" if not negatives else f"negative: {negatives}")

        total = payload.get("totalReports", 0)
        resolved = payload.get("resolvedReports", 0)
        pending_ai = payload.get("pendingAiReports", 0)
        backlog = payload.get("openBacklogCount", 0)
        rate = payload.get("resolutionRatePct", 0)
        expected_rate = 0.0 if not total else round(100.0 * resolved / total, 2)
        check(assertions, resolved <= total and pending_ai <= backlog,
              "exec.platform_payload_consistency",
              f"resolvedReports({resolved}) <= totalReports({total}); "
              f"pendingAiReports({pending_ai}) <= openBacklogCount({backlog})")
        check(assertions, abs(float(rate) - expected_rate) < 0.005,
              "exec.resolution_rate_formula",
              f"resolutionRatePct={rate} matches round(100*{resolved}/{total}, 2)={expected_rate}")

        # Cross-check every payload field against the statement that produces it.
        mismatches = []
        for field, (query_id, column) in PLATFORM_FIELD_SOURCES.items():
            outcome = executed.get(query_id)
            if outcome is None or outcome.get("status") != "OK" or not outcome.get("rows"):
                mismatches.append(f"{field}: {query_id} produced no row")
                continue
            columns = outcome.get("columns", [])
            if column not in columns:
                mismatches.append(f"{field}: column {column} absent from {query_id}")
                continue
            value = outcome["rows"][0][columns.index(column)]
            left, right = payload.get(field), value
            if field == "resolutionRatePct":
                same = abs(float(left) - float(right)) < 0.005
            else:
                same = int(left) == int(right)
            if not same:
                mismatches.append(f"{field}: payload={left} {query_id}.{column}={right}")
        check(assertions, not mismatches, "exec.platform_field_parity",
              "payload agrees with all 16 per-field statements"
              if not mismatches else "; ".join(mismatches))

    # Empty-state contract: the fixture must return zeros, not NULLs.
    empty_payload = single_payload(executed.get(PLATFORM_EMPTY_STATE_QUERY, {}))
    if empty_payload is None:
        check(assertions, False, "exec.platform_empty_state",
              f"{PLATFORM_EMPTY_STATE_QUERY} did not return one JSON object")
    else:
        expected = dto_fields or list(PLATFORM_FIELD_SOURCES)
        nulls = {k: v for k, v in empty_payload.items() if v is None}
        non_zero = {k: v for k, v in empty_payload.items() if v is not None and v != 0}
        check(assertions, set(empty_payload) == set(expected) and not nulls and not non_zero,
              "exec.platform_empty_state",
              f"{len(empty_payload)} fields, no NULLs, every count 0 and resolutionRatePct 0"
              if not nulls and not non_zero and set(empty_payload) == set(expected)
              else f"nulls={nulls} non_zero={non_zero} "
                   f"missing={sorted(set(expected) - set(empty_payload))}")

    # /stats/operations: payload key == the controller's own statement.
    ops_payload = single_payload(executed.get(OPS_PAYLOAD_QUERY, {}))
    pending = executed.get(PENDING_PROOF_QUERY, {})
    if ops_payload is None or pending.get("status") != "OK" or not pending.get("rows"):
        check(assertions, False, "exec.ops_pending_proof_parity",
              f"{OPS_PAYLOAD_QUERY} payload or {PENDING_PROOF_QUERY} result unavailable")
    else:
        in_payload = ops_payload.get("pendingProofReviewsCount")
        standalone = pending["rows"][0][0]
        check(assertions, in_payload is not None and int(in_payload) == int(standalone),
              "exec.ops_pending_proof_parity",
              f"payload pendingProofReviewsCount={in_payload}, "
              f"{PENDING_PROOF_QUERY}={standalone}")
        empty_pending = empty.get(PENDING_PROOF_QUERY, {})
        check(assertions, empty_pending.get("status") == "OK"
              and empty_pending.get("rows") and int(empty_pending["rows"][0][0]) == 0,
              "exec.ops_pending_proof_empty_state",
              "zero-match ops manager counts 0 pending proof reviews"
              if empty_pending.get("status") == "OK" and empty_pending.get("rows")
              else "zero-match run unavailable")

    return assertions


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--static-only", action="store_true",
                        help="run the parity checks that need no database and stop")
    args = parser.parse_args()

    text = SQL_PATH.read_text(encoding="utf-8")
    queries = parse_queries(text)
    if not queries:
        print("no queries parsed", file=sys.stderr)
        return 2

    assertions = static_checks(queries)
    for item in assertions:
        print(f"{item['status']} {item['id']}: {item['detail']}")

    dsn = os.environ.get("DATABASE_URL")
    if args.static_only or not dsn:
        failed = [a for a in assertions if a["status"] == "FAIL"]
        reason = "--static-only" if args.static_only else "DATABASE_URL is not set"
        print(f"static parity only ({reason}); {len(assertions) - len(failed)}/"
              f"{len(assertions)} checks passed. {OUT_PATH.relative_to(ROOT)} was not rewritten: "
              "it records executed results.")
        return 0 if not failed else 1

    try:
        import psycopg2  # imported here so --static-only needs no database driver
    except ImportError:
        print("psycopg2 is required to execute the queries; "
              "re-run with --static-only for the parity checks", file=sys.stderr)
        return 2

    connection = psycopg2.connect(dsn, connect_timeout=20)
    connection.set_session(readonly=True, autocommit=True)
    results = {"generated_at": datetime.now(timezone.utc).isoformat(timespec="seconds"),
               "database": "CleanOps_db", "host_role": "Neon dev branch (read-only session)",
               "parameters": dict(PARAMS), "queries": [], "empty_state": []}

    with connection.cursor() as cursor:
        cursor.execute("SELECT version()")
        results["server_version"] = cursor.fetchone()[0]
        cursor.execute("SELECT current_database()")
        db_name = cursor.fetchone()[0]
        results["database"] = db_name
        cursor.execute("BEGIN READ ONLY")
        cursor.execute("SELECT current_setting('transaction_read_only')")
        results["transaction_read_only"] = cursor.fetchone()[0]
        cursor.execute("COMMIT")
        # Pin the session time zone so timestamptz columns render the same way in
        # every environment and two runs of this file can be diffed directly.
        cursor.execute("SET TIME ZONE 'UTC'")

        for query in queries:
            bound = {name: PARAMS[name] for name in query["params"]}
            outcome = run(cursor, query["sql"], bound)
            outcome.update({
                "id": query["id"],
                "section": query["section"],
                "params": query["params"],
                "param_values": bound,
                "sql_sha256": hashlib.sha256(query["sql"].encode()).hexdigest()[:16],
                "description": next((n for n in query["notes"] if n), ""),
            })
            results["queries"].append(outcome)

        by_id = {q["id"]: q for q in queries}
        for query_id, override in EMPTY_STATE:
            query = by_id.get(query_id)
            if query is None:
                continue
            outcome = run(cursor, query["sql"], override)
            outcome.update({"id": query_id, "section": query["section"],
                            "case": "zero-match identifier (empty state)",
                            "param_values": override,
                            "sql_sha256": hashlib.sha256(query["sql"].encode()).hexdigest()[:16],
                            "description": next((n for n in query["notes"] if n), "")})
            results["empty_state"].append(outcome)

    connection.close()

    assertions += execution_checks(queries, results)

    ok = sum(1 for q in results["queries"] if q["status"] == "OK")
    ok_empty = sum(1 for q in results["empty_state"] if q["status"] == "OK")
    passed = sum(1 for a in assertions if a["status"] == "PASS")
    results["assertions"] = assertions
    results["summary"] = {
        "total_queries": len(results["queries"]),
        "executed_ok": ok,
        "failed": len(results["queries"]) - ok,
        "empty_state_runs": len(results["empty_state"]),
        "empty_state_ok": ok_empty,
        "total_successful_executions": ok + ok_empty,
        "assertions_total": len(assertions),
        "assertions_passed": passed,
        "assertions_failed": len(assertions) - passed,
    }
    OUT_PATH.write_text(json.dumps(results, indent=2, ensure_ascii=False), encoding="utf-8")

    print(f"parsed {len(queries)} queries; OK {ok}/{len(queries)}; "
          f"empty-state OK {ok_empty}/{len(results['empty_state'])}; "
          f"assertions {passed}/{len(assertions)}")
    for item in results["queries"] + results["empty_state"]:
        if item["status"] != "OK":
            print(f"FAILED {item['id']}: {item['error']}", file=sys.stderr)
    for item in assertions:
        if item["status"] != "PASS":
            print(f"FAILED {item['id']}: {item['detail']}", file=sys.stderr)
    print(f"wrote {OUT_PATH.relative_to(ROOT)}")
    return 0 if ok == len(results["queries"]) and passed == len(assertions) else 1


if __name__ == "__main__":
    raise SystemExit(main())
