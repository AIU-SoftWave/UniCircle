#!/usr/bin/env python3
"""Report and slide figures for the CSE363 M3 report (#65) and deck (#66).

Run from the repository root:

    python3 docs/assets/figures/make_figures.py

Every number is hard-coded from the M3 facts sheet, and each value carries the
record path it was read from. Nothing here talks to AWS or recomputes a metric.

Two variants per chart, both drawn at final size (never scaled):

* ``report-*.png``  full measure 110.7 mm = 4.358 in, smallest type 7 pt
* ``slide-*.png``   slide width 300.7 mm = 11.839 in, smallest type 18 pt

Colours are the M3 register: structure navy #1F3A5F, ink #16181D,
muted ink #5C6169, data grey #B9B4A9.
"""

from __future__ import annotations

from pathlib import Path

import matplotlib

matplotlib.use("Agg")

import matplotlib as mpl  # noqa: E402
import matplotlib.pyplot as plt  # noqa: E402
from matplotlib import font_manager  # noqa: E402

REPO_ROOT = Path(__file__).resolve().parents[3]  # docs/assets/figures -> repo root
FONT_DIR = REPO_ROOT / "docs" / "assets" / "fonts"
OUT_DIR = Path(__file__).resolve().parent

MM_PER_INCH = 25.4
REPORT_WIDTH_IN = 110.7 / MM_PER_INCH  # 4.358 in, the 8-column measure
SLIDE_WIDTH_IN = 300.7 / MM_PER_INCH  # 11.839 in, the 16:9 live width

NAVY = "#1F3A5F"  # structure
INK = "#16181D"
MUTED = "#5C6169"
DATA_GREY = "#B9B4A9"

# docs/06-operations/COST_ESTIMATE.md §6.2, column "Learner Lab session cost -
# scenario (a), 15 sessions total". Unit prices [source] S1-S7, amounts [estimated].
# Only the rows with non-zero cost. Total $5.3742 -> $5.37 (formula 13).
# Storage rows (EBS root + data + snapshot + S3) = $3.2022 vs EC2 compute
# $1.8720, so "storage, not compute" is true for this scenario.
COST_ROWS = [
    ("EBS gp3 root volumes", 1.9200),
    ("EC2 app host", 1.2480),
    ("EBS gp3 data volume", 1.2000),
    ("EC2 DB host", 0.6240),
    ("Public IPv4", 0.3000),
    ("S3 storage + requests", 0.0795),
    ("EBS snapshot (T5)", 0.0027),
]
COST_TOTAL = 5.3742  # COST_ESTIMATE.md §6.2, unrounded scenario (a) total

# Durations, all [measured]. The 1152 s fresh-clone redeploy
# (M3_FRESH_CLONE_REDEPLOY.md) is deliberately left out; it is stated in text.
DURATION_ROWS = [
    # docs/07-verification/M3_T3_PERSISTENCE.md: start 239 s + DNS 66 s, "total start = 319s"
    ("T3 · EC2 start + DNS sync", 319),
    # docs/07-verification/M3_T5_EBS_SNAPSHOT_RESTORE.md: create-snapshot + wait
    ("T5 · EBS snapshot", 65),
    # docs/07-verification/M3_T3_PERSISTENCE.md: container recreation, DB + app/proxy
    ("T3 · container recreation", 56),
    # docs/07-verification/M3_T3_PERSISTENCE.md: manage_instances.sh stop
    ("T3 · EC2 stop", 38),
    # docs/07-verification/M3_T8_FAILURE_RECOVERY.md: "Total Time to Recover = 29s",
    # measured from the injected fault (docker stop) to readiness 200
    ("T8 · fault to recovery", 29),
    # docs/07-verification/M3_T5_EBS_SNAPSHOT_RESTORE.md: detach + delete volume + snapshot
    ("T5 · cleanup", 13),
    # docs/07-verification/M3_T5_EBS_SNAPSHOT_RESTORE.md: create-volume + available
    ("T5 · restore volume", 4),
    # docs/07-verification/M3_T5_EBS_SNAPSHOT_RESTORE.md: read-only verify
    ("T5 · read-only verify", 4),
]

