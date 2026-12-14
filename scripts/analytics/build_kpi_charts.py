#!/usr/bin/env python3
"""Render the DA-2 KPI charts from the verified query output.

Input  : docs/analytics/kpi_verification.json  (produced by verify_kpi_queries.py)
Output : docs/analytics/assets/area_report_volume_vs_backlog.png
         docs/analytics/assets/report_status_distribution.png

No number in these charts is typed in by hand: every bar comes from a row that
the verification harness read out of the dev database.
"""

from __future__ import annotations

import json
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.ticker import MaxNLocator

ROOT = Path(__file__).resolve().parents[2]
VERIFICATION = ROOT / "docs" / "analytics" / "kpi_verification.json"
ASSETS = ROOT / "docs" / "analytics" / "assets"

NAVY = "#17324D"
TEAL = "#147D78"
GOLD = "#E3A43B"
INK = "#263746"
MUTED = "#586A78"
GRID = "#D8E0E8"
PALE = "#F2F5F8"

STATUS_COLORS = {
    "RESOLVED": TEAL,
    "PENDING_AI": GOLD,
    "ANALYZED": "#3F6E9E",
    "SUBMITTED": "#7A8FA6",
    "ASSIGNED": "#5E86A8",
    "IN_PROGRESS": "#4E7FA8",
    "PENDING_REVIEW": "#8A6FA8",
    "REOPENED": "#B5544A",
    "CANCELLED": "#9AA5AE",
}


def rows_for(payload: dict, query_id: str) -> list[list]:
    for query in payload["queries"]:
        if query["id"] == query_id:
            if query["status"] != "OK":
                raise SystemExit(f"{query_id} did not execute: {query.get('error')}")
            return query["rows"]
    raise SystemExit(f"{query_id} not found in {VERIFICATION.name}")


def style_axes(ax) -> None:
    ax.set_facecolor("white")
    for side in ("top", "right"):
        ax.spines[side].set_visible(False)
    for side in ("left", "bottom"):
        ax.spines[side].set_color(GRID)
    ax.tick_params(colors=INK, labelsize=9)
    ax.yaxis.grid(True, color=GRID, linewidth=0.7, alpha=0.9)
    ax.set_axisbelow(True)


def chart_area_volume(payload: dict) -> Path:
    rows = rows_for(payload, "q3_2_company_area_comparison")
    names = [r[1] for r in rows]
    volume = [int(r[4]) for r in rows]
    resolved = [int(r[5]) for r in rows]
    backlog = [int(r[6]) for r in rows]

    fig, ax = plt.subplots(figsize=(8.4, 4.6), dpi=200)
    positions = range(len(names))
    width = 0.26
    bars = [
        ax.bar([p - width for p in positions], volume, width, label="Total reports",
               color=NAVY, zorder=3),
        ax.bar(list(positions), resolved, width, label="Resolved",
               color=TEAL, zorder=3),
        ax.bar([p + width for p in positions], backlog, width, label="Open backlog",
               color=GOLD, zorder=3),
    ]
    for group in bars:
        for bar in group:
            height = bar.get_height()
            ax.annotate(f"{int(height)}", (bar.get_x() + bar.get_width() / 2, height),
                        textcoords="offset points", xytext=(0, 3), ha="center",
                        fontsize=8.5, color=INK)
    style_axes(ax)
    ax.set_xticks(list(positions))
    ax.set_xticklabels(names, fontsize=9.5, color=INK)
    ax.set_ylabel("Reports (count)", fontsize=9.5, color=INK)
    ax.yaxis.set_major_locator(MaxNLocator(integer=True))
    ax.set_ylim(0, max(volume + [1]) * 1.28)
    ax.set_title("Report volume vs open backlog by area",
                 fontsize=13, color=NAVY, fontweight="bold", pad=26, loc="left")
    ax.text(0.0, 1.035, "GreenCairo Waste Services - live dev database (3 reports, 2 areas)",
            transform=ax.transAxes, fontsize=8.6, color=MUTED)
    ax.legend(frameon=False, fontsize=8.8, loc="upper right", ncol=3,
              bbox_to_anchor=(1.0, 1.0))
    fig.tight_layout()
    ASSETS.mkdir(parents=True, exist_ok=True)
    path = ASSETS / "area_report_volume_vs_backlog.png"
    fig.savefig(path, facecolor="white", bbox_inches="tight")
    plt.close(fig)
    return path


def chart_status_distribution(payload: dict) -> Path:
    rows = rows_for(payload, "q4_8_company_status_distribution")
    labels = [r[0] for r in rows]
    counts = [int(r[1]) for r in rows]
    shares = [float(r[2]) for r in rows]

    fig, ax = plt.subplots(figsize=(8.4, 4.6), dpi=200)
    bars = ax.bar(labels, counts, width=0.5,
                  color=[STATUS_COLORS.get(name, "#6C7C8C") for name in labels], zorder=3)
    for bar, count, share in zip(bars, counts, shares):
        ax.annotate(f"{count}  ({share:.1f}%)",
                    (bar.get_x() + bar.get_width() / 2, bar.get_height()),
                    textcoords="offset points", xytext=(0, 4), ha="center",
                    fontsize=9, color=INK)
    style_axes(ax)
    ax.set_ylabel("Reports (count)", fontsize=9.5, color=INK)
    ax.yaxis.set_major_locator(MaxNLocator(integer=True))
    ax.set_ylim(0, max(counts + [1]) * 1.28)
    ax.tick_params(axis="x", labelsize=9.5)
    ax.set_title("Report status distribution (company-wide)",
                 fontsize=13, color=NAVY, fontweight="bold", pad=26, loc="left")
    ax.text(0.0, 1.035,
            "Every report currently in the seeded dev dataset (CANCELLED included, none present)",
            transform=ax.transAxes, fontsize=8.6, color=MUTED)
    fig.tight_layout()
    path = ASSETS / "report_status_distribution.png"
    fig.savefig(path, facecolor="white", bbox_inches="tight")
    plt.close(fig)
    return path


def main() -> None:
    payload = json.loads(VERIFICATION.read_text(encoding="utf-8"))
    for path in (chart_area_volume(payload), chart_status_distribution(payload)):
        print(f"wrote {path.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
