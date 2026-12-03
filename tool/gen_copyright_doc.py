# -*- coding: utf-8 -*-
"""Generate the source-code document for 软件著作权登记 of 扬帆健康 V1.9.0.

Layout mirrors the supplied template (源代码文档模板.pdf) with the explicit
overrides requested: header text "扬帆健康V1.9.0", page number top-right (PAGE
field), a full-width rule under the header, Calibri body, >=50 lines/page,
automatic word-wrap. Pagination is deterministic: lines are pre-wrapped to the
content width using the real Calibri/SimSun metrics and a hard page break is
forced every R rows, so the result is exactly 60 pages.
"""
import math, os
from PIL import ImageFont
from docx import Document
from docx.shared import Pt, RGBColor
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_TAB_ALIGNMENT, WD_LINE_SPACING
from docx.enum.section import WD_SECTION
from docx.oxml.ns import qn
from docx.oxml import OxmlElement

ROOT = r"E:\98_APP\yangfan"
OUT = os.path.join(ROOT, "扬帆健康V1.9.0_源代码文档.docx")
HEADER_TEXT = "扬帆健康V1.9.0"

FRONT = [
    "lib/main.dart",
    "lib/app.dart",
    "lib/database/database_helper.dart",
    "lib/models/medication.dart",
    "lib/models/appointment.dart",
    "lib/models/upcoming_appointment.dart",
    "lib/models/user_profile.dart",
    "lib/models/summary.dart",
    "lib/providers/medication_provider.dart",
]
BACK = [
    "lib/services/smart_reminder_options.dart",
    "lib/services/deepseek_service.dart",
    "lib/services/notification_service.dart",
    "lib/services/alarm_service.dart",
    "android/app/src/main/kotlin/com/yangfan/yangfan/MainActivity.kt",
    "android/app/src/main/kotlin/com/yangfan/yangfan/AlarmScheduler.kt",
    "android/app/src/main/kotlin/com/yangfan/yangfan/AlarmReceiver.kt",
    "android/app/src/main/kotlin/com/yangfan/yangfan/AlarmActivity.kt",
    "android/app/src/main/kotlin/com/yangfan/yangfan/BootReceiver.kt",
]

# ---- page geometry (pt), matching the template -------------------------------
PAGE_W, PAGE_H = 595.3, 841.9
ML = MR = 90.0
MT, MB = 61.0, 32.0
HEADER_DIST = 25.0
CONTENT_W = PAGE_W - ML - MR          # ~415.3
BODY_H = PAGE_H - MT - MB             # ~748.9
FONT_PT = 9.0
WRAP_W = CONTENT_W * 0.95             # safety margin so Word never re-wraps
TARGET_PAGES = 60

# ---- precise text width using the actual Calibri glyph metrics ---------------
_cal = ImageFont.truetype(r"C:\Windows\Fonts\calibri.ttf", int(FONT_PT * 4))

def text_w(s):
    """Width of s in pt at FONT_PT: Calibri metric for latin, full-width for CJK."""
    w = 0.0
    buf = ""
    for ch in s:
        if ord(ch) > 0x2E7F:          # CJK / full-width punctuation
            if buf:
                w += _cal.getlength(buf) / 4.0
                buf = ""
            w += FONT_PT
        else:
            buf += ch
    if buf:
        w += _cal.getlength(buf) / 4.0
    return w

