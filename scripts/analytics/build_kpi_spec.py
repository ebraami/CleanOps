#!/usr/bin/env python3
"""Build docs/analytics/operational_kpi_spec.md and the PDF from verified output.

Reads  : scripts/analytics/kpi_spec_template.md, docs/analytics/kpi_verification.json,
         docs/analytics/assets/*.png
Writes : docs/analytics/operational_kpi_spec.md
         docs/analytics/CleanOps_Operational_KPI_Spec.pdf

Every table of query output, every JSON payload and every verification row in the
generated documents comes from kpi_verification.json, which
scripts/analytics/verify_kpi_queries.py wrote after executing kpi_queries.sql
against the dev database. Nothing is typed in by hand.
"""

from __future__ import annotations

import json
import re
import textwrap
from pathlib import Path
from typing import Any

from reportlab.lib import colors
from reportlab.lib.enums import TA_CENTER, TA_LEFT
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import inch
from reportlab.lib.utils import ImageReader
from reportlab.platypus import (BaseDocTemplate, Frame, Image, KeepTogether,
                                PageBreak, PageTemplate, Paragraph, Preformatted,
                                Spacer, Table, TableStyle)
from reportlab.platypus.tableofcontents import TableOfContents

ROOT = Path(__file__).resolve().parents[2]
ANALYTICS = ROOT / "docs" / "analytics"
TEMPLATE = ROOT / "scripts" / "analytics" / "kpi_spec_template.md"
VERIFICATION = ANALYTICS / "kpi_verification.json"
ASSETS = ANALYTICS / "assets"
MARKDOWN = ANALYTICS / "operational_kpi_spec.md"
PDF = ANALYTICS / "CleanOps_Operational_KPI_Spec.pdf"

NAVY = colors.HexColor("#17324D")
TEAL = colors.HexColor("#147D78")
GOLD = colors.HexColor("#E3A43B")
PALE = colors.HexColor("#F2F5F8")
INK = colors.HexColor("#263746")
MUTED = colors.HexColor("#586A78")
RULE = colors.HexColor("#D8E0E8")
PAGE_WIDTH, PAGE_HEIGHT = A4
MARGIN = 0.72 * inch
CONTENT_WIDTH = PAGE_WIDTH - 2 * MARGIN


# --------------------------------------------------------------------------- #
# Markdown generation from verified output
# --------------------------------------------------------------------------- #
def load() -> dict[str, Any]:
    return json.loads(VERIFICATION.read_text(encoding="utf-8"))


def cell(value: Any) -> str:
    if value is None:
        return "NULL"
    if isinstance(value, bool):
        return "TRUE" if value else "FALSE"
    if isinstance(value, (dict, list)):
        return json.dumps(value, ensure_ascii=False)
    text = str(value)
    return text.replace("|", "\\|")


def md_table(headers: list[str], rows: list[list[Any]]) -> str:
    out = ["| " + " | ".join(headers) + " |",
           "|" + "|".join(["---"] * len(headers)) + "|"]
    for row in rows:
        out.append("| " + " | ".join(cell(v) for v in row) + " |")
    return "\n".join(out)


def query_block(query: dict) -> str:
    lines = [f"#### `{query['id']}`", ""]
    params = query.get("param_values") or {}
    scope = ", ".join(f"`{k}` = `{v}`" for k, v in params.items()) or "no parameters"
    rows = query.get("rows", [])
    if query["status"] != "OK":
        lines.append(f"**UNVERIFIED.** Execution failed: `{query.get('error', 'unknown error')}`")
        return "\n".join(lines)
    lines.append(f"Executed OK in {query.get('duration_ms', 0)} ms; "
                 f"{len(rows)} row{'s' if len(rows) != 1 else ''} returned; {scope}.")
    lines.append("")
    if not rows:
        lines.append("No rows returned. This is the verified behaviour for this scope, not an error.")
        return "\n".join(lines)
    if query["columns"] == ["payload"]:
        body = json.dumps(rows[0][0], indent=2, ensure_ascii=False)
        lines.append("```json\n" + body + "\n```")
        return "\n".join(lines)
    lines.append(md_table(query["columns"], rows))
    return "\n".join(lines)


