"""Generates 'OptiPlan Floating Requests - User Manual (Manual Test).pdf' in this folder.

Run from anywhere:  python docs/generate_floating_requests_user_manual.py
Screenshots live in docs/manual_img/ (taken in the NL_Test sandbox, CRONUS NL, job 10000 task 1060).
All content lives in this script; edit here and re-run, never hand-edit the PDF.
"""
import os
import datetime

from reportlab.lib import colors
from reportlab.lib.enums import TA_CENTER
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.units import mm
from reportlab.platypus import (BaseDocTemplate, CondPageBreak, Frame, Image, KeepTogether, PageBreak, PageTemplate,
                                Paragraph, Spacer, Table, TableStyle)
from reportlab.platypus.tableofcontents import TableOfContents

HERE = os.path.dirname(os.path.abspath(__file__))
IMG = os.path.join(HERE, "manual_img")
OUT = os.path.join(HERE, "OptiPlan Floating Requests - User Manual (Manual Test).pdf")
TITLE = "OptiPlan - Floating Requests"
SUBTITLE = "User Manual and Manual Test Script"

PAGE_W, PAGE_H = A4
LEFT = RIGHT = 18 * mm
CONTENT_W = PAGE_W - LEFT - RIGHT
NAVY = colors.HexColor("#1F3A5F")
BLUE = colors.HexColor("#2E6DA4")
LIGHT = colors.HexColor("#EAF1F8")
LINE = colors.HexColor("#B8C7D9")
AMBER = colors.HexColor("#FFF4D6")
GREEN = colors.HexColor("#E6F4EA")
GREY = colors.HexColor("#666666")

S = {
    "title": ParagraphStyle("title", fontName="Helvetica-Bold", fontSize=26, leading=32, textColor=NAVY, alignment=TA_CENTER),
    "subtitle": ParagraphStyle("subtitle", fontName="Helvetica", fontSize=13, leading=18, textColor=BLUE, alignment=TA_CENTER),
    "meta": ParagraphStyle("meta", fontName="Helvetica", fontSize=9.5, leading=14, textColor=GREY, alignment=TA_CENTER),
    "h1": ParagraphStyle("h1", fontName="Helvetica-Bold", fontSize=16, leading=20, textColor=NAVY, spaceBefore=6, spaceAfter=8),
    "h2": ParagraphStyle("h2", fontName="Helvetica-Bold", fontSize=12, leading=16, textColor=BLUE, spaceBefore=10, spaceAfter=4),
    "body": ParagraphStyle("body", fontName="Helvetica", fontSize=9.3, leading=13, spaceAfter=4),
    "step": ParagraphStyle("step", fontName="Helvetica", fontSize=9.3, leading=13, leftIndent=16, bulletIndent=2, spaceAfter=2),
    "bullet": ParagraphStyle("bullet", fontName="Helvetica", fontSize=9.3, leading=13, leftIndent=12, bulletIndent=3, spaceAfter=2),
    "cell": ParagraphStyle("cell", fontName="Helvetica", fontSize=8.2, leading=10.4),
    "cellb": ParagraphStyle("cellb", fontName="Helvetica-Bold", fontSize=8.2, leading=10.4, textColor=colors.white),
    "caption": ParagraphStyle("caption", fontName="Helvetica-Oblique", fontSize=8.3, leading=11, textColor=GREY,
                              alignment=TA_CENTER, spaceAfter=8),
    "toc1": ParagraphStyle("toc1", fontName="Helvetica-Bold", fontSize=10, leading=15),
    "toc2": ParagraphStyle("toc2", fontName="Helvetica", fontSize=9, leading=13, leftIndent=14),
}


class Heading(Paragraph):
    def __init__(self, text, level):
        super().__init__(text, S["h1"] if level == 0 else S["h2"])
        self.level = level
        self.plain = text


