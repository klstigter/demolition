"""Figures (diagrams and UI mockups) for generate_floating_requests_plan_doc.py.

Pure reportlab vector drawings - no screenshots, no code dependency on the AL app.
Every function returns a list of flowables: [Drawing, caption Paragraph].
"""
from reportlab.graphics.shapes import Drawing, Rect, String, Line, Polygon, Group
from reportlab.lib import colors
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.enums import TA_CENTER
from reportlab.platypus import Paragraph, Spacer, KeepTogether

NAVY = colors.HexColor("#1F3A5F")
BLUE = colors.HexColor("#2E6DA4")
LIGHT = colors.HexColor("#EAF1F8")
LINE = colors.HexColor("#B8C7D9")
GREY = colors.HexColor("#666666")
LGREY = colors.HexColor("#F2F2F2")
WEEKEND = colors.HexColor("#E6E6E6")
GREEN = colors.HexColor("#4CAF50")
LGREEN = colors.HexColor("#DFF0D8")
ORANGE = colors.HexColor("#F0A030")
LORANGE = colors.HexColor("#FDEBD0")
RED = colors.HexColor("#D9534F")
PURPLE = colors.HexColor("#8E6CC4")
LPURPLE = colors.HexColor("#E9E1F5")
TEAL = colors.HexColor("#2A9D8F")
WHITE = colors.white

CAP = ParagraphStyle("cap", fontName="Helvetica-Oblique", fontSize=8.5, leading=11, textColor=GREY, alignment=TA_CENTER,
                     spaceBefore=2, spaceAfter=8)

_fig_no = [0]


def _wrap(d, caption):
    _fig_no[0] += 1
    return [KeepTogether([Spacer(1, 4), d, Paragraph("Figure %d - %s" % (_fig_no[0], caption), CAP)])]


def box(d, x, y, w, h, title, lines=(), fill=LIGHT, stroke=NAVY, title_fill=NAVY, fs=7.2):
    d.add(Rect(x, y, w, h, fillColor=fill, strokeColor=stroke, strokeWidth=0.8, rx=3, ry=3))
    if title:
        d.add(Rect(x, y + h - 14, w, 14, fillColor=title_fill, strokeColor=stroke, strokeWidth=0.8, rx=3, ry=3))
        d.add(String(x + w / 2, y + h - 10, title, fontName="Helvetica-Bold", fontSize=7.8, fillColor=WHITE, textAnchor="middle"))
    yy = y + h - 24 if title else y + h - 11
    for ln in lines:
        bold = ln.startswith("*")
        d.add(String(x + 5, yy, ln.lstrip("*"), fontName="Helvetica-Bold" if bold else "Helvetica", fontSize=fs, fillColor=colors.black))
        yy -= fs + 2.6


def text(d, x, y, s, fs=7, color=colors.black, bold=False, anchor="start"):
    d.add(String(x, y, s, fontName="Helvetica-Bold" if bold else "Helvetica", fontSize=fs, fillColor=color, textAnchor=anchor))


def arrow(d, x1, y1, x2, y2, color=NAVY, w=1.0, label=None, dash=None):
    d.add(Line(x1, y1, x2, y2, strokeColor=color, strokeWidth=w, strokeDashArray=dash))
    import math
    a = math.atan2(y2 - y1, x2 - x1)
    s = 5
    p1 = (x2 - s * math.cos(a - 0.4), y2 - s * math.sin(a - 0.4))
    p2 = (x2 - s * math.cos(a + 0.4), y2 - s * math.sin(a + 0.4))
    d.add(Polygon([x2, y2, p1[0], p1[1], p2[0], p2[1]], fillColor=color, strokeColor=color))
    if label:
        text(d, (x1 + x2) / 2 + 3, (y1 + y2) / 2 + 3, label, fs=6.5, color=GREY)


# --------------------------------------------------------------------------------------------
def fig_data_model(W):
    H = 230
    d = Drawing(W, H)
    box(d, W * 0.33, 160, W * 0.34, 62, "Job Task (parent)", [
        "Job No., Job Task No.", "Constraint Type / Date, Max Duration",
        "+ Earliest Start Date, Latest Finish Date", "+ FlowFields: Outstanding/Accepted count"])
    box(d, 4, 8, W * 0.41, 128, "NEW  Floating Request (table 50623)", [
        "*Entry No. (PK, immutable)", "Job No., Job Task No., Skill, Sequence No.",
        "Relative Workday No.", "Requested Date, Date Locked, Earliest, Latest",
        "Req. Start/End Time, Start/End Locked, Required Hours",
        "Window Start / End", "Proposed Date / Start / End / Hours",
        "Status (Outstanding | Accepted), Accepted Day Line No.", "Version No."],
        fill=LPURPLE, stroke=PURPLE, title_fill=PURPLE)
    box(d, W * 0.59 - 4, 8, W * 0.41, 128, "Day Planning (table 50610, existing)", [
        "*Job No., Job Task No., Day Line No. (PK)", "Skill, Sequence No., Plan Date",
        "Start/End Time Requested, Requested Hours", "Assigned Resource / times (later, unchanged)",
        "Order Intake No., Data Owner, Plan Status", "", "*+ Floating Request Entry No.  (NEW link)"],
        fill=LGREEN, stroke=GREEN, title_fill=GREEN)
    arrow(d, W * 0.40, 160, W * 0.22, 137)
    text(d, W * 0.05, 145, "1 : many (outstanding demand)", fs=6.5, color=GREY)
    arrow(d, W * 0.60, 160, W * 0.78, 137)
    text(d, W * 0.80, 145, "1 : many (actual planning)", fs=6.5, color=GREY)
    arrow(d, W * 0.41 + 6, 40, W * 0.59 - 6, 40, color=PURPLE, w=1.4)
    text(d, W * 0.5, 46, "Accept", fs=7.5, bold=True, color=PURPLE, anchor="middle")
    text(d, W * 0.5, 30, "creates Requested", fs=6.3, color=GREY, anchor="middle")
    text(d, W * 0.5, 22, "line + link", fs=6.3, color=GREY, anchor="middle")
    return _wrap(d, "Data model: the existing Job Task stays the single parent of floating and actual planning.")