# Slides carry at most 6 lines (slides.md), so the slide variants are redrawn
# with the six largest rows; the dropped rows stay in the report variant and in
# the speaker notes. Cost: drops the $0.0027 T5 snapshot. Durations: drops the
# two 4 s T5 steps.
SLIDE_ROW_LIMIT = 6
NFR08_TARGET_S = 300  # M3_T8_FAILURE_RECOVERY.md, NFR-08 target < 5 min


def register_fonts() -> None:
    for ttf in [
        FONT_DIR / "archivo" / "Archivo-Regular.ttf",
        FONT_DIR / "archivo" / "Archivo-Medium.ttf",
        FONT_DIR / "archivo" / "Archivo-SemiBold.ttf",
        FONT_DIR / "ibm-plex-mono" / "IBMPlexMono-Regular.ttf",
        FONT_DIR / "ibm-plex-mono" / "IBMPlexMono-Medium.ttf",
    ]:
        font_manager.fontManager.addfont(str(ttf))


def apply_style(width_in: float, height_in: float, *, slide: bool) -> None:
    """figures.md rcParams block at the given final size."""
    base = 20 if slide else 7.5
    tick = 18 if slide else 7
    mpl.rcParams.update(
        {
            "figure.figsize": (width_in, height_in),
            "savefig.bbox": None,  # never "tight": it changes the final width
            "savefig.pad_inches": 0.02,
            "font.family": "Archivo",
            "font.size": base,
            "axes.titlesize": base,
            "axes.labelsize": base,
            "xtick.labelsize": tick,
            "ytick.labelsize": tick,
            "axes.spines.top": False,
            "axes.spines.right": False,
            "axes.spines.left": False,
            "axes.linewidth": 1.5 if slide else 0.75,
            "xtick.major.width": 1.5 if slide else 0.75,
            "ytick.major.width": 0,
            "xtick.major.size": 4 if slide else 2,
            "ytick.major.size": 0,
            "xtick.color": MUTED,
            "ytick.color": INK,
            "axes.edgecolor": MUTED,
            "axes.labelcolor": MUTED,
            "axes.grid": False,
            "axes.prop_cycle": mpl.cycler(color=[NAVY, DATA_GREY]),
            "pdf.fonttype": 42,
            "svg.fonttype": "none",
            "axes.unicode_minus": True,
            "text.color": INK,
        }
    )


def _bar_panel(
    rows: list[tuple[str, float]],
    *,
    width_in: float,
    height_in: float,
    slide: bool,
    xlabel: str,
    value_fmt,
    xmax: float,
    ticks: list[float],
    bottom: float = -0.55,
    highlight: str | None = None,
) -> plt.Figure:
    apply_style(width_in, height_in, slide=slide)
    if slide:
        rows = sorted(rows, key=lambda row: row[1], reverse=True)[:SLIDE_ROW_LIMIT]
    ordered = sorted(rows, key=lambda row: row[1])  # smallest at the bottom
    labels = [row[0] for row in ordered]
    values = [row[1] for row in ordered]

    fig, ax = plt.subplots(constrained_layout=True)
    y = range(len(ordered))
    # highlight: one navy bar (the one the text is about), the rest data grey
    colors = (
        [NAVY if label == highlight else DATA_GREY for label in labels]
        if highlight
        else NAVY
    )
    ax.barh(list(y), values, height=0.62, color=colors, zorder=2)

    ax.set_yticks(list(y))
    ax.set_yticklabels(labels, fontfamily="Archivo")
    ax.set_xlabel(xlabel, fontfamily="Archivo")
    ax.set_xlim(0, xmax)
    ax.set_xticks(ticks)
    ax.set_ylim(bottom, len(ordered) - 0.35)  # extra room only for the reference label
    for tick in ax.get_xticklabels():
        tick.set_fontfamily("IBM Plex Mono")

    mono = "IBM Plex Mono"
    value_size = 18 if slide else 7
    offset = xmax * 0.012
    for yi, value in zip(y, values):
        ax.text(
            value + offset,
            yi,
            value_fmt(value),
            va="center",
            ha="left",
            fontsize=value_size,
            fontfamily=mono,
            color=INK,
        )
    return fig