class Doc(BaseDocTemplate):
    def __init__(self, fn):
        super().__init__(fn, pagesize=A4, leftMargin=LEFT, rightMargin=RIGHT, topMargin=20 * mm, bottomMargin=18 * mm,
                         title=TITLE + " - " + SUBTITLE, author="Optimizers - Daily Optimizer", subject=SUBTITLE)
        frame = Frame(self.leftMargin, self.bottomMargin, self.width, self.height, id="f")
        self.addPageTemplates([PageTemplate(id="p", frames=[frame], onPage=self._decor)])

    def _decor(self, canv, doc):
        if doc.page == 1:
            return
        canv.saveState()
        canv.setFont("Helvetica", 7.8)
        canv.setFillColor(GREY)
        canv.drawString(LEFT, PAGE_H - 12 * mm, TITLE + " - " + SUBTITLE)
        canv.drawRightString(PAGE_W - RIGHT, PAGE_H - 12 * mm, "DailyOptimizer (demolition)")
        canv.setStrokeColor(LINE)
        canv.line(LEFT, PAGE_H - 13.5 * mm, PAGE_W - RIGHT, PAGE_H - 13.5 * mm)
        canv.line(LEFT, 13 * mm, PAGE_W - RIGHT, 13 * mm)
        canv.drawRightString(PAGE_W - RIGHT, 8.5 * mm, "Page %d" % doc.page)
        canv.restoreState()

    def afterFlowable(self, fl):
        if isinstance(fl, Heading):
            key = "h%d" % id(fl)
            self.canv.bookmarkPage(key)
            self.notify("TOCEntry", (fl.level, fl.plain, self.page, key))


# ---------------------------------------------------------------- helpers
def h1(st, t):
    st.append(Heading(t, 0))


def h2(st, t):
    st.append(CondPageBreak(40 * mm))
    st.append(Heading(t, 1))


def p(st, t):
    st.append(Paragraph(t, S["body"]))


def bullets(st, items):
    for it in items:
        st.append(Paragraph(it, S["bullet"], bulletText="\u2022"))


def steps(st, items):
    for i, it in enumerate(items, 1):
        st.append(Paragraph(it, S["step"], bulletText="%d." % i))


def table(st, header, rows, widths):
    data = [[Paragraph(h, S["cellb"]) for h in header]]
    data += [[Paragraph(str(c), S["cell"]) for c in r] for r in rows]
    t = Table(data, colWidths=[w * CONTENT_W for w in widths], repeatRows=1)
    style = [("BACKGROUND", (0, 0), (-1, 0), NAVY), ("VALIGN", (0, 0), (-1, -1), "TOP"),
             ("GRID", (0, 0), (-1, -1), 0.4, LINE), ("LEFTPADDING", (0, 0), (-1, -1), 4),
             ("RIGHTPADDING", (0, 0), (-1, -1), 4), ("TOPPADDING", (0, 0), (-1, -1), 3),
             ("BOTTOMPADDING", (0, 0), (-1, -1), 3)]
    for i in range(2, len(data), 2):
        style.append(("BACKGROUND", (0, i), (-1, i), LIGHT))
    t.setStyle(TableStyle(style))
    st.append(t)
    st.append(Spacer(1, 6))


def box(st, text, bg=AMBER):
    t = Table([[Paragraph(text, S["body"])]], colWidths=[CONTENT_W])
    t.setStyle(TableStyle([("BACKGROUND", (0, 0), (-1, -1), bg), ("BOX", (0, 0), (-1, -1), 0.6, LINE),
                           ("LEFTPADDING", (0, 0), (-1, -1), 7), ("RIGHTPADDING", (0, 0), (-1, -1), 7),
                           ("TOPPADDING", (0, 0), (-1, -1), 5), ("BOTTOMPADDING", (0, 0), (-1, -1), 5)]))
    st.append(t)
    st.append(Spacer(1, 6))


def expected(st, items):
    box(st, "<b>Expected result</b><br/>" + "<br/>".join("\u2713 " + i for i in items), GREEN)


def shot(st, name, caption, width=1.0):
    path = os.path.join(IMG, name + ".png")
    img = Image(path)
    w = CONTENT_W * width
    img.drawHeight = img.imageHeight * w / img.imageWidth
    img.drawWidth = w
    t = Table([[img]], colWidths=[w])
    t.setStyle(TableStyle([("BOX", (0, 0), (-1, -1), 0.6, LINE), ("LEFTPADDING", (0, 0), (-1, -1), 0),
                           ("RIGHTPADDING", (0, 0), (-1, -1), 0), ("TOPPADDING", (0, 0), (-1, -1), 0),
                           ("BOTTOMPADDING", (0, 0), (-1, -1), 0)]))
    st.append(KeepTogether([t, Spacer(1, 3), Paragraph(caption, S["caption"])]))