def fig_status(W):
    H = 120
    d = Drawing(W, H)
    # slot lifecycle
    text(d, 4, H - 10, "Slot lifecycle (Floating Request.Status)", fs=8, bold=True, color=NAVY)
    box(d, 10, 50, 110, 40, None, ["*Outstanding", "movable, counted as", "'new request'"], fill=LPURPLE, stroke=PURPLE)
    box(d, 175, 50, 110, 40, None, ["*Accepted", "fixed point, linked to", "Day Planning line"], fill=LGREEN, stroke=GREEN)
    arrow(d, 120, 70, 175, 70, label="Accept")
    text(d, 147, 40, "(no automatic reversal in v1)", fs=6, color=GREY, anchor="middle")
    # task status matrix
    x0 = W * 0.6
    text(d, x0, H - 10, "Task 'Floating Planning Status' (derived)", fs=8, bold=True, color=NAVY)
    cw, ch = 62, 22
    hdr = ["", "Accepted = 0", "Accepted > 0"]
    rows = [("Outstanding = 0", "(blank)", "Accepted"), ("Outstanding > 0", "Floating", "Partially Acc.")]
    fills = {"(blank)": LGREY, "Accepted": LGREEN, "Floating": LPURPLE, "Partially Acc.": LORANGE}
    for i, hcol in enumerate(hdr):
        if hcol:
            d.add(Rect(x0 + i * cw + 10, 70, cw, ch, fillColor=NAVY, strokeColor=WHITE))
            text(d, x0 + i * cw + 10 + cw / 2, 77, hcol, fs=6.8, color=WHITE, bold=True, anchor="middle")
    for r, row in enumerate(rows):
        y = 70 - (r + 1) * ch
        d.add(Rect(x0 + 10, y, cw, ch, fillColor=NAVY, strokeColor=WHITE))
        text(d, x0 + 10 + cw / 2, y + 8, row[0], fs=6.6, color=WHITE, bold=True, anchor="middle")
        for c in (1, 2):
            d.add(Rect(x0 + 10 + c * cw, y, cw, ch, fillColor=fills[row[c]], strokeColor=LINE))
            text(d, x0 + 10 + c * cw + cw / 2, y + 8, row[c], fs=7, anchor="middle", bold=True)
    text(d, x0 + 10, 12, "Only floating records count - unrelated Day Planning is ignored.", fs=6.5, color=GREY)
    return _wrap(d, "Status: per slot (stored, set only by acceptance) and per task (derived from counts).")


def _calendar(d, x, y, W, days, workday_of, label, anchor_idx, locked_idx=None):
    cw = W / len(days)
    text(d, x, y + 44, label, fs=7.5, bold=True, color=NAVY)
    for i, (dname, dnum, weekend) in enumerate(days):
        cx = x + i * cw
        d.add(Rect(cx, y, cw, 36, fillColor=WEEKEND if weekend else WHITE, strokeColor=LINE, strokeWidth=0.5))
        text(d, cx + cw / 2, y + 27, dname, fs=6.3, color=GREY, anchor="middle")
        text(d, cx + cw / 2, y + 19, dnum, fs=6.3, color=GREY, anchor="middle")
        wd = workday_of.get(i)
        if wd:
            fill = ORANGE if (locked_idx is not None and i == locked_idx) else PURPLE
            d.add(Rect(cx + 2, y + 3, cw - 4, 12, fillColor=fill, strokeColor=fill, rx=2, ry=2))
            text(d, cx + cw / 2, y + 6.5, wd, fs=6.3, color=WHITE, bold=True, anchor="middle")
    ax = x + anchor_idx * cw
    d.add(Line(ax, y - 4, ax, y + 40, strokeColor=RED, strokeWidth=1.3))
    text(d, ax + 2, y - 10, "Workday 1 anchor", fs=6.3, color=RED)


def fig_workday_mapping(W):
    H = 175
    d = Drawing(W, H)
    names = ["Thu", "Fri", "Sat", "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun", "Mon", "Tue", "Wed"]
    nums = ["7-jan", "8-jan", "9-jan", "10-jan", "11-jan", "12-jan", "13-jan", "14-jan", "15-jan", "16-jan", "17-jan",
            "18-jan", "19-jan", "20-jan"]
    days = [(names[i], nums[i], names[i] in ("Sat", "Sun")) for i in range(len(names))]
    _calendar(d, 4, 105, W - 8, days, {1: "WD1", 4: "WD2", 5: "WD3", 12: "FIX"}, "A) Anchor Fri 8-jan-2027: workdays 1-3 skip the weekend; the fixed appointment (orange) is on Tue 19-jan",
              1, locked_idx=12)
    _calendar(d, 4, 25, W - 8, days, {6: "WD1", 7: "WD2", 8: "WD3", 12: "FIX"}, "B) Planner moves the candidate start to Wed 13-jan: the relative pattern moves, the fixed appointment stays",
              6, locked_idx=12)
    return _wrap(d, "Relative workday mapping (spec section 4): weekends stay visible (grey) but are non-working by default.")


def fig_constraint_windows(W):
    H = 150
    d = Drawing(W, H)
    x0, x1 = 95, W - 120
    days = 20
    cw = (x1 - x0) / days
    for i in range(days + 1):
        d.add(Line(x0 + i * cw, 18, x0 + i * cw, H - 12, strokeColor=LGREY, strokeWidth=0.4))
        if i < days:
            text(d, x0 + i * cw + cw / 2, 8, str(i + 1), fs=6, color=GREY, anchor="middle")
    text(d, x0, H - 6, "January (day of month)", fs=6.5, color=GREY)

    def bar(row, a, b, label, fill, note=""):
        y = H - 30 - row * 22
        text(d, 4, y + 3, label, fs=7, bold=True)
        d.add(Rect(x0 + (a - 1) * cw, y, (b - a + 1) * cw, 12, fillColor=fill, strokeColor=fill, rx=2, ry=2))
        if note:
            text(d, x0 + b * cw + 4, y + 3, note, fs=6.3, color=GREY)

    bar(0, 3, 16, "Task window", LINE, "Earliest 3 .. Latest Finish 16")
    bar(1, 1, 18, "Constraint SNET", LIGHT, "SNET from 1")
    bar(2, 10, 15, "Slot date window", LPURPLE, "Earliest 10 .. Latest 15")
    bar(3, 10, 15, "Effective window", GREEN, "= intersection 10 .. 15")
    y = H - 30 - 4 * 22
    text(d, 4, y + 3, "Proposed slots", fs=7, bold=True)
    for day, ok in ((12, True), (17, False)):
        cx = x0 + (day - 1) * cw
        d.add(Rect(cx + 1, y, cw - 2, 12, fillColor=GREEN if ok else RED, strokeColor=WHITE, rx=2, ry=2))
    text(d, x0 + 11.5 * cw, y - 8, "OK", fs=6.5, color=GREEN, bold=True, anchor="middle")
    text(d, x0 + 17 * cw + 2, y + 3, "DATE_WINDOW warning", fs=6.3, color=RED)
    return _wrap(d, "Constraint hierarchy: lower levels can only narrow the window; violations are warnings, never rewrites.")


