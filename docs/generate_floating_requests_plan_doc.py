"""Generates 'OptiPlan Floating Requests - Implementation Plan.pdf' in this folder.

Run from anywhere:  python docs/generate_floating_requests_plan_doc.py
Source spec: OptiPlan_Floating_Requests_AI_Implementation.md. All content lives in this script;
edit here and re-run, never hand-edit the PDF.
"""
import os
import datetime

from reportlab.lib import colors
from reportlab.lib.enums import TA_CENTER
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.units import mm
from reportlab.platypus import (CondPageBreak, BaseDocTemplate, Frame, KeepTogether, PageBreak, PageTemplate, Paragraph,
                                Spacer, Table, TableStyle)
from reportlab.platypus.tableofcontents import TableOfContents

import floating_plan_figures as F

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "OptiPlan Floating Requests - Implementation Plan.pdf")
TITLE = "OptiPlan - Floating Requests & Partial Acceptance"
SUBTITLE = "Implementation Plan (for review before build and deployment)"

PAGE_W, PAGE_H = A4
LEFT = RIGHT = 18 * mm
CONTENT_W = PAGE_W - LEFT - RIGHT
NAVY = colors.HexColor("#1F3A5F")
BLUE = colors.HexColor("#2E6DA4")
LIGHT = colors.HexColor("#EAF1F8")
LINE = colors.HexColor("#B8C7D9")
AMBER = colors.HexColor("#FFF4D6")
GREY = colors.HexColor("#666666")

S = {
    "title": ParagraphStyle("title", fontName="Helvetica-Bold", fontSize=26, leading=32, textColor=NAVY, alignment=TA_CENTER),
    "subtitle": ParagraphStyle("subtitle", fontName="Helvetica", fontSize=13, leading=18, textColor=BLUE, alignment=TA_CENTER),
    "meta": ParagraphStyle("meta", fontName="Helvetica", fontSize=9.5, leading=14, textColor=GREY, alignment=TA_CENTER),
    "h1": ParagraphStyle("h1", fontName="Helvetica-Bold", fontSize=16, leading=20, textColor=NAVY, spaceBefore=6, spaceAfter=8),
    "h2": ParagraphStyle("h2", fontName="Helvetica-Bold", fontSize=12, leading=16, textColor=BLUE, spaceBefore=10, spaceAfter=4),
    "h3": ParagraphStyle("h3", fontName="Helvetica-Bold", fontSize=10, leading=13, textColor=NAVY, spaceBefore=6, spaceAfter=2),
    "body": ParagraphStyle("body", fontName="Helvetica", fontSize=9.3, leading=13, spaceAfter=4),
    "bullet": ParagraphStyle("bullet", fontName="Helvetica", fontSize=9.3, leading=13, leftIndent=12, bulletIndent=3, spaceAfter=2),
    "bullet2": ParagraphStyle("bullet2", fontName="Helvetica", fontSize=9, leading=12.5, leftIndent=24, bulletIndent=15, spaceAfter=1),
    "cell": ParagraphStyle("cell", fontName="Helvetica", fontSize=8.2, leading=10.4),
    "cellb": ParagraphStyle("cellb", fontName="Helvetica-Bold", fontSize=8.2, leading=10.4, textColor=colors.white),
    "note": ParagraphStyle("note", fontName="Helvetica-Oblique", fontSize=8.8, leading=12, textColor=GREY, spaceAfter=4),
    "toc1": ParagraphStyle("toc1", fontName="Helvetica-Bold", fontSize=10, leading=15, leftIndent=0),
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
                         title=TITLE, author="Optimizers - Daily Optimizer", subject=SUBTITLE)
        frame = Frame(self.leftMargin, self.bottomMargin, self.width, self.height, id="f")
        self.addPageTemplates([PageTemplate(id="p", frames=[frame], onPage=self._decor)])

    def _decor(self, canv, doc):
        if doc.page == 1:
            return
        canv.saveState()
        canv.setFont("Helvetica", 7.8)
        canv.setFillColor(GREY)
        canv.drawString(LEFT, PAGE_H - 12 * mm, TITLE)
        canv.drawRightString(PAGE_W - RIGHT, PAGE_H - 12 * mm, "DailyOptimizer (demolition) - DRAFT for review")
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
    st.append(Heading(t, 1))


def h3(st, t):
    st.append(Paragraph(t, S["h3"]))


def p(st, t, style="body"):
    st.append(Paragraph(t, S[style]))


def bullets(st, items, style="bullet"):
    for it in items:
        if isinstance(it, (list, tuple)):
            bullets(st, it, "bullet2")
        else:
            st.append(Paragraph(it, S[style], bulletText="-" if style == "bullet2" else "\u2022"))


def table(st, header, rows, widths, zebra=True, highlight_col=None):
    data = [[Paragraph(h, S["cellb"]) for h in header]]
    for r in rows:
        data.append([Paragraph(str(c), S["cell"]) for c in r])
    t = Table(data, colWidths=[w * CONTENT_W for w in widths], repeatRows=1)
    style = [
        ("BACKGROUND", (0, 0), (-1, 0), NAVY),
        ("VALIGN", (0, 0), (-1, -1), "TOP"),
        ("GRID", (0, 0), (-1, -1), 0.4, LINE),
        ("LEFTPADDING", (0, 0), (-1, -1), 4),
        ("RIGHTPADDING", (0, 0), (-1, -1), 4),
        ("TOPPADDING", (0, 0), (-1, -1), 3),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 3),
    ]
    if zebra:
        for i in range(1, len(data)):
            if i % 2 == 0:
                style.append(("BACKGROUND", (0, i), (-1, i), LIGHT))
    t.setStyle(TableStyle(style))
    st.append(t)
    st.append(Spacer(1, 6))


