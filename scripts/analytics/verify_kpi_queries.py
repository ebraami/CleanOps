#!/usr/bin/env python3
"""Execute every query in docs/analytics/kpi_queries.sql against the CleanOps
dev database and record the actual returned results.

Read-only: the file is parsed, each statement runs inside its own explicit
read-only transaction (BEGIN READ ONLY ... COMMIT), the session default is
read-only as a second line of defence, and anything that is not a SELECT or
WITH statement is refused before it reaches the server. Nothing is written to
the database.

Connection comes from the DATABASE_URL environment variable. The connection
string is never printed, logged or written to any artefact.

Usage:
    DATABASE_URL=postgresql://... python3 scripts/analytics/verify_kpi_queries.py
"""

from __future__ import annotations

import hashlib
import json
import os
import re
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

import psycopg2
import psycopg2.extras

ROOT = Path(__file__).resolve().parents[2]
SQL_PATH = ROOT / "docs" / "analytics" / "kpi_queries.sql"
OUT_PATH = ROOT / "docs" / "analytics" / "kpi_verification.json"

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
    ("q3_1_company_resolution", {"company_id": EMPTY_UUID}),
    ("q3_5_company_teams", {"company_id": EMPTY_UUID}),
    ("q3_7_company_stats_payload", {"company_id": EMPTY_UUID}),
]

PARAM_RE = re.compile(r"(?<![:\w]):([a-z_][a-z0-9_]*)")


def parse_queries(text: str) -> list[dict]:
    """Split the SQL file into blocks delimited by '-- @query: <id>' markers."""
    queries: list[dict] = []
    current: dict | None = None
    for raw_line in text.splitlines():
        marker = re.match(r"^--\s*@query:\s*(\S+)\s*$", raw_line)
        params_marker = re.match(r"^--\s*@params:\s*(.+?)\s*$", raw_line)
        if marker:
            current = {"id": marker.group(1), "params": [], "lines": [], "notes": []}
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


def section_of(query_id: str) -> str:
    if query_id.startswith("q0"):
        return "0 - Scope resolution"
    if query_id.startswith("q1"):
        return "1 - Citizen area statistics"
    if query_id.startswith("q2"):
        return "2 - Operations manager statistics"
    if query_id.startswith("q3"):
        return "3 - Company manager statistics"
    return "4 - Verification"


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


READ_ONLY_PREFIXES = ("select", "with")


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


def main() -> int:
    dsn = os.environ.get("DATABASE_URL")
    if not dsn:
        print("DATABASE_URL is not set", file=sys.stderr)
        return 2

    text = SQL_PATH.read_text(encoding="utf-8")
    queries = parse_queries(text)
    if not queries:
        print("no queries parsed", file=sys.stderr)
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

        for query in queries:
            bound = {name: PARAMS[name] for name in query["params"]}
            outcome = run(cursor, query["sql"], bound)
            outcome.update({
                "id": query["id"],
                "section": section_of(query["id"]),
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
            outcome.update({"id": query_id, "section": section_of(query_id),
                            "case": "zero-match identifier (empty state)",
                            "param_values": override,
                            "sql_sha256": hashlib.sha256(query["sql"].encode()).hexdigest()[:16],
                            "description": next((n for n in query["notes"] if n), "")})
            results["empty_state"].append(outcome)

    connection.close()

    ok = sum(1 for q in results["queries"] if q["status"] == "OK")
    ok_empty = sum(1 for q in results["empty_state"] if q["status"] == "OK")
    results["summary"] = {
        "total_queries": len(results["queries"]),
        "executed_ok": ok,
        "failed": len(results["queries"]) - ok,
        "empty_state_runs": len(results["empty_state"]),
        "empty_state_ok": ok_empty,
        "total_successful_executions": ok + ok_empty,
    }
    OUT_PATH.write_text(json.dumps(results, indent=2, ensure_ascii=False), encoding="utf-8")

    print(f"parsed {len(queries)} queries; OK {ok}/{len(queries)}; "
          f"empty-state OK {ok_empty}/{len(results['empty_state'])}")
    for item in results["queries"] + results["empty_state"]:
        if item["status"] != "OK":
            print(f"FAILED {item['id']}: {item['error']}", file=sys.stderr)
    print(f"wrote {OUT_PATH.relative_to(ROOT)}")
    return 0 if ok == len(results["queries"]) else 1


if __name__ == "__main__":
    raise SystemExit(main())