def fig_acceptance_flow(W):
    H = 150
    d = Drawing(W, H)
    steps = [("1 Resolve", ["expand selection", "to slot ids,", "dedupe"]),
             ("2 Validate", ["exists, outstanding,", "version, times,", "SEQ conflict"]),
             ("3 Preview", ["warnings +", "capacity shortage", "-> planner confirms"]),
             ("4 Insert", ["LockTable, recheck,", "InsertRequestedSlot", "(no resource)"]),
             ("5 Stamp", ["Status = Accepted,", "link both ways"]),
             ("6 Refresh", ["CPO + Day Planning", "redraw from BC"])]
    n = len(steps)
    gap = 10
    bw = (W - 8 - gap * (n - 1)) / n
    for i, (t, ls) in enumerate(steps):
        x = 4 + i * (bw + gap)
        fill = LORANGE if i == 2 else (LGREEN if i >= 3 else LIGHT)
        box(d, x, 62, bw, 62, t, ls, fill=fill, fs=6.5)
        if i < n - 1:
            arrow(d, x + bw, 93, x + bw + gap, 93)
    # transaction bracket around 4-5
    xa = 4 + 3 * (bw + gap) - 3
    xb = 4 + 4 * (bw + gap) + bw + 3
    d.add(Rect(xa, 56, xb - xa, 74, fillColor=None, strokeColor=RED, strokeWidth=1, strokeDashArray=[3, 2]))
    text(d, (xa + xb) / 2, 132, "one transaction - no COMMIT", fs=6.8, color=RED, bold=True, anchor="middle")
    text(d, 4, 38, "Any structural error in steps 2-5 rolls back every line and every stamp of this action.", fs=7, color=colors.black)
    text(d, 4, 26, "A second or concurrent request for the same slot finds Status <> Outstanding (or a changed Version) and is rejected: no duplicates.", fs=7)
    text(d, 4, 14, "Partial acceptance = the planner selects a subset before step 1; nothing is ever half-committed by accident.", fs=7)
    return _wrap(d, "Acceptance algorithm (spec section 8) implemented in codeunit 'Floating Request Acceptance'.")


def fig_job_task_card(W):
    H = 230
    d = Drawing(W, H)
    d.add(Rect(0, 0, W, H, fillColor=WHITE, strokeColor=LINE))
    d.add(Rect(0, H - 22, W, 22, fillColor=LGREY, strokeColor=LINE))
    text(d, 8, H - 15, "Opti Job Task Card  |  J00010 - 0020  Renovation kitchen", fs=8.5, bold=True, color=NAVY)
    # action bar
    acts = ["New quick request", "Generate floating requests...", "Accept selected", "Capacity Planning Overview"]
    x = 8
    for a in acts:
        w = len(a) * 4.1 + 12
        d.add(Rect(x, H - 42, w, 15, fillColor=LIGHT, strokeColor=BLUE, rx=2, ry=2))
        text(d, x + w / 2, H - 37, a, fs=6.8, color=BLUE, anchor="middle", bold=True)
        x += w + 6
    # planning fasttab
    text(d, 8, H - 58, "Planning constraints", fs=7.5, bold=True, color=NAVY)
    flds = [("Constraint Type", "SNET"), ("Constraint Date", "04-01-2027"), ("Max Duration (Days)", "20"),
            ("Earliest Start (NEW)", "04-01-2027"), ("Latest Finish (NEW)", "29-01-2027"),
            ("Floating Status (NEW)", "Partially Acc.")]
    for i, (k, v) in enumerate(flds):
        col, row = i % 3, i // 3
        fx = 8 + col * (W - 16) / 3
        fy = H - 74 - row * 16
        text(d, fx, fy, k, fs=6.6, color=GREY)
        d.add(Rect(fx + 92, fy - 3, 58, 11, fillColor=LORANGE if "NEW" in k or "Status" in k else WHITE, strokeColor=LINE))
        text(d, fx + 95, fy, v, fs=6.6)
    # floating requests fasttab
    text(d, 8, H - 116, "Floating Requests  (NEW FastTab)", fs=7.5, bold=True, color=PURPLE)
    text(d, W - 8, H - 116, "[ ] Show advanced", fs=6.6, color=GREY, anchor="end")
    cols = ["", "Skill", "Seq.", "Rel. Workday", "Req. Hours", "Earliest", "Latest", "Proposed", "Status"]
    widths = [0.04, 0.12, 0.07, 0.11, 0.11, 0.13, 0.13, 0.13, 0.16]
    rows = [["", "CARPENTER", "1", "1", "8.00", "10-01-27", "15-01-27", "11-01-27", "Outstanding"],
            ["x", "CARPENTER", "1", "2", "8.00", "10-01-27", "15-01-27", "12-01-27", "Outstanding"],
            ["", "CARPENTER", "2", "1", "8.00", "10-01-27", "15-01-27", "11-01-27", "Accepted"],
            ["", "ELECTRICIAN", "1", "1", "2.00", "", "20-01-27", "", "Outstanding"],
            ["", "PLUMBER", "1", "1", "4.00", "13-01-27", "13-01-27", "13-01-27", "Outstanding"]]
    tx, ty, tw = 8, H - 134, W - 16
    rh = 14
    cx = tx
    d.add(Rect(tx, ty, tw, rh, fillColor=PURPLE, strokeColor=PURPLE))
    for c, wv in zip(cols, widths):
        text(d, cx + 3, ty + 4, c, fs=6.5, color=WHITE, bold=True)
        cx += wv * tw
    for r, row in enumerate(rows):
        y = ty - (r + 1) * rh
        fill = LGREEN if row[-1] == "Accepted" else (LPURPLE if row[0] == "x" else WHITE)
        d.add(Rect(tx, y, tw, rh, fillColor=fill, strokeColor=LINE, strokeWidth=0.4))
        cx = tx
        for c, wv in zip(row, widths):
            text(d, cx + 3, y + 4, "[x]" if c == "x" else c, fs=6.5)
            cx += wv * tw
    text(d, 8, 8, "Undated quick request (ELECTRICIAN, 2 h, deadline only) - no fake date, no resource. Accepted rows are read-only.",
         fs=6.5, color=GREY)
    return _wrap(d, "Mockup: order intake on page 50618 - quick entry by default, advanced fields only when toggled.")