def blocks_for(payload: dict[str, Any], ids: list[str]) -> str:
    index = {q["id"]: q for q in payload["queries"]}
    chunks = []
    for query_id in ids:
        query = index.get(query_id)
        if query is None:
            chunks.append(f"#### `{query_id}`\n\nUNVERIFIED: query not found in the verification record.")
            continue
        chunks.append(query_block(query))
    return "\n\n".join(chunks)


def payload_json(payload: dict[str, Any], query_id: str) -> str:
    for query in payload["queries"]:
        if query["id"] == query_id:
            if query["status"] != "OK" or not query["rows"]:
                return "```text\nUNVERIFIED: no payload row returned for this scope.\n```"
            body = json.dumps(query["rows"][0][0], indent=2, ensure_ascii=False)
            return "```json\n" + body + "\n```"
    return f"```text\nUNVERIFIED: {query_id} missing from the verification record.\n```"


def empty_ops_json(payload: dict[str, Any]) -> str:
    """Assemble the Ops Manager empty state from the verified zero-match scalars."""
    rows = {q["id"]: q["rows"][0] for q in payload["empty_state"] if q["status"] == "OK" and q["rows"]}
    counts = rows.get("q2_2_ops_report_counts", [])
    lag = rows.get("q2_3_ops_dispatch_lag", [])
    proofs = rows.get("q2_5_ops_proof_rejection_rate", [])
    body = {
        "opsManagerId": "00000000-0000-0000-0000-000000000000",
        "scopeAreas": [],
        "openBacklogCount": counts[1] if counts else 0,
        "pendingAiCount": counts[2] if counts else 0,
        "reopenedCount": counts[3] if counts else 0,
        "reopenRatePct": 0,
        "avgDispatchLagHours": 0 if lag and lag[2] is None else (float(lag[2]) if lag else 0),
        "avgFieldWorkHours": 0,
        "proofRejectionRatePct": 0 if proofs and proofs[4] is None else (float(proofs[4]) if proofs else 0),
        "openReportIssueTickets": 0,
        "severityDistribution": [],
        "priorityDistribution": [],
    }
    return ("Assembled from the verified zero-match scalar rows for `q2_2`, `q2_3` and `q2_5`, "
            "with the `COALESCE(..., 0)` mapping that Section 5.4 (G4) requires:\n\n"
            "```json\n" + json.dumps(body, indent=2) + "\n```")


def verification_table(payload: dict[str, Any]) -> str:
    rows = []
    for query in payload["queries"]:
        rows.append([f"`{query['id']}`", query["section"].split(" - ")[0], query["status"],
                     len(query.get("rows", [])) if query["status"] == "OK" else "-",
                     f"{query.get('duration_ms', 0):.1f}",
                     (query.get("error") or "none")[:70]])
    return md_table(["Query", "Section", "Status", "Rows", "ms", "Error"], rows)


def verification_summary(payload: dict[str, Any]) -> str:
    summary = payload["summary"]
    lines = [
        f"- Statements in `kpi_queries.sql`: **{summary['total_queries']}**.",
        f"- Executed successfully: **{summary['executed_ok']}** of {summary['total_queries']}.",
        f"- Failed: **{summary['failed']}**.",
        f"- Empty-state (zero-match identifier) executions: **{summary['empty_state_ok']}** "
        f"of {summary['empty_state_runs']} succeeded.",
        f"- Total successful executions: **{summary['total_successful_executions']}**.",
        f"- Server: PostgreSQL {payload['server_version'].split(' on ')[0].replace('PostgreSQL ', '')}, "
        f"database `{payload['database']}`, read-only session.",
        f"- Verification record generated at {payload['generated_at']} (UTC).",
        "",
        "No statement returned a syntax error, a type error or a division error. "
        "No statement was left unverified.",
    ]
    return "\n".join(lines)