# ---------------------------------------------------------------- content
def build():
    st = []
    # cover
    st.append(Spacer(1, 55 * mm))
    st.append(Paragraph(TITLE, S["title"]))
    st.append(Spacer(1, 6 * mm))
    st.append(Paragraph(SUBTITLE, S["subtitle"]))
    st.append(Spacer(1, 12 * mm))
    st.append(Paragraph("Extension: DailyOptimizer (demolition) - version 29.0.0.0<br/>"
                        "Test environment: NL_Test sandbox, company CRONUS NL<br/>"
                        "Generated %s" % datetime.date.today().strftime("%d %B %Y"), S["meta"]))
    st.append(PageBreak())

    st.append(Paragraph("Contents", S["h1"]))
    toc = TableOfContents()
    toc.levelStyles = [S["toc1"], S["toc2"]]
    st.append(toc)
    st.append(PageBreak())

    # 1
    h1(st, "1. About this manual")
    p(st, "This manual explains the new <b>Floating Requests</b> feature and gives you a script to test it by hand "
          "in Business Central. Work through chapters 3 to 6 in order. Each step says what to do and what you "
          "should see. Record the result of each test in the checklist in chapter 7.")
    p(st, "A <b>floating request</b> is demand for a skill that does not have a final date yet, for example: "
          "<i>2 electricians, 3 working days, 8 hours a day, some time before the end of the month</i>. "
          "The planner places these requests on dates in the Capacity Planning Overview, checks the capacity, "
          "and then <b>accepts</b> the slots that are ready. An accepted slot becomes a normal Requested "
          "Day Planning line. The slots that are not accepted yet stay floating.")
    box(st, "<b>Before you start</b><br/>"
            "\u2022 Use the <b>NL_Test</b> sandbox only. Never test in production.<br/>"
            "\u2022 Pick a Project Task with no important planning, or create a new one. The examples use job "
            "<b>10000</b>, task <b>1060 Punch List Walkthrough</b>, skill <b>ELEKTR</b>.<br/>"
            "\u2022 Open the task from <i>Project Task List (Project)</i> to reach the <b>Project Task Card</b> (page 50618).")

    h2(st, "1.1 Words used in this manual")
    table(st, ["Term", "Meaning"], [
        ["Floating Request", "One time slot of demand: skill, hours and optional date limits. It belongs to one Project Task."],
        ["Sequence", "One line of work for one person of one skill (Sequence 1, Sequence 2, ...). A floating slot and an "
                     "accepted Day Planning line with the same Job, Task, Skill and Sequence No. are the <b>same</b> sequence."],
        ["Relative workday (WD)", "WD 1, WD 2, ... A slot without a fixed date is placed relative to <b>Workday 1</b>."],
        ["Workday 1 (anchor)", "The date that WD 1 maps to in the overview. It is a view reference, not a customer date. "
                               "Weekends and holidays from the Work-Hour Template / Base Calendar are skipped."],
        ["Proposed Date", "The date the planner has chosen for the slot (by dragging, or from Workday 1)."],
        ["Status", "<b>Outstanding</b> (still floating) or <b>Accepted</b> (now a Day Planning line, locked)."],
        ["Floating Planning Status", "On the task: blank (no floating requests), <b>Floating</b> (none accepted), "
                                     "<b>Partially Accepted</b>, or <b>Accepted</b> (all accepted)."],
    ], [0.25, 0.75])

    # 2
    h1(st, "2. What is new on the Project Task Card")
    p(st, "The Project Task Card has three new actions, a new <b>Floating Requests</b> tab, and three new fields in "
          "the Planning tab.")
    shot(st, "card_actions", "Figure 1 - New actions in the action bar: New Quick Request, Generate Floating Requests, "
                             "Accept Selected Floating Requests.")
    table(st, ["Element", "Where", "What it does"], [
        ["New Quick Request", "Action bar", "Creates floating requests fast: skill, number of people, hours, and optional deadline / time window."],
        ["Generate Floating Requests", "Action bar", "Generator dialog for several workdays or for recurring weekdays."],
        ["Accept Selected Floating Requests", "Action bar", "Accepts the lines you selected in the Floating Requests tab (after a review)."],
        ["Capacity Planning Overview", "Action bar (existing)", "Now shows the floating slots in its upper section for matching."],
        ["Floating Requests tab", "Card body", "List of all floating requests of the task. <i>Show/Hide Advanced Columns</i> shows locks, time windows, etc."],
        ["Earliest Start Date / Latest Finish Date", "Planning tab", "Optional limits for the whole task. Placements outside them give a warning."],
        ["Floating Planning Status", "Planning tab", "Read-only. Floating / Partially Accepted / Accepted."],
    ], [0.27, 0.2, 0.53])

    # 3
    h1(st, "3. Creating floating requests")
    h2(st, "3.1 Test A - New Quick Request")
    steps(st, [
        "On the Project Task Card choose <b>New Quick Request</b>.",
        "Enter <b>Skill</b> = ELEKTR, <b>Number of people</b> = 1, <b>Required Hours</b> = 4.",
        "Optional: fill <b>Earliest Date</b> / <b>Latest Date</b> and <b>Window Start</b> / <b>Window End</b>.",
        "Choose <b>OK</b>.",
    ])
    expected(st, [
        "A message says the request(s) were created.",
        "The Floating Requests tab shows a new line: Skill ELEKTR, a new Sequence No., WD 1, 4 h, Status Outstanding.",
        "With 2 people you get 2 lines, each with its own Sequence No.",
        "Floating Planning Status = Floating (if nothing was accepted before).",
    ])
    p(st, "<b>Negative checks:</b> Required Hours = 0, or Window End before Window Start, must give an error and create nothing.")

    h2(st, "3.2 Test B - Generate Floating Requests (number of workdays)")
    steps(st, [
        "Choose <b>Generate Floating Requests</b>. The generator dialog opens with a <b>Floating Requests</b> group.",
        "Enter <b>Skill</b> = ELEKTR and <b>No. of Resources</b> = 2.",
        "Set <b>Floating Mode</b> = <i>Number of workdays</i>, <b>Number of Workdays</b> = 3, <b>Required Hours</b> = 8.",
        "Leave the dates and window empty, then choose <b>OK</b>.",
    ])
    shot(st, "generator", "Figure 2 - Generator dialog in floating mode. (In the current version the title reads "
                          "'Generate Floating Requests'.)", 0.62)
    expected(st, [
        "Message: <i>6 floating request(s) created</i> (2 people x 3 workdays).",
        "Floating Requests tab: Sequence 1 with WD 1, 2, 3 and Sequence 2 with WD 1, 2, 3, 8 h each, Status Outstanding, "
        "no Proposed Date yet.",
        "Floating Planning Status = Floating.",
    ])
    shot(st, "list_outstanding", "Figure 3 - Six outstanding floating requests and Floating Planning Status = Floating.")

    h2(st, "3.3 Test C - Generate Floating Requests (recurring weekdays)")
    steps(st, [
        "Choose <b>Generate Floating Requests</b> again.",
        "Set <b>Floating Mode</b> = <i>Recurring weekdays</i>. Select the weekdays (for example Monday and Thursday).",
        "Give <b>either</b> a <b>To Date</b> <b>or</b> a <b>Number of Occurrences</b> (for example 4). Choose OK.",
    ])
    expected(st, [
        "One slot is created per selected weekday until the To Date or the number of occurrences is reached.",
        "These slots have a fixed requested date (they do not move with Workday 1).",
        "Giving both (or neither) gives the error <i>Enter either a To Date or a Number of Occurrences, not both and "
        "not neither.</i>",
    ])

    # 4
    h1(st, "4. Matching in the Capacity Planning Overview")
    p(st, "Choose <b>Capacity Planning Overview</b> on the Project Task Card. The page has three parts:")
    bullets(st, [
        "<b>Floating requests</b> (upper part): the task's floating slots, grouped Total order > Skill > Sequence. "
        "Weekends and holidays are tinted pink. Accepted slots show a lock icon and are grey.",
        "<b>Capacity vs. request</b> (graph): per day, C = capacity and R = existing requests. The hatched block on top "
        "of R is the <b>new request</b> (the floating hours placed on that day). The +16h line under a day is the "
        "floating amount.",
        "<b>Current planning</b> (lower part, collapsed): the real Day Planning lines, including the accepted ones.",
    ])
    shot(st, "cpo_overview", "Figure 4 - Capacity Planning Overview with two floating sequences on 22-24 Dec. "
                             "Workday 1 = 22-dec-26 (red box) and the WD1 marker on the date header.")

    h2(st, "4.1 Test D - Workday 1 and Lock reference")
    steps(st, [
        "Check the red box <b>Workday 1 = &lt;date&gt;</b>. It is the first working day on or after the anchor.",
        "Enter another date in <b>Move Workday 1 to</b> and choose <b>Set</b>.",
        "Choose <b>Lock reference</b>, then scroll the lower parts horizontally.",
    ])
    expected(st, [
        "After <b>Set</b>, all slots without a fixed date move with Workday 1; weekends and holidays are skipped "
        "(WD 1-3 never land on a Saturday or Sunday).",
        "Slots with a fixed or locked date do not move.",
        "If you pick a non-working day, Workday 1 becomes the next working day and the box shows that date.",
        "With <i>Reference locked</i> the floating part keeps its position while the lower parts scroll.",
    ])

    h2(st, "4.2 Test E - Select and drag slots")
    steps(st, [
        "Click one slot bar: only that slot is selected (blue outline). The header shows <i>1 time slot selected</i>.",
        "Hold <b>Shift</b> and drag over several slots to add them to the selection.",
        "Or tick the checkbox in front of a <b>Sequence</b>, a <b>Skill</b> or <b>Total order</b> to select everything below it.",
        "Drag one of the selected bars to another date and release it.",
        "<b>Clear selection</b> removes the selection.",
    ])
    shot(st, "after_drag", "Figure 5 - Sequence 1 selected and dragged from 22 Dec to 28 Dec. All three slots moved "
                           "together and kept their spacing; the new-request block in the graph moved with them.")
    expected(st, [
        "The whole selection moves together and keeps the gaps between its slots.",
        "The graph (R and the hatched new-request block) updates while you drag.",
        "After release the placement is saved. Close and reopen the overview: the slots stay on the new dates, and "
        "the Proposed Date column in the Floating Requests tab shows the new dates.",
        "Accepted (locked) slots cannot be selected or dragged.",
        "Dropping a single slot on the <i>+ New sequence</i> row moves it to a new free sequence number. "
        "Dropping it on another sequence of the same skill moves it there.",
    ])

    h2(st, "4.3 Test F - Tooltip, sequence list and day details")
    steps(st, [
        "Point at a slot bar and wait a moment.",
        "Double-click a <b>Sequence</b> label in the upper part.",
        "Double-click a day in the graph.",
    ])
    expected(st, [
        "A tooltip shows the slot: sequence, workday, proposed date and hours, limits and any warnings.",
        "The sequence list opens with each slot's Date, Weekday and Week No. (date format like 22-dec-26).",
        "The day double-click opens the existing <i>Requested vs Capacity Daily</i> details for that date.",
        "Double-clicking a slot bar itself does nothing.",
    ])

    # 5
    h1(st, "5. Accepting floating requests")
    h2(st, "5.1 Test G - Accept from the overview")
    steps(st, [
        "In the overview, tick <b>Sequence 2</b> (or select the slots you want).",
        "Choose <b>Accept selected (3)</b> in the top right corner.",
        "The review dialog <b>Accept floating requests - review</b> opens. Read every line.",
        "Tick <b>I have reviewed the warnings</b>. The <b>Accept 3 slots</b> button becomes active.",
        "Choose <b>Accept 3 slots</b>.",
    ])
    shot(st, "review_dialog", "Figure 6 - Review dialog: each slot shows its proposed date and a check result. "
                              "Capacity shortages are estimates and do not block.", 0.75)
    p(st, "The review dialog shows two kinds of messages:")
    table(st, ["Kind", "Colour", "Examples", "Effect"], [
        ["Error", "Red, with \u2717", "No proposed date; slot already accepted; sequence already has a Day Planning line on "
                                      "that date; changed by another user since you loaded it.", "Blocks. Nothing is saved."],
        ["Warning", "Orange, with !", "Capacity short on a day; date outside Earliest/Latest; locked date or time not met; "
                                      "outstanding requests without a date; Max Duration exceeded.", "Does not block. You confirm with the checkbox."],
    ], [0.12, 0.14, 0.52, 0.22])
    shot(st, "review_errors", "Figure 7 - Example of blocking errors (red). Accept stays disabled; choose "
                              "Back to matching and fix the slots first.", 0.75)
    expected(st, [
        "Message in the overview: <i>3 time slots accepted as Requested Day Planning lines</i>.",
        "Sequence 2 slots now show a lock icon and are grey; they cannot be dragged.",
        "The Accept button and the selection are reset.",
    ])
    shot(st, "after_accept", "Figure 8 - After acceptance: Sequence 2 is locked, Sequence 1 is still floating.")

    h2(st, "5.2 Test H - Check the result on the task")
    steps(st, [
        "Close the overview and refresh the Project Task Card.",
        "Look at the <b>Floating Requests</b> tab, the <b>Day Planning Sequence</b> part and the Planning tab.",
        "Open <b>Day plannings</b> for the task, filtered on the job and task, sorted by Plan Date.",
    ])
    shot(st, "list_after", "Figure 9 - Floating Requests after acceptance: Sequence 2 Accepted on 22-24 Dec, "
                           "Sequence 1 still Outstanding with its new proposed dates.")
    expected(st, [
        "Accepted lines show Status <b>Accepted</b>. Outstanding lines keep their proposed dates.",
        "Floating Planning Status = <b>Partially Accepted</b> (it becomes <b>Accepted</b> when every slot is accepted).",
        "Day plannings shows one Requested line per accepted slot: same Skill and Sequence No., the proposed date, the "
        "required hours, <b>no resource assigned</b>.",
        "The Day Planning Sequence part shows the new lines on their dates.",
        "Visual Bar End Date is extended if the accepted work is later than the old end date.",
    ])

    h2(st, "5.3 Test I - Accept from the Project Task Card")
    steps(st, [
        "In the Floating Requests tab select one or more Outstanding lines that have a Proposed Date.",
        "Choose <b>Accept Selected Floating Requests</b>.",
    ])
    expected(st, [
        "A review with the same checks is shown before anything is saved.",
        "After confirmation the lines become Accepted, exactly as in Test G.",
    ])

    # 6
    h1(st, "6. Rules and negative tests")
    table(st, ["#", "Try this", "Expected"], [
        ["N1", "Change Required Hours or Skill on an <b>Accepted</b> floating request.",
         "Error: <i>Floating Request ... is accepted and can no longer be changed.</i>"],
        ["N2", "Delete an Accepted floating request.", "Error: <i>... is accepted and cannot be deleted.</i>"],
        ["N3", "Drag an accepted (locked) slot in the overview.", "Nothing happens; it cannot be selected."],
        ["N4", "Accept a slot whose Sequence No. already has a Day Planning line on the same date.",
         "Blocking error: <i>Sequence x of skill y already has a Day Planning line on ... Move the slot to another sequence.</i>"],
        ["N5", "Select two slots of the same sequence on the same date and accept.", "Blocking error: two selected slots share the sequence."],
        ["N6", "Set task Latest Finish Date to a date before the proposed slots, then open the review.",
         "Warning that the last work is after the Latest Finish Date. Acceptance is still possible."],
        ["N7", "Give a request Earliest Date after its Latest Date.", "Warning that the date restrictions cannot all be met."],
        ["N8", "Open the overview in two browser tabs, move a slot in one, accept it in the other.",
         "Error: the request was changed since you loaded it. Reload and try again."],
        ["N9", "Accept with the review dialog's checkbox not ticked.", "The Accept button stays disabled."],
        ["N10", "Open the Dashboard (page 50724) and the existing Day Planning sequence tools.",
         "They work as before. No floating slots appear outside the overview of the task."],
    ], [0.06, 0.44, 0.5])

    h2(st, "6.1 Known limits of this version")
    bullets(st, [
        "Deleting or splitting an accepted Day Planning line does <b>not</b> put the floating request back to Outstanding. "
        "The link stays, and the floating request stays Accepted.",
        "Capacity in the review is an estimate per skill. It is not allocated across skills.",
        "Floating requests have no API page in this version.",
        "Acceptance creates Requested lines only. Resources are assigned later with the existing tools.",
    ])

    # 7
    h1(st, "7. Test checklist")
    p(st, "Tick Pass or Fail and write a short note (record no., message text, screenshot name) for every Fail.")
    rows = [
        ["A", "New Quick Request creates outstanding lines"],
        ["B", "Generator - number of workdays"],
        ["C", "Generator - recurring weekdays"],
        ["D", "Workday 1 / Set / Lock reference"],
        ["E", "Select and drag (single, Shift, checkbox, new sequence)"],
        ["F", "Tooltip, sequence list and day details"],
        ["G", "Accept from the overview (review, warnings, accept)"],
        ["H", "Result on task: status, Day Planning lines, Visual Bar"],
        ["I", "Accept from the Project Task Card"],
    ] + [["N%d" % i, "Negative test N%d" % i] for i in range(1, 11)]
    table(st, ["Test", "Description", "Pass", "Fail", "Notes"], [r + ["\u2610", "\u2610", ""] for r in rows],
          [0.07, 0.45, 0.07, 0.07, 0.34])
    box(st, "When you report a problem, include the Project No. and Task No., what you did, the exact message, and a "
            "screenshot. For a BC error use <i>Copy error details</i> in the error dialog and paste it in the report.")
    return st


def main():
    doc = Doc(OUT)
    doc.multiBuild(build())
    print("Written:", OUT)


if __name__ == "__main__":
    main()