def fig_cpo(W):
    H = 430
    d = Drawing(W, H)
    d.add(Rect(0, 0, W, H, fillColor=WHITE, strokeColor=LINE))
    # title bar
    d.add(Rect(0, H - 22, W, 22, fillColor=NAVY, strokeColor=NAVY))
    text(d, 8, H - 15, "Capacity Planning Overview  -  J00010|0020 Renovation kitchen", fs=8.5, bold=True, color=WHITE)
    text(d, W - 8, H - 15, "Days to show [30]   [Accept selected]   [Clear selection]", fs=7, color=WHITE, anchor="end")
    label_w = 120
    days = 14
    gx0 = label_w
    cw = (W - gx0 - 6) / days
    names = ["Thu", "Fri", "Sat", "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun", "Mon", "Tue", "Wed"]
    nums = list(range(7, 21))

    def grid(top, bottom, header=True):
        for i in range(days):
            x = gx0 + i * cw
            we = names[i] in ("Sat", "Sun")
            d.add(Rect(x, bottom, cw, top - bottom, fillColor=WEEKEND if we else WHITE, strokeColor=LGREY, strokeWidth=0.4))
            if names[i] == "Mon":
                d.add(Line(x, bottom, x, top + (14 if header else 0), strokeColor=NAVY, strokeWidth=1))
            if header:
                text(d, x + cw / 2, top + 4, "%s %d" % (names[i], nums[i]), fs=5.8, color=GREY, anchor="middle")

    # ---- section 2: floating
    s2_top, s2_bot = H - 50, H - 175
    text(d, 6, s2_top + 4, "UPPER - Floating demand", fs=7.2, bold=True, color=PURPLE)
    grid(s2_top, s2_bot)
    anchor_x = gx0 + 1 * cw
    d.add(Line(anchor_x, s2_bot, anchor_x, s2_top + 14, strokeColor=RED, strokeWidth=1.5))
    d.add(Rect(anchor_x + 2, s2_top + 16, 112, 11, fillColor=RED, strokeColor=RED, rx=2, ry=2))
    text(d, anchor_x + 5, s2_top + 19, "Workday 1 = Fri 8-jan  [lock]", fs=6.3, color=WHITE, bold=True)
    rows = [("- Total order", 0, None), ("  - CARPENTER", 1, None), ("     Sequence 1", 2, [(1, "8h", False), (4, "8h", True), (5, "8h", True)]),
            ("     Sequence 2", 2, [(1, "8h", False), (4, "acc", "acc"), (5, "8h", False)]),
            ("  + ELECTRICIAN", 1, [(8, "2h", False)]),
            ("  + PLUMBER", 1, [(12, "4h FIX", "fix")])]
    rh = (s2_top - s2_bot) / len(rows)
    for r, (lab, lvl, slots) in enumerate(rows):
        y = s2_top - (r + 1) * rh
        d.add(Rect(0, y, label_w, rh, fillColor=LIGHT if lvl < 2 else WHITE, strokeColor=LGREY, strokeWidth=0.4))
        d.add(Rect(6, y + rh / 2 - 3, 6, 6, fillColor=WHITE, strokeColor=GREY, strokeWidth=0.5))
        text(d, 16, y + rh / 2 - 2.5, lab, fs=6.6, bold=lvl < 2)
        if lvl == 0:
            for i in (1, 4, 5, 8, 12):
                d.add(Rect(gx0 + i * cw + 2, y + 4, cw - 4, rh - 8, fillColor=LINE, strokeColor=LINE, rx=2, ry=2))
        for (i, t, sel) in (slots or []):
            x = gx0 + i * cw + 2
            if sel == "acc":
                d.add(Rect(x, y + 3, cw - 4, rh - 6, fillColor=LGREY, strokeColor=GREY, strokeDashArray=[2, 1], rx=2, ry=2))
                text(d, x + (cw - 4) / 2, y + rh / 2 - 2.5, "locked", fs=5.6, color=GREY, anchor="middle")
                continue
            fill = ORANGE if sel == "fix" else PURPLE
            d.add(Rect(x, y + 3, cw - 4, rh - 6, fillColor=fill, strokeColor=RED if sel is True else fill,
                       strokeWidth=1.6 if sel is True else 0.5, rx=2, ry=2))
            text(d, x + (cw - 4) / 2, y + rh / 2 - 2.5, t, fs=5.8, color=WHITE, bold=True, anchor="middle")
    # drag ghost
    gx = gx0 + 6 * cw + 2
    gy = s2_top - 3 * rh
    for off in (0, 1):
        d.add(Rect(gx + off * cw, gy + 3, cw - 4, rh - 6, fillColor=None, strokeColor=PURPLE, strokeDashArray=[2, 2], strokeWidth=1, rx=2, ry=2))
    arrow(d, gx0 + 5 * cw, gy + rh - 2, gx + cw * 0.6, gy + rh - 2, color=PURPLE, w=0.8, dash=[2, 2])
    text(d, gx + 2 * cw + 2, gy + rh / 2 - 2, "<- dragging Mon+Tue to Wed+Thu (offsets kept)", fs=6, color=PURPLE)

    # ---- section 3: graph
    s3_top, s3_bot = s2_bot - 22, s2_bot - 125
    text(d, 6, s3_top + 6, "MIDDLE - Daily capacity vs request  (skill: CARPENTER)", fs=7.2, bold=True, color=NAVY)
    grid(s3_top, s3_bot, header=False)
    cap = [16, 16, 0, 0, 16, 16, 16, 16, 16, 0, 0, 16, 16, 16]
    req = [6, 8, 0, 0, 10, 8, 6, 4, 6, 0, 0, 8, 8, 4]
    new = [0, 16, 0, 0, 8, 16, 0, 0, 0, 0, 0, 0, 0, 0]
    scale = (s3_top - s3_bot - 12) / 32.0
    bw = (cw - 6) / 2
    for i in range(days):
        x = gx0 + i * cw + 2
        if cap[i]:
            d.add(Rect(x, s3_bot + 2, bw, cap[i] * scale, fillColor=GREEN, strokeColor=GREEN))
            text(d, x + bw / 2, s3_bot - 6, "C", fs=5.5, color=GREY, anchor="middle")
        if req[i] or new[i]:
            d.add(Rect(x + bw + 2, s3_bot + 2, bw, req[i] * scale, fillColor=BLUE, strokeColor=BLUE))
            if new[i]:
                d.add(Rect(x + bw + 2, s3_bot + 2 + req[i] * scale, bw, new[i] * scale, fillColor=LPURPLE, strokeColor=PURPLE,
                           strokeDashArray=[2, 1]))
            if req[i] + new[i] > cap[i]:
                text(d, x + bw + 2 + bw / 2, s3_bot + 4 + (req[i] + new[i]) * scale, "!", fs=8, color=RED, bold=True, anchor="middle")
            text(d, x + bw + 2 + bw / 2, s3_bot - 6, "R", fs=5.5, color=GREY, anchor="middle")
    # legend
    lx = 6
    for lbl, col in (("Capacity (C)", GREEN), ("Existing request (R)", BLUE), ("New request (floating)", LPURPLE), ("! shortage", None)):
        if col:
            d.add(Rect(lx, s3_bot + 40 - 12 * [0, 1, 2][["Capacity (C)", "Existing request (R)", "New request (floating)"].index(lbl)], 7, 7,
                       fillColor=col, strokeColor=PURPLE if col == LPURPLE else col))
            text(d, lx + 10, s3_bot + 41 - 12 * [0, 1, 2][["Capacity (C)", "Existing request (R)", "New request (floating)"].index(lbl)], lbl, fs=6)
        else:
            text(d, lx, s3_bot + 5, "! = shortage   dbl-click -> page 50681", fs=6, color=RED)

    # ---- section 4: actual
    s4_top, s4_bot = s3_bot - 22, 14
    text(d, 6, s4_top + 6, "LOWER - Current dated planning (actual Day Planning, incl. newly accepted)", fs=7.2, bold=True, color=GREEN)
    grid(s4_top, s4_bot, header=False)
    arows = [("CARPENTER - J00010|0020 seq 2", [(4, "acc")]), ("CARPENTER - J00007|0010", [(0, ""), (1, ""), (4, ""), (5, "")]),
             ("CARPENTER - J00012|0030", [(5, ""), (6, ""), (7, ""), (8, "")]), ("ELECTRICIAN - J00009|0010", [(1, ""), (4, "")])]
    rh = (s4_top - s4_bot) / len(arows)
    for r, (lab, chips) in enumerate(arows):
        y = s4_top - (r + 1) * rh
        d.add(Rect(0, y, label_w, rh, fillColor=WHITE, strokeColor=LGREY, strokeWidth=0.4))
        text(d, 4, y + rh / 2 - 2.5, lab, fs=6)
        for i, t in chips:
            x = gx0 + i * cw + 2
            d.add(Rect(x, y + 4, cw - 4, rh - 8, fillColor=TEAL if t == "acc" else GREEN, strokeColor=WHITE, rx=2, ry=2))
            if t:
                text(d, x + (cw - 4) / 2, y + rh / 2 - 2.5, "new", fs=5.6, color=WHITE, bold=True, anchor="middle")
    return _wrap(d, "Mockup: CPO after the change. Purple = outstanding floating slot (red border = selected), orange = fixed "
                    "customer date, grey dashed = accepted (locked), red line = Workday 1 anchor, grey columns = weekend.")