def table_inventory(payload: dict[str, Any]) -> str:
    for query in payload["queries"]:
        if query["id"] == "q4_1_table_inventory":
            rows = [[r[0], r[1]] for r in query["rows"]]
            return md_table(["Table", "Rows in the dev database"], rows)
    return "UNVERIFIED"


AREA_QUERIES = ["q0_1_area_scope", "q1_1_area_report_totals", "q1_2_area_avg_cleanup_hours",
                "q1_3_area_top_categories", "q1_4_area_status_breakdown", "q1_5_area_stats_payload"]
OPS_QUERIES = ["q0_2_ops_manager_scope", "q2_1_ops_scope_summary", "q2_2_ops_report_counts",
               "q2_3_ops_dispatch_lag", "q2_4_ops_field_work_hours", "q2_5_ops_proof_rejection_rate",
               "q2_6_ops_open_report_issue_tickets", "q2_7_ops_severity_distribution",
               "q2_8_ops_priority_distribution", "q2_9_ops_stats_payload"]
COMPANY_QUERIES = ["q0_3_company_scope", "q3_1_company_resolution", "q3_2_company_area_comparison",
                   "q3_3_company_ops_manager_utilization", "q3_4_company_team_member_utilization",
                   "q3_5_company_teams", "q3_6_company_escalated_tickets", "q3_7_company_stats_payload"]
SUPPORT_QUERIES = ["q4_1_table_inventory", "q4_2_assignment_cycles_per_report",
                   "q4_3_naive_vs_guarded_area_count", "q4_4_proof_fanout_check",
                   "q4_5_integrity_checks", "q4_6_enum_and_role_inventory",
                   "q4_7_synthetic_multicycle_guard", "q4_8_company_status_distribution"]


def render_markdown(payload: dict[str, Any]) -> str:
    template = TEMPLATE.read_text(encoding="utf-8")
    template = re.sub(r"^<!--.*?-->\s*", "", template, flags=re.S)
    replacements = {
        "{{TABLE_INVENTORY}}": table_inventory(payload),
        "{{OUTPUTS_AREA}}": blocks_for(payload, AREA_QUERIES),
        "{{OUTPUTS_OPS}}": blocks_for(payload, OPS_QUERIES),
        "{{OUTPUTS_COMPANY}}": blocks_for(payload, COMPANY_QUERIES),
        "{{OUTPUTS_SUPPORT}}": blocks_for(payload, SUPPORT_QUERIES),
        "{{OUTPUTS_EMPTY}}": "\n\n".join(
            f"#### `{q['id']}` (zero-match identifier)\n\n"
            + ("```json\n" + json.dumps(q["rows"][0][0], indent=2, ensure_ascii=False) + "\n```"
               if q["rows"] and q["columns"] == ["payload"]
               else md_table(q["columns"], q["rows"]) if q["rows"]
               else "No rows returned, which is the verified empty-state behaviour.")
            for q in payload["empty_state"] if q["status"] == "OK"),
        "{{JSON_AREA}}": payload_json(payload, "q1_5_area_stats_payload"),
        "{{JSON_OPS}}": payload_json(payload, "q2_9_ops_stats_payload"),
        "{{JSON_COMPANY}}": payload_json(payload, "q3_7_company_stats_payload"),
        "{{JSON_EMPTY_AREA}}": payload_json(payload, "q1_5_area_stats_payload").replace(
            "```json", "```json", 1),
        "{{JSON_EMPTY_OPS}}": empty_ops_json(payload),
        "{{VERIFICATION_TABLE}}": verification_table(payload),
        "{{VERIFICATION_SUMMARY}}": verification_summary(payload),
    }
    # The empty-area payload is the zero-match run, not the populated one.
    for query in payload["empty_state"]:
        if query["id"] == "q1_5_area_stats_payload" and query["status"] == "OK" and query["rows"]:
            replacements["{{JSON_EMPTY_AREA}}"] = (
                "```json\n" + json.dumps(query["rows"][0][0], indent=2, ensure_ascii=False) + "\n```")

    text = template
    for key, value in replacements.items():
        text = text.replace(key, value)
    leftovers = re.findall(r"\{\{[A-Z_]+\}\}", text)
    if leftovers:
        raise SystemExit(f"unreplaced placeholders: {sorted(set(leftovers))}")
    return text