def callout(st, text, bg=AMBER):
    t = Table([[Paragraph(text, S["body"])]], colWidths=[CONTENT_W])
    t.setStyle(TableStyle([("BACKGROUND", (0, 0), (-1, -1), bg), ("BOX", (0, 0), (-1, -1), 0.6, LINE),
                           ("LEFTPADDING", (0, 0), (-1, -1), 7), ("RIGHTPADDING", (0, 0), (-1, -1), 7),
                           ("TOPPADDING", (0, 0), (-1, -1), 5), ("BOTTOMPADDING", (0, 0), (-1, -1), 5)]))
    st.append(t)
    st.append(Spacer(1, 6))


# ---------------------------------------------------------------- content
def cover(st):
    st.append(Spacer(1, 50 * mm))
    st.append(Paragraph("OptiPlan", S["title"]))
    st.append(Spacer(1, 4 * mm))
    st.append(Paragraph("Floating Requests &amp; Partial Acceptance", S["title"]))
    st.append(Spacer(1, 8 * mm))
    st.append(Paragraph(SUBTITLE, S["subtitle"]))
    st.append(Spacer(1, 30 * mm))
    st.append(Paragraph("Extension: DailyOptimizer (repository <i>demolition</i>), branch dev_ah, app 29.0.0.0", S["meta"]))
    st.append(Paragraph("Source specification: OptiPlan_Floating_Requests_AI_Implementation.md", S["meta"]))
    st.append(Paragraph("Document date: %s - Status: DRAFT, nothing implemented yet" % datetime.date.today().strftime("%d %B %Y"), S["meta"]))
    st.append(Spacer(1, 25 * mm))
    callout(st, "<b>Purpose.</b> This document maps every requirement of the specification onto the existing OptiPlan "
                "objects, proposes the exact new and changed AL/JS objects, defines the implementation phases and tests, "
                "and lists the business decisions that must be confirmed <b>before</b> any code is written or deployed to "
                "Business Central. Object IDs are proposals and will be re-verified against the repository at build time.",
            bg=LIGHT)
    st.append(PageBreak())


def toc(st):
    st.append(Paragraph("Contents", S["h1"]))
    t = TableOfContents()
    t.levelStyles = [S["toc1"], S["toc2"]]
    st.append(t)
    st.append(PageBreak())


def sec1(st):
    h1(st, "1. Summary and scope")
    p(st, "Incoming orders range from a two-hour job to multi-month projects. The planner must find out <b>when</b> the "
          "requested work can be done before committing it to actual Day Planning. The specification introduces "
          "<b>Floating Requests</b>: time slots with a skill, an amount of work and a relative position, without a "
          "required actual date. The planner positions them in the Capacity Planning Overview (CPO) against real "
          "capacity and then <b>accepts</b> all or part of them, which creates dated <i>Requested</i> Day Planning lines.")
    h2(st, "1.1 What will be built")
    bullets(st, [
        "A persistent <b>Floating Request</b> table (one record per individual time slot) under the existing Job Task.",
        "AL service codeunits for generation, relative-workday mapping, proposed-placement persistence, constraint "
        "warnings and transactional (partial) acceptance.",
        "Order intake on the Opti Job Task Card (page 50618): quick entry for small requests, a generator for long "
        "or recurring requests.",
        "CPO (page 50722) upper section showing outstanding floating demand with skill/sequence/slot selection, group "
        "drag, a locked reference date (Workday 1) and a 'new request' layer in the daily capacity graph.",
        "Acceptance of selected slots, sequences, skills or the whole task into Day Planning as Requested lines "
        "(no resource assignment), with duplicate prevention and full rollback on failure.",
        "Automated AL tests for every scenario in the specification, plus Playwright steps for JS-only behaviour.",
    ])
    h2(st, "1.2 Terminology mapping")
    table(st, ["Spec term", "OptiPlan representation"], [
        ["Project Task", "Standard table <b>Job Task</b> + tableext 50605 'Job Task ext'. Remains the single parent."],
        ["Floating Request / Time Slot", "New table <b>Floating Request</b> - one row = one slot for one person."],
        ["Sequence", "Same identity as Day Planning: (Job No., Job Task No., Skill, Sequence No.)."],
        ["Proposed placement", "Proposed Date / Start / End / Hours on the Floating Request row."],
        ["Accepted placement", "A Day Planning (table 50610) line with Requested times and no assigned resource, "
                               "linked through the new field 'Floating Request Entry No.'."],
        ["Capacity", "Existing Res. Capacity Entry based calculations (codeunits 50608/50662, CPO_BuildDailyCapacityArray)."],
        ["Task constraints", "Existing 'Planning Constraint Type/Date', 'Max Duration (Days)' + new Earliest Start / Latest Finish."],
    ], [0.27, 0.73])
    h2(st, "1.3 What stays unchanged")
    bullets(st, [
        "Commercial / Order Intake status, Plan Status, Data Owner and approval statuses are never changed by floating "
        "operations or acceptance.",
        "No resource is assigned at intake or acceptance; assignment keeps using the existing assignment functions.",
        "Visual Bar Start/End dates are never touched by creating or moving floating demand (see O3 for acceptance).",
        "Existing actual Day Planning rescheduling (Task Scheduler, Gantt, Request Assignment, Day Planning Sequence) is "
        "unchanged and remains the way to move accepted work.",
        "Existing API pages and their JSON field names are not altered (third-party integrations).",
        "No new extension dependencies, no app.json version bump, no change of app ID.",
    ])