def fig_phases(W):
    H = 95
    d = Drawing(W, H)
    phases = [("P1", "Data model", LIGHT), ("P2", "Business logic + tests", LIGHT), ("P3", "Order intake UI", LPURPLE),
              ("P4", "CPO matching", LPURPLE), ("P5", "Partial acceptance", LGREEN), ("P6", "Regression + sign-off", LORANGE)]
    n = len(phases)
    gap = 8
    bw = (W - 8 - gap * (n - 1)) / n
    for i, (k, t, f) in enumerate(phases):
        x = 4 + i * (bw + gap)
        d.add(Rect(x, 40, bw, 38, fillColor=f, strokeColor=NAVY, rx=3, ry=3))
        text(d, x + bw / 2, 64, k, fs=10, bold=True, color=NAVY, anchor="middle")
        text(d, x + bw / 2, 49, t, fs=6.6, anchor="middle")
        if i < n - 1:
            arrow(d, x + bw, 59, x + bw + gap, 59)
        d.add(Polygon([x + bw / 2 - 5, 34, x + bw / 2 + 5, 34, x + bw / 2, 26], fillColor=ORANGE, strokeColor=ORANGE))
    text(d, 4, 12, "Orange marker = gate after every phase: compile, tests pass, user review. Publish to NL_Test and commit only on your request.",
         fs=6.8, color=GREY)
    return _wrap(d, "Implementation phases and review gates.")


# ------------------------------------------------------------------ interaction mockups
def _dialog(d, x, y, w, h, title):
    d.add(Rect(x + 3, y - 3, w, h, fillColor=colors.HexColor("#CCCCCC"), strokeColor=None))
    d.add(Rect(x, y, w, h, fillColor=WHITE, strokeColor=NAVY, strokeWidth=0.8))
    d.add(Rect(x, y + h - 18, w, 18, fillColor=NAVY, strokeColor=NAVY))
    text(d, x + 8, y + h - 12, title, fs=8, bold=True, color=WHITE)


def _field(d, x, y, label, value, lw=95, vw=110, hl=False):
    text(d, x, y, label, fs=6.8, color=GREY)
    d.add(Rect(x + lw, y - 3, vw, 12, fillColor=LORANGE if hl else WHITE, strokeColor=LINE))
    text(d, x + lw + 3, y, value, fs=6.8)


def _button(d, x, y, label, primary=False):
    w = len(label) * 4.2 + 14
    d.add(Rect(x, y, w, 15, fillColor=BLUE if primary else WHITE, strokeColor=BLUE, rx=2, ry=2))
    text(d, x + w / 2, y + 4.5, label, fs=6.8, color=WHITE if primary else BLUE, bold=True, anchor="middle")
    return w