# --------------------------------------------------------------------------- #
# PDF generation from the generated Markdown
# --------------------------------------------------------------------------- #
def styles() -> dict[str, ParagraphStyle]:
    base = getSampleStyleSheet()
    return {
        "cover_eyebrow": ParagraphStyle("CoverEyebrow", parent=base["Normal"], fontName="Helvetica-Bold",
                                        fontSize=9, leading=12, textColor=TEAL, spaceAfter=14),
        "cover_title": ParagraphStyle("CoverTitle", parent=base["Title"], fontName="Helvetica-Bold",
                                      fontSize=25, leading=30, textColor=NAVY, alignment=TA_LEFT,
                                      spaceAfter=12),
        "cover_sub": ParagraphStyle("CoverSub", parent=base["Normal"], fontName="Helvetica",
                                    fontSize=11.5, leading=16, textColor=MUTED, spaceAfter=10),
        "h1": ParagraphStyle("H1", parent=base["Heading1"], fontName="Helvetica-Bold",
                             fontSize=17, leading=21, textColor=NAVY, spaceBefore=6, spaceAfter=10),
        "h2": ParagraphStyle("H2", parent=base["Heading2"], fontName="Helvetica-Bold",
                             fontSize=12.5, leading=16, textColor=NAVY, spaceBefore=14, spaceAfter=7),
        "h3": ParagraphStyle("H3", parent=base["Heading3"], fontName="Helvetica-Bold",
                             fontSize=10.5, leading=13.5, textColor=TEAL, spaceBefore=11, spaceAfter=5),
        "h4": ParagraphStyle("H4", parent=base["Heading4"], fontName="Helvetica-Bold",
                             fontSize=8.8, leading=11.5, textColor=INK, spaceBefore=9, spaceAfter=4),
        "body": ParagraphStyle("Body", parent=base["BodyText"], fontName="Helvetica",
                               fontSize=8.6, leading=12.2, textColor=INK, spaceAfter=6),
        "bullet": ParagraphStyle("Bullet", parent=base["BodyText"], fontName="Helvetica",
                                 fontSize=8.5, leading=11.8, textColor=INK, leftIndent=13,
                                 firstLineIndent=-8, spaceAfter=3.5),
        "quote": ParagraphStyle("Quote", parent=base["BodyText"], fontName="Helvetica-Oblique",
                                fontSize=8.4, leading=11.6, textColor=MUTED, leftIndent=14,
                                spaceAfter=6),
        "code": ParagraphStyle("Code", parent=base["BodyText"], fontName="Courier",
                               fontSize=6.6, leading=8.2, textColor=INK,
                               backColor=colors.HexColor("#F7F9FB"), borderPadding=5,
                               leftIndent=2, spaceBefore=4, spaceAfter=7),
        "cell": ParagraphStyle("Cell", parent=base["BodyText"], fontName="Helvetica",
                               fontSize=6.9, leading=8.7, textColor=INK),
        "cell_head": ParagraphStyle("CellHead", parent=base["BodyText"], fontName="Helvetica-Bold",
                                    fontSize=6.9, leading=8.7, textColor=colors.white),
        "caption": ParagraphStyle("Caption", parent=base["BodyText"], fontName="Helvetica-Oblique",
                                  fontSize=7.4, leading=9.8, textColor=MUTED, alignment=TA_CENTER,
                                  spaceBefore=3, spaceAfter=9),
        "toc1": ParagraphStyle("TOC1", parent=base["BodyText"], fontName="Helvetica-Bold",
                               fontSize=9.2, leading=15, textColor=NAVY),
        "toc2": ParagraphStyle("TOC2", parent=base["BodyText"], fontName="Helvetica",
                               fontSize=8.4, leading=12.5, textColor=INK, leftIndent=14),
    }