def sec2(st):
    h1(st, "2. Existing-object inventory (verified in the repository)")
    p(st, "The specification requires reusing the existing architecture. The following objects were inspected and will "
          "be reused or extended. Names and IDs below are taken from the current dev_ah branch.")
    table(st, ["Spec concept", "Existing object(s)", "Relevant facts found", "Plan"], [
        ["Project Task", "Job Task + tableext 50605", "Constraint Type (enum 50617: ASAP, ALAP, SNET, SNLT, FNET, FNLT, MSO, MFO), "
         "Constraint Date, Max Duration, Constraint Calc. Start/End, VisualBarStartDate/EndDate, Work Hour Template, Duration "
         "(inclusive: End - Start + 1).", "Parent of floating data; add 2 date fields + FlowFields."],
        ["Actual time slot", "Table 50610 Day Planning", "PK Job No., Job Task No., Day Line No. Fields Skill, Sequence No., Plan "
         "Date, Start/End Time Requested, Idle Minutes Requested, Requested Hours, Order Intake No., Data Owner. Obsolete field "
         "'Day No.' (10) still exists.", "Target of acceptance; add source link field."],
        ["Sequence identity", "Codeunit 50695 Day Planning Sequence Mgt.", "CalcSequence keeps Sequence No. unique per "
         "(Job, Task, Skill, Plan Date) and renumbers on conflict; FindFreeSequenceNoForRange; InsertSequenceLine computes "
         "Requested Hours directly (no resource); ExtendJobTaskPlannedPeriod widens the Visual Bar.", "Reuse; expose a public "
         "InsertRequestedSlot."],
        ["Working calendar", "Codeunit 50610 Day Plannings Mgt.", "IsActiveWorkDay / ClassifyDate combine Work-Hour Template "
         "weekdays with Base Calendar holidays.", "Relative workday mapping."],
        ["Generator dialog", "Page 50657 Generate Pre DayPlannings, temp table 50609, enums 50608/50609", "StandardDialog with "
         "No. of Resources, Skill, Start/End Date, Recurrence, weekdays Mon-Sun, Work-Hour Template, Base Calendar, Skip "
         "Non-Working Days. No live callers today.", "Reuse as floating generator."],
        ["Sequence UI", "Pages 50711/50712 + DHXDayPlanningSequenceAddin", "Tooltip and hover conventions, sequence generator on "
         "the Job Task Card.", "Tooltip style for CPO sequences."],
        ["CPO", "Page 50722, DHXCapacityPlanningOverviewAddin, capacityPlanningOverview.js (190 KB), demand-hierarchy.js, "
         "sequence-details.js, codeunit 50604 CPO_* procedures", "Section 2 currently shows this task's ACTUAL Day Planning; "
         "PersistReschedule shifts Plan Date; weekends are refused; demand-hierarchy already implements skill/sequence/slot "
         "selection; sequence-details lists Date/Weekday/Week.", "Extend: section 2 becomes floating."],
        ["Daily drill-down", "Page 50681 Requested vs Capacity Daily", "SetAnchorDate(PlanDate) already called from the CPO "
         "OnOpenRequestedVsCapacityDaily trigger.", "Keep as is."],
        ["Capacity per skill", "Codeunits 50608, 50662; queries 50713, 50715", "Per-skill capacity counts a multi-skilled "
         "resource in each skill (potential capacity).", "Reuse; label honestly."],
        ["Mutation logging", "Codeunit 50627 + table 50607", "DB-trigger logging for tables registered in API Record Exposed.",
         "Optional registration (O8)."],
        ["Order intake", "Tables 50604/50608 Order Intake Header/Line; Day Planning.'Order Intake No.'", "Order Intake No. "
         "identifies an intake batch.", "Copied to floating rows."],
        ["Tests", "test/*.Test.Codeunit.al", "Existing convention e.g. DayPlanningSequenceNo.Test.", "New test codeunits."],
    ], [0.13, 0.2, 0.45, 0.22])


