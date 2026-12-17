#!/usr/bin/env python3
"""Build a polished, 100% native-editable 16:9 AIU CSE363 PowerPoint (.pptx).

Accepts either:
  1. A Marp-style Markdown slide file (.md / .markdown)
     - Slides separated by '---'
     - YAML frontmatter supported (title, footer, etc.)
     - Headings (# / ##), nested bullets, Markdown tables, fenced code blocks,
       blockquotes, aspect-ratio-safe PNG images, and <!-- speaker notes -->
     - Recognizes <!-- _class: lead --> / <!-- _class: title --> and
       <!-- _class: section -->
  2. A structured JSON slide specification (.json)
     - Supports layouts: title, section, content, two_column, diagram, table, kpi

Zero browser dependency (requires only python-pptx and Pillow).
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
from pathlib import Path
from typing import Any

try:
    from PIL import Image
except ImportError:
    sys.stderr.write(
        "Error: Missing Python dependency 'Pillow'. Install with: pip install python-pptx Pillow\n"
    )
    sys.exit(1)

try:
    from pptx import Presentation
    from pptx.dml.color import RGBColor
    from pptx.enum.shapes import MSO_SHAPE
    from pptx.enum.text import MSO_ANCHOR, PP_ALIGN
    from pptx.oxml.ns import qn
    from pptx.oxml.xmlchemy import OxmlElement
    from pptx.util import Inches, Pt
except ImportError:
    sys.stderr.write(
        "Error: Missing Python dependency 'python-pptx'. Install with: pip install python-pptx Pillow\n"
    )
    sys.exit(1)


# ---------------------------------------------------------------------------
# AIU · CSE363 Design Tokens (16:9 Widescreen)
# ---------------------------------------------------------------------------
SLIDE_W = Inches(13.333)
SLIDE_H = Inches(7.5)

COLOR_NAVY = RGBColor(0x1E, 0x3A, 0x8A)
COLOR_NAVY_DARK = RGBColor(0x17, 0x25, 0x54)
COLOR_CRIMSON = RGBColor(0xB9, 0x1C, 0x1C)
COLOR_INK = RGBColor(0x1E, 0x29, 0x3B)
COLOR_SLATE = RGBColor(0x47, 0x55, 0x69)
COLOR_MUTED = RGBColor(0x64, 0x74, 0x8B)
COLOR_SUBTLE_BG = RGBColor(0xF8, 0xFA, 0xFC)
COLOR_CODE_BG = RGBColor(0xF1, 0xF5, 0xF9)
COLOR_BORDER = RGBColor(0xCB, 0xD5, 0xE1)
COLOR_LIGHT_BLUE = RGBColor(0xDB, 0xEA, 0xFE)
COLOR_WHITE = RGBColor(0xFF, 0xFF, 0xFF)

FONT_SANS = "Calibri"
FONT_MONO = "Consolas"
DEFAULT_FOOTER = "AIU · CSE363 Cloud Computing"
DEFAULT_COURSE = "Alamein International University · CSE363 Cloud Computing"


# ---------------------------------------------------------------------------
# XML / Styling Helpers
# ---------------------------------------------------------------------------
def set_slide_bg(slide: Any, color: RGBColor) -> None:
    bg = slide.background
    fill = bg.fill
    fill.solid()
    fill.fore_color.rgb = color


def set_cell_border(cell: Any, border_hex: str = "CBD5E1", width_emu: str = "6350") -> None:
    tc_pr = cell._tc.get_or_add_tcPr()
    for edge in ("lnL", "lnR", "lnT", "lnB"):
        existing = tc_pr.find(qn(f"a:{edge}"))
        if existing is not None:
            tc_pr.remove(existing)
        ln = OxmlElement(f"a:{edge}")
        ln.set("w", width_emu)
        ln.set("cap", "flat")
        ln.set("cmpd", "sng")
        ln.set("algn", "ctr")
        solid_fill = OxmlElement("a:solidFill")
        srgb = OxmlElement("a:srgbClr")
        srgb.set("val", border_hex)
        solid_fill.append(srgb)
        ln.append(solid_fill)
        tc_pr.append(ln)


def set_cell_margins(
    cell: Any,
    left: float = 0.08,
    right: float = 0.08,
    top: float = 0.05,
    bottom: float = 0.05,
) -> None:
    cell.margin_left = Inches(left)
    cell.margin_right = Inches(right)
    cell.margin_top = Inches(top)
    cell.margin_bottom = Inches(bottom)


INLINE_TOKEN_RE = re.compile(r"(\*\*[^*]+\*\*|`[^`]+`|\*[^*]+\*)")


def add_formatted_runs(
    paragraph: Any,
    text: str,
    font_size: int = 16,
    base_color: RGBColor = COLOR_INK,
    bold_color: RGBColor | None = None,
) -> None:
    """Render simple inline Markdown (**bold**, `code`, *italic*) into runs."""
    parts = INLINE_TOKEN_RE.split(text)
    for part in parts:
        if not part:
            continue
        run = paragraph.add_run()
        if part.startswith("**") and part.endswith("**") and len(part) > 4:
            run.text = part[2:-2]
            run.font.name = FONT_SANS
            run.font.size = Pt(font_size)
            run.font.bold = True
            run.font.color.rgb = bold_color or base_color
        elif part.startswith("`") and part.endswith("`") and len(part) > 2:
            run.text = part[1:-1]
            run.font.name = FONT_MONO
            run.font.size = Pt(max(font_size - 1, 10))
            run.font.color.rgb = COLOR_NAVY_DARK
        elif part.startswith("*") and part.endswith("*") and len(part) > 2:
            run.text = part[1:-1]
            run.font.name = FONT_SANS
            run.font.size = Pt(font_size)
            run.font.italic = True
            run.font.color.rgb = base_color
        else:
            run.text = part
            run.font.name = FONT_SANS
            run.font.size = Pt(font_size)
            run.font.color.rgb = base_color


def set_speaker_notes(slide: Any, notes: str) -> None:
    cleaned = notes.strip()
    if not cleaned:
        return
    notes_slide = slide.notes_slide
    tf = notes_slide.notes_text_frame
    tf.text = cleaned


def resolve_image_path(raw_path: str, search_dirs: list[Path]) -> Path | None:
    candidate = Path(raw_path)
    if candidate.is_absolute() and candidate.is_file():
        return candidate
    for base in search_dirs:
        joined = (base / raw_path).resolve()
        if joined.is_file():
            return joined
    # Fallback by basename inside search_dirs
    name = Path(raw_path).name
    for base in search_dirs:
        joined = (base / name).resolve()
        if joined.is_file():
            return joined
    return None


def add_aspect_safe_image(
    slide: Any,
    image_path: Path | None,
    raw_label: str,
    left: float,
    top: float,
    max_w: float,
    max_h: float,
    caption: str = "",
) -> None:
    """Embed a PNG/image preserving exact aspect ratio inside (left, top, max_w, max_h)."""
    caption_h = 0.32 if caption else 0.0
    avail_h = max(0.5, max_h - caption_h)

    if image_path is None or not image_path.is_file():
        sys.stderr.write(f"Warning: Diagram image not found: {raw_label}\n")
        box = slide.shapes.add_shape(
            MSO_SHAPE.ROUNDED_RECTANGLE,
            Inches(left),
            Inches(top),
            Inches(max_w),
            Inches(avail_h),
        )
        box.fill.solid()
        box.fill.fore_color.rgb = COLOR_SUBTLE_BG
        box.line.color.rgb = COLOR_BORDER
        box.line.width = Pt(1.25)
        tf = box.text_frame
        tf.word_wrap = True
        tf.vertical_anchor = MSO_ANCHOR.MIDDLE
        p = tf.paragraphs[0]
        p.alignment = PP_ALIGN.CENTER
        run = p.add_run()
        run.text = f"[Diagram placeholder — file not found]\n{raw_label}"
        run.font.name = FONT_SANS
        run.font.size = Pt(14)
        run.font.color.rgb = COLOR_MUTED
        return

    with Image.open(image_path) as img:
        img_w, img_h = img.size

    if img_w <= 0 or img_h <= 0:
        return

    scale = min(max_w / float(img_w), avail_h / float(img_h))
    draw_w = img_w * scale
    draw_h = img_h * scale
    draw_left = left + (max_w - draw_w) / 2.0
    draw_top = top + (avail_h - draw_h) / 2.0

    slide.shapes.add_picture(
        str(image_path),
        Inches(draw_left),
        Inches(draw_top),
        width=Inches(draw_w),
        height=Inches(draw_h),
    )

    if caption:
        cap_box = slide.shapes.add_textbox(
            Inches(left),
            Inches(draw_top + draw_h + 0.06),
            Inches(max_w),
            Inches(0.28),
        )
        tf = cap_box.text_frame
        tf.word_wrap = True
        p = tf.paragraphs[0]
        p.alignment = PP_ALIGN.CENTER
        run = p.add_run()
        run.text = caption
        run.font.name = FONT_SANS
        run.font.size = Pt(11)
        run.font.italic = True
        run.font.color.rgb = COLOR_SLATE


def add_owner_badge(
    slide: Any,
    badge_text: str,
    top: float = 0.22,
    height: float = 0.62,
    width: float = 3.75,
) -> None:
    """Render a crisp top-right Section / Speaker badge pill."""
    left = 13.333 - 0.55 - width
    pill = slide.shapes.add_shape(
        MSO_SHAPE.ROUNDED_RECTANGLE, Inches(left), Inches(top), Inches(width), Inches(height)
    )
    pill.fill.solid()
    pill.fill.fore_color.rgb = RGBColor(0x21, 0x3D, 0x69)
    pill.line.color.rgb = COLOR_LIGHT_BLUE
    pill.line.width = Pt(1.0)

    tf = pill.text_frame
    tf.word_wrap = True
    tf.vertical_anchor = MSO_ANCHOR.MIDDLE
    tf.margin_left = Inches(0.12)
    tf.margin_right = Inches(0.12)
    tf.margin_top = Inches(0.04)
    tf.margin_bottom = Inches(0.04)

    lines = [part.strip() for part in badge_text.split("|") if part.strip()]
    if len(lines) >= 2:
        p1 = tf.paragraphs[0]
        p1.alignment = PP_ALIGN.RIGHT
        r1 = p1.add_run()
        r1.text = lines[0].upper()
        r1.font.name = FONT_SANS
        r1.font.size = Pt(9.5)
        r1.font.bold = True
        r1.font.color.rgb = COLOR_LIGHT_BLUE

        p2 = tf.add_paragraph()
        p2.alignment = PP_ALIGN.RIGHT
        p2.space_before = Pt(1)
        r2 = p2.add_run()
        r2.text = lines[1]
        r2.font.name = FONT_SANS
        r2.font.size = Pt(12)
        r2.font.bold = True
        r2.font.color.rgb = COLOR_WHITE
    else:
        p1 = tf.paragraphs[0]
        p1.alignment = PP_ALIGN.RIGHT
        r1 = p1.add_run()
        r1.text = badge_text.strip()
        r1.font.name = FONT_SANS
        r1.font.size = Pt(11.5)
        r1.font.bold = True
        r1.font.color.rgb = COLOR_WHITE


def add_chrome(
    slide: Any,
    title: str,
    footer_text: str,
    slide_idx: int,
    total_slides: int,
    subtitle: str = "",
    badge: str = "",
) -> float:
    """Draw the AIU Navy top banner, Crimson accent line, and footer with slide number.

    Returns the Y offset (in inches) where slide body content should start.
    """
    set_slide_bg(slide, COLOR_WHITE)

    banner_h = 0.95 if not subtitle else 1.15
    banner = slide.shapes.add_shape(
        MSO_SHAPE.RECTANGLE, Inches(0), Inches(0), SLIDE_W, Inches(banner_h)
    )
    banner.fill.solid()
    banner.fill.fore_color.rgb = COLOR_NAVY
    banner.line.fill.background()

    accent = slide.shapes.add_shape(
        MSO_SHAPE.RECTANGLE, Inches(0), Inches(banner_h), SLIDE_W, Inches(0.06)
    )
    accent.fill.solid()
    accent.fill.fore_color.rgb = COLOR_CRIMSON
    accent.line.fill.background()

    title_w = 8.15 if badge else 12.1
    title_box = slide.shapes.add_textbox(
        Inches(0.6), Inches(0.14), Inches(title_w), Inches(banner_h - 0.18)
    )
    tf = title_box.text_frame
    tf.word_wrap = True
    tf.vertical_anchor = MSO_ANCHOR.MIDDLE
    p = tf.paragraphs[0]
    run = p.add_run()
    run.text = title
    run.font.name = FONT_SANS
    run.font.size = Pt(22.5 if badge else 26)
    run.font.bold = True
    run.font.color.rgb = COLOR_WHITE

    if subtitle:
        p2 = tf.add_paragraph()
        p2.space_before = Pt(2)
        run2 = p2.add_run()
        run2.text = subtitle
        run2.font.name = FONT_SANS
        run2.font.size = Pt(12.5 if badge else 14)
        run2.font.color.rgb = COLOR_LIGHT_BLUE

    if badge:
        badge_h = 0.64 if subtitle else 0.58
        badge_top = (banner_h - badge_h) / 2.0
        add_owner_badge(slide, badge, top=badge_top, height=badge_h, width=3.85)

    # Footer separator line
    footer_line = slide.shapes.add_shape(
        MSO_SHAPE.RECTANGLE, Inches(0.6), Inches(7.03), Inches(12.13), Inches(0.015)
    )
    footer_line.fill.solid()
    footer_line.fill.fore_color.rgb = COLOR_BORDER
    footer_line.line.fill.background()

    # Footer text
    footer_box = slide.shapes.add_textbox(Inches(0.6), Inches(7.08), Inches(9.5), Inches(0.32))
    ftf = footer_box.text_frame
    fp = ftf.paragraphs[0]
    frun = fp.add_run()
    frun.text = footer_text
    frun.font.name = FONT_SANS
    frun.font.size = Pt(11)
    frun.font.color.rgb = COLOR_MUTED

    # Slide number
    num_box = slide.shapes.add_textbox(Inches(10.8), Inches(7.08), Inches(1.93), Inches(0.32))
    ntf = num_box.text_frame
    np_ = ntf.paragraphs[0]
    np_.alignment = PP_ALIGN.RIGHT
    nrun = np_.add_run()
    nrun.text = f"{slide_idx} / {total_slides}"
    nrun.font.name = FONT_SANS
    nrun.font.size = Pt(11)
    nrun.font.bold = True
    nrun.font.color.rgb = COLOR_NAVY

    return banner_h + 0.25


def add_bullets_box(
    slide: Any,
    bullets: list[tuple[int, str]],
    left: float,
    top: float,
    width: float,
    height: float,
    font_size: int = 16,
) -> None:
    if not bullets:
        return
    box = slide.shapes.add_textbox(Inches(left), Inches(top), Inches(width), Inches(height))
    tf = box.text_frame
    tf.word_wrap = True
    tf.margin_left = Inches(0.05)
    tf.margin_right = Inches(0.05)
    tf.margin_top = Inches(0.04)
    tf.margin_bottom = Inches(0.04)

    for idx, (level, text) in enumerate(bullets):
        p = tf.paragraphs[0] if idx == 0 else tf.add_paragraph()
        lvl = max(0, min(level, 2))
        p.level = lvl
        p.space_after = Pt(6 if lvl == 0 else 4)
        p.space_before = Pt(2 if lvl == 0 else 0)
        prefix = "▸ " if lvl == 0 else ("• " if lvl == 1 else "– ")
        indent_spaces = "    " * lvl
        size = font_size if lvl == 0 else max(font_size - 2, 12)
        color = COLOR_INK if lvl == 0 else COLOR_SLATE

        bullet_run = p.add_run()
        bullet_run.text = f"{indent_spaces}{prefix}"
        bullet_run.font.name = FONT_SANS
        bullet_run.font.size = Pt(size)
        bullet_run.font.bold = True
        bullet_run.font.color.rgb = COLOR_CRIMSON if lvl == 0 else COLOR_NAVY

        add_formatted_runs(p, text, font_size=size, base_color=color, bold_color=COLOR_NAVY_DARK)


def add_styled_table(
    slide: Any,
    headers: list[str],
    rows: list[list[str]],
    left: float,
    top: float,
    width: float,
    max_height: float,
) -> float:
    """Add a styled AIU-themed native PowerPoint table and return its height in inches."""
    if not headers and not rows:
        return 0.0
    col_count = max(len(headers), max((len(r) for r in rows), default=0))
    if col_count == 0:
        return 0.0

    total_rows = (1 if headers else 0) + len(rows)
    row_h = min(0.46, max(0.32, max_height / max(total_rows, 1)))
    table_h = min(max_height, row_h * total_rows)

    shape = slide.shapes.add_table(
        total_rows, col_count, Inches(left), Inches(top), Inches(width), Inches(table_h)
    )
    table = shape.table
    table.first_row = bool(headers)

    col_w = width / col_count
    for c in range(col_count):
        table.columns[c].width = Inches(col_w)

    font_size = 11 if (col_count > 4 or len(rows) >= 7) else 13
    row_offset = 0

    if headers:
        for c in range(col_count):
            cell = table.cell(0, c)
            cell.fill.solid()
            cell.fill.fore_color.rgb = COLOR_NAVY
            cell.vertical_anchor = MSO_ANCHOR.MIDDLE
            set_cell_margins(cell)
            set_cell_border(cell, "1E3A8A")
            p = cell.text_frame.paragraphs[0]
            text = headers[c] if c < len(headers) else ""
            run = p.add_run()
            run.text = text.replace("**", "")
            run.font.name = FONT_SANS
            run.font.size = Pt(font_size)
            run.font.bold = True
            run.font.color.rgb = COLOR_WHITE
        row_offset = 1

    for r_idx, row in enumerate(rows):
        bg = COLOR_SUBTLE_BG if r_idx % 2 == 1 else COLOR_WHITE
        for c in range(col_count):
            cell = table.cell(r_idx + row_offset, c)
            cell.fill.solid()
            cell.fill.fore_color.rgb = bg
            cell.vertical_anchor = MSO_ANCHOR.MIDDLE
            set_cell_margins(cell)
            set_cell_border(cell, "CBD5E1")
            p = cell.text_frame.paragraphs[0]
            text = row[c] if c < len(row) else ""
            add_formatted_runs(p, text, font_size=font_size, base_color=COLOR_INK)

    return table_h


def add_callout_box(
    slide: Any, text: str, left: float, top: float, width: float, height: float = 0.72
) -> None:
    bg = slide.shapes.add_shape(
        MSO_SHAPE.RECTANGLE, Inches(left), Inches(top), Inches(width), Inches(height)
    )
    bg.fill.solid()
    bg.fill.fore_color.rgb = COLOR_SUBTLE_BG
    bg.line.color.rgb = COLOR_BORDER
    bg.line.width = Pt(0.75)

    bar = slide.shapes.add_shape(
        MSO_SHAPE.RECTANGLE, Inches(left), Inches(top), Inches(0.08), Inches(height)
    )
    bar.fill.solid()
    bar.fill.fore_color.rgb = COLOR_CRIMSON
    bar.line.fill.background()

    tb = slide.shapes.add_textbox(
        Inches(left + 0.18), Inches(top + 0.06), Inches(width - 0.26), Inches(height - 0.12)
    )
    tf = tb.text_frame
    tf.word_wrap = True
    tf.vertical_anchor = MSO_ANCHOR.MIDDLE
    p = tf.paragraphs[0]
    add_formatted_runs(p, text, font_size=14, base_color=COLOR_INK, bold_color=COLOR_CRIMSON)


def add_code_box(
    slide: Any, code: str, left: float, top: float, width: float, height: float
) -> None:
    box = slide.shapes.add_shape(
        MSO_SHAPE.RECTANGLE, Inches(left), Inches(top), Inches(width), Inches(height)
    )
    box.fill.solid()
    box.fill.fore_color.rgb = COLOR_CODE_BG
    box.line.color.rgb = COLOR_BORDER
    box.line.width = Pt(0.75)

    bar = slide.shapes.add_shape(
        MSO_SHAPE.RECTANGLE, Inches(left), Inches(top), Inches(0.07), Inches(height)
    )
    bar.fill.solid()
    bar.fill.fore_color.rgb = COLOR_NAVY
    bar.line.fill.background()

    tb = slide.shapes.add_textbox(
        Inches(left + 0.16), Inches(top + 0.08), Inches(width - 0.24), Inches(height - 0.16)
    )
    tf = tb.text_frame
    tf.word_wrap = True
    lines = code.splitlines()
    for idx, line in enumerate(lines):
        p = tf.paragraphs[0] if idx == 0 else tf.add_paragraph()
        run = p.add_run()
        run.text = line
        run.font.name = FONT_MONO
        run.font.size = Pt(11 if len(lines) <= 12 else 10)
        run.font.color.rgb = COLOR_INK


def add_kpi_cards(
    slide: Any, kpis: list[dict[str, Any]], left: float, top: float, width: float, height: float
) -> None:
    if not kpis:
        return
    n = len(kpis)
    gap = 0.25
    card_w = (width - gap * (n - 1)) / n

    for idx, kpi in enumerate(kpis):
        x = left + idx * (card_w + gap)
        card = slide.shapes.add_shape(
            MSO_SHAPE.ROUNDED_RECTANGLE, Inches(x), Inches(top), Inches(card_w), Inches(height)
        )
        card.fill.solid()
        card.fill.fore_color.rgb = COLOR_SUBTLE_BG
        card.line.color.rgb = COLOR_BORDER
        card.line.width = Pt(1.0)

        top_bar = slide.shapes.add_shape(
            MSO_SHAPE.RECTANGLE, Inches(x), Inches(top), Inches(card_w), Inches(0.08)
        )
        top_bar.fill.solid()
        top_bar.fill.fore_color.rgb = COLOR_NAVY if idx % 2 == 0 else COLOR_CRIMSON
        top_bar.line.fill.background()

        tb = slide.shapes.add_textbox(
            Inches(x + 0.16), Inches(top + 0.18), Inches(card_w - 0.32), Inches(height - 0.28)
        )
        tf = tb.text_frame
        tf.word_wrap = True

        p_lbl = tf.paragraphs[0]
        r_lbl = p_lbl.add_run()
        r_lbl.text = str(kpi.get("label", "")).upper()
        r_lbl.font.name = FONT_SANS
        r_lbl.font.size = Pt(12)
        r_lbl.font.bold = True
        r_lbl.font.color.rgb = COLOR_MUTED

        p_val = tf.add_paragraph()
        p_val.space_before = Pt(10)
        r_val = p_val.add_run()
        r_val.text = str(kpi.get("value", ""))
        r_val.font.name = FONT_SANS
        r_val.font.size = Pt(34)
        r_val.font.bold = True
        r_val.font.color.rgb = COLOR_NAVY

        detail = str(kpi.get("detail", "")).strip()
        if detail:
            p_det = tf.add_paragraph()
            p_det.space_before = Pt(8)
            r_det = p_det.add_run()
            r_det.text = detail
            r_det.font.name = FONT_SANS
            r_det.font.size = Pt(13)
            r_det.font.color.rgb = COLOR_SLATE


# ---------------------------------------------------------------------------
# Slide Renderers
# ---------------------------------------------------------------------------
def render_title_slide(slide: Any, spec: dict[str, Any], default_course: str) -> None:
    set_slide_bg(slide, COLOR_NAVY_DARK)

    # Diagonal / geometric right panel accent
    panel = slide.shapes.add_shape(
        MSO_SHAPE.RECTANGLE, Inches(0), Inches(0), SLIDE_W, Inches(7.32)
    )
    panel.fill.solid()
    panel.fill.fore_color.rgb = COLOR_NAVY
    panel.line.fill.background()

    # Bottom crimson stripe
    stripe = slide.shapes.add_shape(
        MSO_SHAPE.RECTANGLE, Inches(0), Inches(7.32), SLIDE_W, Inches(0.18)
    )
    stripe.fill.solid()
    stripe.fill.fore_color.rgb = COLOR_CRIMSON
    stripe.line.fill.background()

    # Course eyebrow label
    course_text = str(spec.get("course") or default_course)
    badge = str(spec.get("badge") or "").strip()
    eyebrow = slide.shapes.add_textbox(
        Inches(0.9), Inches(1.05), Inches(7.8 if badge else 11.5), Inches(0.45)
    )
    etf = eyebrow.text_frame
    ep = etf.paragraphs[0]
    erun = ep.add_run()
    erun.text = course_text.upper()
    erun.font.name = FONT_SANS
    erun.font.size = Pt(14)
    erun.font.bold = True
    erun.font.color.rgb = COLOR_LIGHT_BLUE

    if badge:
        add_owner_badge(slide, badge, top=0.88, height=0.68, width=3.95)

    # Title
    title_box = slide.shapes.add_textbox(Inches(0.9), Inches(1.7), Inches(11.5), Inches(1.8))
    ttf = title_box.text_frame
    ttf.word_wrap = True
    tp = ttf.paragraphs[0]
    trun = tp.add_run()
    trun.text = str(spec.get("title") or "CSE363 Cloud Computing Presentation")
    trun.font.name = FONT_SANS
    trun.font.size = Pt(42)
    trun.font.bold = True
    trun.font.color.rgb = COLOR_WHITE

    # Crimson rule
    rule = slide.shapes.add_shape(
        MSO_SHAPE.RECTANGLE, Inches(0.9), Inches(3.55), Inches(3.2), Inches(0.08)
    )
    rule.fill.solid()
    rule.fill.fore_color.rgb = COLOR_CRIMSON
    rule.line.fill.background()

    # Subtitle & metadata lines
    meta_lines: list[str] = []
    if spec.get("subtitle"):
        meta_lines.append(str(spec["subtitle"]))
    for line in spec.get("meta_lines", []):
        meta_lines.append(str(line))
    for _, b in spec.get("bullets", []):
        meta_lines.append(str(b))

    if meta_lines:
        mbox = slide.shapes.add_textbox(Inches(0.9), Inches(3.9), Inches(11.5), Inches(2.8))
        mtf = mbox.text_frame
        mtf.word_wrap = True
        for idx, line in enumerate(meta_lines):
            mp = mtf.paragraphs[0] if idx == 0 else mtf.add_paragraph()
            mp.space_after = Pt(8)
            size = 22 if idx == 0 else 16
            color = COLOR_LIGHT_BLUE if idx == 0 else COLOR_WHITE
            add_formatted_runs(mp, line, font_size=size, base_color=color, bold_color=COLOR_WHITE)

    set_speaker_notes(slide, str(spec.get("notes", "")))


def render_section_slide(
    slide: Any, spec: dict[str, Any], footer_text: str, slide_idx: int, total_slides: int
) -> None:
    set_slide_bg(slide, COLOR_SUBTLE_BG)

    left_bar = slide.shapes.add_shape(
        MSO_SHAPE.RECTANGLE, Inches(0), Inches(0), Inches(0.42), SLIDE_H
    )
    left_bar.fill.solid()
    left_bar.fill.fore_color.rgb = COLOR_NAVY
    left_bar.line.fill.background()

    tbox = slide.shapes.add_textbox(Inches(1.1), Inches(2.3), Inches(11.2), Inches(1.5))
    ttf = tbox.text_frame
    ttf.word_wrap = True
    tp = ttf.paragraphs[0]
    trun = tp.add_run()
    trun.text = str(spec.get("title", "Section"))
    trun.font.name = FONT_SANS
    trun.font.size = Pt(40)
    trun.font.bold = True
    trun.font.color.rgb = COLOR_NAVY

    rule = slide.shapes.add_shape(
        MSO_SHAPE.RECTANGLE, Inches(1.1), Inches(3.85), Inches(2.8), Inches(0.08)
    )
    rule.fill.solid()
    rule.fill.fore_color.rgb = COLOR_CRIMSON
    rule.line.fill.background()

    subtitle = str(spec.get("subtitle", ""))
    if subtitle:
        sbox = slide.shapes.add_textbox(Inches(1.1), Inches(4.15), Inches(10.8), Inches(1.2))
        stf = sbox.text_frame
        stf.word_wrap = True
        sp = stf.paragraphs[0]
        srun = sp.add_run()
        srun.text = subtitle
        srun.font.name = FONT_SANS
        srun.font.size = Pt(20)
        srun.font.color.rgb = COLOR_SLATE

    # Footer
    fbox = slide.shapes.add_textbox(Inches(1.1), Inches(7.05), Inches(9.0), Inches(0.32))
    fp = fbox.text_frame.paragraphs[0]
    fr = fp.add_run()
    fr.text = footer_text
    fr.font.name = FONT_SANS
    fr.font.size = Pt(11)
    fr.font.color.rgb = COLOR_MUTED

    nbox = slide.shapes.add_textbox(Inches(10.8), Inches(7.05), Inches(1.93), Inches(0.32))
    np_ = nbox.text_frame.paragraphs[0]
    np_.alignment = PP_ALIGN.RIGHT
    nr = np_.add_run()
    nr.text = f"{slide_idx} / {total_slides}"
    nr.font.name = FONT_SANS
    nr.font.size = Pt(11)
    nr.font.bold = True
    nr.font.color.rgb = COLOR_NAVY

    set_speaker_notes(slide, str(spec.get("notes", "")))


def render_content_slide(
    slide: Any,
    spec: dict[str, Any],
    footer_text: str,
    slide_idx: int,
    total_slides: int,
    search_dirs: list[Path],
) -> None:
    title = str(spec.get("title") or f"Slide {slide_idx}")
    subtitle = str(spec.get("subtitle") or "")
    badge = str(spec.get("badge") or "").strip()
    y = add_chrome(
        slide, title, footer_text, slide_idx, total_slides, subtitle=subtitle, badge=badge
    )

    layout = str(spec.get("layout", "content")).lower()
    bullets: list[tuple[int, str]] = spec.get("bullets", [])
    left_bullets: list[tuple[int, str]] = spec.get("left_bullets", [])
    right_bullets: list[tuple[int, str]] = spec.get("right_bullets", [])
    table_data: dict[str, Any] | None = spec.get("table")
    image_data: dict[str, str] | None = spec.get("image")
    callout: str = str(spec.get("callout") or "").strip()
    code: str = str(spec.get("code") or "").strip()
    kpis: list[dict[str, Any]] = spec.get("kpis", [])

    body_left = 0.6
    body_w = 12.13
    bottom_limit = 6.9
    callout_h = 0.72 if callout else 0.0
    content_bottom = bottom_limit - (callout_h + 0.14 if callout else 0.0)
    avail_h = max(1.0, content_bottom - y)

    if layout == "kpi" and kpis:
        kpi_h = min(2.45, avail_h * 0.55)
        add_kpi_cards(slide, kpis, body_left, y, body_w, kpi_h)
        y_after = y + kpi_h + 0.22
        rem_h = max(0.8, content_bottom - y_after)
        if table_data:
            add_styled_table(
                slide,
                table_data.get("headers", []),
                table_data.get("rows", []),
                body_left,
                y_after,
                body_w,
                rem_h,
            )
        elif bullets:
            add_bullets_box(slide, bullets, body_left, y_after, body_w, rem_h, font_size=15)
    elif layout == "two_column" and (left_bullets or right_bullets):
        col_gap = 0.4
        col_w = (body_w - col_gap) / 2.0
        add_bullets_box(slide, left_bullets, body_left, y, col_w, avail_h, font_size=15)
        add_bullets_box(
            slide, right_bullets, body_left + col_w + col_gap, y, col_w, avail_h, font_size=15
        )
    elif image_data and (bullets or table_data or code):
        # Balanced side-by-side split: left content, right aspect-ratio-safe PNG diagram
        col_gap = 0.35
        img_ratio = float(spec.get("image_width_ratio") or 0.0)
        if 0.35 <= img_ratio <= 0.72:
            right_w = (body_w - col_gap) * img_ratio
            left_w = body_w - col_gap - right_w
        else:
            left_w = 5.6
            right_w = body_w - left_w - col_gap
        cur_y = y
        if table_data:
            th = add_styled_table(
                slide,
                table_data.get("headers", []),
                table_data.get("rows", []),
                body_left,
                cur_y,
                left_w,
                avail_h * (0.58 if bullets else 1.0),
            )
            cur_y += th + 0.18
        if bullets:
            add_bullets_box(
                slide, bullets, body_left, cur_y, left_w, max(0.8, content_bottom - cur_y), font_size=15
            )
        elif code:
            add_code_box(slide, code, body_left, cur_y, left_w, max(0.8, content_bottom - cur_y))

        img_path = resolve_image_path(image_data.get("path", ""), search_dirs)
        add_aspect_safe_image(
            slide,
            img_path,
            image_data.get("path", ""),
            body_left + left_w + col_gap,
            y,
            right_w,
            avail_h,
            caption=image_data.get("caption", ""),
        )
    elif image_data:
        # Full-canvas aspect-ratio-safe diagram slide
        img_path = resolve_image_path(image_data.get("path", ""), search_dirs)
        add_aspect_safe_image(
            slide,
            img_path,
            image_data.get("path", ""),
            body_left,
            y,
            body_w,
            avail_h,
            caption=image_data.get("caption", ""),
        )
    else:
        cur_y = y
        if table_data:
            tbl_max_h = avail_h * (0.56 if (bullets or code) else 0.96)
            th = add_styled_table(
                slide,
                table_data.get("headers", []),
                table_data.get("rows", []),
                body_left,
                cur_y,
                body_w,
                tbl_max_h,
            )
            cur_y += th + 0.2
        if bullets:
            b_h = (content_bottom - cur_y) * (0.52 if code else 1.0)
            add_bullets_box(slide, bullets, body_left, cur_y, body_w, max(0.8, b_h), font_size=17)
            cur_y += b_h + 0.12
        if code:
            add_code_box(
                slide, code, body_left, cur_y, body_w, max(0.8, content_bottom - cur_y)
            )

    if callout:
        add_callout_box(slide, callout, body_left, content_bottom + 0.12, body_w, callout_h)

    set_speaker_notes(slide, str(spec.get("notes", "")))


# ---------------------------------------------------------------------------
# Marp Markdown Parser
# ---------------------------------------------------------------------------
def parse_frontmatter(text: str) -> tuple[dict[str, str], str]:
    meta: dict[str, str] = {}
    lines = text.splitlines()
    if not lines or lines[0].strip() != "---":
        return meta, text

    end_idx = None
    for i in range(1, len(lines)):
        if lines[i].strip() == "---":
            end_idx = i
            break

    if end_idx is None:
        return meta, text

    for line in lines[1:end_idx]:
        if ":" in line:
            k, v = line.split(":", 1)
            meta[k.strip().lower()] = v.strip().strip('"').strip("'")

    body = "\n".join(lines[end_idx + 1 :])
    return meta, body


def split_markdown_slides(body: str) -> list[str]:
    slides: list[str] = []
    current: list[str] = []
    in_fence = False

    for line in body.splitlines():
        stripped = line.strip()
        if stripped.startswith("```"):
            in_fence = not in_fence
            current.append(line)
            continue
        if not in_fence and stripped == "---":
            chunk = "\n".join(current).strip()
            if chunk:
                slides.append(chunk)
            current = []
        else:
            current.append(line)

    tail = "\n".join(current).strip()
    if tail:
        slides.append(tail)
    return slides


COMMENT_RE = re.compile(r"<!--(.*?)-->", re.DOTALL)
CLASS_DIRECTIVE_RE = re.compile(r"_?class\s*:\s*([A-Za-z0-9_-]+)")
IMAGE_RE = re.compile(r"!\[([^\]]*)\]\(([^)]+)\)")
TABLE_SEP_RE = re.compile(r"^\s*\|?\s*:?-{3,}:?\s*(\|\s*:?-{3,}:?\s*)+\|?\s*$")


def split_table_row(line: str) -> list[str]:
    trimmed = line.strip()
    if trimmed.startswith("|"):
        trimmed = trimmed[1:]
    if trimmed.endswith("|"):
        trimmed = trimmed[:-1]
    return [cell.strip() for cell in trimmed.split("|")]


def parse_markdown_slide(chunk: str, is_first: bool) -> dict[str, Any]:
    slide_class = ""
    notes_parts: list[str] = []

    def handle_comment(match: re.Match[str]) -> str:
        nonlocal slide_class
        inner = match.group(1).strip()
        class_match = CLASS_DIRECTIVE_RE.search(inner)
        if class_match:
            slide_class = class_match.group(1).lower()
            return ""
        # Ignore standalone Marp directives like <!-- _paginate: false -->
        if re.match(r"^_?[a-zA-Z0-9_-]+\s*:\s*\S+$", inner):
            return ""
        if inner:
            notes_parts.append(inner)
        return ""

    cleaned = COMMENT_RE.sub(handle_comment, chunk)

    title = ""
    subtitle = ""
    meta_lines: list[str] = []
    bullets: list[tuple[int, str]] = []
    callout_lines: list[str] = []
    code_lines: list[str] = []
    image_data: dict[str, str] | None = None
    table_headers: list[str] = []
    table_rows: list[list[str]] = []

    lines = cleaned.splitlines()
    i = 0
    in_fence = False

    while i < len(lines):
        raw = lines[i]
        stripped = raw.strip()

        if stripped.startswith("```"):
            in_fence = not in_fence
            i += 1
            continue

        if in_fence:
            code_lines.append(raw)
            i += 1
            continue

        if not stripped:
            i += 1
            continue

        # Image line
        img_match = IMAGE_RE.search(stripped)
        if img_match:
            alt_text = img_match.group(1).strip()
            img_path = img_match.group(2).strip().split()[0]
            # Strip Marp size directives from alt text (e.g., "w:500px Diagram")
            clean_caption = re.sub(r"\b[wh]:\S+\s*", "", alt_text).strip()
            image_data = {"path": img_path, "caption": clean_caption}
            i += 1
            continue

        # Headings
        if stripped.startswith("# "):
            if not title:
                title = stripped[2:].strip()
            else:
                bullets.append((0, f"**{stripped[2:].strip()}**"))
            i += 1
            continue
        if stripped.startswith("## "):
            if not subtitle:
                subtitle = stripped[3:].strip()
            else:
                bullets.append((0, f"**{stripped[3:].strip()}**"))
            i += 1
            continue
        if stripped.startswith("### "):
            bullets.append((0, f"**{stripped[4:].strip()}**"))
            i += 1
            continue

        # Markdown table detection
        if "|" in stripped and i + 1 < len(lines) and TABLE_SEP_RE.match(lines[i + 1]):
            table_headers = split_table_row(stripped)
            i += 2
            while i < len(lines):
                row_line = lines[i].strip()
                if not row_line or "|" not in row_line:
                    break
                table_rows.append(split_table_row(row_line))
                i += 1
            continue

        # Blockquote callout
        if stripped.startswith(">"):
            callout_lines.append(stripped.lstrip(">").strip())
            i += 1
            continue

        # Bullet / numbered list
        bullet_match = re.match(r"^(\s*)(?:[-*+]|\d+\.)\s+(.+)$", raw)
        if bullet_match:
            indent = len(bullet_match.group(1).replace("\t", "  "))
            level = indent // 2
            bullets.append((level, bullet_match.group(2).strip()))
            i += 1
            continue

        # Plain paragraph text
        if slide_class in ("lead", "title") or (is_first and not bullets and not table_headers):
            meta_lines.append(stripped)
        else:
            bullets.append((0, stripped))
        i += 1

    layout = "content"
    if slide_class in ("lead", "title"):
        layout = "title"
    elif slide_class == "section":
        layout = "section"
    elif is_first and title and not table_headers and not image_data and not bullets:
        layout = "title"

    spec: dict[str, Any] = {
        "layout": layout,
        "title": title,
        "subtitle": subtitle,
        "meta_lines": meta_lines,
        "bullets": bullets,
        "callout": " ".join(callout_lines).strip(),
        "code": "\n".join(code_lines).strip(),
        "notes": "\n\n".join(notes_parts).strip(),
    }
    if table_headers or table_rows:
        spec["table"] = {"headers": table_headers, "rows": table_rows}
    if image_data:
        spec["image"] = image_data
    return spec


def load_deck_spec(input_path: Path) -> dict[str, Any]:
    raw_text = input_path.read_text(encoding="utf-8")
    if input_path.suffix.lower() == ".json":
        data = json.loads(raw_text)
        # Normalize bullets in JSON specs to (level, text) tuples
        for slide in data.get("slides", []):
            for key in ("bullets", "left_bullets", "right_bullets"):
                if key in slide and isinstance(slide[key], list):
                    normalized: list[tuple[int, str]] = []
                    for item in slide[key]:
                        if isinstance(item, dict):
                            normalized.append((int(item.get("level", 0)), str(item.get("text", ""))))
                        elif isinstance(item, (list, tuple)) and len(item) == 2:
                            normalized.append((int(item[0]), str(item[1])))
                        else:
                            normalized.append((0, str(item)))
                    slide[key] = normalized
        return data

    meta, body = parse_frontmatter(raw_text)
    chunks = split_markdown_slides(body)
    slides = [parse_markdown_slide(chunk, idx == 0) for idx, chunk in enumerate(chunks)]
    return {
        "title": meta.get("title", input_path.stem),
        "footer": meta.get("footer", DEFAULT_FOOTER),
        "course": meta.get("course", DEFAULT_COURSE),
        "slides": slides,
    }


def build_presentation(
    deck: dict[str, Any], output_path: Path, search_dirs: list[Path], footer_override: str = ""
) -> int:
    prs = Presentation()
    prs.slide_width = SLIDE_W
    prs.slide_height = SLIDE_H
    blank_layout = prs.slide_layouts[6]

    footer_text = footer_override or str(deck.get("footer") or DEFAULT_FOOTER)
    default_course = str(deck.get("course") or DEFAULT_COURSE)
    slides_spec: list[dict[str, Any]] = deck.get("slides", [])
    total = len(slides_spec)

    for idx, spec in enumerate(slides_spec, start=1):
        slide = prs.slides.add_slide(blank_layout)
        layout = str(spec.get("layout", "content")).lower()
        if layout in ("title", "lead"):
            render_title_slide(slide, spec, default_course)
        elif layout == "section":
            render_section_slide(slide, spec, footer_text, idx, total)
        else:
            render_content_slide(slide, spec, footer_text, idx, total, search_dirs)

    output_path.parent.mkdir(parents=True, exist_ok=True)
    prs.save(str(output_path))
    return total


def default_repo_root() -> Path:
    script_dir = Path(__file__).resolve().parent
    return (script_dir / ".." / ".." / ".." / "..").resolve()


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Build a native 16:9 AIU CSE363 PowerPoint (.pptx) from Marp Markdown or JSON."
    )
    parser.add_argument("input_file", help="Path to .md (Marp) or .json (deck spec) file")
    parser.add_argument(
        "output_file",
        nargs="?",
        default=None,
        help="Destination .pptx path (default: <repo-root>/dist/exports/<stem>.pptx)",
    )
    parser.add_argument(
        "--resource-path",
        default="",
        help="Colon-separated directories searched for embedded PNG diagrams",
    )
    parser.add_argument(
        "--footer",
        default="",
        help="Optional footer override text",
    )
    args = parser.parse_args()

    input_path = Path(args.input_file).resolve()
    if not input_path.is_file():
        sys.stderr.write(f"Error: Input file not found: {input_path}\n")
        return 1

    repo_root = default_repo_root()
    if args.output_file:
        output_path = Path(args.output_file).resolve()
    else:
        output_path = repo_root / "dist" / "exports" / f"{input_path.stem}.pptx"

    search_dirs: list[Path] = [input_path.parent]
    if args.resource_path:
        for entry in args.resource_path.split(os.pathsep):
            if entry:
                p = Path(entry).resolve()
                if p not in search_dirs:
                    search_dirs.append(p)
    for default_dir in (repo_root, repo_root / "docs" / "05-diagrams"):
        if default_dir not in search_dirs:
            search_dirs.append(default_dir)

    deck = load_deck_spec(input_path)
    slide_count = build_presentation(deck, output_path, search_dirs, footer_override=args.footer)
    size_kb = output_path.stat().st_size / 1024.0
    print(f"Exported PPTX (python-pptx): {output_path}")
    print(f"  Slides : {slide_count}")
    print(f"  Size   : {size_kb:.1f} KB")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