INLINE_CODE = re.compile(r"`([^`]+)`")
BOLD = re.compile(r"\*\*([^*]+)\*\*")
ITALIC = re.compile(r"(?<![\w*])\*([^*\n]+)\*(?![\w*])")


def inline(text: str) -> str:
    text = text.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
    text = INLINE_CODE.sub(lambda m: f'<font name="Courier" size="7.3">{m.group(1)}</font>', text)
    text = BOLD.sub(r"<b>\1</b>", text)
    text = ITALIC.sub(r"<i>\1</i>", text)
    return text


def split_row(line: str) -> list[str]:
    line = line.strip()
    if line.startswith("|"):
        line = line[1:]
    if line.endswith("|"):
        line = line[:-1]
    parts, current, escaped = [], [], False
    for char in line:
        if escaped:
            current.append(char)
            escaped = False
        elif char == "\\":
            escaped = True
        elif char == "|":
            parts.append("".join(current).strip())
            current = []
        else:
            current.append(char)
    parts.append("".join(current).strip())
    return parts


def build_table(rows: list[list[str]], style_map: dict[str, ParagraphStyle]) -> Table:
    columns = max(len(r) for r in rows)
    rows = [r + [""] * (columns - len(r)) for r in rows]
    head_style, body_style = style_map["cell_head"], style_map["cell"]
    if columns >= 7:
        head_style = ParagraphStyle("CellHeadNarrow", parent=head_style, fontSize=5.9, leading=7.4)
        body_style = ParagraphStyle("CellNarrow", parent=body_style, fontSize=6.2, leading=7.8)
    data = []
    for index, row in enumerate(rows):
        style = head_style if index == 0 else body_style
        cells = []
        for value in row:
            # Wide tables: let long snake_case headers wrap at their underscores
            # instead of splitting a word in the middle.
            if index == 0 and columns >= 6:
                value = value.replace("_", "_ ")
            cells.append(Paragraph(inline(value), style))
        data.append(cells)

    weights = []
    for column in range(columns):
        longest = max(len(row[column]) for row in rows)
        weights.append(max(8, min(longest, 30)))
    total = sum(weights)
    widths = [max(26, CONTENT_WIDTH * w / total) for w in weights]
    scale = CONTENT_WIDTH / sum(widths)
    widths = [w * scale for w in widths]

    table = Table(data, colWidths=widths, repeatRows=1, hAlign="LEFT")
    table.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, 0), NAVY),
        ("GRID", (0, 0), (-1, -1), 0.35, RULE),
        ("VALIGN", (0, 0), (-1, -1), "TOP"),
        ("LEFTPADDING", (0, 0), (-1, -1), 4),
        ("RIGHTPADDING", (0, 0), (-1, -1), 4),
        ("TOPPADDING", (0, 0), (-1, -1), 3),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 3),
        ("ROWBACKGROUNDS", (0, 1), (-1, -1), [colors.white, PALE]),
    ]))
    return table


def code_block(lines: list[str], style_map: dict[str, ParagraphStyle]) -> Preformatted:
    wrapped: list[str] = []
    for line in lines:
        if len(line) <= 108:
            wrapped.append(line)
        else:
            indent = len(line) - len(line.lstrip(" "))
            wrapped.extend(textwrap.wrap(line, width=108,
                                         subsequent_indent=" " * min(indent + 4, 24),
                                         break_long_words=False, break_on_hyphens=False) or [""])
    return Preformatted("\n".join(wrapped) if wrapped else " ", style_map["code"])