def sec3(st):
    h1(st, "3. Data model")
    callout(st, "Proposed IDs (free in src at the time of writing): table 50623 Floating Request, table 50624 Floating Request "
                "Warning (temporary), enums 50622 / 50629, codeunits 50618 / 50619 / 50620, pages 50638 / 50666, query 50610. "
                "IDs are re-checked against all object types before implementation.")
    h2(st, "3.1 New table 50623 'Floating Request'")
    p(st, "One record per individual requested time slot. Identity is immutable and independent of position, date or "
          "sequence membership.")
    st.extend(F.fig_data_model(CONTENT_W))
    table(st, ["Group", "Field (type)", "Rules"], [
        ["Identity", "Entry No. (Integer, AutoIncrement, PK); SystemId", "Never changes; survives moves and sequence transfers."],
        ["Parent", "Job No. (Code20), Job Task No. (Code20)", "TableRelation Job / Job Task; NotBlank."],
        ["Demand", "Skill (Code20, TR Skill Code), Required Hours (Decimal), Idle Minutes (Integer), Description (Text100)",
         "Required Hours &gt; 0 = demand quantity, never derived from the time window."],
        ["Sequence", "Sequence No. (Integer)", "Same composite identity as Day Planning (Job, Task, Skill, Sequence No.)."],
        ["Intake batch", "Order Intake No. (Code20)", "Optional; copied to Day Planning on acceptance."],
        ["Relative position", "Relative Workday No. (Integer)", "1 = first workday of the pattern; 0 = no relative position. "
         "New name on purpose; the obsolete Day Planning 'Day No.' is not reused."],
        ["Date requirements", "Requested Date, Date Locked (Boolean), Earliest Date, Latest Date", "0D = no restriction. "
         "Both bounds may coexist; either may be absent."],
        ["Time requirements", "Requested Start Time, Requested End Time, Start Time Locked, End Time Locked", "0T = unset "
         "(same convention as Day Planning); midnight 000000T is a valid, distinct value."],
        ["Time window", "Window Start Time, Window End Time", "Fixed customer restriction; never moved by dragging."],
        ["Proposed placement", "Proposed Date, Proposed Start Time, Proposed End Time, Proposed Hours", "Planner's tentative "
         "placement; never overwrites the requirement fields."],
        ["Acceptance", "Status (enum Outstanding/Accepted), Accepted Day Line No., Accepted At (DateTime), Accepted By (Code50)",
         "Written only by the acceptance codeunit inside the same transaction as the Day Planning insert."],
        ["Concurrency", "Version No. (Integer)", "Incremented in OnModify; the UI sends the version it saw, stale updates are rejected."],
        ["Restriction (O7)", "Requested Resource No. (Code20)", "Optional same/named-person restriction for later assignment, "
         "never an assignment."],
    ], [0.15, 0.37, 0.48])
    h3(st, "Keys")
    bullets(st, [
        "PK: Entry No. (clustered).",
        "Task: Job No., Job Task No., Skill, Sequence No., Relative Workday No. (hierarchy and generation).",
        "Outstanding: Status, Job No., Job Task No. (status FlowFields and outstanding queries).",
        "Overlay: Status, Proposed Date, Skill - SumIndexFields Required Hours (CPO daily 'new request' layer).",
    ])
    h3(st, "Structural validation (errors - data integrity)")
    bullets(st, [
        "Missing Job/Job Task/Skill, Skill not in Skill Codes, Required Hours &lt;= 0.",
        "Requested/Proposed End Time not after Start Time; Window End not after Window Start.",
        "Modification of an Accepted row's requirement or proposed fields (accepted slots are fixed points).",
        "Deletion of an Accepted row (link must be preserved).",
    ])
    p(st, "Conflicting customer constraints (for example Earliest Date after Latest Date, or a locked date outside the window) "
          "are <b>warnings</b>, not structural errors: the record is stored as entered and the conflict is shown.")

    h2(st, "3.2 Changes to existing tables")
    table(st, ["Object", "Change", "Reason"], [
        ["Table 50610 Day Planning", "New field 'Floating Request Entry No.' (Integer) + key (Floating Request Entry No.).",
         "Trace each actual Requested line to its source; prevent duplicates; allow future reversal. Not added to API pages."],
        ["Tableext 50605 Job Task", "New 'Earliest Start Date', 'Latest Finish Date' (Date).", "Task-level date window that "
         "coexists with Planning Constraint Type/Date and Max Duration."],
        ["Tableext 50605 Job Task", "FlowFields 'Floating Outstanding Count', 'Floating Accepted Count' (Count of Floating Request "
         "by Status).", "Derive planning status without a stored status that can drift."],
        ["Tableext 50605 Job Task", "Procedure GetFloatingPlanningStatus(): enum 'Floating Planning Status'.", "Blank (no floating "
         "history) / Floating / Partially Accepted / Accepted. Derived only from floating records."],
        ["Temp table 50609 Pre DayPlanning Request Buf.", "Fields: Target, Number of Workdays, Number of Occurrences, Earliest/Latest "
         "Date, Window Start/End, Start/End Time Locked, Date Locked, Required Hours per slot.", "Reuse the existing generator "
         "dialog for floating generation."],
        ["Permission set 50600 Demolition", "RIMD on Floating Request; X on new codeunits/pages.", "Follow existing permission pattern."],
    ], [0.24, 0.43, 0.33])
    h2(st, "3.3 New enums and buffer")
    table(st, ["Object", "Values / fields"], [
        ["Enum 50622 'Floating Request Status'", "Outstanding (0), Accepted (1). Extensible = true for later reversal states."],
        ["Enum 50629 'Floating Planning Status'", "' ' (none), Floating, Partially Accepted, Accepted."],
        ["Table 50624 'Floating Request Warning' (TableType = Temporary)", "Entry No., Floating Request Entry No., Job No., Job Task No., "
         "Severity (Warning/Error), Code (e.g. DATE_WINDOW, TIME_WINDOW, LOCK_DATE, LOCK_TIME, MAX_DURATION, TASK_CONSTRAINT, "
         "UNRESOLVED, CAPACITY, SEQ_CONFLICT), Message (Text250)."],
    ], [0.38, 0.62])
    h2(st, "3.4 Planning status derivation")
    table(st, ["Outstanding count", "Accepted count", "Status"], [
        ["0", "0", "' ' - task has no floating demand history (not an accepted floating order)."],
        ["&gt; 0", "0", "Floating"],
        ["&gt; 0", "&gt; 0", "Partially Accepted"],
        ["0", "&gt; 0", "Accepted"],
    ], [0.2, 0.2, 0.6])
    st.extend(F.fig_status(CONTENT_W))
    p(st, "Existing Day Planning lines that did not come from a floating request do not count, so a new intake on an existing "
          "project is never shown as (partially) accepted by unrelated work.")