def fig_quick_and_generate_dialogs(W):
    H = 235
    d = Drawing(W, H)
    w1 = W * 0.42
    _dialog(d, 4, 18, w1, 205, "New quick request")
    y = 190
    for lab, val in (("Skill", "ELECTRICIAN"), ("Number of people", "1"), ("Hours per person", "2.00"),
                     ("Deadline (Latest Date)", "20-01-2027"), ("Earliest Date", ""), ("Time window", "08:00 - 12:00")):
        _field(d, 14, y, lab, val, lw=90, vw=w1 - 115)
        y -= 18
    text(d, 14, y - 2, "No date and no resource needed.", fs=6.5, color=GREEN, bold=True)
    text(d, 14, y - 12, "Creates 1 slot, Relative Workday 1, Outstanding.", fs=6.5, color=GREY)
    _button(d, 14, 28, "OK", True)
    _button(d, 50, 28, "Cancel")

    x2 = W * 0.47
    w2 = W * 0.52
    _dialog(d, x2, 18, w2, 205, "Generate floating requests  (page 50657, Floating mode)")
    y = 190
    for lab, val, hl in (("Skill", "CARPENTER", False), ("Number of people", "2", False),
                         ("Work-Hour Template", "DAY 07-16", False), ("Mode", "Recurring weekdays", True)):
        _field(d, x2 + 10, y, lab, val, lw=95, vw=w2 - 120, hl=hl)
        y -= 18
    text(d, x2 + 10, y, "Weekdays", fs=6.8, color=GREY)
    for i, (dn, on) in enumerate((("Mo", 1), ("Tu", 0), ("We", 0), ("Th", 0), ("Fr", 1), ("Sa", 0), ("Su", 0))):
        bx = x2 + 105 + i * 19
        d.add(Rect(bx, y - 3, 16, 12, fillColor=PURPLE if on else WHITE, strokeColor=LINE))
        text(d, bx + 8, y, dn, fs=6.2, color=WHITE if on else GREY, anchor="middle", bold=bool(on))
    y -= 18
    text(d, x2 + 10, y, "Ends", fs=6.8, color=GREY)
    text(d, x2 + 105, y, "(o) End date 30-06-2027   ( ) After N times", fs=6.6)
    y -= 18
    _field(d, x2 + 10, y, "Earliest / Latest", "04-01-2027 / 30-06-2027", lw=95, vw=w2 - 120)
    y -= 18
    text(d, x2 + 10, y, "[ ] Show advanced (locks, time window, fixed date)", fs=6.6, color=GREY)
    y -= 6
    d.add(Rect(x2 + 10, y - 14, w2 - 20, 16, fillColor=LIGHT, strokeColor=LINE))
    text(d, x2 + 14, y - 9, "Preview: 2 sequences x 52 days = 104 slots (holidays skipped)", fs=6.5, color=NAVY, bold=True)
    _button(d, x2 + 10, 28, "Generate", True)
    _button(d, x2 + 64, 28, "Cancel")
    return _wrap(d, "Mockup: a simple order takes one small dialog (left); long or recurring orders use the existing generator "
                    "dialog (right). Both create individual floating slots, not Day Planning.")


def _mini_cpo(d, x, y, w, h, title, slots, selected=(), ghost=None, warn=None, accepted=(), anchor=1, note=""):
    d.add(Rect(x, y, w, h, fillColor=WHITE, strokeColor=NAVY, strokeWidth=0.8))
    d.add(Rect(x, y + h - 16, w, 16, fillColor=NAVY, strokeColor=NAVY))
    text(d, x + 5, y + h - 11, title, fs=7, bold=True, color=WHITE)
    lw = 46
    days = 9
    names = ["Fr", "Sa", "Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"]
    cw = (w - lw - 4) / days
    top = y + h - 30
    rows = ["Seq 1", "Seq 2"]
    rh = 22
    for i in range(days):
        cx = x + lw + i * cw
        we = names[i] in ("Sa", "Su")
        d.add(Rect(cx, top - rh * 2, cw, rh * 2, fillColor=WEEKEND if we else WHITE, strokeColor=LGREY, strokeWidth=0.4))
        text(d, cx + cw / 2, top + 3, names[i], fs=5.8, color=GREY, anchor="middle")
    for r, lab in enumerate(rows):
        text(d, x + 4, top - (r + 1) * rh + 8, lab, fs=6.3, bold=True)
    ax = x + lw + anchor * cw
    d.add(Line(ax, top - rh * 2 - 2, ax, top + 10, strokeColor=RED, strokeWidth=1.2))
    for (r, i) in slots:
        sx = x + lw + i * cw + 1.5
        sy = top - (r + 1) * rh + 4
        if (r, i) in accepted:
            d.add(Rect(sx, sy, cw - 3, rh - 8, fillColor=LGREY, strokeColor=GREY, strokeDashArray=[2, 1], rx=2, ry=2))
            continue
        sel = (r, i) in selected
        d.add(Rect(sx, sy, cw - 3, rh - 8, fillColor=PURPLE, strokeColor=RED if sel else PURPLE, strokeWidth=1.6 if sel else 0.5,
                   rx=2, ry=2))
        if warn and (r, i) in warn:
            d.add(Rect(sx + cw - 10, sy + rh - 14, 8, 8, fillColor=ORANGE, strokeColor=WHITE))
            text(d, sx + cw - 6, sy + rh - 12.5, "!", fs=6, bold=True, color=WHITE, anchor="middle")
    for (r, i) in (ghost or []):
        sx = x + lw + i * cw + 1.5
        sy = top - (r + 1) * rh + 4
        d.add(Rect(sx, sy, cw - 3, rh - 8, fillColor=None, strokeColor=PURPLE, strokeDashArray=[2, 2], strokeWidth=1.1, rx=2, ry=2))
    # graph strip
    gy = y + 22
    for i in range(days):
        cx = x + lw + i * cw
        if names[i] in ("Sa", "Su"):
            continue
        cap = 14
        d.add(Rect(cx + 2, gy, (cw - 6) / 2, cap, fillColor=GREEN, strokeColor=GREEN))
        req = 6
        d.add(Rect(cx + 2 + (cw - 6) / 2 + 2, gy, (cw - 6) / 2, req, fillColor=BLUE, strokeColor=BLUE))
    text(d, x + 4, gy + 4, "C / R", fs=6, color=GREY)
    for i, lines in enumerate(note.split("\n")):
        text(d, x + 4, y + 10 - i * 0, lines, fs=6.2, color=colors.black)
    return lw, cw, top, rh


