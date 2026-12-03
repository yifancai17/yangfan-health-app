# -*- coding: utf-8 -*-
"""Generate a source-code PDF for software copyright registration.

Layout per spec:
- Header "扬帆健康 V1.9.0" on every page
- Line numbers on every line (continuous/global)
- 50 lines per page
- Page number at the bottom (original page number)
- Starts from lib/main.dart (page 1), files in order
- Output = first 30 pages + last 30 pages
"""
import os
import glob
import math

from reportlab.lib.pagesizes import letter
from reportlab.pdfgen import canvas
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.cidfonts import UnicodeCIDFont

HEADER = "扬帆健康 V1.9.0"
LINES_PER_PAGE = 50
FONT_SIZE = 8
LEADING = 14.0
MAX_CHARS = 120          # truncate overly long lines so they don't overflow
TOP_LINE_Y = 745         # baseline of the first content line
GUTTER_NUM_X = 56        # right edge for the (right-aligned) line number
CODE_X = 62              # left edge of the code text
HEADER_Y = 767
FOOTER_Y = 33
OUT = os.path.join("outputs", "yangfan_source_code.pdf")

FONT = "STSong-Light"    # built-in CID font: renders ASCII + Chinese
pdfmetrics.registerFont(UnicodeCIDFont(FONT))

PAGE_W, PAGE_H = letter


def collect_files():
    """All lib/*.dart files, main.dart first, then the rest sorted by path."""
    files = sorted(glob.glob("lib/**/*.dart", recursive=True))
    files = [f.replace("\\", "/") for f in files]
    main = "lib/main.dart"
    ordered = ([main] if main in files else []) + [f for f in files if f != main]
    return ordered


def build_lines(files):
    """Flatten all files into a single list of display lines.

    Each file is preceded by a marker comment line so reviewers can see file
    boundaries. Tabs expand to 4 spaces; lines are truncated to MAX_CHARS.
    """
    lines = []
    for path in files:
        lines.append("// ===================== %s =====================" % path)
        with open(path, "r", encoding="utf-8") as fh:
            for raw in fh.read().split("\n"):
                text = raw.replace("\t", "    ").rstrip("\r")
                if len(text) > MAX_CHARS:
                    text = text[:MAX_CHARS]
                lines.append(text)
    return lines


def draw_page(c, page_lines, first_global_idx, page_no):
    # Header
    c.setFont(FONT, 9)
    c.drawString(40, HEADER_Y, HEADER)
    c.setLineWidth(0.5)
    c.line(40, HEADER_Y - 6, PAGE_W - 40, HEADER_Y - 6)

    # Content
    c.setFont(FONT, FONT_SIZE)
    y = TOP_LINE_Y
    for i, text in enumerate(page_lines):
        ln = first_global_idx + i + 1
        c.drawRightString(GUTTER_NUM_X, y, str(ln))
        c.drawString(CODE_X, y, text)
        y -= LEADING

    # Footer page number (original page number, centered)
    c.setFont(FONT, 9)
    c.drawCentredString(PAGE_W / 2.0, FOOTER_Y, str(page_no))

    c.showPage()


def main():
    os.makedirs("outputs", exist_ok=True)
    files = collect_files()
    lines = build_lines(files)
    total_lines = len(lines)
    total_pages = math.ceil(total_lines / LINES_PER_PAGE)

    # Select pages: first 30 + last 30 (or all if 60 or fewer).
    if total_pages <= 60:
        pages = list(range(1, total_pages + 1))
    else:
        pages = list(range(1, 31)) + list(range(total_pages - 29, total_pages + 1))

    c = canvas.Canvas(OUT, pagesize=letter)
    for page_no in pages:
        start = (page_no - 1) * LINES_PER_PAGE
        page_lines = lines[start:start + LINES_PER_PAGE]
        draw_page(c, page_lines, start, page_no)
    c.save()

    print("Files:", len(files))
    print("Total source lines:", total_lines)
    print("Total pages:", total_pages)
    print("Pages emitted:", len(pages), "->", pages[:3], "...", pages[-3:])
    print("Saved:", OUT)


if __name__ == "__main__":
    main()