def sec4(st):
    h1(st, "4. Business logic (AL service codeunits)")
    p(st, "All authoritative generation, validation and acceptance runs in AL. JavaScript only previews, requests actions and "
          "redraws from server data.")
    h2(st, "4.1 Codeunit 50618 'Floating Request Mgt.'")
    table(st, ["Procedure", "Behaviour"], [
        ["QuickCreate(JobNo, TaskNo, Skill, NoOfPeople, Hours, EarliestDate, LatestDate, WindowStart, WindowEnd)",
         "Creates NoOfPeople slots, each in its own sequence (one person per sequence, as in Day Planning), Relative Workday 1, "
         "no date, no resource. Hours and idle minutes default from the Work-Hour Template."],
        ["GenerateMultiDay(Request buffer)", "Number of workdays x number of people; workdays 1..N per sequence; working-time "
         "pattern from the template; optional weekday selection."],
        ["GenerateRecurring(Request buffer)", "Selected weekdays (e.g. Mon + Fri) until an absolute End Date <b>or</b> for a fixed "
         "number of occurrences; the dialog requires exactly one of the two. Creates dated (Requested Date) slots."],
        ["MapRelativeWorkday(Anchor, N, TemplateCode): Date", "Walks forward from the anchor counting days where "
         "IsActiveWorkDay is true. Example: anchor Fri 08-01-2027, Mon-Fri: 1 = Fri 08-01, 2 = Mon 11-01, 3 = Tue 12-01."],
        ["ApplyAnchor(JobNo, TaskNo, Anchor, Scope)", "Sets Proposed Date for relative outstanding slots; Date Locked slots keep "
         "their Requested Date; accepted slots are skipped."],
        ["SaveProposedPlacements(PayloadJson)", "Batch from the CPO: {id, version, proposedDate, start, end, toSequenceNo}. Checks "
         "version, status and structure for all rows first, then writes all rows; one transaction; never changes requirements or locks."],
        ["MoveToSequence(Ids, TargetSequenceNo)", "Only within the same Job Task and Skill; 0 = new sequence using the next free "
         "number across BOTH Floating Request and Day Planning. The skill is never changed."],
        ["GetOutstanding(JobNo, TaskNo, var FloatingRequest)", "Filtered on Outstanding key; used by CPO payload and acceptance."],
    ], [0.38, 0.62])
    st.extend(F.fig_workday_mapping(CONTENT_W))
    h2(st, "4.2 Codeunit 50619 'Floating Request Validation'")
    h3(st, "Effective window (hierarchy: lower levels can only narrow)")
    bullets(st, [
        "Effective earliest date = latest of: task Earliest Start Date, SNET/MSO constraint date, slot Earliest Date, slot "
        "Locked Date.",
        "Effective latest date = earliest of: task Latest Finish Date, FNLT/MFO constraint date, slot Latest Date, slot Locked Date.",
        "Effective time window = slot Time Window narrowed by Start/End Time locks.",
        "If effective earliest &gt; effective latest (or the time window cannot hold Required Hours) the warning 'impossible "
        "combination' is raised - requirements are kept as entered.",
    ])
    st.extend(F.fig_constraint_windows(CONTENT_W))
    h3(st, "Task span and DHTMLX constraint check")
    bullets(st, [
        "Span = earliest/latest of: all actual Day Planning on the task + outstanding floating proposed dates. The proposed "
        "placement of an already accepted source is excluded.",
        "SNET/SNLT and MSO checked against first work; FNET/FNLT and MFO against last work; Max Duration (inclusive "
        "End - Start + 1) against the span. ASAP/ALAP are preferences only and never produce a hard-bound warning.",
        "Outstanding slots without a proposed date are reported as 'UNRESOLVED': the task is not claimed to meet its constraints.",
    ])
    h3(st, "Slot warnings")
    table(st, ["Example from spec", "Check"], [
        ["Work between 10 and 15 January", "Proposed date outside [Earliest, Latest] (inclusive) -&gt; DATE_WINDOW."],
        ["Must occur on 15 January", "Date Locked and Proposed Date &lt;&gt; Requested Date -&gt; LOCK_DATE."],
        ["Two hours between 08:00 and 12:00", "10:00-12:00 OK; 11:00-13:00 -&gt; TIME_WINDOW; demand stays 2 h."],
        ["Mandatory presence 08:00-12:00", "Start and End locked; any other proposed time -&gt; LOCK_TIME; demand 4 h."],
        ["Must start at 08:00, finish flexible", "Only Start Time Locked checked; duration preserved."],
        ["Duration change", "Proposed Hours &lt;&gt; Required Hours -&gt; warning; Required Hours only changes by explicit edit."],
    ], [0.35, 0.65])
    h2(st, "4.3 Codeunit 50620 'Floating Request Acceptance'")
    st.extend(F.fig_acceptance_flow(CONTENT_W))
    table(st, ["Step", "Detail"], [
        ["1 Resolve", "Expand the selection (slot / sequence / skill / task) to Entry Nos. server-side; remove duplicates; each id "
         "must exist, belong to the given Job Task and be Outstanding."],
        ["2 Validate", "Version matches; Proposed Date and Start/End present; valid interval; Skill exists; no SEQ_CONFLICT (O2). "
         "Scheduling warnings computed on the combined floating + accepted plan."],
        ["3 Preview", "Preview(ids) returns warnings + skill/day capacity shortages to the UI; the planner confirms explicitly."],
        ["4 Insert", "Accept(ids, versions): FloatingRequest.LockTable(); re-check step 1-2; per slot call "
         "InsertRequestedSlot (refactored from 50695 InsertSequenceLine: same Requested Hours/idle semantics, Order Intake No., "
         "no resource) with Floating Request Entry No. set."],
        ["5 Stamp", "Source: Status = Accepted, Accepted Day Line No., Accepted At/By. Repeated or concurrent requests find "
         "Status &lt;&gt; Outstanding and are rejected - no duplicate line."],
        ["6 Atomic", "No COMMIT anywhere in the path (insertion routines checked); any error rolls back the whole action."],
        ["7 Refresh", "CPO reloads: accepted hours move from the 'new request' layer to existing requests; remaining slots stay "
         "floating."],
    ], [0.13, 0.87])
    callout(st, "Partial acceptance = the planner selects a subset of complete slots before the action. Splitting one slot's hours "
                "is out of scope for v1 (use the existing split mechanism after acceptance). Reversal is not implemented; the "
                "link is designed so original demand can be recovered later.")