def fig_cpo_storyboard(W):
    H = 330
    d = Drawing(W, H)
    pw = (W - 12) / 2
    ph = 150
    base = [(0, 0), (0, 3), (0, 4), (1, 0), (1, 3), (1, 4)]
    # 1 select
    _mini_cpo(d, 4, H - ph - 4, pw, ph, "Step 1 - Select (click, Shift+click)", base, selected=[(0, 3), (0, 4)],
              note="Shift+mousedown adds Mo+Tu of Seq 1; headers are not selectable.")
    # 2 drag
    lw, cw, top, rh = _mini_cpo(d, 8 + pw, H - ph - 4, pw, ph, "Step 2 - Drag the selection as a group",
                                [(0, 0), (1, 0), (1, 3), (1, 4)], selected=[], ghost=[(0, 5), (0, 6)],
                                note="Both slots float together; offsets kept; graph R updates live.")
    arrow(d, 8 + pw + lw + 3.5 * cw, top - rh + 17, 8 + pw + lw + 5.4 * cw, top - rh + 17, color=PURPLE, w=0.9, dash=[2, 2])
    for i in (3, 4):
        d.add(Rect(8 + pw + lw + i * cw + 1.5, top - rh + 4, cw - 3, rh - 8, fillColor=None, strokeColor=LINE, strokeDashArray=[1, 2]))
    # 3 drop with warning
    _mini_cpo(d, 4, 4, pw, ph, "Step 3 - Drop: saved once, warnings shown",
              [(0, 0), (0, 5), (0, 6), (1, 0), (1, 3), (1, 4)], warn=[(0, 6)],
              note="Th is after Latest Date: orange '!' warning; requirement kept.")
    # 4 accept
    _mini_cpo(d, 8 + pw, 4, pw, ph, "Step 4 - Accept selected -> Day Planning",
              [(0, 0), (0, 5), (0, 6), (1, 0), (1, 3), (1, 4)], accepted=[(1, 0), (1, 3), (1, 4)],
              note="Seq 2 accepted: locked here, now in the lower section.")
    return _wrap(d, "Storyboard: how the planner matches floating demand in the CPO upper section (red line = Workday 1 anchor).")


def fig_anchor_lock(W):
    H = 150
    d = Drawing(W, H)
    pw = (W - 12) / 2
    for k, (title, shift, locked) in enumerate((("Reference date locked: scroll the lower timeline only", 0, True),
                                                 ("Unlocked: move Workday 1 -> the relative pattern moves", 3, False))):
        x = 4 + k * (pw + 4)
        d.add(Rect(x, 4, pw, H - 8, fillColor=WHITE, strokeColor=NAVY))
        d.add(Rect(x, H - 22, pw, 18, fillColor=NAVY, strokeColor=NAVY))
        text(d, x + 5, H - 16, title, fs=6.8, bold=True, color=WHITE)
        cw = (pw - 10) / 12
        # upper strip
        text(d, x + 5, H - 34, "Upper (floating)  " + ("[lock ON]" if locked else "[lock OFF]"), fs=6.5, bold=True, color=PURPLE)
        for i in range(12):
            cx = x + 5 + i * cw
            d.add(Rect(cx, H - 62, cw, 22, fillColor=WEEKEND if i in (1, 2, 8, 9) else WHITE, strokeColor=LGREY, strokeWidth=0.4))
        for j, i in enumerate(((0, 3, 4) if shift == 0 else (3, 4, 5))):
            d.add(Rect(x + 5 + i * cw + 1, H - 58, cw - 2, 14, fillColor=PURPLE, strokeColor=PURPLE, rx=2, ry=2))
            text(d, x + 5 + i * cw + cw / 2, H - 54, "WD%d" % (j + 1), fs=5.6, color=WHITE, bold=True, anchor="middle")
        d.add(Rect(x + 5 + 10 * cw + 1, H - 58, cw - 2, 14, fillColor=ORANGE, strokeColor=ORANGE, rx=2, ry=2))
        text(d, x + 5 + 10.5 * cw, H - 54, "FIX", fs=5.6, color=WHITE, bold=True, anchor="middle")
        ax = x + 5 + (0 if shift == 0 else 3) * cw
        d.add(Line(ax, H - 64, ax, H - 38, strokeColor=RED, strokeWidth=1.3))
        # lower strip
        text(d, x + 5, H - 76, "Lower (actual planning)", fs=6.5, bold=True, color=GREEN)
        off = 2 if locked else 0
        for i in range(12):
            cx = x + 5 + i * cw
            d.add(Rect(cx, H - 104, cw, 22, fillColor=WHITE, strokeColor=LGREY, strokeWidth=0.4))
            if (i + off) % 3 != 1:
                d.add(Rect(cx + 1, H - 100, cw - 2, 14, fillColor=GREEN, strokeColor=WHITE, rx=2, ry=2))
        if locked:
            arrow(d, x + 5 + 9 * cw, H - 112, x + 5 + 5 * cw, H - 112, color=GREEN)
            text(d, x + 5, H - 126, "Lower section scrolls to search for room; floating pattern and Workday 1 stay put.", fs=6.2)
        else:
            arrow(d, x + 5, H - 112, x + 5 + 3 * cw, H - 112, color=RED)
            text(d, x + 5, H - 126, "Relative slots follow the anchor (weekend skipped); FIX date does not move.", fs=6.2)
        text(d, x + 5, H - 138, "The view lock never changes a customer's locked date.", fs=6.2, color=GREY)
    return _wrap(d, "Interaction: the Workday 1 reference lock lets the upper and lower sections move independently.")


def fig_drop_rules(W):
    H = 120
    d = Drawing(W, H)
    cases = [("Same skill, other sequence", "allowed - moves into Seq 1", GREEN),
             ("Empty row below the skill", "allowed - new sequence no.", GREEN),
             ("Row of another skill", "refused - skill never changes", RED),
             ("Accepted (locked) slot", "not draggable", RED)]
    bw = (W - 8 - 3 * 8) / 4
    for i, (t, r, c) in enumerate(cases):
        x = 4 + i * (bw + 8)
        d.add(Rect(x, 20, bw, 86, fillColor=WHITE, strokeColor=c, strokeWidth=1.2, rx=3, ry=3))
        text(d, x + bw / 2, 94, t, fs=6.8, bold=True, anchor="middle")
        # tiny rows
        d.add(Rect(x + 8, 60, bw - 16, 14, fillColor=LIGHT, strokeColor=LINE))
        d.add(Rect(x + 8, 42, bw - 16, 14, fillColor=LORANGE if i == 2 else LIGHT, strokeColor=LINE))
        if i == 3:
            d.add(Rect(x + 14, 62, 22, 10, fillColor=LGREY, strokeColor=GREY, strokeDashArray=[2, 1]))
        else:
            d.add(Rect(x + 14, 62, 22, 10, fillColor=PURPLE, strokeColor=PURPLE))
            arrow(d, x + 36, 66, x + bw - 30, 48, color=c)
            d.add(Rect(x + bw - 36, 44, 22, 10, fillColor=None, strokeColor=PURPLE, strokeDashArray=[2, 2]))
        text(d, x + bw / 2, 27, r, fs=6.5, color=c, bold=True, anchor="middle")
    return _wrap(d, "Drop rules when a single slot is dragged onto another row.")