def cost_figure(*, slide: bool) -> plt.Figure:
    width = SLIDE_WIDTH_IN if slide else REPORT_WIDTH_IN
    # The slide variant is shorter and has no x-axis label, so the chart ends
    # above the deck's footer line: the slide subtitle states the scenario and
    # every bar is directly labelled; the axis wording is in the speaker notes.
    height = 3.5 if slide else 2.6
    fig = _bar_panel(
        COST_ROWS,
        width_in=width,
        height_in=height,
        slide=slide,
        xlabel="" if slide else "USD, 15 sessions + 1.5 months retention",
        value_fmt=lambda v: f"${v:,.4f}" if 0 < v < 0.01 else f"${v:,.2f}",
        xmax=2.25,
        ticks=[0.0, 0.5, 1.0, 1.5, 2.0],
    )
    if slide:
        # The direct value labels carry the numbers; the deck's bars need no axis ticks.
        fig.axes[0].set_xticks([])
    return fig


def duration_figure(*, slide: bool) -> plt.Figure:
    width = SLIDE_WIDTH_IN if slide else REPORT_WIDTH_IN
    height = 4.2 if slide else 2.9
    fig = _bar_panel(
        DURATION_ROWS,
        width_in=width,
        height_in=height,
        slide=slide,
        xlabel="Seconds",
        value_fmt=lambda v: f"{v:g} s",
        xmax=380,
        ticks=[0, 100, 200, 300],
        bottom=-1.15,
        # report only (review round 1, S2): T8 navy, the rest data grey;
        # the slide variant keeps its own colours (deck worker owns it)
        highlight=None if slide else "T8 · fault to recovery",
    )
    ax = fig.axes[0]
    ax.axvline(
        NFR08_TARGET_S,
        color=MUTED,
        linewidth=1.5 if slide else 0.75,
        linestyle=(0, (3, 2)),
        zorder=3,
    )
    ax.text(
        NFR08_TARGET_S - 4,
        -0.8,
        "NFR-08 recovery target, 5 min",
        ha="right",
        va="center",
        fontsize=18 if slide else 7,
        fontfamily="IBM Plex Mono",
        color=MUTED,
    )
    return fig


def check_figure(fig: plt.Figure, floor_pt: float) -> tuple[float, set[str]]:
    """Smallest text size and the font files matplotlib actually resolved."""
    fig.canvas.draw()
    sizes, files = [], set()
    for text in fig.findobj(mpl.text.Text):
        if not text.get_visible() or not text.get_text().strip():
            continue
        sizes.append(text.get_fontsize())
        files.add(Path(font_manager.findfont(text.get_fontproperties(),
                                             fallback_to_default=False)).name)
    smallest = min(sizes)
    if smallest < floor_pt:
        raise SystemExit(f"text at {smallest} pt is below the {floor_pt} pt floor")
    return smallest, files


def main() -> None:
    register_fonts()
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    for name, builder in [
        ("cost-breakdown", cost_figure),
        ("operational-durations", duration_figure),
    ]:
        for variant, slide in [("report", False), ("slide", True)]:
            fig = builder(slide=slide)
            smallest, files = check_figure(fig, 18 if slide else 7)
            out = OUT_DIR / f"{variant}-{name}.png"
            fig.savefig(out, dpi=300, bbox_inches=None)
            width_mm = fig.get_figwidth() * MM_PER_INCH
            plt.close(fig)
            print(f"wrote {out.relative_to(REPO_ROOT)}: {width_mm:.1f} mm wide, "
                  f"smallest text {smallest:g} pt, fonts {sorted(files)}")


if __name__ == "__main__":
    main()