def sec5(st):
    h1(st, "5. Order intake and generation UI")
    p(st, "Guiding principle: simple orders stay simple to enter, complex orders are possible to enter.")
    h2(st, "5.1 Opti Job Task Card (page 50618)")
    bullets(st, [
        "New FastTab 'Floating Requests' = ListPart page 50638 'Floating Requests' (SubPageLink Job No./Job Task No.).",
        "Default columns: Skill, Sequence No., Relative Workday No., Required Hours, Earliest/Latest Date, Proposed Date, Status.",
        "Advanced columns (locks, time window, requested times, Requested Resource No.) are in a group whose Visible is bound to "
        "a 'Show advanced' toggle (group-level visibility pattern already used in this app).",
        "Task fields 'Earliest Start Date' and 'Latest Finish Date' next to the existing Planning Constraint fields; a read-only "
        "'Floating Planning Status' field.",
    ])
    st.extend(F.fig_job_task_card(CONTENT_W))
    h2(st, "5.2 Actions")
    table(st, ["Action", "Behaviour"], [
        ["New quick request", "Small dialog: Skill (default from Setup), Number of people, Hours, optional deadline/window. No date, "
         "no resource. Calls QuickCreate."],
        ["Generate floating requests...", "Page 50657 opened in Floating mode: workdays or recurrence, weekdays, Work-Hour Template, "
         "Base Calendar, End Date or Occurrences, window and locks. Calls GenerateMultiDay / GenerateRecurring."],
        ["Capacity Planning Overview", "Existing action; opens page 50722 with floating demand in section 2."],
        ["Accept selected", "Runs Preview, shows warnings, then Accept on confirmation."],
    ], [0.3, 0.7])
    st.extend(F.fig_quick_and_generate_dialogs(CONTENT_W))
    p(st, "Defaults: Work-Hour Template of the Job Task, else the Daily Optimizer Setup default, else 07:00-16:00 (the same fallback "
          "InsertSequenceLine uses today). Required Hours = (End - Start - Idle Minutes); never derived from the time window.")


def sec6(st):
    h1(st, "6. Capacity Planning Overview (page 50722 + JS)")
    callout(st, "The existing V2 design is kept: calmer style, larger graph, skill shortage indicators, C/R pairs, calendar "
                "orientation. Libraries stay the same (DHTMLX Scheduler/Suite + plain JS). No layout change beyond what is listed.")
    st.extend(F.fig_before_after(CONTENT_W))
    h2(st, "6.1 Payload (AL to JS) additions")
    table(st, ["Key", "Content"], [
        ["floatingSlots[]", "{id, version, job, task, skill, sequenceNo, relWorkday, requiredHours, requestedDate, dateLocked, "
         "earliest, latest, reqStart, reqEnd, startLocked, endLocked, windowStart, windowEnd, proposedDate, proposedStart, "
         "proposedEnd, status, warnings[]}"],
        ["floatingDaily[]", "Proposed outstanding hours per skill and date (one query on the Overlay key)."],
        ["anchorDate", "Candidate Workday 1 (JS state; not stored per row)."],
        ["Dates", "ISO yyyy-MM-dd and HH:mm only; identity always by id, never by array index or label."],
    ], [0.2, 0.8])
    h2(st, "6.2 Sections")
    table(st, ["Section", "Change"], [
        ["Upper (section 2)", "Outstanding floating slots: Total order &gt; Skill &gt; Sequence &gt; Slot, using demand-hierarchy.js. "
         "Shift + mousedown multi-select, clear deselect, headers not selectable, group drag keeps relative offsets. Accepted "
         "slots are shown greyed with a lock icon and are not draggable. Reference-date lock with a visible 'Workday 1 = date' "
         "marker; horizontal scroll independent of section 4. Weekend columns shown and tinted (calendar dates)."],
        ["Graph (section 3)", "Extra 'New request' stacked layer on the R bar from floating proposed hours, recomputed client-side "
         "while dragging; tooltip: 'Potential capacity per skill - not allocated across skills; not a guaranteed time-slot fit'. "
         "Double-click keeps opening page 50681 at that date."],
        ["Lower (section 4)", "Unchanged: actual Day Planning, now including newly accepted lines."],
    ], [0.18, 0.82])
    st.extend(F.fig_cpo(CONTENT_W))
    h2(st, "6.3 Interaction rules")
    bullets(st, [
        "Drop sends ONE OnSaveFloatingPlacement(json) with the final placements; AL saves and returns fresh data; failure restores "
        "the last saved placement. No intermediate mouse-move saves.",
        "Dropping a slot onto another sequence of the same skill is allowed; onto an empty row creates a new sequence; a different "
        "skill is refused.",
        "Double-click on the left sequence label opens the scrollable slot list (Date, Weekday, Week No., format 1-nov-26). "
        "Double-click on a floating slot bar does nothing (keeps selection/drag).",
        "Warnings from the server are shown on the slot (icon + tooltip) and in the acceptance preview.",
        "Native text selection is suppressed during drag; event handlers are bound once per render.",
    ])
    st.append(CondPageBreak(110 * mm))
    h3(st, "User interaction walkthrough")
    st.extend(F.fig_cpo_storyboard(CONTENT_W))
    st.extend(F.fig_anchor_lock(CONTENT_W))
    st.extend(F.fig_drop_rules(CONTENT_W))
    st.extend(F.fig_sequence_list(CONTENT_W))
    st.extend(F.fig_acceptance_dialog(CONTENT_W))
    h2(st, "6.4 Control add-in contract changes")
    table(st, ["Type", "Name", "Purpose"], [
        ["event", "OnSaveFloatingPlacement(PayloadJsonTxt)", "Persist proposed placements / sequence moves."],
        ["event", "OnSetAnchorDate(DateTxt)", "Apply a new candidate Workday 1 (ApplyAnchor) for relative slots."],
        ["event", "OnPreviewAcceptance(PayloadJsonTxt)", "Selected ids -&gt; warnings and shortages."],
        ["event", "OnAcceptFloating(PayloadJsonTxt)", "Selected ids + versions -&gt; Accept."],
        ["procedure", "ShowAcceptancePreview(JsonTxt)", "Render the warning list with Accept / Cancel."],
        ["kept", "Existing events (OnOpenRequestedVsCapacityDaily, scheduler links, background-task polling)", "Unchanged."],
    ], [0.12, 0.43, 0.45])
    p(st, "PersistReschedule (actual Day Planning date shift from section 2) is retired for section 2 if O1 is approved; actual work "
          "is rescheduled with the existing Day Planning tools.")