def fig_acceptance_dialog(W):
    H = 215
    d = Drawing(W, H)
    w = W * 0.82
    x = (W - w) / 2
    _dialog(d, x, 10, w, 195, "Accept floating requests - review")
    text(d, x + 10, 172, "Selected: 3 slots (CARPENTER Seq 2) -> 3 Requested Day Planning lines, no resource assigned", fs=7, bold=True)
    cols = ["Slot", "Proposed", "Hours", "Check"]
    cwid = [0.22, 0.3, 0.12, 0.36]
    rows = [("Seq 2 / WD1", "Fri 08-01-27 07:00-16:00", "8.00", ("OK", GREEN)),
            ("Seq 2 / WD2", "Mon 11-01-27 07:00-16:00", "8.00", ("! Capacity short 4 h (CARPENTER)", ORANGE)),
            ("Seq 2 / WD3", "Tue 12-01-27 07:00-16:00", "8.00", ("! Outside task window (Latest Finish)", ORANGE))]
    tw = w - 20
    ty = 150
    cx = x + 10
    d.add(Rect(x + 10, ty, tw, 13, fillColor=NAVY, strokeColor=NAVY))
    for c, cwv in zip(cols, cwid):
        text(d, cx + 3, ty + 4, c, fs=6.6, color=WHITE, bold=True)
        cx += cwv * tw
    for r, row in enumerate(rows):
        y = ty - (r + 1) * 14
        d.add(Rect(x + 10, y, tw, 14, fillColor=WHITE if r % 2 == 0 else LIGHT, strokeColor=LINE, strokeWidth=0.4))
        cx = x + 10
        for k, (c, cwv) in enumerate(zip(row, cwid)):
            if k == 3:
                text(d, cx + 3, y + 4, c[0], fs=6.6, color=c[1], bold=True)
            else:
                text(d, cx + 3, y + 4, c, fs=6.6)
            cx += cwv * tw
    text(d, x + 10, 86, "Warnings do not block. Customer requirements and locks stay unchanged.", fs=6.8)
    text(d, x + 10, 75, "Errors (e.g. slot already accepted by someone else, sequence conflict) would block and nothing is saved.", fs=6.8, color=RED)
    text(d, x + 10, 60, "[x] I have reviewed the warnings", fs=6.8, bold=True)
    _button(d, x + 10, 22, "Accept 3 slots", True)
    _button(d, x + 90, 22, "Back to matching")
    return _wrap(d, "Mockup: acceptance preview - the planner sees warnings and shortages and confirms explicitly.")


def fig_sequence_list(W):
    H = 160
    d = Drawing(W, H)
    x = 4
    d.add(Rect(x, 30, 110, 22, fillColor=LIGHT, strokeColor=LINE))
    text(d, x + 6, 38, "Sequence 1  (dbl-click)", fs=6.8, bold=True)
    arrow(d, x + 112, 41, x + 150, 90, color=BLUE)
    w = W - 170
    px = 160
    _dialog(d, px, 8, w, 145, "CARPENTER - Sequence 1  (time slots)")
    cols = ["Date", "Weekday", "Week No.", "Hours", "Status"]
    cwid = [0.2, 0.22, 0.16, 0.14, 0.28]
    rows = [("8-jan-27", "Friday", "1", "8.00", "Outstanding"), ("11-jan-27", "Monday", "2", "8.00", "Outstanding"),
            ("12-jan-27", "Tuesday", "2", "8.00", "Outstanding"), ("19-jan-27", "Tuesday", "3", "4.00", "Outstanding (fixed)"),
            ("—", "—", "—", "2.00", "Unresolved (no date)")]
    tw = w - 16
    ty = 118
    d.add(Rect(px + 8, ty, tw, 13, fillColor=NAVY, strokeColor=NAVY))
    cx = px + 8
    for c, cwv in zip(cols, cwid):
        text(d, cx + 3, ty + 4, c, fs=6.6, color=WHITE, bold=True)
        cx += cwv * tw
    for r, row in enumerate(rows):
        y = ty - (r + 1) * 14
        d.add(Rect(px + 8, y, tw, 14, fillColor=WHITE if r % 2 == 0 else LIGHT, strokeColor=LINE, strokeWidth=0.4))
        cx = px + 8
        for c, cwv in zip(row, cwid):
            text(d, cx + 3, y + 4, c, fs=6.6, color=RED if "Unresolved" in c else colors.black)
            cx += cwv * tw
    text(d, px + 8, 20, "Scrollable; double-click on a slot bar itself does NOT navigate (keeps selection/drag).", fs=6.3, color=GREY)
    return _wrap(d, "Interaction: double-click the left sequence label to open its slot list (Date, Weekday, Week No.).")


def fig_before_after(W):
    H = 140
    d = Drawing(W, H)
    pw = (W - 12) / 2
    for k, (title, upper, upper_col, lower) in enumerate((
            ("BEFORE (today)", "Upper: this task's ACTUAL Day Planning", GREEN, "Drag shifts Plan Date of real lines; weekends refused"),
            ("AFTER", "Upper: FLOATING requests (not yet planned)", PURPLE, "Drag saves Proposed Date only; Accept creates real lines"))):
        x = 4 + k * (pw + 4)
        d.add(Rect(x, 4, pw, H - 8, fillColor=WHITE, strokeColor=NAVY))
        d.add(Rect(x, H - 22, pw, 18, fillColor=NAVY if k else GREY, strokeColor=NAVY))
        text(d, x + 6, H - 16, title, fs=7.5, bold=True, color=WHITE)
        d.add(Rect(x + 6, H - 56, pw - 12, 28, fillColor=LGREEN if k == 0 else LPURPLE, strokeColor=upper_col))
        text(d, x + 10, H - 40, upper, fs=6.8, bold=True)
        text(d, x + 10, H - 51, lower, fs=6.2, color=GREY)
        d.add(Rect(x + 6, H - 90, pw - 12, 28, fillColor=LIGHT, strokeColor=BLUE))
        text(d, x + 10, H - 74, "Middle: daily C/R graph per skill", fs=6.8, bold=True)
        text(d, x + 10, H - 85, "after: + 'New request' layer from floating slots" if k else "existing requests only", fs=6.2, color=GREY)
        d.add(Rect(x + 6, H - 124, pw - 12, 28, fillColor=LGREEN, strokeColor=GREEN))
        text(d, x + 10, H - 108, "Lower: other orders' actual planning", fs=6.8, bold=True)
        text(d, x + 10, H - 119, "after: incl. this task's accepted lines" if k else "unchanged", fs=6.2, color=GREY)
    return _wrap(d, "What changes in the CPO layout (decision O1).")