def wrap_line(line):
    """Pre-wrap one source line into rows that each fit within WRAP_W."""
    if line == "":
        return [""]
    indent = line[:len(line) - len(line.lstrip(" "))]
    cont = indent + "    "            # continuation rows keep + add indent
    rows = []
    remaining = line
    first = True
    guard = 0
    while True:
        guard += 1
        if guard > 400:
            rows.append(remaining)
            break
        prefix = "" if first else cont
        avail = WRAP_W - text_w(prefix)
        if avail < FONT_PT * 4:       # pathological deep indent: relax
            avail = WRAP_W * 0.6
        if text_w(remaining) <= avail:
            rows.append(prefix + remaining)
            break
        best = 1
        for k in range(1, len(remaining) + 1):
            if text_w(remaining[:k]) <= avail:
                best = k
            else:
                break
        sp = remaining.rfind(" ", max(1, best // 2), best)
        if sp != -1:
            rows.append(prefix + remaining[:sp])
            remaining = remaining[sp:].lstrip(" ")
        else:
            rows.append(prefix + remaining[:best])
            remaining = remaining[best:]
        first = False
    return rows

# ---- build the row list (with a one-line banner per file) --------------------
def build_rows(file_list):
    rows = []
    for rel in file_list:
        path = os.path.join(ROOT, rel.replace("/", os.sep))
        with open(path, "r", encoding="utf-8") as f:
            src = f.read().replace("\t", "    ").rstrip("\n").split("\n")
        banner = "// ==================== %s ====================" % rel
        for ln in wrap_line(banner):
            rows.append(ln)
        for line in src:
            for r in wrap_line(line.rstrip()):
                rows.append(r)
    return rows

front_rows = build_rows(FRONT)
back_rows = build_rows(BACK)

# Pin to a UNIFORM 60 pages x R rows so even the final page (the BootReceiver
# module end) is full (>=50 lines). Land total exactly on 60*R by dropping only
# surplus BLANK rows from the back block head (no code lost); if there aren't
# enough blanks, trim the back-block head (never the BootReceiver tail, never the
# main.dart start). If content is short, fall back to ceil pagination.
R = 59
target = TARGET_PAGES * R             # 3540 -> every page holds exactly R lines
surplus = (len(front_rows) + len(back_rows)) - target
if surplus >= 0:
    removed, nb, n = 0, [], len(back_rows)
    for idx, r in enumerate(back_rows):
        if removed < surplus and r.strip() == "" and idx < n - 5:
            removed += 1
            continue
        nb.append(r)
    if removed < surplus:             # last resort: trim back-block head
        nb = nb[(surplus - removed):]
    print("trimmed surplus rows: %d (blank=%d, head=%d)" % (surplus, removed, max(0, surplus - removed)))
    back_rows = nb
else:
    R = math.ceil((len(front_rows) + len(back_rows)) / TARGET_PAGES)
    print("content short; ceil pagination, R =", R)

boundary = len(front_rows)            # index where back block begins
rows = front_rows + back_rows
total = len(rows)
line_h = (BODY_H / R) * 0.99          # EXACT spacing that fills the page
pages = math.ceil(total / R)

print("front source files:", len(FRONT), "-> rows:", len(front_rows))
print("back  source files:", len(BACK), "-> rows:", len(back_rows))
print("total rows:", total, "| R (rows/page):", R, "| pages:", pages)
print("line height pt: %.2f  (font %.1fpt)" % (line_h, FONT_PT))
print("block boundary at row %d -> page %d" % (boundary, boundary // R + 1))
print("row[0]   :", repr(rows[0][:60]))
print("row[-1]  :", repr(rows[-1][:60]))

# ---- docx helpers ------------------------------------------------------------
def set_run_font(run, name="Calibri", size=FONT_PT, cjk="SimSun", color=(0, 0, 0)):
    run.font.size = Pt(size)
    run.font.color.rgb = RGBColor(*color)
    rPr = run._r.get_or_add_rPr()
    rFonts = rPr.find(qn("w:rFonts"))
    if rFonts is None:
        rFonts = OxmlElement("w:rFonts"); rPr.append(rFonts)
    rFonts.set(qn("w:ascii"), name)
    rFonts.set(qn("w:hAnsi"), name)
    rFonts.set(qn("w:cs"), name)
    rFonts.set(qn("w:eastAsia"), cjk)

def add_page_field(paragraph):
    run = paragraph.add_run()
    b = OxmlElement("w:fldChar"); b.set(qn("w:fldCharType"), "begin")
    instr = OxmlElement("w:instrText"); instr.set(qn("xml:space"), "preserve"); instr.text = "PAGE"
    e = OxmlElement("w:fldChar"); e.set(qn("w:fldCharType"), "end")
    run._r.append(b); run._r.append(instr); run._r.append(e)
    set_run_font(run, size=FONT_PT)
    return run

def set_header_rule(paragraph):
    pPr = paragraph._p.get_or_add_pPr()
    pbdr = OxmlElement("w:pBdr")
    bottom = OxmlElement("w:bottom")
    bottom.set(qn("w:val"), "single"); bottom.set(qn("w:sz"), "6")
    bottom.set(qn("w:space"), "1"); bottom.set(qn("w:color"), "000000")
    pbdr.append(bottom); pPr.append(pbdr)

# ---- build the document ------------------------------------------------------
doc = Document()
normal = doc.styles["Normal"]
normal.font.name = "Calibri"
normal.font.size = Pt(FONT_PT)
normal.element.rPr.rFonts.set(qn("w:eastAsia"), "SimSun")

sec = doc.sections[0]
sec.page_width = Pt(PAGE_W); sec.page_height = Pt(PAGE_H)
sec.left_margin = Pt(ML); sec.right_margin = Pt(MR)
sec.top_margin = Pt(MT); sec.bottom_margin = Pt(MB)
sec.header_distance = Pt(HEADER_DIST); sec.footer_distance = Pt(MB / 2)

# header: "扬帆健康V1.9.0" left + PAGE field right (same line) + rule beneath
hp = sec.header.paragraphs[0]
hp.text = ""
hp.alignment = WD_ALIGN_PARAGRAPH.LEFT
hp.paragraph_format.tab_stops.add_tab_stop(Pt(CONTENT_W), WD_TAB_ALIGNMENT.RIGHT)
hp.paragraph_format.space_after = Pt(2)
r = hp.add_run(HEADER_TEXT); set_run_font(r, size=FONT_PT)
rt = hp.add_run("\t"); set_run_font(rt, size=FONT_PT)
add_page_field(hp)
set_header_rule(hp)

# body: one paragraph per pre-wrapped row, forced break every R rows
for i, text in enumerate(rows):
    p = doc.add_paragraph()
    pf = p.paragraph_format
    pf.space_before = Pt(0); pf.space_after = Pt(0)
    pf.line_spacing = Pt(line_h); pf.line_spacing_rule = WD_LINE_SPACING.EXACTLY
    if i > 0 and i % R == 0:
        pf.page_break_before = True
    run = p.add_run(text if text != "" else "")
    set_run_font(run, size=FONT_PT)

doc.save(OUT)
print("saved:", OUT)
print("page_break_before count:", sum(1 for i in range(total) if i > 0 and i % R == 0), "(=> pages =", pages, ")")