def sec7(st):
    h1(st, "7. Implementation phases and gates")
    st.extend(F.fig_phases(CONTENT_W))
    table(st, ["Phase", "Deliverables", "Gate before next phase"], [
        ["P1 Data model", "Table 50623, temp table 50624, enums, Day Planning link field, Job Task fields/FlowFields, buffer 50609 "
         "fields, permission set.", "Compiles; no change to existing behaviour; user review of object list."],
        ["P2 Business logic", "Codeunits 50618 / 50619; workday mapping; placement persistence; validation; AL tests.",
         "All new tests pass; existing tests still pass."],
        ["P3 Order intake", "Page 50638, quick request, page 50657 Floating mode, card fields and actions.",
         "Compile + user tries entry in NL_Test (after explicit publish approval)."],
        ["P4 CPO", "Payload, section 2 floating hierarchy, drag/drop save, anchor lock, weekend columns, graph layer, slot list.",
         "Playwright run in the live BC web client; user verification."],
        ["P5 Acceptance", "Codeunit 50620, InsertRequestedSlot refactor in 50695, preview UI, status refresh, tests.",
         "Acceptance, duplicate, rollback and concurrency tests pass."],
        ["P6 Regression", "Check Day Planning Sequence 50711, Task Scheduler 50621, Gantt 50620, Request Assignment 50710, "
         "Day Plannings 50630, API pages.", "Report of changed objects; user sign-off; commit/push only when asked."],
    ], [0.15, 0.5, 0.35])
    p(st, "Each phase: compile, run tests, publish to NL_Test only on explicit request, user verifies in BC. No app.json version "
          "change, no upgrade codeunit; no data migration is needed because all objects are new or additive.")


def sec8(st):
    h1(st, "8. Test matrix")
    p(st, "New test codeunit(s) in test/ following the existing Given/When/Then convention. JS-only behaviour is verified with "
          "Playwright in the live BC client.")
    table(st, ["#", "Scenario (spec section 10)", "Verification", "Type"], [
        ["1", "Small 2-hour request without date", "Required Hours 2, Requested/Proposed Date 0D, no resource, Status Outstanding.", "AL"],
        ["2", "3 consecutive workdays from Fri 08-01-2027", "Mapped to 08-01, 11-01, 12-01; weekend visible in CPO.", "AL + PW"],
        ["3", "Change candidate start", "Relative slots move; Date Locked slot unchanged.", "AL"],
        ["4", "Mon/Fri recurring with end date", "Exact count; nothing after End Date; correct week numbers.", "AL"],
        ["5", "Date window both / earliest-only / latest-only", "Outside placement -&gt; DATE_WINDOW; fields unchanged.", "AL"],
        ["6", "2 h within 08:00-12:00", "10-12 OK, 11-13 warns, demand stays 2 h.", "AL"],
        ["7", "Mandatory presence 08:00-12:00", "Locks preserved, 4 h; other time -&gt; LOCK_TIME.", "AL"],
        ["8", "Task and slot windows", "Intersection applied; impossible overlap reported.", "AL"],
        ["9", "Max duration and fixed inspection", "Span over accepted + proposed; conflicts warned; undated = UNRESOLVED.", "AL"],
        ["10", "Multi-skilled resource", "Capacity not double-counted when evaluating simultaneous demand; shortage visible.", "AL"],
        ["11", "Daily total fits, intervals do not", "Daily graph makes no time-slot claim; detailed planner shows conflict.", "PW"],
        ["12", "Shift selection and drag", "Only selected slots move; headers not selected; deselect works.", "PW"],
        ["13", "Move slot to compatible/new sequence", "Skill preserved; valid sequence no.; no duplicate demand.", "AL + PW"],
        ["14", "Accept subset of a sequence", "Only selected ids create lines; rest Outstanding; links present.", "AL"],
        ["15", "Accept all outstanding", "Status Accepted; no overlay for accepted; no assignment; order status unchanged.", "AL"],
        ["16", "Existing actual work + new intake", "Status Floating, not Partially Accepted.", "AL"],
        ["17", "Repeated / concurrent acceptance", "Second call rejected (status/version); no duplicate line.", "AL"],
        ["18", "Failure during acceptance", "Error on one slot rolls back all lines and stamps.", "AL"],
        ["19", "Reschedule accepted work", "Existing rules apply; link field kept on the Day Planning line.", "AL"],
        ["20", "Graph and sequence navigation", "Graph opens 50681; label opens slot list; slot double-click no navigation.", "PW"],
        ["21", "Midnight vs unset time", "000000T stored and read back distinct from 0T.", "AL"],
    ], [0.05, 0.3, 0.53, 0.12])