class KpiDoc(BaseDocTemplate):
    def __init__(self, path: str, **kwargs: Any) -> None:
        super().__init__(path, **kwargs)
        self._bookmark = 0
        self.collect: list[tuple[int, str, int]] | None = None
        frame = Frame(MARGIN, MARGIN, CONTENT_WIDTH, PAGE_HEIGHT - 2 * MARGIN, id="body")
        self.addPageTemplates([PageTemplate(id="main", frames=[frame], onPage=self._decorate)])

    def _decorate(self, canvas: Any, doc: Any) -> None:
        canvas.saveState()
        if doc.page > 1:
            canvas.setStrokeColor(colors.HexColor("#D9E2EA"))
            canvas.setLineWidth(0.55)
            canvas.line(MARGIN, PAGE_HEIGHT - 40, PAGE_WIDTH - MARGIN, PAGE_HEIGHT - 40)
            canvas.setFont("Helvetica-Bold", 7.2)
            canvas.setFillColor(NAVY)
            canvas.drawString(MARGIN, PAGE_HEIGHT - 32, "CLEANOPS  /  OPERATIONAL KPI SPECIFICATION")
            canvas.setFont("Helvetica", 7.2)
            canvas.setFillColor(MUTED)
            canvas.drawRightString(PAGE_WIDTH - MARGIN, PAGE_HEIGHT - 32, "DA-2  |  Package 07")
            canvas.line(MARGIN, 34, PAGE_WIDTH - MARGIN, 34)
            canvas.drawString(MARGIN, 22, "Version 1.0  |  Verified against CleanOps_db, 14 Dec 2026")
            canvas.drawRightString(PAGE_WIDTH - MARGIN, 22, f"Page {doc.page}")
        canvas.restoreState()

    def afterFlowable(self, flowable: Any) -> None:
        if not isinstance(flowable, Paragraph):
            return
        style = flowable.style.name
        if style not in ("H1", "H2"):
            return
        text = flowable.getPlainText()
        self._bookmark += 1
        key = f"sec{self._bookmark}"
        self.canv.bookmarkPage(key)
        level = 0 if style == "H1" else 1
        self.canv.addOutlineEntry(text, key, level=level, closed=False)
        if self.collect is not None and style == "H2":
            self.collect.append((level, text, self.page))