def sec9(st):
    h1(st, "9. Open decisions (answer before build)")
    p(st, "Each item has a recommendation. Items marked <b>business</b> need your decision; <b>technical</b> items will follow the "
          "recommendation unless you object.")
    table(st, ["ID", "Question", "Recommendation", "Kind"], [
        ["O1", "CPO section 2 today shows and reschedules this task's ACTUAL Day Planning. Switch it to floating requests only?",
         "Yes. Actual work is rescheduled with existing tools (Task Scheduler, Gantt, Day Planning Sequence). For a task without "
         "floating requests section 2 shows 'No floating demand' + a Generate action.", "business"],
        ["O2", "Accepting a slot whose (Skill, Sequence No., date) is already used in Day Planning: CalcSequence would silently "
         "renumber it.", "Block that slot with SEQ_CONFLICT in the preview; the planner moves it to another sequence. Identity is "
         "never changed silently.", "business"],
        ["O3", "Should acceptance extend the Visual Bar to cover the new actual lines?", "Yes, same as existing sequence generation "
         "(ExtendJobTaskPlannedPeriod). Floating moves never touch it.", "business"],
        ["O4", "Candidate start on a non-working day.", "Workday 1 = first working day on/after the anchor; shown in the marker.",
         "technical"],
        ["O5", "Calendar source for mapping.", "Job Task Work-Hour Template, else Setup default, else Mon-Fri; plus Base Calendar "
         "holidays (IsActiveWorkDay).", "technical"],
        ["O6", "Max Duration inclusive or exclusive.", "Inclusive (End - Start + 1), as CalculateDuration and "
         "UpdateConstraintCalcDates already do.", "technical"],
        ["O7", "Same/named-person requirement.", "Optional Requested Resource No. as a restriction, copied to Day Planning "
         "'Requested Resource No.' on acceptance (no assignment). Alternative: leave out of v1.", "business"],
        ["O8", "API exposure / logging for the new table.", "No API page in v1; logging via API Record Exposed registration only "
         "if wanted.", "business"],
        ["O9", "Deleting or splitting an accepted Day Planning line.", "v1: no automatic reversal; link kept; an integrity check "
         "lists accepted sources whose line no longer exists.", "business"],
        ["O10", "Intake batches.", "Order Intake No. copied to floating rows; status is per task over all floating rows (no "
         "separate batch status) unless you need per-intake status.", "technical"],
    ], [0.06, 0.32, 0.5, 0.12])


def sec10(st):
    h1(st, "10. Risks and mitigations")
    table(st, ["Risk", "Mitigation"], [
        ["capacityPlanningOverview.js is large (190 KB) and section 2 logic is shared with the dashboard page 50724.",
         "Floating code in a separate file (floating-demand.js) mixed into the prototype, like demand-hierarchy.js; dashboard "
         "page regression-tested."],
        ["CalcSequence renumbering on insert/modify of Day Planning.", "Pre-check SEQ_CONFLICT in acceptance; test with "
         "overlapping sequences."],
        ["Day Planning OnModify/OnDelete owner check (Data Owner &lt;&gt; Planner).", "Acceptance only inserts; Data Owner = Planner."],
        ["Implicit side effects in insert path (Visual Bar extension, logging triggers).", "Insert path reviewed; no COMMIT; "
         "rollback test (scenario 18)."],
        ["Overlay performance on large data.", "SumIndex key + one query per refresh; client-side recompute while dragging."],
        ["Stale UI after another user's change.", "Version No. per slot; stale save/accept rejected with a reload message."],
        ["Scope creep into a scheduling engine.", "Warnings only; no auto-rescheduling or dependency engine (spec 5.3)."],
    ], [0.45, 0.55])
    h2(st, "Change summary (expected)")
    table(st, ["Kind", "New", "Changed"], [
        ["Tables", "50623 Floating Request, 50624 Floating Request Warning (temp)", "50610 Day Planning (1 field + key), 50609 buffer"],
        ["Table extensions", "-", "50605 Job Task (2 fields, 2 FlowFields, 1 procedure)"],
        ["Enums", "50622, 50629", "-"],
        ["Codeunits", "50618, 50619, 50620", "50695 (public InsertRequestedSlot), 50604 (CPO payload)"],
        ["Pages", "50638 Floating Requests (ListPart), 50666 Quick Request dialog", "50618 Job Task Card, 50657 generator, 50722 CPO"],
        ["Control add-in / JS", "floating-demand.js", "DHXCapacityPlanningOverviewAddin, capacityPlanningOverview.js, "
         "demand-hierarchy.js, sequence-details.js, cpo-v2.css"],
        ["Query", "50610 Floating Proposed Skill Hours", "-"],
        ["Permission set", "-", "50600 Demolition"],
        ["Tests", "Floating Request tests (test/)", "-"],
    ], [0.18, 0.4, 0.42])


def build():
    st = []
    cover(st)
    toc(st)
    for s in (sec1, sec2, sec3, sec4, sec5, sec6, sec7, sec8, sec9, sec10):
        s(st)
        st.append(PageBreak())
    st.pop()
    Doc(OUT).multiBuild(st)
    print("Written:", OUT)


if __name__ == "__main__":
    build()