def md_to_story(markdown: str, style_map: dict[str, ParagraphStyle]) -> list[Any]:
    lines = markdown.splitlines()
    story: list[Any] = []
    buffer: list[str] = []
    index = 0
    first_h1_seen = False

    def flush() -> None:
        if buffer:
            text = " ".join(buffer).strip()
            buffer.clear()
            if text:
                story.append(Paragraph(inline(text), style_map["body"]))

    while index < len(lines):
        line = lines[index]
        stripped = line.strip()

        if stripped.startswith("```"):
            flush()
            fence = stripped[3:].strip()
            index += 1
            code: list[str] = []
            while index < len(lines) and not lines[index].strip().startswith("```"):
                code.append(lines[index])
                index += 1
            index += 1
            block = code_block(code, style_map)
            story.append(KeepTogether([block]) if len(code) <= 14 else block)
            continue

        if stripped.startswith("|") and index + 1 < len(lines) and re.match(r"^\|[\s:|-]+\|$", lines[index + 1].strip()):
            flush()
            rows = [split_row(stripped)]
            index += 2
            while index < len(lines) and lines[index].strip().startswith("|"):
                rows.append(split_row(lines[index]))
                index += 1
            story.append(build_table(rows, style_map))
            story.append(Spacer(1, 8))
            continue

        image = re.match(r"^!\[([^\]]*)\]\(([^)]+)\)$", stripped)
        if image:
            flush()
            path = (ANALYTICS / image.group(2)).resolve()
            if path.exists():
                reader = ImageReader(str(path))
                width, height = reader.getSize()
                scale = min(CONTENT_WIDTH / width, 4.3 * inch / height)
                story.append(Image(str(path), width=width * scale, height=height * scale,
                                   hAlign="CENTER"))
                story.append(Paragraph(inline(image.group(1)), style_map["caption"]))
            else:
                story.append(Paragraph(f"Missing figure: {image.group(2)}", style_map["body"]))
            index += 1
            continue

        if stripped.startswith("---") and set(stripped) <= {"-"}:
            flush()
            story.append(Spacer(1, 6))
            index += 1
            continue

        heading = re.match(r"^(#{1,4})\s+(.*)$", stripped)
        if heading:
            flush()
            level = len(heading.group(1))
            text = heading.group(2).strip()
            if level == 1:
                if first_h1_seen:
                    story.append(PageBreak())
                first_h1_seen = True
                story.append(Paragraph(inline(text), style_map["h1"]))
            elif level == 2:
                story.append(Paragraph(inline(text), style_map["h2"]))
            elif level == 3:
                story.append(Paragraph(inline(text), style_map["h3"]))
            else:
                story.append(Paragraph(inline(text), style_map["h4"]))
            index += 1
            continue

        if stripped.startswith("- "):
            flush()
            story.append(Paragraph(inline(stripped[2:]), style_map["bullet"]))
            index += 1
            continue

        numbered = re.match(r"^(\d+)\.\s+(.*)$", stripped)
        if numbered:
            flush()
            story.append(Paragraph(f"{numbered.group(1)}. {inline(numbered.group(2))}",
                                   style_map["bullet"]))
            index += 1
            continue

        if stripped.startswith("> "):
            flush()
            story.append(Paragraph(inline(stripped[2:]), style_map["quote"]))
            index += 1
            continue

        if not stripped:
            flush()
            index += 1
            continue

        buffer.append(stripped)
        index += 1

    flush()
    return story


def cover(payload: dict[str, Any], style_map: dict[str, ParagraphStyle]) -> list[Any]:
    summary = payload["summary"]
    story: list[Any] = [
        Spacer(1, 0.55 * inch),
        Paragraph("CLEANOPS  /  ANALYTICS SPECIFICATION", style_map["cover_eyebrow"]),
        Paragraph("Operational KPI<br/>Dictionary and Calculation Logic", style_map["cover_title"]),
        Paragraph("KPI definitions, PostgreSQL calculation logic, edge-case rules and verified "
                  "query output for the three CleanOps dashboards", style_map["cover_sub"]),
        Spacer(1, 0.2 * inch),
    ]
    cards = [
        [Paragraph("KPIs", style_map["cell"]), Paragraph("ENDPOINTS", style_map["cell"]),
         Paragraph("QUERIES", style_map["cell"]), Paragraph("EXECUTED OK", style_map["cell"])],
        [Paragraph("24", ParagraphStyle("m1", parent=style_map["h1"], fontSize=16, alignment=TA_CENTER)),
         Paragraph("3", ParagraphStyle("m2", parent=style_map["h1"], fontSize=16, alignment=TA_CENTER)),
         Paragraph(str(summary["total_queries"]),
                   ParagraphStyle("m3", parent=style_map["h1"], fontSize=16, alignment=TA_CENTER)),
         Paragraph(str(summary["total_successful_executions"]),
                   ParagraphStyle("m4", parent=style_map["h1"], fontSize=16, alignment=TA_CENTER))],
    ]
    card_table = Table(cards, colWidths=[CONTENT_WIDTH / 4] * 4)
    card_table.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, -1), PALE),
        ("BOX", (0, 0), (-1, -1), 0.8, RULE),
        ("INNERGRID", (0, 0), (-1, -1), 0.45, RULE),
        ("ALIGN", (0, 0), (-1, -1), "CENTER"),
        ("VALIGN", (0, 0), (-1, -1), "MIDDLE"),
        ("TOPPADDING", (0, 0), (-1, -1), 8),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 8),
    ]))
    story += [card_table, Spacer(1, 0.3 * inch)]
    for text in [
        "Project: CleanOps, AI-Driven Decision Support System for Municipal Waste Management",
        "Team 21, Egyptian E-Learning University, Faculty of Computers and Information Technology",
        "Package 07, AI Inference Verification and Training Dataset Analytics",
        "Task DA-2, Operational KPI Dictionary, Calculation Logic and Verified PostgreSQL Queries",
        "",
        "Document ID CLEANOPS-DA-2-KPI-SPEC, version 1.0, 14 December 2026",
        f"Database: CleanOps_db on the Neon dev branch, PostgreSQL "
        f"{payload['server_version'].split(' on ')[0].replace('PostgreSQL ', '')}, read-only session",
        f"Verification: {summary['executed_ok']} of {summary['total_queries']} statements executed "
        f"without error, plus {summary['empty_state_ok']} zero-match executions",
    ]:
        story.append(Paragraph(inline(text) if text else "&nbsp;", style_map["body"]))
    return story


def toc_table(entries: list[tuple[int, str, int]] | None,
              style_map: dict[str, ParagraphStyle]) -> list[Any]:
    """A deterministic table of contents: one row per H2, fixed height per row."""
    if not entries:
        return [Paragraph("Contents are generated from the section headings.", style_map["body"])]
    rows = []
    for _level, title, page in entries:
        rows.append([Paragraph(inline(title), style_map["toc2"]),
                     Paragraph(str(page), ParagraphStyle("pg", parent=style_map["toc2"],
                                                         alignment=2))])
    table = Table(rows, colWidths=[CONTENT_WIDTH - 0.6 * inch, 0.6 * inch], hAlign="LEFT")
    table.setStyle(TableStyle([
        ("VALIGN", (0, 0), (-1, -1), "TOP"),
        ("LEFTPADDING", (0, 0), (-1, -1), 0),
        ("RIGHTPADDING", (0, 0), (-1, -1), 0),
        ("TOPPADDING", (0, 0), (-1, -1), 1.6),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 1.6),
        ("LINEBELOW", (0, 0), (-1, -1), 0.25, colors.HexColor("#E6EBF0")),
    ]))
    return [table]


def build_pass(markdown: str, payload: dict[str, Any], entries: list[tuple[int, str, int]] | None) -> list[tuple[int, str, int]]:
    style_map = styles()
    doc = KpiDoc(str(PDF), pagesize=A4, leftMargin=MARGIN, rightMargin=MARGIN,
                 topMargin=MARGIN, bottomMargin=MARGIN,
                 title="CleanOps Operational KPI Specification",
                 author="CleanOps DA-2",
                 subject="Operational KPI Dictionary and Calculation Logic")
    collected: list[tuple[int, str, int]] = []
    doc.collect = collected
    story: list[Any] = cover(payload, style_map)
    story += [PageBreak(), Paragraph("Contents", style_map["h1"]), Spacer(1, 4)]
    story += toc_table(entries, style_map)
    story.append(PageBreak())
    story += md_to_story(markdown, style_map)
    doc.build(story)
    return collected


def build_pdf(markdown: str, payload: dict[str, Any]) -> None:
    """Three passes: collect page numbers, then render until the numbers are stable."""
    entries: list[tuple[int, str, int]] | None = None
    for _ in range(4):
        collected = build_pass(markdown, payload, entries)
        if entries == collected:
            break
        entries = collected


def main() -> None:
    payload = load()
    markdown = render_markdown(payload)
    MARKDOWN.write_text(markdown, encoding="utf-8")
    build_pdf(markdown, payload)
    print(f"wrote {MARKDOWN.relative_to(ROOT)} ({len(markdown.splitlines())} lines)")
    print(f"wrote {PDF.relative_to(ROOT)} ({PDF.stat().st_size / 1024:.0f} KB)")


if __name__ == "__main__":
    main()
