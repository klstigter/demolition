/// <summary>
/// Parses a "yyyy-MM-dd" string into a local-midnight JS Date.
/// </summary>
function cpoParseDateOnly(value) {
    if (!value) return null;
    if (value instanceof Date) return value;
    const parts = String(value).split('-').map(Number);
    const year = parts[0], month = parts[1], day = parts[2];
    if (!year || !month || !day) return null;
    return new Date(year, month - 1, day);
}

/// <summary>Formats a local-midnight JS Date as "yyyy-MM-dd" - the exact inverse of cpoParseDateOnly above, used by confirmChanges (2026-09-04) to tell AL which occurrence's CURRENT Plan Date to match when persisting a per-occurrence reschedule.</summary>
function cpoFormatDateOnly(date) {
    const y = date.getFullYear();
    const m = String(date.getMonth() + 1).padStart(2, '0');
    const d = String(date.getDate()).padStart(2, '0');
    return y + '-' + m + '-' + d;
}

/// <summary>HTML-escapes a value for safe interpolation into template strings (reference's own "esc").</summary>
function cpoEsc(v) {
    return String(v === undefined || v === null || v === '' ? '\u2014' : v).replace(/[&<>"]/g, function (m) {
        return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[m];
    });
}

function cpoIsWeekend(date) {
    return !!date && (date.getDay() === 0 || date.getDay() === 6);
}

// Base Calendar non-working days (Mon-Fri), pushed from AL via SetColors ("holidays"); visual tint only
var cpoHolidays = {};
function cpoIsHoliday(date) {
    if (!date || cpoIsWeekend(date)) return false;
    var k = date.getFullYear() + '-' + ('0' + (date.getMonth() + 1)).slice(-2) + '-' + ('0' + date.getDate()).slice(-2);
    return !!cpoHolidays[k];
}
// Class for a scale/cell: weekend wins over holiday (same precedence as the Gantt)
function cpoDayOffClass(date, base) {
    if (cpoIsWeekend(date)) return base;
    return cpoIsHoliday(date) ? 'cpo-holiday-cell' : '';
}

function cpoSameDay(a, b) {
    return !!a && !!b && a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
}

/// <summary>Formats a JS Date back to "yyyy-MM-dd".</summary>
function cpoIsoDate(date) {
    if (!date) return '';
    const y = date.getFullYear();
    const m = String(date.getMonth() + 1).padStart(2, '0');
    const d = String(date.getDate()).padStart(2, '0');
    return y + '-' + m + '-' + d;
}

/// <summary>
/// ISO-8601 week number for the standard single-Day-Planning-line hover tooltip (2026-09-11,
/// standard-tooltip unification - see this add-in's project memory) - ported verbatim from
/// src/dhx/request_assignment/wrapper.js's own isoWeekNumber, the reference implementation every
/// DHX add-in's single-line tooltip is being unified against.
/// </summary>
function cpoIsoWeekNumber(dateValue) {
    const date = dateValue instanceof Date ? new Date(dateValue) : new Date(dateValue);
    if (Number.isNaN(date.getTime())) return '';
    const utcDate = new Date(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()));
    const day = utcDate.getUTCDay() || 7;
    utcDate.setUTCDate(utcDate.getUTCDate() + 4 - day);
    const yearStart = new Date(Date.UTC(utcDate.getUTCFullYear(), 0, 1));
    return Math.ceil((((utcDate - yearStart) / 86400000) + 1) / 7);
}

/// <summary>
/// Compares a single "HH:MM–HH:MM" request range against an assigned range for the standard
/// tooltip's Time row, on parsed hour/minute values rather than raw string equality - two ranges
/// built from independent sources (a JS Date vs. a server-formatted string) can be the same time
/// and still fail a plain string compare on formatting differences, or coincidentally match as
/// text without actually being equal. assignedText may instead be several comma-joined ranges
/// (workOrderAssignmentState aggregates multiple resources' distinct assigned windows for one
/// day/sequence) - that can never equal a single request window, so it's always "differs".
/// </summary>
function cpoTimeDiffers(reqText, assignedText) {
    if (!assignedText || assignedText === '—') return false;
    if (assignedText.indexOf(',') !== -1) return true;
    const parse = (text) => {
        // AL's Format(...,'<Hours24,2>') space-pads single-digit hours (" 7:00", not "07:00") -
        // tolerate that on either side of the dash rather than requiring a digit immediately.
        const m = /^\s*(\d{1,2}):(\d{2})–\s*(\d{1,2}):(\d{2})\s*$/.exec(text || '');
        return m ? [Number(m[1]) * 60 + Number(m[2]), Number(m[3]) * 60 + Number(m[4])] : null;
    };
    const req = parse(reqText), assigned = parse(assignedText);
    if (!req || !assigned) return reqText !== assignedText;
    return req[0] !== assigned[0] || req[1] !== assigned[1];
}

/// <summary>Reference's own "slug" - CSS-class-safe skill code.</summary>
function cpoSlug(s) {
    return String(s).toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
}

/// <summary>Reference's own "hoursText" - "0" hours renders as an em-dash, everything else as "Nh".</summary>
function cpoHoursText(v) {
    return Number(v) > 0 ? (Math.round(Number(v) * 10) / 10) + 'h' : '\u2014';
}

/// <summary>Idle minutes cell: em-dash when the value is missing, otherwise "N min".</summary>
function cpoIdleText(v) {
    return (v === undefined || v === null || v === '') ? '\u2014' : (Number(v) || 0) + ' min';
}

/// <summary>
/// This add-in's version of the reference prototype's DHTMLXtempv112-app.js (C:\Users\Ahmad\
/// OneDrive\x\PROJECT\KLAAS\CPO_v131). PORTED PER AN EXPLICIT ARCHITECTURE-REVERSAL DECISION
/// (2026-09-02): an earlier pass had this add-in compute shortage/coverage with a simplified
/// AL-side "sum team capacity minus other-WO-assigned-hours" formula, deliberately WITHOUT the
/// reference's own client-side multi-skill max-flow optimizer, to save engineering effort. That
/// simplified formula had a real bug (company-wide resource pools produced 5700%+ coverage
/// numbers) and the user explicitly asked for the real algorithm back - a correctly-implemented
/// max-flow model's achievable coverage is capped by DEMAND, not supply, so it does not have that
/// bug even against a broad resource pool. This file is therefore now a NEAR-VERBATIM port of the
/// reference's own maxFlowDay/evaluateWO/currentPositionShortage/idxWork/workOrderExtra engine
/// (Section 1's evaluateWO/currentPositionShortage pair was later REPLACED 2026-09-15 by
/// excludingWOFlow - see that method's own doc comment; maxFlowDay/idxWork/workOrderExtraCurrent
/// remain as originally ported) and
/// its buildCentralSections/skillDaySummary/taskDaySummary/sequenceDayLines/sequenceDayCellHtml
/// section-4 tree builder and its capParts/dailyCapacityRequestData section-3 daily-bars builder -
/// function names/bodies kept as close to the original as reasonably possible for future
/// maintainability. AL's own job has correspondingly SHRUNK to building one JSON payload shaped
/// like the reference's own mock "window.DHTMLXPlannerData" object (skills[]/resources[]/
/// baseCapacity/externalFree[]/groups[]/dayPlanningLines[]/workOrderSequences[]) from real
/// Business Central data - see codeunit 50604 "DHX Data Handler"'s CPO_BuildPlanningDataJson.
///
/// Deliberate structural deviations from the reference (everything else ported as closely as
/// reasonably possible):
/// 1. The reference reads `const db = window.DHTMLXPlannerData` ONCE at module load (a standalone
///    page). This is a BC control add-in - data arrives asynchronously via SetPlanningData, and can
///    arrive AGAIN (Days-to-show change, Reset position). So `db`/`dates`/`skills`/etc become
///    per-instance fields (this.db, this.dates, ...) rebuilt on every applyPlanningData() call,
///    instead of module-scope consts computed once. The reference's own init() (buildLayout +
///    create every section) is correspondingly split: buildLayout() runs ONCE (constructor, builds
///    the static DOM shell only DHTMLX will not later recreate), everything else re-runs on every
///    applyPlanningData() call.
/// 2. maxFlowDay-based computations are genuinely expensive (Edmonds-Karp-style augmenting-path
///    search) - the reference's own toy dataset (10 resources, 4 skills) never needed caching, but
///    real BC data can have far larger resource pools (this codebase's own project memory notes a
///    demo company seeding 100+ resources for a single skill), and every section-1 day CELL's
///    class+value template calls excludingWOFlow()[idx] (2026-09-15; formerly
///    evaluateWO(idx)/currentPositionShortage()[idx]) with no memoization of its own in the
///    reference. This port adds per-render-pass caching (this._excludingWOFlowArr for section 1,
///    this._currentPositionSkillShortageArr for section 2's own per-sequence allocation - cleared
///    by applyPlanningData()/appendOtherWorkOrderData(), the latter also by
///    resetAnchorDependentCaches() since it alone still depends on occurrence placement) so
///    DHTMLX's own repeated template invocations don't re-run the same max-flow computation many
///    times over. AL's own CPO_MaxResourcesPerSkill cap (15/skill) is the OTHER half of keeping
///    this tractable in a real browser - see that procedure's own doc comment.
/// 3. Section 4 (the Skill/Job-Task/Sequence tree) legitimately does NOT depend on `woAnchor` at
///    all in the reference either (its cells read real calendar dates directly, not anchor-relative
///    offsets) - matching the reference exactly, renderCentralTree() runs once per
///    applyPlanningData() call, never re-run by renderWorkOrder()/moveWorkOrderToDay() the way
///    sections 1/2/3 are.
/// 4. This add-in's own "Days to show" JS-owned input (bindDaysToShowInput) and window-resize
///    section-3 realignment (bindResizeRealign) are UNRELATED to this pivot and kept exactly as
///    they worked before it.
/// 5. CROSS-WORK-ORDER SCOPE (2026-09-03, explicit user correction; DIRECTION CORRECTED AGAIN
///    2026-09-15 - see codeunit 50604's own CPO_BuildPlanningDataJson doc comment for the AL-side
///    story): db.dayPlanningLines[] mixes the inspected Job Task's own rows with every OTHER Job
///    Task's rows in the same visible window, each row tagged with a real "workOrderNo". Section
///    1/2 stay scoped to the inspected Job Task via an explicit `line.workOrderNo ===
///    (this.db.workOrder && this.db.workOrder.no)` check (unchanged). Section 3's own "Requested"
///    bar (dailyCapacityRequestData) and section 4's own line-matching
///    (skillDaySummary/taskDaySummary/sequenceDayLines, via treeSummaryIndex) now BOTH use the
///    SAME `line.workOrderNo === woNo` -> EXCLUDE check - "everything else going on in this window,
///    except the one being inspected" - so a drag-relocate in section 3 shows exactly the same
///    competing-demand universe section 4's tree already shows. (2026-09-03 through 2026-09-14,
///    section 3 was the OPPOSITE - `!==` INCLUDE-only, kept ONLY the inspected WO's own lines -
///    superseded 2026-09-15 per explicit user ask: section 3 must show ALL other demand for that
///    day, company-wide, minus the inspected WO's own lines which Sections 1/2 already cover.)
///    section 3's capParts() "assigned"/freeInt total is deliberately NOT workOrderNo-filtered - a
///    resource committed to another WO that day is genuinely unavailable, so that side was already
///    correctly company-wide before either change.
/// 6. JSON-CONTRACT UPDATE (Work Order table removal, AL-side - see codeunit 50604's own
///    CPO_BuildDayPlanningLineObj doc comment and this add-in's project memory,
///    [[project_cpo_cross_wo_scope_fix]]): Job Task's own primary key is composite ("Job No." +
///    "Job Task No."), so AL can no longer hand this file a single real Work Order No. Rather than
///    rename this field/rework every comparison below (JSON-contract option (b)), AL keeps the
///    JSON field NAMED "workOrderNo" (both on `db.workOrder.no` and every `dayPlanningLines[]`
///    entry's own "workOrderNo") but now populates it with a pipe-joined "JobNo|JobTaskNo"
///    composite string - the SAME idiom this file's own aggregateRequests()/renderCentralTree()
///    already use for their own group/sequence keys. Every `===`/`!==` equality check below
///    (dailyCapacityRequestData, workOrderAssignmentState, skillDaySummary/taskDaySummary/
///    sequenceDayLines) is therefore UNCHANGED - plain string equality on the composite works
///    exactly like it did on the old single value, so this section's own filtering behavior is
///    byte-for-byte identical to before. The ONLY place that composite is user-visible is the
///    title-bar render (applyPlanningData, "Workorder " + this.db.workOrder.no + ...) - reformatted
///    there to swap the pipe for a friendlier separator, purely cosmetic, no effect on matching.
/// </summary>
class CapacityPlanningOverview {
    constructor(containerId) {
        this.containerId = containerId;
        this.db = null;
        this.dates = [];
        this.skills = [];
        this.skillMetaByCode = {};
        this.BASE_CAP = 8;
        this.startDate = null;
        this.endDate = null;
        // Per-OCCURRENCE anchor map (2026-09-04 redesign, replacing the single shared woAnchor,
        // then a per-SEQUENCE-ROW anchor - see occurrenceKey's own doc comment for why sequence
        // granularity still wasn't fine enough) - keyed by occurrenceKey(seq, wd)
        // ('job|task|skill|sequenceNo|workday'), each value is that ONE individual Day Planning
        // occurrence's own day-index. Dragging one bar in section 2 now moves ONLY that bar (see
        // the onEventChanged handler in renderWoScheduler), never any other occurrence of the same
        // sequence, let alone another row - the user explicitly reported anything coarser as a bug
        // ("I want effected on 15 sep only, the others of day plannings should be stay same").
        // Section 3's click-to-relocate (moveWorkOrderToDay) is DELIBERATELY still a bulk action -
        // it sets EVERY occurrence at once (preserving their relative workday spacing via
        // idxWork), unchanged from the old shared-woAnchor behavior (explicit user correction:
        // "Section 3 should relocate the whole group as it does today") - the two input paths are
        // intentionally asymmetric.
        this.occurrenceAnchors = {};
        // Cross-row (Sequence No.) reassignment tracking (2026-09-04) - see moveOccurrenceToSequence's
        // own doc comment for why this is needed on top of occurrenceAnchors alone.
        this.pendingSequenceMoves = {};
        this._bulkAnchorHint = null; // cosmetic only - see renderCapacityBars' own comment on cpo-wo-anchor-day
        this.woSummaryScheduler = null;
        this.woScheduler = null;
        this.centralTreeScheduler = null;
        // Section 1's own excluding-this-WO baseline shortage/coverage cache (2026-09-15 - see
        // excludingWOFlow's own doc comment) - replaces the earlier _evalWOCache/
        // _currentPositionShortageArr pair (evaluateWO/currentPositionShortage, both removed) that
        // used to compute a before/after MARGINAL delta instead. Not anchor-dependent (nothing it
        // reads is affected by where this WO's own occurrences currently sit), so unlike its
        // predecessor it is NOT cleared by resetAnchorDependentCaches() - only by a fresh
        // applyPlanningData()/appendOtherWorkOrderData() load, same lifetime as _baselineWithoutWO
        // itself, which it is directly derived from.
        this._excludingWOFlowArr = null;
        this._currentPositionSkillShortageArr = null;
        this._baseRequests = null;
        this._baselineWithoutWO = null;
        this._treeSummaryIndex = null;
        this._scrollLock = false;
        this._treeChipTooltipBound = false;
        this._treeContextMenuBound = false;
        this._hasUnconfirmedChanges = false;
        this.buildLayout();
    }

    // ================================================================================
    // DOM shell / "Days to show" input / resize realign - unrelated to the max-flow pivot, kept
    // as-is from before it.
    // ================================================================================

    buildLayout() {
        const host = document.getElementById(this.containerId);
        if (!host) return;
        host.innerHTML =
            '<div class="cpo-top-bar">' +
            '<div class="cpo-top-title" id="cpo-title">Capacity Planning Overview</div>' +
            '<button id="cpo-confirm-btn" class="cpo-confirm-btn" type="button" disabled>Confirm changes</button>' +
            '<div class="cpo-inline-loading" id="cpo-bg-loading"><span class="cpo-spinner"></span><span>Loading more data...</span></div>' +
            '<label class="cpo-days-to-show"><span>Days to show</span><input type="number" id="cpo-days-to-show-input" min="1" max="365" step="1"></label>' +
            '</div>' +
            // Same wrapper-vs-render-target split as section 4 below (see its own comment) -
            // applies equally to DHTMLX's row-squeezing behavior here, just less likely to be
            // visibly triggered when this WO only has a few sequences.
            '<div id="cpo-wo-scheduler-wrap" class="cpo-scheduler-host cpo-wo-scheduler-host">' +
            '<div id="cpo-wo-scheduler" class="cpo-scheduler-host"></div>' +
            '</div>' +
            '<section class="cpo-v2-panel" id="cpo-v2-capacity-panel">' +
            '<div class="cpo-v2-panel-heading"><button type="button" class="cpo-v2-panel-toggle" aria-expanded="true" aria-controls="cpo-v2-capacity-content"><span class="cpo-v2-chevron" aria-hidden="true"></span>Capacity vs. request</button><span class="cpo-v2-panel-meta">All skills · existing + new order</span></div>' +
            '<div class="cpo-v2-panel-content" id="cpo-v2-capacity-content"><div id="cpo-capacity-bars" class="cpo-capacity-bars"></div></div></section>' +
            // Two nested divs, not one: DHTMLX Scheduler reads ITS OWN init-target element's
            // clientHeight and fits rendered row content to exactly that height (shrinking rows
            // rather than overflowing) - confirmed live via getBoundingClientRect()/scrollHeight,
            // this happens even with dy/folder_dy/section_autoheight:false all set. So the actual
            // DHTMLX render target (#cpo-central-tree, still what s.init() points at) must stay
            // height-UNCONSTRAINED (natural rowCount*dy height, can genuinely exceed the wrapper),
            // while THIS outer wrapper (#cpo-central-tree-wrap) carries the MIN/MAX-clamped height
            // + overflow-y:auto that actually clips/scrolls it - the wrapper is what
            // applyCentralTreeHeight below now sizes, not the DHTMLX target itself.
            '<section class="cpo-v2-panel" id="cpo-v2-current-panel">' +
            '<div class="cpo-v2-panel-heading"><button type="button" class="cpo-v2-panel-toggle" aria-expanded="false" aria-controls="cpo-v2-current-content"><span class="cpo-v2-chevron" aria-hidden="true"></span>Current planning</button><div class="cpo-v2-tree-actions" hidden>' +
            '<button id="cpo-expand-all" class="cpo-mini-action-btn" type="button" title="Expand all">Expand all</button>' +
            '<button id="cpo-expand-to-task" class="cpo-mini-action-btn" type="button" title="Expand to Task">Expand to task</button>' +
            '<button id="cpo-collapse-all" class="cpo-mini-action-btn" type="button" title="Collapse all">Collapse all</button>' +
            '</div><span class="cpo-v2-panel-meta cpo-v2-current-hint">Other orders</span></div>' +
            '<div id="cpo-v2-current-content" class="cpo-v2-panel-content cpo-v2-panel-closed" inert><div id="cpo-central-tree-wrap" class="cpo-scheduler-host cpo-central-tree-host">' +
            '<div id="cpo-central-tree" class="cpo-scheduler-host"></div>' +
            '</div></div></section>' +
            '<div id="cpo-shared-scroll" class="cpo-shared-scroll"><div id="cpo-shared-scroll-inner" class="cpo-shared-scroll-inner"></div></div>' +
            '<div id="cpo-event-tip" class="cpo-event-tip"></div>' +
            '<div id="cpo-daily-summary-tip" class="cpo-daily-summary-tip"></div>' +
            // Section 4 right-click "Open Day Planning(s)" menu (attachTreeContextMenu) - same
            // "fixed-position button list, hidden by default" shell as src/dhx/request_assignment/
            // wrapper.js's #slotContextMenu, just built here since this add-in's whole DOM shell is
            // JS-rendered rather than a static HTML file.
            '<div id="cpo-tree-context-menu" class="cpo-context-menu" hidden></div>' +
            '<div id="cpo-loading-overlay" class="cpo-loading-overlay"><span class="cpo-spinner"></span></div>';

        if (!host.style.position) host.style.position = 'relative';
        this.bindDaysToShowInput();
        this.bindConfirmButton();
        this.bindResizeRealign();
        this.bindV2Panels();
    }

    // Keep closed panels measurable: the existing schedulers still synchronize
    // dates and horizontal scroll, but their contents are hidden and inert.
    bindV2Panels() {
        const self = this;
        document.querySelectorAll('#' + this.containerId + ' .cpo-v2-panel-toggle').forEach(button => {
            button.addEventListener('click', () => {
                const content = document.getElementById(button.getAttribute('aria-controls'));
                const open = button.getAttribute('aria-expanded') !== 'true';
                const left = self.getScrollOwner('cpo-wo-scheduler')?.scrollLeft || 0;
                button.setAttribute('aria-expanded', String(open));
                content.classList.toggle('cpo-v2-panel-closed', !open);
                content.inert = !open;
                const actions = button.parentElement.querySelector('.cpo-v2-tree-actions');
                if (actions) actions.hidden = !open;
                self.hideSequenceSummary();
                self.hideTreeContextMenu();
                self.bindScrollSync();
                self.demandRestoreScroll(left);
            });
        });
    }

    bindResizeRealign() {
        const self = this;
        let timer = null;
        window.addEventListener('resize', function () {
            if (timer) clearTimeout(timer);
            timer = setTimeout(function () {
                if (!self.db) return;
                self.measuredColumnWidth = self.measureColumnWidth();
                self.renderCapacityBars(self.db);
            }, 150);
        });
    }

    bindDaysToShowInput() {
        const input = document.getElementById('cpo-days-to-show-input');
        if (!input) return;
        const self = this;
        const commit = function () {
            let n = parseInt(input.value, 10);
            if (!n || n <= 0) n = 30;
            if (typeof Microsoft !== 'undefined') {
                // Re-triggers AL's RefreshData -> full SetPlanningData round-trip, same as the
                // initial load - show the same blocking spinner while it rebuilds.
                self.showLoading();
                Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('OnDaysToShowChanged', [n]);
            }
        };
        input.addEventListener('change', commit);
        input.addEventListener('keydown', function (e) {
            if (e.key === 'Enter') { commit(); input.blur(); }
        });
    }

    /// <summary>
    /// Reschedule (section 2 drag - per-row now, section 3 click-to-relocate - still bulk, see
    /// moveWorkOrderToDay's own comment) is pure client-side simulation (2026-09-04 redesign, per
    /// the user's explicit ask) - moving one or more sequences' own anchors and re-rendering
    /// sections 1-3 from data already in JS needs no BC round-trip at all (profiling the OLD
    /// per-action InvokeExtensibilityMethod('OnRescheduleWorkOrder', ...) call showed the call
    /// itself was near-instant, but firing one on every single drag/click still meant paying real
    /// network latency for nothing useful yet). Now every local move just calls
    /// markUnconfirmedChange() to enable this button instead of touching AL at all; the ONE
    /// deliberate BC round-trip point is this button, clicked once the user is happy with wherever
    /// they've dragged/clicked the schedule to - and (2026-09-04) OnRescheduleWorkOrder now really
    /// does persist it (page 50722's PersistReschedule), no longer a no-op stub.
    /// </summary>
    bindConfirmButton() {
        const self = this;
        const btn = document.getElementById('cpo-confirm-btn');
        if (!btn) return;
        btn.onclick = function () {
            if (!self._hasUnconfirmedChanges) return;
            self.confirmChanges();
        };
    }

    /// <summary>Enables/highlights the Confirm button - called after every local reschedule move (moveWorkOrderToDay, the section 2 drag handler) instead of any AL invoke.</summary>
    markUnconfirmedChange() {
        this._hasUnconfirmedChanges = true;
        this.updateConfirmButtonState();
    }

    updateConfirmButtonState() {
        const btn = document.getElementById('cpo-confirm-btn');
        if (!btn) return;
        btn.disabled = !this._hasUnconfirmedChanges || !!this._confirmInFlight;
        btn.classList.toggle('cpo-confirm-btn-pending', this._hasUnconfirmedChanges);
    }

    /// <summary>
    /// The one deliberate BC round-trip point for a reschedule - sends one entry per INDIVIDUALLY-
    /// moved occurrence (2026-09-04: per-occurrence, not per-sequence-row or one shared woAnchor -
    /// see occurrenceAnchors' own doc comment), rather than one call per intermediate drag/click.
    /// Only occurrences actually present in occurrenceAnchors AND whose current day-index differs
    /// from their natural never-moved position (idxWork(0, wd)) are sent - an untouched occurrence,
    /// or one section 3 happened to bulk-relocate back to exactly where it already was, has nothing
    /// to persist. `fromDate` (that natural position's calendar date - i.e. whatever Plan Date this
    /// occurrence currently has IN BC, since occurrenceAnchors is always empty right after a fresh
    /// load) is what lets AL's PersistReschedule find the SPECIFIC Day Planning line among however
    /// many share the same Job/Task/Skill/SequenceNo - `shift` alone (as used by the WO-level and
    /// sequence-level designs this replaced) could no longer disambiguate which of several dates
    /// under one sequence was the one actually dragged. DayShift (the first invoke arg) is sent as
    /// 0 and otherwise unused now; PayloadJsonTxt carries the real data as
    /// {shifts:[{job,task,skill,sequenceNo,fromDate,shift,toSequenceNo},...]}.
    ///
    /// Cross-row moves (2026-09-04, moveOccurrenceToSequence/pendingSequenceMoves) are folded into
    /// this same loop rather than a separate payload shape: for an occurrence with a pending move,
    /// `sequenceNo`/`fromDate` are read from pendingSequenceMoves' TRUE ORIGINAL identity (what's
    /// still actually in BC right now), not from the current seq/wd - which, post-move, is a
    /// synthetic local-only identity (see moveOccurrenceToSequence's own comment). `toSequenceNo`
    /// is only included when a move is pending, so PersistReschedule can tell "just a date shift"
    /// (no such field) apart from "also reassign Sequence No." - and the `newIdx === originalIdx`
    /// early-return below is skipped for a pending move even with zero date delta, since dropping
    /// straight onto a same-day vacant slot in another row is still a real change to persist.
    ///
    /// hideLoading right after the invoke returns matches openCapacityLookup's own stub-invoke
    /// pattern elsewhere in this file - PersistReschedule (page 50722) is synchronous within this
    /// one trigger call and calls RefreshData() itself once done, so by the time this JS call
    /// returns the persist has either already fully happened or errored out natively; there is no
    /// separate async completion callback to wait for.
    /// </summary>
    confirmChanges() {
        if (this._confirmInFlight) return;
        if (typeof Microsoft !== 'undefined') {
            const self = this;
            const shifts = [];
            (this.db.workOrderSequences || []).forEach(function (seq) {
                (seq.workdays || []).forEach(function (wd) {
                    const key = self.occurrenceKey(seq, wd);
                    if (!Object.prototype.hasOwnProperty.call(self.occurrenceAnchors, key)) return;
                    const pendingMove = self.pendingSequenceMoves[key];
                    const originalWd = pendingMove ? pendingMove.originalWd : wd;
                    const originalSequenceNo = pendingMove ? pendingMove.originalSequenceNo : seq.sequenceNo;
                    const originalIdx = self.idxWork(0, originalWd);
                    const newIdx = self.occurrenceAnchors[key];
                    if (!pendingMove && newIdx === originalIdx) return;
                    const originalDate = self.dates[originalIdx];
                    if (!originalDate) return;
                    // sequenceNo/toSequenceNo always sent as NUMBERs (0 for blank/unset) - NOT the
                    // `|| ''` fallback used elsewhere in this file for display purposes - so AL's
                    // own "Sequence No." field (Integer) can parse them directly with no separate
                    // string-vs-number branch (see PersistReschedule's own comment).
                    const entry = {
                        job: seq.job, task: seq.task, skill: seq.skill, sequenceNo: Number(originalSequenceNo) || 0,
                        fromDate: cpoFormatDateOnly(originalDate), shift: newIdx - originalIdx
                    };
                    if (pendingMove) entry.toSequenceNo = Number(seq.sequenceNo) || 0;
                    shifts.push(entry);
                });
            });
            if (!shifts.length) {
                this._hasUnconfirmedChanges = false;
                this.updateConfirmButtonState();
                return;
            }
            this._confirmInFlight = true;
            this.updateConfirmButtonState();
            this.showLoading();
            // The refreshed BC payload is the acknowledgement. On error retain the proposal.
            const failed = function () {
                self._confirmInFlight = false;
                self._hasUnconfirmedChanges = true;
                self.demandMessage = 'Changes were not confirmed. Review the Business Central error and try again.';
                self.hideLoading();
                self.updateConfirmButtonState();
                self.refreshDemandSelection();
            };
            try {
                Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('OnRescheduleWorkOrder',
                    [0, JSON.stringify({ shifts: shifts })], false, function () {}, failed);
            } catch (e) {
                failed();
                console.error('CPO confirmation failed', e);
            }
        }
    }

    /// <summary>
    /// Full-host blocking spinner (style.css's .cpo-loading-overlay) for a load/reload that
    /// replaces ALL of this WO's data - there is nothing worth interacting with underneath yet, so
    /// blocking it is correct, unlike showBackgroundLoading below. wrapper.js's BOOT shows this at
    /// the earliest point this add-in's own JS runs (well before ControlReady's round-trip
    /// completes); its SetPlanningData hides it right after applyPlanningData finishes rendering -
    /// that hide is the user's actual "processing is done, safe to act" signal. Also
    /// shown/hidden around an OnDaysToShowChanged reload (bindDaysToShowInput below), since that
    /// re-triggers the exact same full RefreshData/SetPlanningData round-trip.
    /// </summary>
    showLoading() {
        const el = document.getElementById('cpo-loading-overlay');
        if (el) el.style.display = 'flex';
        if (typeof window._cpoArmLoadingSafetyTimer === 'function') window._cpoArmLoadingSafetyTimer();
    }
    hideLoading() {
        const el = document.getElementById('cpo-loading-overlay');
        if (el) el.style.display = 'none';
        if (typeof window._cpoClearLoadingSafetyTimer === 'function') window._cpoClearLoadingSafetyTimer();
    }

    /// <summary>
    /// Wraps a synchronous, GENUINELY slow (multi-second) unit of PURE client-side work with the
    /// same showLoading/hideLoading signal used for a full data reload - currently only
    /// setTreeOpenState's Expand/Collapse-all rebuild (bindHierarchyButtons below) qualifies;
    /// moveWorkOrderToDay/the section 2 drag handler's renderWorkOrder call used to be wrapped here
    /// too, but at only ~100-150ms it never needed a spinner and the ~5s+ delay a user could see
    /// from it was this wrapper's OWN double-rAF overhead being starved on a page with an
    /// unrelated, already-bloated DOM (see moveWorkOrderToDay's own comment) - not a real cost of
    /// the render itself, so it was removed from that path rather than kept "just in case".
    /// Calling showLoading() and running heavy synchronous work in the very same tick would never
    /// let the browser get a chance to actually PAINT the overlay before the work blocks the
    /// thread, since nothing in that path ever returns control to the browser on its own - the
    /// double requestAnimationFrame here forces one real paint first; confirmed live via a
    /// MutationObserver on #cpo-loading-overlay's style attribute, the overlay reliably shows and
    /// holds for the full multi-second Expand/Collapse-all rebuild before hiding again. NOT needed
    /// around InvokeExtensibilityMethod itself elsewhere in this file (openCapacityLookup, the
    /// section 4 chip click, confirmChanges) - that call is fire-and-forget from JS's own
    /// perspective (confirmed live: it returns in under a millisecond, well before AL's own trigger
    /// handler finishes running - any real response comes back later through a separate AL-to-JS
    /// call, e.g. SetPlanningData), so showLoading() called right before it already gets a real
    /// paint for free.
    /// </summary>
    runBusy(fn) {
        this.showLoading();
        const self = this;
        requestAnimationFrame(function () {
            requestAnimationFrame(function () {
                try { fn(); } finally { self.hideLoading(); }
            });
        });
    }

    /// <summary>
    /// Toggles the small non-blocking top-bar spinner badge for the OTHER-Work-Order background
    /// pagination task (see style.css's .cpo-inline-loading doc comment for why this must stay
    /// non-blocking, unlike showLoading above) - shown by wrapper.js's
    /// NotifyOtherWorkOrderDataTaskPending when the poll loop starts, hidden once
    /// StopOtherWorkOrderDataPolling fires (a result was delivered, whether or not it actually had
    /// lines to merge - see appendOtherWorkOrderData) or the poll's own 30s ceiling is hit, so the
    /// user sees it disappear exactly when Section 4's "other work orders" totals become complete
    /// (or the load gave up) and it's safe to act.
    /// </summary>
    showBackgroundLoading() {
        const el = document.getElementById('cpo-bg-loading');
        if (el) el.style.display = 'flex';
    }
    hideBackgroundLoading() {
        const el = document.getElementById('cpo-bg-loading');
        if (el) el.style.display = 'none';
    }

    // ================================================================================
    // Data entry point
    // ================================================================================

    applyPlanningData(json) {
        const priorDemandScroll = this.getScrollOwner('cpo-wo-scheduler')?.scrollLeft || 0;
        this.db = json || {};
        this.resetDemandSelection?.();
        this.skills = Array.isArray(this.db.skills) ? this.db.skills.map(function (x) { return x.code; }) : [];
        this.skillMetaByCode = {};
        (this.db.skills || []).forEach((s) => { this.skillMetaByCode[s.code] = s; });
        this.BASE_CAP = this.db.baseCapacity || 8;
        this.startDate = cpoParseDateOnly(this.db.startDate);
        this.endDate = cpoParseDateOnly(this.db.endDate);

        this.dates = [];
        if (this.startDate && this.endDate) {
            for (let d = new Date(this.startDate); d <= this.endDate; d = new Date(d.getTime() + 86400000)) this.dates.push(new Date(d));
        }
        // The visible window's own start (dates[0]) doubles as the reference's implicit
        // workday-offset anchor (offset 1 = the first workday at/after StartDate - see codeunit
        // 50604's CPO_ComputeWorkdayOffset) - every occurrence starts un-overridden (empty map, so
        // getOccurrenceDayIndex falls back to its natural idxWork(0, wd) position - exactly
        // wherever AL's fresh workOrderSequences[] currently has it), matching the reference's own
        // `let woAnchor=0` for the exact same reason, just per-occurrence now instead of one shared
        // value (see this class's own constructor comment on occurrenceAnchors).
        this.occurrenceAnchors = {};
        this.pendingSequenceMoves = {};
        this._bulkAnchorHint = null; // cosmetic only - see renderCapacityBars' own comment on cpo-wo-anchor-day
        this._confirmInFlight = false; // authoritative BC refresh
        this._hasUnconfirmedChanges = false; // fresh server data - any earlier unconfirmed local moves are moot

        this._excludingWOFlowArr = null;
        this._currentPositionSkillShortageArr = null;
        this._baseRequests = this.aggregateRequests();
        this._baselineWithoutWO = this.aggregateOutstandingRequestsWithoutWO();
        this._treeSummaryIndex = null;

        const titleEl = document.getElementById('cpo-title');
        if (titleEl) {
            // The Job Task's OWN description ("Snag List Resolution"), NOT its parent
            // Project's description ("Work Order Demo Data") - the previous version read the
            // wrong field.
            //
            // this.db.workOrder.no is now a pipe-joined "JobNo|JobTaskNo" composite (Work Order
            // table removal - see this file's own top-of-file doc comment, point 6) since Job
            // Task's own key is composite; the pipe is swapped for " / " here purely for display -
            // every OTHER read of workOrder.no/workOrderNo in this file compares the raw
            // pipe-joined value unchanged.
            const hasWO = !!this.db.workOrder;
            const titleText = hasWO
                ? 'Workorder ' + this.db.workOrder.no.replace('|', ' / ') + (this.db.workOrder.description ? (' | ' + this.db.workOrder.description) : '')
                : 'Capacity Planning Overview';

            // #cpo-title is a small flex row: title text + an optional audit-totals box. Both are
            // rebuilt here on every applyPlanningData() call (innerHTML='' below wipes whatever was
            // there before).
            titleEl.innerHTML = '';
            const titleTextEl = document.createElement('span');
            titleTextEl.className = 'cpo-title-text';
            titleTextEl.textContent = titleText;
            titleEl.appendChild(titleTextEl);

            // Title-bar audit-totals box (#cpo-title-audit) - "Requested: N hours | Assigned: N
            // hours" for THIS Work Order's own Day Planning lines, for the user to manually
            // cross-check against Section 3's per-day bars.
            //
            // FIFTH/FINAL design (2026-09-15, explicit final user instruction, after FOUR prior
            // attempts all failed/were superseded - see this add-in's project memory,
            // project_cpo_section3_exclude_flip_2026-09-15, for the full history: attempt 1 filtered
            // db.dayPlanningLines[] by workOrderNo with no date-window check; attempt 2 added a
            // date-window check to that SAME array; attempt 3 switched to summing renderWorkOrder()'s
            // own this._woEvents/computeWorkOrderTotals()/renderTitleAuditBox() machinery, a
            // client-side "reschedule preview" simulation window-relative to this.dates[0], not the
            // literal stored Plan Date; attempt 4 (server-side) summed via Job Task's "Planning Date
            // Filter" FlowFilter + tableext 50605's "Total Requested Hours"/"Total Assigned Hours"
            // FlowFields, but RECOMPUTED FRESH on every single applyPlanningData() payload against
            // whatever StartDate/EndDate window RefreshData currently had (i.e. it changed when the
            // user changed "Days to show" or hit Reset Position). This (5th) design keeps the SAME
            // AL-side FlowFields but moves the computation to a ONE-TIME snapshot: page 50618 "Opti
            // Job Task Card"'s "Capacity Planning Overview" ribbon action computes it once, over a
            // fixed 30-day-from-WorkDate() window, and passes it into page 50722 via SetJobTask -
            // codeunit_50604_DHXDataHandler.al's CPO_BuildPlanningDataJson_Paged now just forwards
            // that caller-supplied value straight into the JSON, unchanged, on every refresh. This
            // JS code itself is UNCHANGED by the 4th->5th switch - still a plain, direct read of
            // this.db.workOrder.requestedHoursTotal/assignedHoursTotal, no client-side derivation,
            // no dependency on Section 2's own event array. What changed is WHEN the AL side
            // computes the number, not how this code consumes it.
            //
            // DELIBERATE TRADEOFF (accepted by the user for simplicity): since this value is now a
            // FIXED SNAPSHOT taken at page-open time, it will NOT update at all while this page
            // stays open - not for an uncommitted Section 2/3 drag before Confirm (as before), and
            // now also not for a "Days to show" change or Reset Position (new in this 5th design).
            // Only closing and re-opening this page from the Job Task Card recomputes it.
            if (hasWO) {
                const auditEl = document.createElement('span');
                auditEl.className = 'cpo-title-audit-box';
                auditEl.id = 'cpo-title-audit';
                const round1 = function (v) { return Math.round((Number(v) || 0) * 10) / 10; };
                auditEl.textContent = 'Requested: ' + round1(this.db.workOrder.requestedHoursTotal) + ' hours | Assigned: ' + round1(this.db.workOrder.assignedHoursTotal) + ' hours';
                titleEl.appendChild(auditEl);
            }
        }

        const daysInput = document.getElementById('cpo-days-to-show-input');
        if (daysInput && this.db.daysToShow) daysInput.value = this.db.daysToShow;

        // V2 shows the baseline shortage in the demand timeline date header.
        // renderWoScheduler ends by calling this.renderWorkOrder(), which itself renders section 3
        // once using whatever this.measuredColumnWidth currently is (undefined on first load, so
        // it falls back to the COLUMN_WIDTH constant) - measureColumnWidth() can only read a REAL
        // rendered day-column cell, which does not exist until section 2 has painted at least once.
        this.renderWoScheduler(this.db);
        // Now that section 2 has real cells, measure the actual column width and re-render section
        // 3 once more with the correct value (cheap - see measureColumnWidth's own doc comment for
        // why this can't be done in the other order).
        this.measuredColumnWidth = this.measureColumnWidth();
        this.renderCapacityBars(this.db);
        this.renderCentralTree(this.db);
        this.bindScrollSync();
        this.demandRestoreScroll?.(priorDemandScroll);
        this.updateConfirmButtonState(); // fresh server data - clears the Confirm button's pending/enabled look too
        // True last step of every full load/reload cycle (initial ControlReady or a "Days to
        // show" change) - always hide, even on a re-entrant call, so the overlay never gets stuck;
        // this is the user's actual "processing is done, ready for the next action" signal.
        this.hideLoading();
    }

    /// <summary>
    /// Page Background Task pagination companion to applyPlanningData (2026-09-03) - merges a
    /// background-loaded remainder of "dayPlanningLines" (whole Skill+Job No.+Job Task No. groups
    /// that didn't fit RefreshData's first synchronous page, built by codeunit "CPO BG Other WO
    /// Data") into the already-rendered add-in, WITHOUT a full reset.
    ///
    /// Unlike request_assignment's much simpler AppendDayTaskLines (which only needs a tree
    /// rebuild - its board just displays rows, it doesn't derive anything FROM them), CPO's
    /// shortage/coverage engine (maxFlowDay/excludingWOFlow/currentPositionSkillShortage) and section 3's
    /// capacity bars are COMPUTED from the full company-wide dayPlanningLines set (capParts()'s
    /// "assigned" sum, aggregateOutstandingRequestsWithoutWO()'s baseline) - so every derived cache
    /// must be invalidated and sections 1/3/4 re-rendered once more of that set arrives. Section 2
    /// (this WO's own scheduler) is untouched - its own source (workOrderSequences[]) was always
    /// sent complete on the first SetPlanningData call, never paginated, so appending more OTHER
    /// Work Orders' lines can't add anything Section 2 would show. "groups[]" (Section 4's tree
    /// skeleton - which skills/Job/Task nodes exist) is likewise always already complete from the
    /// first call (a cheap, never-paginated pre-scan AL-side - see codeunit 50604's
    /// CPO_BuildPlanningDataJson_Paged doc comment) - only the LINES (chip-level detail) inside
    /// already-existing groups are what this call backfills, so renderCentralTree() just needs to
    /// re-run against the now-more-complete this.db.dayPlanningLines, no groups[] merge needed.
    ///
    /// The title bar's own audit-totals box (2026-09-15 - see applyPlanningData's own doc comment)
    /// is likewise NOT re-rendered here, for the opposite reason: it sums only THIS WO's own lines
    /// (workOrderNo === woNo), which are the Pass 1 set - already complete, unpaginated, from the
    /// very first applyPlanningData() call - and every line this method ever appends is, by AL's
    /// own Pass 3 query filter, guaranteed to belong to some OTHER Work Order. So the audit box's
    /// inputs never change here; nothing would be gained by recomputing it.
    /// </summary>
    appendOtherWorkOrderData(rawLines) {
        if (!this.db) return;
        const lines = Array.isArray(rawLines) ? rawLines : [];
        if (!lines.length) return;

        if (!Array.isArray(this.db.dayPlanningLines)) this.db.dayPlanningLines = [];
        this.db.dayPlanningLines.push(...lines);

        // Every cache derived from the (now more complete) dayPlanningLines set is stale -
        // same caches applyPlanningData() itself resets on a full load.
        this._excludingWOFlowArr = null;
        this._currentPositionSkillShortageArr = null;
        this._baseRequests = this.aggregateRequests();
        this._baselineWithoutWO = this.aggregateOutstandingRequestsWithoutWO();
        this._treeSummaryIndex = null;

        // V2 shows the baseline shortage in the demand timeline date header.
        this.renderCapacityBars(this.db);
        this.renderCentralTree(this.db);
        this.bindScrollSync();
    }

    /// <summary>
    /// Clears the one remaining sequence-anchor-dependent cache (Section 2's own
    /// currentPositionSkillShortage, which still needs each occurrence's CURRENT placement to
    /// allocate per-day shortage across sequence rows) - call after any anchor change (a
    /// single-row drag, or Section 3's bulk click-to-relocate). Section 1's own
    /// excludingWOFlow()/_excludingWOFlowArr is NOT anchor-dependent (2026-09-15 - see that
    /// method's own doc comment) and deliberately NOT cleared here anymore.
    /// </summary>
    resetAnchorDependentCaches() {
        this._currentPositionSkillShortageArr = null;
    }

    /// <summary>
    /// Reads the ACTUAL rendered day-column pixel width off a real, already-painted
    /// ".dhx_matrix_cell" - DHTMLX's own `column_width` config is just a hint; it auto-stretches
    /// every day column to fill however much width the host div's own CSS gives it whenever that's
    /// wider than column_width*dayCount (always true here), so section 3's plain-HTML day divs must
    /// match that ACTUAL rendered width, not the configured constant, to stay pixel-aligned with
    /// sections 1/2/4's real DHTMLX Scheduler instances.
    /// </summary>
    measureColumnWidth() {
        const cell = document.querySelector('#cpo-wo-scheduler .dhx_matrix_cell') || document.querySelector('#cpo-wo-summary .dhx_matrix_cell');
        const width = cell ? cell.getBoundingClientRect().width : 0;
        return width > 0 ? width : CapacityPlanningOverview.COLUMN_WIDTH;
    }

    /// <summary>Skill metadata lookup (color/textColor/border/dark/light) - reference's own "skillMeta". Falls back to a generic blue if the skill is unknown (defensive - should not happen for any skill AL actually sent).</summary>
    skillMeta(skill) {
        return this.skillMetaByCode[skill] || (this.db.skills && this.db.skills[0]) || { color: '#8fb7ee', border: '#5f8fd8', dark: '#5f8fd8', light: '#dbe8fb', textColor: '#26344e', assignedColor: '#63aa72' };
    }
    /// <summary>Alias kept for readability at call sites that specifically want "the color pair for this skill" rather than the full meta object - same data either way.</summary>
    skillColorFor(skill) { return this.skillMeta(skill); }

    // ================================================================================
    // Ported date/index helpers - reference's dayIndex/dplDayIndex/assignedDayIndex/
    // resourceAssignedHours/resourceRemaining (DHTMLXtempv112-app.js ~L30-40).
    // ================================================================================

    dayIndex(date) {
        if (!date || !this.startDate) return -1;
        return Math.round((new Date(date.getFullYear(), date.getMonth(), date.getDate()) - this.startDate) / 86400000);
    }
    dplDayIndex(line) { return this.dayIndex(cpoParseDateOnly(line.requestDate)); }
    assignedDayIndex(line) { return line.assignedDate ? this.dayIndex(cpoParseDateOnly(line.assignedDate)) : -1; }
    resourceAssignedHours(resourceName, dayIdx) {
        const lines = this.db.dayPlanningLines || [];
        let sum = 0;
        for (let i = 0; i < lines.length; i++) {
            const l = lines[i];
            if (l.assignedResourceNo === resourceName && this.assignedDayIndex(l) === dayIdx) sum += Number(l.assignedHours) || 0;
        }
        return sum;
    }
    resourceRemaining(r, dayIdx) {
        if (dayIdx < 0 || dayIdx >= this.dates.length || cpoIsWeekend(this.dates[dayIdx])) return 0;
        return Math.max(0, this.BASE_CAP - this.resourceAssignedHours(r.name, dayIdx));
    }

    // ================================================================================
    // Ported demand aggregation - reference's aggregateRequests/selectedWOKeys/
    // aggregateOutstandingRequestsWithoutWO (DHTMLXtempv112-app.js ~L77-102).
    // ================================================================================

    aggregateRequests() {
        const self = this;
        const out = this.dates.map(function () { const o = {}; self.skills.forEach(function (s) { o[s] = 0; }); return o; });
        (this.db.dayPlanningLines || []).forEach((line) => {
            const i = this.dplDayIndex(line);
            if (out[i]) out[i][line.requestedSkill] = (out[i][line.requestedSkill] || 0) + (Number(line.requestedHours) || 0);
        });
        return out;
    }

    selectedWOKeys() {
        const set = {};
        (this.db.workOrderSequences || []).forEach(function (s) { set[s.job + '|' + s.task] = true; });
        return set;
    }

    /// <summary>
    /// "Outstanding demand from every OTHER Job/Task NOT part of this WO's own sequences" - this
    /// baseline is what excludingWOFlow() runs maxFlowDay against DIRECTLY (2026-09-15) to report
    /// Section 1's own shortage/coverage numbers; currentPositionSkillShortage (Section 2) still
    /// uses it as the "before" side of its own before/after marginal-delta computation, isolating
    /// the added effect of THIS Work Order's own demand at its current placement.
    /// </summary>
    aggregateOutstandingRequestsWithoutWO() {
        const self = this;
        const selected = this.selectedWOKeys();
        const out = this.dates.map(function () { const o = {}; self.skills.forEach(function (s) { o[s] = 0; }); return o; });
        (this.db.dayPlanningLines || []).forEach((line) => {
            if (selected[line.job + '|' + line.task]) return;
            const i = this.dplDayIndex(line);
            if (!out[i]) return;
            const requested = Number(line.requestedHours) || 0;
            const assigned = Math.min(requested, Number(line.assignedHours) || 0);
            const outstanding = Math.max(0, requested - assigned);
            out[i][line.requestedSkill] = (out[i][line.requestedSkill] || 0) + outstanding;
        });
        return out;
    }

    // ================================================================================
    // The max-flow shortage/coverage engine - near-verbatim port of the reference's maxFlowDay/
    // idxWork/workOrderExtra/evaluateWO/currentPositionShortage/currentPositionSkillShortage
    // (DHTMLXtempv112-app.js ~L104-197) - Section 1's own evaluateWO/currentPositionShortage were
    // later replaced 2026-09-15 by excludingWOFlow, see that method's own doc comment; the rest
    // (maxFlowDay/idxWork/workOrderExtraCurrent/currentPositionSkillShortage) remain as ported.
    // Source/resource-nodes/skill-nodes/sink flow network,
    // Edmonds-Karp-style BFS augmenting-path max-flow - same algorithm, same node numbering
    // convention, same edge-capacity rules (resource->skill edges are effectively uncapped at
    // 9999; skill->sink edges carry that day's requested hours for that skill).
    // ================================================================================

    /// <summary>
    /// Computes max-flow for ONE day given a {skill: requestedHours} map, matching resource supply
    /// (this.resourceRemaining) against demand via a flow network: source -> one node per resource
    /// (capacity = that resource's remaining hours that day) -> one node per skill the resource
    /// holds (uncapped) -> sink (capacity = that skill's requested hours). The resulting matched
    /// flow per skill is CAPPED BY DEMAND, not supply - this is the property that makes a broad
    /// real resource pool safe to feed in (unlike the earlier simplified sum-of-capacity formula,
    /// a bigger pool cannot inflate coverage past 100%).
    /// </summary>
    maxFlowDay(dayIdx, requestMap) {
        const dates = this.dates, skills = this.skills, resources = this.db.resources || [];
        if (dayIdx < 0 || dayIdx >= dates.length || cpoIsWeekend(dates[dayIdx])) {
            const bySkill = {};
            skills.forEach(function (s) { bySkill[s] = { requested: 0, matched: 0, shortage: 0, coverage: 100 }; });
            return { totalRequested: 0, totalMatched: 0, totalShortage: 0, bySkill: bySkill };
        }
        const R = resources.length, S = skills.length, source = 0, r0 = 1, s0 = r0 + R, sink = s0 + S, N = sink + 1;
        const cap = []; for (let i = 0; i < N; i++) cap.push(new Array(N).fill(0));
        const orig = []; for (let i = 0; i < N; i++) orig.push(new Array(N).fill(0));
        const add = function (u, v, c) { cap[u][v] += c; orig[u][v] += c; };
        const self = this;
        resources.forEach(function (r, ri) {
            add(source, r0 + ri, self.resourceRemaining(r, dayIdx));
            (r.skills || []).forEach(function (sk) { const si = skills.indexOf(sk); if (si >= 0) add(r0 + ri, s0 + si, 9999); });
        });
        skills.forEach(function (sk, si) { add(s0 + si, sink, requestMap[sk] || 0); });

        let flow = 0;
        while (true) {
            const parent = new Array(N).fill(-1); parent[source] = source;
            const q = [source];
            for (let qi = 0; qi < q.length && parent[sink] === -1; qi++) {
                const u = q[qi];
                for (let v = 0; v < N; v++) if (parent[v] === -1 && cap[u][v] > 1e-9) { parent[v] = u; q.push(v); if (v === sink) break; }
            }
            if (parent[sink] === -1) break;
            let aug = Infinity;
            for (let v = sink; v !== source; v = parent[v]) aug = Math.min(aug, cap[parent[v]][v]);
            for (let v = sink; v !== source; v = parent[v]) { const u = parent[v]; cap[u][v] -= aug; cap[v][u] += aug; }
            flow += aug;
        }

        const bySkill = {};
        let totalRequested = 0;
        skills.forEach(function (sk, si) {
            const requested = requestMap[sk] || 0;
            const matched = orig[s0 + si][sink] - cap[s0 + si][sink];
            const shortage = Math.max(0, requested - matched);
            bySkill[sk] = { requested: requested, matched: matched, shortage: shortage, coverage: requested ? Math.round(matched / requested * 100) : 100 };
            totalRequested += requested;
        });
        return { totalRequested: totalRequested, totalMatched: flow, totalShortage: Math.max(0, totalRequested - flow), bySkill: bySkill };
    }

    /// <summary>Walks forward from day index `start`, landing on the `wd`-th workday (1-based, weekends skipped) - reference's own "idxWork".</summary>
    idxWork(start, wd) {
        const dates = this.dates;
        let i = start;
        while (i < dates.length && cpoIsWeekend(dates[i])) i++;
        let c = 1;
        while (i < dates.length && c < wd) { i++; while (i < dates.length && cpoIsWeekend(dates[i])) i++; c++; }
        return i;
    }
    /// <summary>
    /// Stable per-OCCURRENCE identity for occurrenceAnchors (2026-09-04, replacing an earlier
    /// per-SEQUENCE-ROW design) - one sequence row (Skill+Job+Task+SequenceNo) can carry several
    /// individually-dated occurrences (workOrderSequences[].workdays[], each a real Day Planning
    /// line), and the user explicitly corrected that dragging ONE of those must not move the
    /// others: "I want effected on 15 sep only, the others of day plannings should be stay same".
    /// `wd` (the workday number) is part of the key precisely so each occurrence under the same
    /// sequence gets its own independent slot.
    /// </summary>
    occurrenceKey(seq, wd) {
        return (seq.job || '') + '|' + (seq.task || '') + '|' + (seq.skill || '') + '|' + (seq.sequenceNo == null ? '' : seq.sequenceNo) + '|' + wd;
    }
    /// <summary>This occurrence's CURRENT day-index - its own override if it was moved (individually or by section 3's bulk relocate), else its natural, never-moved position (idxWork(0, wd), which is exactly wherever AL's own workOrderSequences[] currently has it, since occurrenceAnchors is empty on every fresh load).</summary>
    getOccurrenceDayIndex(seq, wd) {
        const key = this.occurrenceKey(seq, wd);
        return Object.prototype.hasOwnProperty.call(this.occurrenceAnchors, key) ? this.occurrenceAnchors[key] : this.idxWork(0, wd);
    }
    setOccurrenceDayIndex(seq, wd, dayIndex) {
        this.occurrenceAnchors[this.occurrenceKey(seq, wd)] = dayIndex;
    }

    /// <summary>
    /// Cross-row reassignment (2026-09-04, explicit user request: "as long as same skill, and
    /// there is vacant sequence for a day then user must able to move single day planning from
    /// sequence 2 into sequence 1 in same day") - moves ONE occurrence out of `sourceSeq.workdays`
    /// and into `targetSeq.workdays`, landing at `targetDayIndex`. Deliberately narrower than the
    /// user's literal wording per their own follow-up answer: only allowed between two sequences
    /// that share the same Job No./Job Task No. (just a different Sequence No.) AND the same
    /// Skill, and only onto a genuinely vacant slot (no existing occurrence of targetSeq already
    /// sitting on that exact day) - returns false and mutates nothing on any mismatch, letting the
    /// caller's unconditional renderWorkOrder() snap the dragged bar back to its untouched origin.
    ///
    /// `wd` numbers are otherwise just a per-sequence identity tag (idxWork(0, wd) only matters as
    /// a FALLBACK default position - see getOccurrenceDayIndex), so reusing the source's own `wd`
    /// on the target is fine UNLESS targetSeq already has an unrelated occurrence tagged with that
    /// same number (their identity keys would collide and overwrite each other) - in that case the
    /// smallest free integer above it is used instead.
    ///
    /// pendingSequenceMoves tracks the TRUE original (job/task/skill/sequenceNo/wd - i.e. exactly
    /// what's still persisted in BC right now) for confirmChanges to find later, since after this
    /// move idxWork(0, newWd) under targetSeq no longer corresponds to any real BC date/sequence -
    /// it's a synthetic identity that only exists locally until Confirm. Carries the ORIGINAL
    /// identity forward (not just "whatever it was one move ago") so a same-session move-then-move
    /// (A into B, then B into C, before ever confirming) still traces back to the one real BC
    /// record - see confirmChanges' own doc comment for how this is consumed.
    /// </summary>
    moveOccurrenceToSequence(sourceSeqIndex, wd, targetSeqIndex, targetDayIndex) {
        const sequences = (this.db && this.db.workOrderSequences) || [];
        const sourceSeq = sequences[sourceSeqIndex];
        const targetSeq = sequences[targetSeqIndex];
        if (!sourceSeq || !targetSeq || sourceSeq === targetSeq) return false;
        if (sourceSeq.job !== targetSeq.job || sourceSeq.task !== targetSeq.task || sourceSeq.skill !== targetSeq.skill) return false;
        if (!Array.isArray(sourceSeq.workdays) || sourceSeq.workdays.indexOf(wd) === -1) return false;

        const self = this;
        const targetWorkdays = Array.isArray(targetSeq.workdays) ? targetSeq.workdays : (targetSeq.workdays = []);
        const occupied = targetWorkdays.some(function (existingWd) { return self.getOccurrenceDayIndex(targetSeq, existingWd) === targetDayIndex; });
        if (occupied) return false;

        const oldKey = this.occurrenceKey(sourceSeq, wd);
        const priorMove = this.pendingSequenceMoves[oldKey];
        const trueOriginalSequenceNo = priorMove ? priorMove.originalSequenceNo : sourceSeq.sequenceNo;
        const trueOriginalWd = priorMove ? priorMove.originalWd : wd;
        const hours = sourceSeq.hoursByWorkday ? sourceSeq.hoursByWorkday[wd] : undefined;

        sourceSeq.workdays.splice(sourceSeq.workdays.indexOf(wd), 1);
        if (sourceSeq.hoursByWorkday) delete sourceSeq.hoursByWorkday[wd];
        delete this.occurrenceAnchors[oldKey];
        if (priorMove) delete this.pendingSequenceMoves[oldKey];

        let newWd = wd;
        while (targetWorkdays.indexOf(newWd) !== -1) newWd++;
        targetWorkdays.push(newWd);
        targetWorkdays.sort(function (a, b) { return a - b; });
        if (!targetSeq.hoursByWorkday) targetSeq.hoursByWorkday = {};
        if (hours != null) targetSeq.hoursByWorkday[newWd] = hours;
        this.setOccurrenceDayIndex(targetSeq, newWd, targetDayIndex);

        this.pendingSequenceMoves[this.occurrenceKey(targetSeq, newWd)] = {
            originalSequenceNo: trueOriginalSequenceNo,
            originalWd: trueOriginalWd
        };
        return true;
    }

    /// <summary>
    /// Per-OCCURRENCE placement of this Work Order's own workOrderSequences[] demand - each
    /// individual occurrence at ITS OWN current day-index (getOccurrenceDayIndex), returning a
    /// per-day {skill: hours} map - reference's own "workOrderExtra", kept under its "Current"
    /// name (2026-09-04) now that the uniform-`start`-anchor variant this used to sit alongside
    /// (the old "workOrderExtra(start)"/evaluateWO(start) pair, section 1's former "Calculated
    /// conclusion" hypothetical-placement scan) was removed 2026-09-15 - see excludingWOFlow's own
    /// doc comment for why. Used by currentPositionSkillShortage (Section 2's own per-day/
    /// per-sequence shortage allocation) and renderWorkOrder (Section 2's own bar placement) -
    /// Section 1 no longer uses any WO-placement-dependent calculation at all.
    /// </summary>
    workOrderExtraCurrent() {
        const self = this;
        const extra = this.dates.map(function () { const o = {}; self.skills.forEach(function (s) { o[s] = 0; }); return o; });
        (this.db.workOrderSequences || []).forEach(function (seq) {
            (seq.workdays || []).forEach(function (wd) {
                const idx = self.getOccurrenceDayIndex(seq, wd);
                if (idx >= 0 && idx < self.dates.length) {
                    const hrs = (seq.hoursByWorkday && seq.hoursByWorkday[wd] != null) ? Number(seq.hoursByWorkday[wd]) : 8;
                    extra[idx][seq.skill] = (extra[idx][seq.skill] || 0) + hrs;
                }
            });
        });
        return extra;
    }
    /// <summary>
    /// Per-day max-flow shortage/coverage of ALL day planning in the active window EXCLUDING this
    /// project task's own demand (2026-09-15, explicit user request/correction) - reads
    /// maxFlowDay's own result for this._baselineWithoutWO[i] DIRECTLY, with nothing of this WO's
    /// own demand ever added back in. this._baselineWithoutWO is already built excluding this WO's
    /// own Job No./Job Task No. (see aggregateOutstandingRequestsWithoutWO's own doc comment) -
    /// same "company-wide minus the inspected WO" direction Sections 3/4 now use (see this class's
    /// own header doc comment, point 5) - so no new AL data or exclusion logic was needed here,
    /// only a different way of consuming the SAME baseline this file already computed.
    ///
    /// SUPERSEDES the former evaluateWO(start)/currentPositionShortage() pair (both removed), which
    /// instead computed a MARGINAL/ADDED-shortage delta: add this WO's own demand (hypothetically
    /// placed at a candidate `start`, or at each occurrence's actual current position) on top of
    /// the SAME _baselineWithoutWO, re-run maxFlowDay, and report the INCREASE in totalShortage
    /// caused by that addition ("how much worse do things get because of me"). The user explicitly
    /// asked for Section 1 to instead report the shortage/coverage of "all day planning in the
    /// window excluding this project task" directly - i.e. the baseline's own shortage, full stop,
    /// not a before/after delta - so this method just stops adding this WO's demand back in.
    ///
    /// A direct consequence, called out explicitly since it changes observed UI behavior: the
    /// result is now POSITION-INDEPENDENT - dragging an occurrence in Section 2 no longer changes
    /// Section 1's numbers at all (renderWorkOrder() still calls
    /// woSummaryScheduler.setCurrentView(...) after a drag, which is harmless - the cell templates
    /// just re-read the same cached, unchanged values). This is the CORRECT and INTENDED
    /// consequence of "excluding this project task": a number that excludes this task's demand by
    /// definition cannot depend on where that (excluded) demand currently sits. Cached for the
    /// lifetime of the current payload (this.db), same as _baselineWithoutWO itself - unlike its
    /// predecessor, deliberately NOT cleared by resetAnchorDependentCaches() (see that method's own
    /// doc comment).
    /// </summary>
    excludingWOFlow() {
        if (this._excludingWOFlowArr) return this._excludingWOFlowArr;
        const out = this.dates.map((d, i) => {
            if (cpoIsWeekend(d)) return null;
            const flow = this.maxFlowDay(i, this._baselineWithoutWO[i]);
            return {
                totalRequested: flow.totalRequested,
                totalShortage: flow.totalShortage,
                coverage: flow.totalRequested ? Math.round((flow.totalRequested - flow.totalShortage) / flow.totalRequested * 100) : 100
            };
        });
        this._excludingWOFlowArr = out;
        return out;
    }
    /// <summary>Same as currentPositionShortage but broken out per skill - reference's own "currentPositionSkillShortage", used by renderWorkOrder() to allocate each day's shortage across the sequence rows actually contributing to it.</summary>
    currentPositionSkillShortage() {
        if (this._currentPositionSkillShortageArr) return this._currentPositionSkillShortageArr;
        const self = this;
        const extra = this.workOrderExtraCurrent();
        const out = this.dates.map(function () { const o = {}; self.skills.forEach(function (s) { o[s] = 0; }); return o; });
        for (let i = 0; i < this.dates.length; i++) {
            if (cpoIsWeekend(this.dates[i])) continue;
            const before = this.maxFlowDay(i, this._baselineWithoutWO[i]);
            const combined = {};
            this.skills.forEach((s) => { combined[s] = (this._baselineWithoutWO[i][s] || 0) + (extra[i][s] || 0); });
            const after = this.maxFlowDay(i, combined);
            this.skills.forEach(function (s) {
                out[i][s] = Math.max(0, (after.bySkill[s] ? after.bySkill[s].shortage : 0) - (before.bySkill[s] ? before.bySkill[s].shortage : 0));
            });
        }
        this._currentPositionSkillShortageArr = out;
        return out;
    }

    // ================================================================================
    // Shared base Scheduler config / view-teardown - unchanged from before this pivot.
    // ================================================================================

    configureBaseScheduler(s) {
        s.config.drag_create = false;
        s.config.drag_resize = false;
        s.config.details_on_create = false;
        s.config.details_on_dblclick = false;
        s.config.readonly_form = true;
        // Double-clicking an empty cell would otherwise create a "New event" and open the
        // standard DHTMLX lightbox - block both (shared by Overview + Dashboard).
        s.config.dblclick_create = false;
        if (!s._cpoNoLightbox) {
            s._cpoNoLightbox = true;
            s.attachEvent('onBeforeLightbox', function () { return false; });
        }
        s.config.header = [];
        if (s.xy) s.xy.nav_height = 0;
    }
    teardownView(s, name) {
        if (s.matrix && s.matrix[name]) {
            if (typeof s.deleteView === 'function') s.deleteView(name);
            delete s.matrix[name];
        }
    }

    // ================================================================================
    // Section 1 - Stats header (2-row synthetic Scheduler timeline, cell_template HTML). Originally
    // a near-verbatim port of the reference's createWorkOrderSummaryScheduler/
    // workordersummary_cell_class/_cell_value (DHTMLXtempv112-app.js ~L211-253), reading
    // this.evaluateWO(idx)/this.currentPositionShortage()[idx] (a before/after MARGINAL-shortage
    // delta) LIVE at render time instead of a pre-computed AL "statsRows" array. 2026-09-15,
    // explicit user request: both rows now read this.excludingWOFlow()[idx] instead - the DIRECT
    // shortage/coverage of all day planning in the window EXCLUDING this project task, no
    // before/after delta - see excludingWOFlow's own doc comment for the full reasoning and its
    // consequence (the result is now independent of this WO's own placement).
    // ================================================================================

    renderWoSummaryScheduler(json) {
        if (typeof Scheduler === 'undefined') {
            console.error('CapacityPlanningOverview: DHX Scheduler library not loaded.');
            return;
        }
        if (!this.woSummaryScheduler) this.woSummaryScheduler = Scheduler.getSchedulerInstance();
        const s = this.woSummaryScheduler;
        s.plugins({ timeline: true });
        this.configureBaseScheduler(s);
        this.teardownView(s, 'workordersummary');

        if (this.dates.length === 0) return;

        const self = this;
        const sections = [
            { key: 'fit', section_id: 'fit', label: 'Calculated conclusion' },
            { key: 'shortage', section_id: 'shortage', label: 'Current position shortage' }
        ];

        s.createTimelineView({
            name: 'workordersummary',
            render: 'bar',
            x_unit: 'day',
            x_step: 1,
            x_size: this.dates.length,
            x_date: '%d %M',
            first_hour: 6,
            last_hour: 18,
            y_unit: sections,
            y_property: 'section_id',
            dy: CapacityPlanningOverview.CALC_ROW_HEIGHT,
            section_autoheight: false,
            column_width: CapacityPlanningOverview.COLUMN_WIDTH,
            dx: CapacityPlanningOverview.ROW_LABEL_WIDTH,
            scrollable: true,
            cell_template: true,
            scale_height: CapacityPlanningOverview.SCALE_HEIGHT
        });

        s.date.workordersummary_start = function () { return self.dates[0]; };
        s.templates.workordersummary_scalex_class = function (date) { return cpoDayOffClass(date, 'cpo-weekend-scale'); };
        s.templates.workordersummary_row_class = function (section) { return section.key === 'shortage' ? 'cpo-wo-summary-divider' : ''; };
        s.templates.workordersummary_cell_class = function (evs, date, section) {
            const idx = self.dayIndex(date);
            if (cpoIsWeekend(date)) return 'cpo-weekend-cell';
            if (cpoIsHoliday(date)) return 'cpo-holiday-cell';
            if (section.key === 'fit') {
                const ev = self.excludingWOFlow()[idx];
                if (!ev) return 'cpo-wo-fit-off';
                return ev.totalShortage === 0 ? 'cpo-wo-fit-good' : (ev.coverage >= 85 ? 'cpo-wo-fit-tight' : 'cpo-wo-fit-bad');
            }
            if (section.key === 'shortage') {
                const ev = self.excludingWOFlow()[idx];
                const val = ev ? ev.totalShortage : 0;
                const cls = val === 0 ? 'cpo-wo-short-good' : (val <= 8 ? 'cpo-wo-short-small' : 'cpo-wo-short-bad');
                return cls + ' cpo-wo-summary-divider-cell';
            }
            return '';
        };
        // Both rows now read the SAME excludingWOFlow() result (2026-09-15 - see that method's own
        // doc comment) - "fit" shows it as a coverage percentage, "shortage" as raw hours; they are
        // intentionally two views of one number, not two independent calculations, now that neither
        // depends on this WO's own demand/placement at all.
        s.templates.workordersummary_cell_value = function (evs, date, section) {
            const idx = self.dayIndex(date);
            if (idx < 0 || idx >= self.dates.length) return '';
            if (section.key === 'fit') {
                if (cpoIsWeekend(date)) return '<div class="cpo-wo-cell-text"><b>\u2014</b><small>off</small></div>';
                const ev = self.excludingWOFlow()[idx];
                if (!ev) return '<div class="cpo-wo-cell-text"><b>\u2014</b><small>outside</small></div>';
                return '<div class="cpo-wo-cell-text"><b>' + ev.coverage + '%</b><small>' + (ev.totalShortage ? (ev.totalShortage + 'h shortage') : 'no shortage') + '</small></div>';
            }
            if (section.key === 'shortage') {
                if (cpoIsWeekend(date)) return '<div class="cpo-wo-cell-text"><b>\u2014</b><small>off</small></div>';
                const ev = self.excludingWOFlow()[idx];
                const v = ev ? ev.totalShortage : 0;
                return '<div class="cpo-wo-cell-text"><b>' + v + 'h</b><small>' + (v ? 'shortage' : 'no shortage') + '</small></div>';
            }
            return '';
        };

        s.init('cpo-wo-summary', this.dates[0], 'workordersummary');
    }

    // ================================================================================
    // Section 2 - the WO's own Day Planning sequence rows, a REAL Scheduler timeline with native
    // drag. Near-verbatim port of the reference's createWorkOrderScheduler/renderWorkOrder/
    // workOrderAssignmentState (DHTMLXtempv112-app.js ~L255-372) - events are positioned via
    // idxWork(anchor, workday-offset), same as the reference's own idxWork(woAnchor, ...), except
    // `anchor` is now EACH INDIVIDUAL OCCURRENCE's own independent getOccurrenceDayIndex(seq, wd)
    // (2026-09-04), not one shared value for the whole WO, nor even one shared value per sequence
    // row - dragging a bar shifts ONLY that one occurrence and re-renders client-side; nothing
    // reaches AL until the user clicks Confirm (§3.1/§13.1x - see bindConfirmButton/confirmChanges).
    // ================================================================================

    renderWoScheduler(json) {
        if (typeof Scheduler === 'undefined') {
            console.error('CapacityPlanningOverview: DHX Scheduler library not loaded.');
            return;
        }
        if (!this.woScheduler) this.woScheduler = Scheduler.getSchedulerInstance();
        const s = this.woScheduler;
        // DHTMLX's native tooltip plugin is deliberately NOT loaded here - this section already
        // renders its own richer hover tooltip (attachEventTooltip -> #cpo-event-tip, called below),
        // and loading both at once showed two overlapping tooltip boxes on the same hover (the
        // plain DHTMLX default alongside the custom one) - see the identical fix on the central
        // tree's scheduler below.
        s.plugins({ timeline: true });
        this.configureBaseScheduler(s);
        s.config.drag_move = true;
        s.config.drag_resize = false;
        this.teardownView(s, 'workorder');

        const sequences = Array.isArray(json && json.workOrderSequences) ? json.workOrderSequences : [];

        if (this.dates.length === 0) {
            this.applySchedulerContainerHeight(0);
            return;
        }

        const self = this;
        const sections = this.demandSections();
        this.applySchedulerContainerHeight(sections.length);

        s.createTimelineView({
            name: 'workorder',
            render: 'bar',
            x_unit: 'day',
            x_step: 1,
            x_size: this.dates.length,
            x_date: '%d %M',
            first_hour: 6,
            last_hour: 18,
            y_unit: sections,
            y_property: 'section_id',
            dy: CapacityPlanningOverview.ROW_HEIGHT,
            event_dy: CapacityPlanningOverview.ROW_HEIGHT - 8,
            section_autoheight: false,
            column_width: CapacityPlanningOverview.COLUMN_WIDTH,
            dx: CapacityPlanningOverview.ROW_LABEL_WIDTH,
            scrollable: true,
            cell_template: false,
            // Own independent header (2026-09-04) - matches section 4's own long-standing pattern
            // instead of section 1's (see applySchedulerContainerHeight's own comment and this
            // section's updated doc comment for why relying on a SIBLING instance's header was the
            // actual root cause of a user-reported horizontal-scroll visual seam between sections
            // 1 and 2, and why giving each instance its own header removes the need for the two to
            // ever stay pixel-continuous with each other).
            scale_height: CapacityPlanningOverview.SCALE_HEIGHT
        });

        s.date.workorder_start = function () { return self.dates[0]; };
        s.templates.workorder_scale_date = function (date) {
            return self.v2DemandDateHeader(date);
        };
        s.templates.workorder_scale_header = function () {
            return '<span class="cpo-v2-date-axis-label">Existing shortage shown in red</span>';
        };
        s.templates.workorder_scalex_class = function (date) { return cpoDayOffClass(date, 'cpo-weekend-scale'); };
        s.templates.workorder_cell_class = function (evs, date) { return cpoDayOffClass(date, 'cpo-weekend-cell'); };
        s.templates.workorder_cell_value = function () { return ''; };
        s.templates.event_class = function (a, b, e) { return 'cpo-planner-event cpo-wo-request-event cpo-skill-' + cpoSlug(e.skill) + ((Number(e.shortageHours) || 0) > 0 ? ' cpo-wo-capacity-shortage' : '') + self.demandEventClass(e); };
        s.templates.event_bar_text = function (a, b, e) {
            const meta = e.demandLevel === 'task' ? {dark:'#819ba8',light:'#edf1f3'} : self.skillMeta(e.skill);
            const pct = Math.max(0, Math.min(100, Number(e.assignedPct) || 0));
            const shortage = Number(e.shortageHours) || 0;
            const caption = shortage > 0
                ? '<span class="cpo-wo-event-main">' + (e.floatIcon || '') + e.hours + 'h</span><span class="cpo-wo-event-shortage-caption" aria-label="Shortage ' + shortage + ' hours">−' + shortage + 'h</span>'
                : '<span class="cpo-wo-event-main">' + (e.floatIcon || '') + e.hours + 'h</span>';
            return '<span class="cpo-wo-event-heat" style="' + (meta.textColor ? '--skill-text:' + cpoEsc(meta.textColor) + ';' : '') + 'background:linear-gradient(to right,' + meta.dark + ' 0 ' + pct + '%,' + meta.light + ' ' + pct + '% 100%)">' + caption + '</span>';
        };
        this.bindDemandHierarchy?.(s);

        s.init('cpo-wo-scheduler', this.dates[0], 'workorder');
        if (!this._demandTooltipBound) { this._demandTooltipBound = true; this.attachEventTooltip(s, 'cpo-wo-scheduler'); }
        this.renderWorkOrder();
    }

    v2DemandDateHeader(date) {
        const idx = this.dayIndex(date);
        const info = this.excludingWOFlow()[idx];
        const day = date.toLocaleDateString('en-GB', { day: 'numeric', month: 'short' });
        const title = !info ? day + ' · non-working day' :
            day + ' · existing planning: ' + (info.totalShortage ? cpoHoursText(info.totalShortage) + ' shortage' : 'no shortage') + ' · ' + info.coverage + '% coverage';
        return '<span class="cpo-v2-date" title="' + cpoEsc(title) + '">' +
            '<span>' + cpoEsc(day) + '</span>' +
            (info?.totalShortage > 0 ? '<small class="cpo-v2-baseline-shortage">−' + cpoEsc(cpoHoursText(info.totalShortage)) + '</small>' : '') +
            '</span>';
    }

    /// <summary>Per-day/per-sequence assigned%/resource/time summary for the sequence rows' event bars - reference's own "workOrderAssignmentState".</summary>
    workOrderAssignmentState(seq, dayIdx) {
        if (dayIdx < 0 || dayIdx >= this.dates.length) return { pct: 0, resource: '', assignedTime: '\u2014' };
        // workOrderNo equality (2026-09-03 addition) - db.workOrderSequences[] (seq) is always the
        // INSPECTED Work Order's own data, but db.dayPlanningLines now also carries every OTHER
        // Work Order's rows (see this file's own architecture-pivot doc comment) - without this
        // check, an other WO's line that coincidentally shares job/task/skill/sequenceNo with this
        // WO's own sequence would double up into this WO's own assignment stats.
        const woNo = this.db.workOrder && this.db.workOrder.no;
        const lines = (this.db.dayPlanningLines || []).filter((line) =>
            line.workOrderNo === woNo &&
            line.job === seq.job &&
            line.task === seq.task &&
            line.requestedSkill === seq.skill &&
            String(line.sequenceNo == null ? '' : line.sequenceNo) === String(seq.sequenceNo == null ? '' : seq.sequenceNo) &&
            this.dplDayIndex(line) === dayIdx
        );
        const requested = lines.reduce(function (n, line) { return n + (Number(line.requestedHours) || 0); }, 0);
        const assigned = lines.reduce(function (n, line) { return n + Math.min(Number(line.requestedHours) || 0, Number(line.assignedHours) || 0); }, 0);
        const assignedLines = lines.filter(function (line) { return (Number(line.assignedHours) || 0) > 0; });
        const resources = [];
        assignedLines.forEach(function (line) { if (line.assignedResourceNo && resources.indexOf(line.assignedResourceNo) === -1) resources.push(line.assignedResourceNo); });
        const times = [];
        assignedLines.forEach(function (line) {
            if (line.assignedStartTime && line.assignedEndTime) {
                const t = line.assignedStartTime + '\u2013' + line.assignedEndTime;
                if (times.indexOf(t) === -1) times.push(t);
            }
        });
        return {
            pct: requested ? Math.max(0, Math.min(100, assigned / requested * 100)) : 0,
            resource: resources.join(', '),
            assignedTime: times.join(', ') || '\u2014'
        };
    }

    /// <summary>
    /// Rebuilds section 2's events from db.workOrderSequences, each individual OCCURRENCE
    /// positioned at ITS OWN current day-index (getOccurrenceDayIndex, 2026-09-04 - no longer one
    /// shared woAnchor for the whole WO, nor even one anchor per sequence row - see
    /// occurrenceAnchors' own doc comment), allocating each day's currentPositionSkillShortage()
    /// across the sequence cells that actually contribute to it (never double-counted - a running
    /// "remaining" pool per day/skill is depleted as each sequence event claims its share) -
    /// near-verbatim port of the reference's own "renderWorkOrder". Also refreshes section 1
    /// (setCurrentView forces its cell templates to re-read the now-current occurrence
    /// anchors/caches) and re-renders section 3 (its "shortage" figure and, cosmetically, its
    /// single-day highlight both depend on this) - section 4 is deliberately NOT touched here (its
    /// own data has no anchor dependency at all, matching the reference).
    ///
    /// KNOWN PITFALL, worth over-documenting since it caused two consecutive wrong fixes in one
    /// session (2026-09-15, see &sect;13.12/13.13 of the technical PDF): the `events` array built
    /// here is a client-side, WINDOW-RELATIVE "reschedule preview" of db.workOrderSequences[] -
    /// each occurrence's day-index comes from getOccurrenceDayIndex(seq, wd), which repositions it
    /// relative to THIS.DATES[0] (the currently visible window's own start), NOT from the literal
    /// "Plan Date" stored on the real Day Planning record. `hours`/`requestedHours` here come from
    /// seq.hoursByWorkday[wd] (defaulting to 8 if AL sent none) - again NOT a re-read of
    /// db.dayPlanningLines[]'s own requestedHours field. This is a SEPARATE data path/concept from
    /// db.dayPlanningLines[] entirely (matches this file's own drag/moveWorkOrderToDay design: pure
    /// client-side simulation, no AL round-trip until Confirm) - what Section 2 visibly shows on
    /// screen is this array, always, regardless of what real calendar date any given occurrence's
    /// underlying Day Planning row actually carries. The two arrays can legitimately disagree about
    /// which calendar day an occurrence "is on" - any FUTURE code meant to reconcile against what
    /// Section 2 visibly renders should be aware of this rather than assuming db.dayPlanningLines[]
    /// tells the same story. (The title-bar audit-totals box used to read a totals-of-this-array
    /// helper for exactly this reason - as of 2026-09-15 it no longer does, see
    /// applyPlanningData()'s own title-block doc comment: it now reads a plain AL-computed field
    /// instead, by explicit final user design, precisely to get OUT of this array's window-relative
    /// semantics.)
    /// </summary>
    renderWorkOrder() {
        if (!this.woScheduler) return;
        const self = this;
        const shortage = this.currentPositionSkillShortage();
        const shortageRemaining = shortage.map((day) => {
            const o = {};
            this.skills.forEach(function (skill) { o[skill] = Number(day && day[skill]) || 0; });
            return o;
        });

        const sequences = Array.isArray(this.db && this.db.workOrderSequences) ? this.db.workOrderSequences : [];
        const events = [];
        let id = 1;
        sequences.forEach(function (seq, seqIndex) {
            (seq.workdays || []).forEach(function (wd) {
                const idx = self.getOccurrenceDayIndex(seq, wd);
                if (idx < 0 || idx >= self.dates.length) return;
                const d = self.dates[idx];
                const start = new Date(d); start.setHours(8, 0, 0, 0);
                const end = new Date(d); end.setHours(16, 0, 0, 0);
                const assignment = self.workOrderAssignmentState(seq, idx);
                const requestedHours = Number((seq.hoursByWorkday && seq.hoursByWorkday[wd] != null) ? seq.hoursByWorkday[wd] : 8);
                const remaining = Number(shortageRemaining[idx] && shortageRemaining[idx][seq.skill]) || 0;
                const shortageHours = Math.max(0, Math.min(requestedHours, remaining));
                if (shortageRemaining[idx]) shortageRemaining[idx][seq.skill] = Math.max(0, remaining - shortageHours);

                events.push({
                    id: 'cpowo' + (id++),
                    start_date: start,
                    end_date: end,
                    text: '',
                    section_id: 'seq:' + seqIndex,
                    seqIndex: seqIndex,
                    skill: seq.skill,
                    hours: requestedHours,
                    requestedHours: requestedHours,
                    assignedHours: Number(assignment.pct) ? Math.round(requestedHours * assignment.pct / 100) : 0,
                    workday: wd,
                    dayIndex: idx,
                    shortageHours: shortageHours,
                    job: seq.job,
                    // Section 2 is always scoped to the ONE inspected Job Task (db.project/
                    // db.workOrder are that same Job's/Job Task's own root-level description
                    // objects, already sent for every payload regardless of section) - reused here
                    // rather than adding a per-sequence AL field, since every section-2 event shares
                    // the same job/task by definition. See eventTooltipHtml's own doc comment.
                    jobDescription: (self.db.project && self.db.project.description) || '',
                    task: seq.task,
                    taskDescription: (self.db.workOrder && self.db.workOrder.description) || '',
                    lineNo: seq.lineNo,
                    sequenceNo: seq.sequenceNo || '',
                    kind: 'workorder',
                    assignedPct: assignment.pct,
                    assignedResource: assignment.resource,
                    assignedResourceNo: assignment.resource,
                    assignedTime: assignment.assignedTime,
                    planStatus: ''
                });
            });
        });

        this.woScheduler.clearAll();
        this.woScheduler.parse(this.demandEvents(events), 'json');
        this.woScheduler.setCurrentView(this.dates[0], 'workorder');
        if (this.woSummaryScheduler) this.woSummaryScheduler.setCurrentView(this.dates[0], 'workordersummary');
        this.renderCapacityBars(this.db);
        this.bindScrollSync();
        this.refreshDemandSelection?.();
    }

    /// <summary>
    /// Section 3/4 shared "Capacity lookup" entry point - stub extensibility round-trip, matches
    /// page 50722's own currently-stubbed OnRequestCapacityLookup trigger (the shared modal itself
    /// is a later, still out-of-scope build step). showLoading/hideLoading bracket the invoke
    /// itself here (not deferred via runBusy - InvokeExtensibilityMethod is fire-and-forget from
    /// JS's own perspective, confirmed live it returns immediately rather than blocking the thread,
    /// so a plain showLoading() right before it still gets a real paint) so the spinner shows for
    /// this action too - hideLoading is ALSO called from showCapacityModal below, so this stays
    /// correct either way once OnRequestCapacityLookup is wired to real AL logic: a same-call-stack
    /// response hides here first (that later call becomes a harmless no-op), an async
    /// background-task response hides itself when it actually arrives instead.
    /// </summary>
    openCapacityLookup(dayIdx, skillFilter) {
        if (typeof Microsoft !== 'undefined') {
            this.showLoading();
            Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('OnRequestCapacityLookup', [JSON.stringify({ dayIndex: dayIdx, skill: skillFilter || null })]);
            this.hideLoading();
        }
    }

    /// <summary>
    /// Click-to-relocate - reference's own "moveWorkOrderToDay". Pure client-side simulation
    /// (2026-09-04 redesign) - no AL round-trip, no runBusy overlay (renderWorkOrder's own cost is
    /// a real but small ~100-150ms of synchronous JS, not worth a spinner flash for) -
    /// markUnconfirmedChange enables the Confirm button instead, same as the section 2 drag
    /// handler now does; see bindConfirmButton's doc comment for the full reasoning. (A prior
    /// version of this method WAS wrapped in runBusy, and one live measurement showed a ~5s gap
    /// before hideLoading fired despite renderWorkOrder itself only costing ~124ms - traced to a
    /// test session whose DOM was still carrying tens of thousands of nodes from repeated
    /// Expand-all clicks earlier in that same session, which starves requestAnimationFrame; not a
    /// real cost of this action on a normal page, and moot now that this path doesn't call
    /// runBusy/rAF at all.)
    ///
    /// DELIBERATELY still a bulk action (2026-09-04 - explicit, repeated user correction: "leave
    /// section 3 as is, do not change, section 3 should be drive section 2 in a group or whole
    /// sequence") - sets EVERY occurrence of EVERY sequence to idxWork(dayIndex, wd), preserving
    /// each occurrence's relative workday spacing from the others exactly like the old single
    /// shared woAnchor did, unlike the section 2 drag handler above (onEventChanged), which moves
    /// only the one bar actually dragged and nothing else. _bulkAnchorHint is cosmetic-only
    /// bookkeeping for renderCapacityBars' single-day highlight (see its own comment) - never read
    /// by any shortage/positioning math, since once individual occurrences have been dragged
    /// independently there is no longer one single day everything sits on in general.
    /// </summary>
    moveWorkOrderToDay(dayIndex) {
        if (dayIndex < 0 || dayIndex >= this.dates.length || cpoIsWeekend(this.dates[dayIndex])) return;
        const self = this;
        (this.db.workOrderSequences || []).forEach(function (seq) {
            (seq.workdays || []).forEach(function (wd) {
                self.setOccurrenceDayIndex(seq, wd, self.idxWork(dayIndex, wd));
            });
        });
        this._bulkAnchorHint = dayIndex;
        this.resetAnchorDependentCaches();
        this.renderWorkOrder();
        this.markUnconfirmedChange();
    }

    /// <summary>
    /// Applies section 2's own row-count-proportional container height. Same wrapper-vs-render-
    /// target split as applyCentralTreeHeight (see its own comment) - #cpo-wo-scheduler-wrap is the
    /// clamped/scrollable box, #cpo-wo-scheduler (DHTMLX's real init target) gets its full natural
    /// height so DHTMLX never squeezes rows to fit when this WO has more sequences than fit.
    /// </summary>
    applySchedulerContainerHeight(rowCount) {
        const wrapEl = document.getElementById('cpo-wo-scheduler-wrap');
        const containerEl = document.getElementById('cpo-wo-scheduler');
        if (!wrapEl || !containerEl) return;
        // +SCALE_HEIGHT (2026-09-04) - section 2 now renders its own date-header row instead of
        // borrowing section 1's (same reasoning as applyCentralTreeHeight's own +SCALE_HEIGHT for
        // section 4); without this the row list would get squeezed to make room for that header
        // inside a container still sized for rows alone.
        const computedHeight = (Math.max(0, rowCount) * CapacityPlanningOverview.ROW_HEIGHT) + CapacityPlanningOverview.SCHEDULER_HEIGHT_PADDING + CapacityPlanningOverview.SCALE_HEIGHT;
        const finalHeight = Math.max(CapacityPlanningOverview.MIN_SCHEDULER_HEIGHT, Math.min(CapacityPlanningOverview.MAX_SCHEDULER_HEIGHT, computedHeight));
        wrapEl.style.height = finalHeight + 'px';
        containerEl.style.height = Math.max(computedHeight, finalHeight) + 'px';
    }

    // ================================================================================
    // Shared event tooltip - ports the reference's eventTooltipHtml/attachEventTooltip
    // (DHTMLXtempv112-app.js ~L1026-1055, ~L1249-1260), reused by section 2's real Scheduler events
    // AND section 4's chip cells (see attachTreeChipTooltip below).
    // ================================================================================

    /// <summary>
    /// Standard single-Day-Planning-line hover tooltip (2026-09-11, standard-tooltip unification -
    /// see this add-in's project memory) - structure/CSS class names ported from the reference
    /// implementation, src/dhx/request_assignment/wrapper.js's requestTooltipHtml/
    /// assignmentTooltipHtml, so every DHX add-in shows the same "Job and Task" table / Skill+Sqnc+
    /// weekday+date head / Request-vs-Assigned Time+Resource table for a single line, regardless of
    /// which add-in the user is hovering in. Used for BOTH section 2's real Scheduler events
    /// (renderWorkOrder) and section 4's chip cells (attachTreeChipTooltip/dplTooltipEvent) - both
    /// now carry jobDescription/taskDescription (ev.job/.task's own Description, as opposed to
    /// ev.description which is the Day Planning line's OWN description) so this single function can
    /// render the full Job/Task table for either source.
    /// </summary>
    eventTooltipHtml(ev) {
        if (ev.demandLevel && ev.demandLevel !== 'sequence') return this.demandAggregateTooltip(ev);
        const weekday = ev.start_date.toLocaleDateString('en-GB', { weekday: 'long' });
        const shortDate = ev.start_date.toLocaleDateString('en-GB', { month: 'short', day: 'numeric', year: 'numeric' });
        const reqTime = String(ev.start_date.getHours()).padStart(2, '0') + ':' + String(ev.start_date.getMinutes()).padStart(2, '0') + '\u2013' + String(ev.end_date.getHours()).padStart(2, '0') + ':' + String(ev.end_date.getMinutes()).padStart(2, '0');
        const jobNo = ev.job || '\u2014';
        const jobDescription = ev.jobDescription || '\u2014';
        const taskNo = ev.task || '\u2014';
        const taskDescription = ev.taskDescription || '\u2014';
        const sequenceNo = (ev.sequenceNo !== undefined && ev.sequenceNo !== null && ev.sequenceNo !== '')
            ? ev.sequenceNo
            : (ev.lineNo != null ? ev.lineNo : '\u2014');
        const assignedTimeKnown = !!(ev.assignedTime && ev.assignedTime !== '\u2014');
        const timeDiffers = assignedTimeKnown && cpoTimeDiffers(reqTime, ev.assignedTime);
        // Assigned: strike out the Request side, same as the Gantt resource panel tooltip
        const reqCell = ev.assigned ? '<td class="cpo-req-struck">' : '<td>';
        const shortageNote = (ev.kind === 'workorder' && (Number(ev.shortageHours) || 0) > 0)
            ? ('<div class="cpo-tip-capacity-shortage">Capacity shortage: <b>' + cpoHoursText(ev.shortageHours) + '</b></div>')
            : '';
        return '<div class="standard-tooltip-context">' +
            '<div class="standard-tooltip-context-title">Job and Task</div>' +
            '<table class="standard-tooltip-table standard-tooltip-context-table"><tbody>' +
            '<tr><td>' + cpoEsc(jobNo) + '</td><td>' + cpoEsc(jobDescription) + '</td></tr>' +
            '<tr><td>' + cpoEsc(taskNo) + '</td><td>' + cpoEsc(taskDescription) + '</td></tr>' +
            '</tbody></table>' +
            '</div>' +
            '<div class="standard-tooltip-head">' +
            '<div class="standard-tooltip-title">Skill: ' + cpoEsc(ev.skill || 'Planning') + '</div>' +
            '<div class="standard-tooltip-detail">Sqnc ' + cpoEsc(sequenceNo) + '</div>' +
            '<div class="standard-tooltip-detail">' + cpoEsc(weekday) + ' (wk ' + cpoIsoWeekNumber(ev.start_date) + ')</div>' +
            '<div class="standard-tooltip-detail">' + cpoEsc(shortDate) + '</div>' +
            '<div class="standard-tooltip-detail">Status: ' + cpoEsc(ev.planStatus || '\u2014') + '</div>' +
            '</div>' +
            shortageNote +
            '<table class="standard-tooltip-table"><thead><tr><th></th><th>Request</th><th>Assigned</th><th>Amount</th></tr></thead><tbody>' +
            '<tr><th>Time</th>' + reqCell + cpoEsc(reqTime) + '</td><td class="' + (timeDiffers ? 'standard-tooltip-different' : '') + '">' + (assignedTimeKnown ? cpoEsc(ev.assignedTime) : '<span class="cpo-missing">\u2014</span>') + '</td><td>' + cpoHoursText(ev.hours) + '</td></tr>' +
            '<tr><th>Hours</th>' + reqCell + cpoHoursText(ev.requestedHours) + '</td><td>' + cpoHoursText(ev.assignedHours) + '</td><td>\u2014</td></tr>' +
            '<tr><th>Idle</th>' + reqCell + cpoIdleText(ev.requestedIdleMinutes) + '</td><td>' + cpoIdleText(ev.assignedIdleMinutes) + '</td><td>\u2014</td></tr>' +
            '<tr><th>Resource</th><td>\u2014</td><td>' + (ev.assignedResource ? cpoEsc(ev.assignedResource) : '<span class="cpo-missing">\u2014</span>') + '</td><td>\u2014</td></tr>' +
            '</tbody></table>';
    }

    attachEventTooltip(schedulerInstance, hostId) {
        const tip = document.getElementById('cpo-event-tip');
        const host = document.getElementById(hostId);
        if (!tip || !host) return;
        const self = this;
        host.addEventListener('mousemove', function (e) {
            if (self.demandDrag?.started || self.demandMarquee || document.querySelector('dialog[open]')) { tip.style.display = 'none'; return; }
            const label = e.target.closest('[data-demand-row^="seq:"]');
            if (label) { self.showSequenceSummary(Number(label.dataset.demandRow.slice(4)), label, e); return; }
            const node = e.target.closest('.dhx_cal_event_line,.dhx_cal_event');
            if (!node) { tip.style.display = 'none'; return; }
            const eventId = node.getAttribute('event_id') || node.dataset.eventId;
            let ev = null;
            if (eventId != null) { try { ev = schedulerInstance.getEvent(eventId); } catch (_) { } }
            if (!ev) { tip.style.display = 'none'; return; }
            if (ev.demandLevel === 'sequence') { self.showSequenceSummary(ev.seqIndex, node, e); return; }
            tip.classList.remove('cpo-group-tip','cpo-sequence-summary-tip');
            tip.innerHTML = self.eventTooltipHtml(ev);
            tip.style.display = 'block';
            let x = e.clientX + 12, y = e.clientY + 12;
            const r = tip.getBoundingClientRect();
            if (x + r.width > window.innerWidth - 8) x = e.clientX - r.width - 12;
            if (y + r.height > window.innerHeight - 8) y = e.clientY - r.height - 12;
            tip.style.left = x + 'px'; tip.style.top = y + 'px';
        });
        host.addEventListener('mouseleave', function () { tip.style.display = 'none'; });
    }

    // ================================================================================
    // Section 3 - Capacity vs Requested daily bars, hand-rolled HTML/CSS (not DHTMLX). Now computed
    // ENTIRELY client-side from db.dayPlanningLines/db.resources/db.externalFree, near-verbatim port
    // of the reference's capParts/dailyCapacityRequestData/renderDailyCapacityRequestChart
    // (DHTMLXtempv112-app.js ~L142-148, ~L526-663) - the pre-pivot AL "capacityBars" payload (a
    // forward to codeunit 50662) is gone; this section no longer depends on that codeunit at all.
    // ================================================================================

    /// <summary>
    /// Per-day {assigned, freeInt, freeExt} capacity breakdown - reference's own "capParts".
    ///
    /// BUG FOUND 2026-09-08 (reported live, flagged "dangerous"): this used to derive freeInt from
    /// `resources.length * BASE_CAP` - a flat "headcount x 8h" guess over `db.resources`, which is
    /// ALSO the max-flow engine's own performance-capped pool (up to 15 resources per skill - see
    /// codeunit 50604's CPO_BuildResourcesArray) - so this bar's total capacity could read a small
    /// fraction of the real company total for the same day (confirmed live against the Weekly/Daily
    /// Insights parts: 408h, then 1798h, against a real ~2038h). Now reads AL's own
    /// "dailyCapacity[]" (codeunit 604's CPO_BuildDailyCapacityArray, itself a thin call-through to
    /// codeunit 50662's PrepareDailyCapacityBuffer/GetDailyCapacitySplit) - the EXACT SAME real
    /// "Res. Capacity Entry"-backed computation the Weekly/Daily parts plot, so this bar's capacity
    /// total is now byte-identical to theirs for the same day, not a client-side approximation.
    /// "assigned" here is the day's REAL company-wide assigned hours (Internal+External, from that
    /// same source) - no longer summed from db.dayPlanningLines (which mixes in every OTHER Work
    /// Order's demand for section 4's own purposes, a different concept - see this class's own
    /// header doc comment point 5 - and was never actually restricted to "assigned resource's own
    /// capacity usage" the way codeunit 50662's Assigned Hours read already correctly is).
    /// </summary>
    capParts(i) {
        if (i < 0 || i >= this.dates.length || cpoIsWeekend(this.dates[i])) return { assigned: 0, freeInt: 0, freeExt: 0 };
        const day = (this.db.dailyCapacity && this.db.dailyCapacity[i]) || null;
        if (day) {
            return {
                assigned: (Number(day.assignedInternal) || 0) + (Number(day.assignedExternal) || 0),
                freeInt: Number(day.freeInternal) || 0,
                freeExt: Number(day.freeExternal) || 0
            };
        }
        // Defensive fallback only - every CPO_Build*Json* caller now always sends dailyCapacity[].
        const lines = this.db.dayPlanningLines || [];
        let assigned = 0;
        for (let k = 0; k < lines.length; k++) { if (this.assignedDayIndex(lines[k]) === i) assigned += Number(lines[k].assignedHours) || 0; }
        const totalInternal = (this.db.resources || []).length * this.BASE_CAP;
        const freeInt = Math.max(0, totalInternal - assigned);
        const freeExt = (this.db.externalFree && this.db.externalFree[i]) || 0;
        return { assigned: assigned, freeInt: freeInt, freeExt: freeExt };
    }

    /// <summary>One row per this.dates entry - reference's own "dailyCapacityRequestData", minus the reference's separate fixed-30-column "timelineDates"/outOfData padding concept (this add-in's own "Days to show" window already IS the exact display window, so no separate longer horizon is needed).</summary>
    dailyCapacityRequestData() {
        const self = this;
        // "Requested" side is now COMPANY-WIDE, EXCLUDING the inspected Work Order's own lines
        // (2026-09-15 correction - supersedes the 2026-09-03 INCLUDE-only design below). Purpose:
        // when the user drags a Section 3 bar to relocate work to a different day, they need to
        // see how much capacity OTHER work has already claimed that day - Sections 1/2 already
        // show the inspected WO's own demand, so re-showing it here too would double-count it
        // visually. This now mirrors treeSummaryIndex()'s own exclusion (`line.workOrderNo ===
        // woNo` -> skip), i.e. Section 3's "Requested" bar and Section 4's tree are now built from
        // the exact same "everything except the inspected WO" universe - previously Section 3 was
        // INCLUDE-only (kept ONLY the inspected WO's lines) while Section 4 was EXCLUDE-only (kept
        // everything BUT the inspected WO's lines), an intentional-at-the-time but now-corrected
        // asymmetry (see this class's own header doc comment point 5, also updated 2026-09-15).
        // capParts()'s "assigned"/freeInt total, just below, is deliberately NOT filtered this way
        // - a resource assigned to ANOTHER Work Order that day is genuinely unavailable to this
        // one, so that side of the bar was already correctly company-wide before either change.
        //
        // BUG FOUND 2026-09-08 (reported live, flagged "dangerous" - Capacity Planning Dashboard,
        // src/dhx/capacity_planning_dashboard, has no inspected Work Order at all): with
        // `this.db.workOrder` absent, `woNo` is `undefined`. Back when this filter was INCLUDE-only
        // (`line.workOrderNo !== woNo`), that made EVERY real line's condition true (a real Work
        // Order No. string is never `undefined`), so every line was excluded and "Requested"
        // rendered a constant 0h for every day. This fallback reasoning still matters under the
        // new EXCLUDE-only direction too: `line.workOrderNo === woNo` is simply always false when
        // `woNo` is `undefined`, so nothing is ever excluded on the Dashboard page (which has no
        // inspected WO to exclude) - it stays fully company-wide by construction, no separate
        // `hasInspectedWO` branch needed for correctness, but the guard is kept below anyway so the
        // intent (Dashboard = always company-wide) reads explicitly rather than falling out of an
        // `undefined` comparison accidentally.
        const hasInspectedWO = !!(this.db.workOrder && this.db.workOrder.no);
        const woNo = this.db.workOrder && this.db.workOrder.no;
        return this.dates.map(function (d, i) {
            const weekend = cpoIsWeekend(d);
            const cp = self.capParts(i);
            const unassignedBySkill = {};
            self.skills.forEach(function (sk) { unassignedBySkill[sk] = 0; });
            let assignedRequest = 0, request = 0;
            (self.db.dayPlanningLines || []).forEach(function (line) {
                if (hasInspectedWO && line.workOrderNo === woNo) return;
                if (self.dplDayIndex(line) !== i) return;
                const req = Number(line.requestedHours) || 0;
                const ass = Math.min(req, Number(line.assignedHours) || 0);
                request += req;
                assignedRequest += ass;
                unassignedBySkill[line.requestedSkill] = (unassignedBySkill[line.requestedSkill] || 0) + Math.max(0, req - ass);
            });
            const total = cp.assigned + cp.freeInt + cp.freeExt;
            return {
                date: d, dayIndex: i, weekend: weekend,
                // A weekend only shows as "non-workday" when it carries no data; weekend work is still charted.
                offDay: weekend && total + request === 0,
                assigned: cp.assigned, freeInt: cp.freeInt, freeExt: cp.freeExt,
                request: request, assignedRequest: assignedRequest, unassignedBySkill: unassignedBySkill,
                shortage: Math.max(0, request - total)
            };
        });
    }

    /// <summary>Section 3's C/R bar colours - AL's "capacityColors" ("Daily Optimizer Setup" Assigned / Free Capacity / External Border Color, same resolution as the Daily/Weekly Insights charts), with the old hardcoded values only as fallback.</summary>
    capColors() {
        const c = this.db.capacityColors || {};
        return { assigned: c.assigned || '#63aa72', capacity: c.capacity || '#5f8fd8', externalBorder: c.externalBorder || '#FF0000' };
    }

    dailyCapacityTooltipHtml(x) {
        const cc = this.capColors();
        const dayLabel = x.date.toLocaleDateString('en-GB', { weekday: 'short' }) + ' ' + x.date.toLocaleDateString('en-GB', { day: '2-digit', month: 'short', year: 'numeric' });
        return '<div class="cpo-dst-title">' + cpoEsc(dayLabel) + '</div>' +
            '<div class="cpo-dst-row"><span class="cpo-dst-swatch" style="background:' + cc.capacity + ';border-color:' + cc.externalBorder + '"></span><span>Free external</span><span class="cpo-dst-value">' + cpoHoursText(x.freeExt) + '</span></div>' +
            '<div class="cpo-dst-row"><span class="cpo-dst-swatch" style="background:' + cc.capacity + '"></span><span>Free internal</span><span class="cpo-dst-value">' + cpoHoursText(x.freeInt) + '</span></div>' +
            '<div class="cpo-dst-rule"></div><div class="cpo-dst-total" style="gap:12px"><span style="flex:1;text-align:right">Total Free Capacity</span><span>' + cpoHoursText(x.freeInt + x.freeExt) + '</span></div>' +
            '<div class="cpo-dst-rule" style="border-top:1px solid #ececec"></div>' +
            '<div class="cpo-dst-row"><span class="cpo-dst-swatch" style="background:' + cc.assigned + '"></span><span>Assigned</span><span class="cpo-dst-value">' + cpoHoursText(x.assigned) + '</span></div>';
    }

    dailyRequestTooltipHtml(x) {
        const self = this;
        let rows = '';
        this.skills.slice().reverse().forEach(function (sk) {
            const meta = self.skillMeta(sk);
            const value = x.unassignedBySkill[sk] || 0;
            if (value <= 0) return;
            rows += '<div class="cpo-dst-row"><span class="cpo-dst-swatch" style="background:' + meta.color + ';border-color:' + meta.border + '"></span><span>' + cpoEsc(sk) + '</span><span class="cpo-dst-value">' + cpoHoursText(value) + '</span></div>';
        });
        const dayLabel = x.date.toLocaleDateString('en-GB', { weekday: 'short' }) + ' ' + x.date.toLocaleDateString('en-GB', { day: '2-digit', month: 'short', year: 'numeric' });
        return '<div class="cpo-dst-title">' + cpoEsc(dayLabel) + '</div>' +
            rows +
            '<div class="cpo-dst-total" style="gap:12px"><span style="flex:1;text-align:right">Total open request</span><span>' + cpoHoursText(x.request - x.assignedRequest) + '</span></div>' +
            '<div class="cpo-dst-rule" style="border-top:1px solid #ececec"></div>' +
            '<div class="cpo-dst-row"><span class="cpo-dst-swatch" style="background:' + self.capColors().assigned + '"></span><span>Assigned</span><span class="cpo-dst-value">' + cpoHoursText(x.assignedRequest) + '</span></div>';
    }

    positionDailySummaryTip(tip, e) {
        tip.style.display = 'block';
        let x = e.clientX + 12, y = e.clientY + 12;
        const r = tip.getBoundingClientRect();
        if (x + r.width > window.innerWidth - 8) x = e.clientX - r.width - 12;
        if (y + r.height > window.innerHeight - 8) y = e.clientY - r.height - 12;
        tip.style.left = x + 'px'; tip.style.top = y + 'px';
    }

    // The existing chart baseline excludes the inspected work order. Add its current
    // requested hours exactly once, following local placement rather than persisted dates.
    dailyCapacityProjection(baseline, plan = null) {
        const extra = this.workOrderExtraCurrent();
        if (plan?.valid && plan.changed) {
            for (const move of plan.moves) {
                const { skill } = move.x.seq;
                const hours = Number(move.x.hours) || 0;
                if (move.next === move.x.index) continue;
                if (extra[move.x.index]) extra[move.x.index][skill] = (extra[move.x.index][skill] || 0) - hours;
                if (extra[move.next]) extra[move.next][skill] = (extra[move.next][skill] || 0) + hours;
            }
        }
        return baseline.map((x, i) => {
            const newRequestBySkill = extra[i] || {};
            const newRequest = Object.values(newRequestBySkill).reduce((sum, h) => sum + Math.max(0, h), 0);
            const capacity = x.assigned + x.freeInt + x.freeExt;
            const combinedRequest = x.request + newRequest;
            return { ...x, newRequestBySkill, newRequest, combinedRequest,
                overallRemaining: capacity - combinedRequest,
                shortage: Math.max(0, combinedRequest - capacity),
                offDay: x.offDay && newRequest === 0 };
        });
    }

    capacityChartCells(data, columnWidth) {
        const self = this;
        const maxVal = Math.max(8, ...data.map(x => Math.max(x.assigned + x.freeInt + x.freeExt, x.combinedRequest)));
        const maxBarPx = 174;
        const cc = this.capColors();
        const hoursText = n => (Math.round(n * 100) / 100) + 'h';
        const seg = function (value, colorHex, segKey, borderHex, proposed = false) {
            if (!(value > 0)) return '';
            const h = value / maxVal * maxBarPx;
            return '<div class="cpo-daily-chart-segment' + (proposed ? ' cpo-new-order-segment' : '') +
                '" data-seg="' + cpoEsc(segKey) + '" style="height:' + h + 'px;background-color:' + cpoEsc(colorHex || '#ccc') + ';' +
                (borderHex ? 'box-shadow:inset 0 0 0 1.5px ' + cpoEsc(borderHex) + ';' : '') + '"></div>';
        };
        return data.map(x => {
            const date = x.date;
            const dayHead = '<div class="cpo-daily-chart-date"><b>' + date.getDate() + '</b><span>' +
                cpoEsc(date.toLocaleDateString('en-GB', { weekday: 'short' })) + '</span></div>';
            const anchor = self._bulkAnchorHint !== null && x.dayIndex === self._bulkAnchorHint ? ' cpo-wo-anchor-day' : '';
            const dayOpen = '<div class="cpo-daily-chart-day' + (x.weekend ? ' cpo-weekend' : '') + anchor +
                '" data-day-index="' + x.dayIndex + '" title="Double-click to open Requested vs Capacity Daily" style="width:' +
                columnWidth + 'px;min-width:' + columnWidth + 'px;">' + dayHead;
            if (x.offDay) return dayOpen +
                '<div class="cpo-daily-chart-off" aria-label="Non-working day">\u2014</div><div class="cpo-daily-chart-value"></div></div>';

            const cStack = seg(x.assigned, cc.assigned, 'assigned') + seg(x.freeInt, cc.capacity, 'freeInternal') +
                seg(x.freeExt, cc.capacity, 'freeExternal', cc.externalBorder);
            let rStack = seg(x.assignedRequest, cc.assigned, 'assigned');
            // Include even unknown skill codes, if present in server data, without losing hours.
            const skills = [...new Set([...self.skills, ...Object.keys(x.unassignedBySkill), ...Object.keys(x.newRequestBySkill)])];
            for (const sk of skills) rStack += seg(x.unassignedBySkill[sk], self.skillMeta(sk).color, 'skill:' + sk);
            // The inspected order is a separate, striped stack at the top, retaining its skill colours.
            for (const sk of skills) rStack += seg(x.newRequestBySkill[sk], self.skillMeta(sk).color, 'skill:' + sk, null, true);
            const shortageBar = x.shortage > 0 ? '<div class="cpo-daily-chart-shortage" aria-label="Overall shortage ' +
                hoursText(x.shortage) + '"></div>' : '';
            const column = (kind, label, stack) => '<div class="cpo-daily-chart-col" data-summary-kind="' + kind +
                '" data-day-index="' + x.dayIndex + '"><div class="cpo-daily-chart-label">' + label +
                '</div><div class="cpo-daily-chart-bar-area"><div class="cpo-daily-chart-stack">' + stack + '</div></div></div>';
            return dayOpen + '<div class="cpo-daily-chart-bars">' + shortageBar +
                column('capacity', 'C', cStack) + column('request', 'R', rStack) + '</div>' +
                '<div class="cpo-daily-chart-value' + (x.shortage > 0 ? ' cpo-daily-chart-overload' : '') + '">' +
                '<span>' + hoursText(x.assigned + x.freeInt + x.freeExt) + '</span> <span>' + hoursText(x.combinedRequest) + '</span></div>' +
                '<div class="cpo-new-order-hours">' + (x.newRequest > 0 ? '+' + hoursText(x.newRequest) : '&nbsp;') + '</div></div>';
        }).join('');
    }

    // Only the inner grid is repainted when a valid drag target changes. This retains
    // the same horizontal scroll owner and avoids recomputing the original data per pointer frame.
    updateCapacityChartProposal(plan = null) {
        const grid = document.querySelector('#cpo-daily-chart-scroll .cpo-daily-chart-grid');
        if (!grid || !this._capacityChartBaseline) return;
        this._capacityChartPreviewPlan = plan?.valid && plan.changed ? plan : null;
        this._capacityChartProjection = this.dailyCapacityProjection(this._capacityChartBaseline, this._capacityChartPreviewPlan);
        grid.innerHTML = this.capacityChartCells(this._capacityChartProjection, this.measuredColumnWidth || CapacityPlanningOverview.COLUMN_WIDTH);
        const tip = document.getElementById('cpo-daily-summary-tip');
        if (tip) tip.style.display = 'none';
    }

    renderCapacityBars(json) {
        const host = document.getElementById('cpo-capacity-bars');
        if (!host) return;
        if (!this.dates.length) { host.innerHTML = ''; this._capacityChartBaseline = null; return; }
        const oldScrollLeft = this.getScrollOwner('cpo-wo-scheduler')?.scrollLeft ??
            document.getElementById('cpo-daily-chart-scroll')?.scrollLeft ?? 0;
        this._capacityChartBaseline = this.dailyCapacityRequestData();
        this._capacityChartProjection = this.dailyCapacityProjection(this._capacityChartBaseline, this._capacityChartPreviewPlan);
        const cc = this.capColors();
        const width = this.measuredColumnWidth || CapacityPlanningOverview.COLUMN_WIDTH;
        host.innerHTML =
            '<div class="cpo-daily-chart-fixed" style="width:' + CapacityPlanningOverview.TREE_LABEL_WIDTH + 'px;min-width:' +
            CapacityPlanningOverview.TREE_LABEL_WIDTH + 'px;">' +
            '<div class="cpo-daily-chart-overview-box cpo-v2-chart-legend">' +
            '<div><b>C</b><span>Capacity</span></div>' +
            '<div class="cpo-v2-key"><i style="background:' + cc.assigned + '"></i>Assigned <i style="background:' + cc.capacity + '"></i>Free</div>' +
            '<div><b>R</b><span>Existing + new request</span></div>' +
            '<div class="cpo-v2-key"><i class="cpo-new-order-segment" style="background-color:#b9c9d2"></i>New order (striped by skill)</div>' +
            '<div class="cpo-v2-chart-note">Double-click a day for saved details</div>' +
            '</div></div><div id="cpo-daily-chart-scroll" class="cpo-daily-chart-scroll"><div class="cpo-daily-chart-grid">' +
            this.capacityChartCells(this._capacityChartProjection, width) + '</div></div>';
        document.getElementById('cpo-daily-chart-scroll').scrollLeft = oldScrollLeft;
        this.bindHierarchyButtons();
        this.bindScrollSync();
        this.attachCapacityChartInteractions();
        this.attachCapacityBarsContextMenu();
    }

    dailyRequestProjectionTooltipHtml(x) {
        let html = this.dailyRequestTooltipHtml(x);
        const hourText = n => (Math.round(n * 100) / 100) + 'h';
        html += '<div class="cpo-dst-rule"></div><div class="cpo-dst-total"><span>Existing request</span><span>' + hourText(x.request) + '</span></div>';
        for (const [skill, hours] of Object.entries(x.newRequestBySkill)) {
            if (hours <= 0) continue;
            const meta = this.skillMeta(skill);
            html += '<div class="cpo-dst-row"><span class="cpo-dst-swatch cpo-new-order-segment" style="background-color:' +
                cpoEsc(meta.color) + '"></span><span>New: ' + cpoEsc(skill) + '</span><span class="cpo-dst-value">' + hourText(hours) + '</span></div>';
        }
        html += '<div class="cpo-dst-total"><span>New order</span><span>' + hourText(x.newRequest) + '</span></div>' +
            '<div class="cpo-dst-rule"></div><div class="cpo-dst-total"><span>Combined request</span><span>' + hourText(x.combinedRequest) + '</span></div>' +
            '<div class="cpo-dst-total' + (x.shortage > 0 ? ' cpo-daily-chart-overload' : '') + '"><span>' +
            (x.shortage > 0 ? 'Overall shortage' : 'Overall remaining') + '</span><span>' + hourText(Math.abs(x.overallRemaining)) + '</span></div>' +
            '<div class="cpo-chart-tooltip-note">Overall balance is not skill-specific availability.</div>';
        return html;
    }

    attachCapacityChartInteractions() {
        const host = document.getElementById('cpo-capacity-bars');
        if (!host || this._capacityChartInteractionsBound) return;
        this._capacityChartInteractionsBound = true;
        host.addEventListener('mousemove', e => {
            const col = e.target.closest('.cpo-daily-chart-col[data-summary-kind]');
            const tip = document.getElementById('cpo-daily-summary-tip');
            const x = col && this._capacityChartProjection?.[Number(col.dataset.dayIndex)];
            if (!x || !tip) { if (tip) tip.style.display = 'none'; return; }
            tip.innerHTML = col.dataset.summaryKind === 'capacity' ? this.dailyCapacityTooltipHtml(x) :
                this.dailyRequestProjectionTooltipHtml(x);
            this.positionDailySummaryTip(tip, e);
        });
        host.addEventListener('mouseleave', () => {
            const tip = document.getElementById('cpo-daily-summary-tip');
            if (tip) tip.style.display = 'none';
        });
        // Both C and R (and the day header) navigate to the native daily analysis.
        host.addEventListener('dblclick', e => {
            const day = e.target.closest('.cpo-daily-chart-day[data-day-index]');
            if (!day || this.demandDrag?.started || this._confirmInFlight) return;
            const date = this.dates[Number(day.dataset.dayIndex)];
            if (!date) return;
            e.preventDefault();
            e.stopPropagation();
            this.hideTreeContextMenu();
            const tip = document.getElementById('cpo-daily-summary-tip');
            if (tip) tip.style.display = 'none';
            // No SetPlanningData/RefreshData: closing the daily page must preserve a local proposal.
            if (typeof Microsoft !== 'undefined') Microsoft.Dynamics.NAV.InvokeExtensibilityMethod(
                'OnOpenRequestedVsCapacityDaily', [cpoFormatDateOnly(date)]);
        });
    }

    /// Section 3: navigation only. Reuse the scheduler targets of page 50708
    /// and the payload/event contract already used by the CPO Dashboard.
    capacitySchedulerPayload(dayIndex, segment) {
        const date = this.dates[dayIndex];
        if (!date) return null;
        const skillCode = String(segment || '').startsWith('skill:') ? segment.slice(6) : '';
        return { date: cpoFormatDateOnly(date), skill: this.skills.includes(skillCode) ? skillCode : '' };
    }

    attachCapacityBarsContextMenu() {
        if (this._capacityBarsContextMenuBound) return;
        const host = document.getElementById('cpo-capacity-bars');
        const menu = document.getElementById('cpo-tree-context-menu');
        if (!host || !menu) return;
        this._capacityBarsContextMenuBound = true;
        this.bindTipsHiddenWhileMenuOpen();
        const self = this;

        host.addEventListener('contextmenu', function (e) {
            const col = e.target.closest('.cpo-daily-chart-col[data-summary-kind]');
            if (!col) return;
            const segEl = e.target.closest('.cpo-daily-chart-segment');
            const payload = self.capacitySchedulerPayload(Number(col.dataset.dayIndex), segEl?.dataset.seg);
            if (!payload) return;
            e.preventDefault();
            e.stopPropagation();
            self.hideTreeContextMenu();
            menu.innerHTML = '';
            const raise = function (eventName) {
                if (typeof Microsoft === 'undefined') return;
                self.showLoading();
                Microsoft.Dynamics.NAV.InvokeExtensibilityMethod(eventName, [JSON.stringify(payload)]);
                self.hideLoading();
            };
            self.addTreeContextMenuItem(menu, 'Resource Scheduler', function () { raise('OnOpenResourceScheduler'); });
            self.addTreeContextMenuItem(menu, 'Capacity Scheduler', function () { raise('OnOpenCapacityScheduler'); });
            menu.hidden = false;
            const menuRect = menu.getBoundingClientRect();
            menu.style.left = Math.max(4, Math.min(e.clientX, window.innerWidth - menuRect.width - 4)) + 'px';
            menu.style.top = Math.max(4, Math.min(e.clientY, window.innerHeight - menuRect.height - 4)) + 'px';
        });
        document.addEventListener('click', function (e) {
            if (!menu.hidden && !menu.contains(e.target)) self.hideTreeContextMenu();
        });
        document.addEventListener('scroll', function () { self.hideTreeContextMenu(); }, true);
    }

    // ================================================================================
    // Section 4 - Skill -> Job/Task -> Sequence tree+chip panel, a third real Scheduler timeline
    // (render:'tree' + treetimeline). Now built ENTIRELY client-side from db.groups +
    // db.dayPlanningLines - near-verbatim port of the reference's buildCentralSections/
    // skillDaySummary/taskDaySummary/sequenceDayLines/sequenceDayCellHtml/createCentralScheduler
    // (DHTMLXtempv112-app.js ~L374-515) - the pre-pivot AL "treeNodes"/"treeCells" payload (built by
    // codeunit 50604's now-removed CPO_BuildTreeNodesArray/CPO_BuildTreeCellsObj) is gone.
    // ================================================================================

    // Both levels start CLOSED (2026-09-04) regardless of AL's own groups[].expanded flag -
    // fully expanding this tree is expensive (real DOM-construction cost that scales with row
    // count, confirmed live: 2,831 rows fully expanded took ~1.7s even after treeSummaryIndex made
    // every cell lookup O(1) - see that method's own comment), so it should only ever be paid when
    // the user deliberately clicks Expand/Exp. to Task, not on every page open.
    buildCentralSections() {
        const self = this;
        return (this.db.groups || []).map(function (g) {
            return {
                key: 'skill:' + g.skill, section_id: 'skill:' + g.skill, label: g.skill, skill: g.skill, type: 'skill', open: false,
                children: (g.details || []).map(function (det, di) {
                    const lines = (self.db.dayPlanningLines || []).filter(function (line) { return line.requestedSkill === g.skill && line.job === det.job && line.task === det.task; });
                    const seqNos = [];
                    lines.forEach(function (l) { const sn = l.sequenceNo == null ? '' : l.sequenceNo; if (seqNos.indexOf(sn) === -1) seqNos.push(sn); });
                    return {
                        key: 'detail:' + g.skill + ':' + di, section_id: 'detail:' + g.skill + ':' + di,
                        label: det.description || (det.job + ' / ' + det.task), skill: g.skill, type: 'detail', job: det.job, task: det.task,
                        description: det.description || '', open: false,
                        children: seqNos.map(function (sequenceNo, si) {
                            return { key: 'sequence:' + g.skill + ':' + di + ':' + si, section_id: 'sequence:' + g.skill + ':' + di + ':' + si,
                                label: '', skill: g.skill, type: 'sequence', job: det.job, task: det.task, description: det.description || '', sequenceNo: sequenceNo };
                        })
                    };
                })
            };
        });
    }

    // skillDaySummary/taskDaySummary/sequenceDayLines all exclude the INSPECTED Work Order's own
    // lines (2026-09-03 addition) - db.groups[]/db.workOrderSequences' job/task/skill(/sequenceNo)
    // combos legitimately CAN collide between the inspected WO and an unrelated other WO (nothing
    // in the real Business Central data guarantees otherwise), and db.dayPlanningLines now holds
    // both WOs' rows in one array (see this file's own architecture-pivot doc comment) - without
    // this exclusion, a colliding inspected-WO row could double into Section 4's "other work
    // orders" totals, which are meant to be this WO's own schedule's exact complement.
    //
    // All three are called once per RENDERED CELL (DHTMLX's cell_template - one call per visible
    // row x visible day), so a per-call O(dayPlanningLines) scan/filter here means the WHOLE
    // section 4 redraw costs O(rows x days x dayPlanningLines.length) - confirmed live as the
    // actual cost of Expand/Collapse-all on a real multi-work-order dataset (profiled at several
    // real seconds, ALL of it inside DHTMLX's own native redraw calling these repeatedly - not an
    // AL round-trip, the data is already local, see the 2026-09-04 "why does this take so long"
    // question this fixes). buildTreeSummaryIndex groups dayPlanningLines ONCE per render pass
    // (O(dayPlanningLines.length) total) into skill/day, skill+job+task/day, and
    // skill+job+task+sequenceNo/day buckets, turning every one of these into an O(1) lookup - same
    // exclusion/aggregation rules as before, just computed once instead of once per cell.
    treeSummaryIndex() {
        if (this._treeSummaryIndex) return this._treeSummaryIndex;
        const woNo = this.db.workOrder && this.db.workOrder.no;
        const bySkillDay = {};
        const byTaskDay = {};
        const bySeqDay = {};
        const linesBySkillDay = {}, linesByJobTaskDay = {};
        (this.db.dayPlanningLines || []).forEach((line) => {
            if (line.workOrderNo === woNo) return;
            const idx = this.dplDayIndex(line);
            const req = Number(line.requestedHours) || 0;
            const assigned = Math.min(req, Number(line.assignedHours) || 0);

            const skillKey = line.requestedSkill + '|' + idx;
            (linesBySkillDay[skillKey] || (linesBySkillDay[skillKey] = [])).push(line);
            const jtKey = line.job + '|' + line.task + '|' + idx;
            (linesByJobTaskDay[jtKey] || (linesByJobTaskDay[jtKey] = [])).push(line);
            const sAgg = bySkillDay[skillKey] || (bySkillDay[skillKey] = { requested: 0, assigned: 0 });
            sAgg.requested += req; sAgg.assigned += assigned;

            const taskKey = skillKey + '|' + line.job + '|' + line.task;
            const tAgg = byTaskDay[taskKey] || (byTaskDay[taskKey] = { requested: 0, assigned: 0 });
            tAgg.requested += req; tAgg.assigned += assigned;

            const seqKey = taskKey + '|' + (line.sequenceNo == null ? '' : line.sequenceNo);
            (bySeqDay[seqKey] || (bySeqDay[seqKey] = [])).push(line);
        });
        this._treeSummaryIndex = { bySkillDay: bySkillDay, byTaskDay: byTaskDay, bySeqDay: bySeqDay, linesBySkillDay: linesBySkillDay, linesByJobTaskDay: linesByJobTaskDay };
        return this._treeSummaryIndex;
    }

    skillDaySummary(skill, idx) {
        const agg = this.treeSummaryIndex().bySkillDay[skill + '|' + idx] || { requested: 0, assigned: 0 };
        return { requested: agg.requested, assigned: agg.assigned, shortage: Math.max(0, agg.requested - agg.assigned) };
    }

    taskDaySummary(section, idx) {
        const key = section.skill + '|' + idx + '|' + section.job + '|' + section.task;
        const agg = this.treeSummaryIndex().byTaskDay[key] || { requested: 0, assigned: 0 };
        return { requested: agg.requested, assigned: agg.assigned, shortage: Math.max(0, agg.requested - agg.assigned) };
    }

    sequenceDayLines(section, idx) {
        const key = section.skill + '|' + idx + '|' + section.job + '|' + section.task + '|' + (section.sequenceNo == null ? '' : section.sequenceNo);
        const lines = this.treeSummaryIndex().bySeqDay[key];
        if (!lines) return [];
        return lines.slice().sort(function (a, b) {
            return String(a.requestedStartTime).localeCompare(String(b.requestedStartTime)) ||
                String(a.requestedEndTime).localeCompare(String(b.requestedEndTime)) ||
                String(a.id).localeCompare(String(b.id));
        });
    }

    sequenceDayCellHtml(section, idx) {
        const lines = this.sequenceDayLines(section, idx);
        if (!lines.length) return '';
        const meta = this.skillMeta(section.skill);
        const chips = lines.map((line) => {
            const req = Number(line.requestedHours) || 0;
            const ass = Math.min(req, Number(line.assignedHours) || 0);
            const pct = req ? Math.max(0, Math.min(100, ass / req * 100)) : 0;
            // assignedDate is only filled when the Day Planning is Assigned
            return '<span class="cpo-tree-chip' + (line.assignedDate ? ' cpo-assigned-struck' : '') + '" data-line-id="' + cpoEsc(this.cpoDayPlanningLineId(line)) + '" style="' + (meta.textColor ? '--skill-text:' + cpoEsc(meta.textColor) + ';' : '') + 'background:linear-gradient(to right,' + meta.dark + ' 0 ' + pct + '%,' + meta.light + ' ' + pct + '% 100%);border-color:' + meta.border + '">' + cpoHoursText(req) + '</span>';
        }).join('');
        return '<div class="cpo-tree-chip-row">' + chips + '</div>';
    }

    centralTreeLeftColumnHtml(o) {
        if (!o || o.key === 'nodata') return o && o.label ? cpoEsc(o.label) : '';
        if (o.type === 'sequence') {
            const text = [o.job, '-', o.task, o.skill, 'SeqNo', o.sequenceNo].filter(Boolean).join(' ');
            return '<div class="cpo-sequence-label-full">' + cpoEsc(text) + '</div>';
        }
        if (o.type === 'skill') {
            return '<div class="cpo-central-left-grid cpo-skill-left-grid"><span>' + cpoEsc(o.skill || o.label) + '</span><span></span><span></span></div>';
        }
        return '<div class="cpo-central-left-grid cpo-tree-detail-label" data-job="' + cpoEsc(o.job) + '" data-task="' + cpoEsc(o.task) + '"><span></span><span>' + cpoEsc(o.job) + '</span><span>' + cpoEsc(o.task) + '</span></div>';
    }

    renderCentralTree(json) {
        if (typeof Scheduler === 'undefined') {
            console.error('CapacityPlanningOverview: DHX Scheduler library not loaded.');
            return;
        }
        if (!this.centralTreeScheduler) this.centralTreeScheduler = Scheduler.getSchedulerInstance();
        const s = this.centralTreeScheduler;
        // tooltip plugin deliberately omitted - see the identical fix + comment on the WO
        // scheduler above; this section already has its own custom hover tooltip
        // (attachTreeChipTooltip -> #cpo-event-tip, called below).
        s.plugins({ timeline: true, treetimeline: true });
        this.configureBaseScheduler(s);
        s.config.drag_move = false;
        s.config.drag_resize = false;
        this.teardownView(s, 'centraltree');

        if (this.dates.length === 0) return;

        const self = this;
        const yUnitBuilt = this.buildCentralSections();
        const yUnit = yUnitBuilt.length > 0 ? yUnitBuilt : [{ key: 'nodata', section_id: 'nodata', label: 'No skill demand for this Work Order', type: 'skill' }];

        this.applyCentralTreeHeight(yUnit);

        s.createTimelineView({
            name: 'centraltree',
            render: 'tree',
            x_unit: 'day',
            x_step: 1,
            x_size: this.dates.length,
            x_date: '%d %M',
            y_unit: yUnit,
            y_property: 'section_id',
            dy: CapacityPlanningOverview.ROW_HEIGHT,
            folder_dy: CapacityPlanningOverview.ROW_HEIGHT,
            section_autoheight: false,
            fit_events: false,
            column_width: CapacityPlanningOverview.COLUMN_WIDTH,
            dx: CapacityPlanningOverview.TREE_LABEL_WIDTH,
            scrollable: true,
            // Tried smart_rendering: true here (2026-09-04) - DHTMLX Scheduler's own viewport-based lazy-render
            // option, on the theory that Expand-all's real cost (confirmed by profiling: ~218ms of template-callback
            // time out of ~3.4s total - see treeSummaryIndex's own comment) was DHTMLX eagerly building DOM for all
            // 2,831 rows x ~20 workdays at once instead of only the ~420px visible window. Measured LIVE: it made
            // Expand-all slower (~8.1s, not faster) - reverted. Section 4 was rebuilt on the Gantt add-ins' own tree
            // mechanism instead (see buildGanttStyleCentralTree's own comment) rather than pursuing further
            // Scheduler-treetimeline-specific tuning.
            columns: [{
                label: '<div class="cpo-central-left-header"><span>Skill</span><span>Job</span><span>Task</span></div>',
                width: CapacityPlanningOverview.TREE_LABEL_WIDTH,
                template: function (o) { return self.centralTreeLeftColumnHtml(o); }
            }],
            cell_template: true,
            // Section 4 has its OWN date-header row (scale_height nonzero), unlike section 2 -
            // it uses a wider TREE_LABEL_WIDTH (360px) than sections 1-3's ROW_LABEL_WIDTH
            // (200px), so it can't share section 1's header (a shared header assumes a single
            // consistent left-offset). Matches the reference prototype's own layout: its "Central
            // planning grid" block shows its own independent date-number row, at a different
            // left-offset than the Work Order block's header above it.
            scale_height: CapacityPlanningOverview.SCALE_HEIGHT
        });

        s.date.centraltree_start = function () { return self.dates[0]; };
        s.templates.centraltree_scalex_class = function (date) { return cpoDayOffClass(date, 'cpo-weekend-scale'); };
        s.templates.centraltree_row_class = function (section) { return section.type === 'skill' ? 'cpo-tree-row-skill' : (section.type === 'detail' ? 'cpo-tree-row-detail' : ''); };
        s.templates.centraltree_cell_class = function (evs, date) { return cpoDayOffClass(date, 'cpo-weekend-cell'); };
        s.templates.centraltree_cell_value = function (evs, date, section) {
            if (!section || section.key === 'nodata') return '';
            const idx = self.dayIndex(date);
            // Weekend cells render too: they are simply empty unless a Day Planning line sits on that day.
            if (idx < 0 || idx >= self.dates.length) return '';
            if (section.type === 'skill') {
                const m = self.skillDaySummary(section.skill, idx);
                if (!m.requested) return '';
                const meta = self.skillMeta(section.skill);
                const pct = m.requested ? Math.max(0, Math.min(100, m.assigned / m.requested * 100)) : 100;
                // Assigned% portion uses the shared "Assigned Color" (meta.assignedColor, AL's
                // Daily Optimizer Setup override - matches the Daily/Weekly Insights charts' own
                // Assigned green), NOT meta.dark (that skill's own border color) - see
                // CPO_BuildSkillsArray's own doc comment for why those two used to be conflated
                // (a skill with a dark/black configured border rendered its Assigned% black
                // instead of green). Falls back to meta.dark only if an older AL build hasn't been
                // republished yet and never sent assignedColor.
                return '<div class="cpo-tree-summary-cell" data-master-skill="' + cpoEsc(section.skill) + '" data-day-index="' + idx + '" style="' + (meta.textColor ? '--skill-text:' + cpoEsc(meta.textColor) + ';' : '') + 'background:linear-gradient(to right,' + (meta.assignedColor || meta.dark) + ' 0 ' + pct + '%,' + meta.light + ' ' + pct + '% 100%)"><b>' + m.requested + 'h</b></div>';
            }
            if (section.type === 'detail') {
                const sm = self.taskDaySummary(section, idx);
                if (!sm.requested) return '';
                const meta = self.skillMeta(section.skill);
                const pct = sm.requested ? Math.max(0, Math.min(100, sm.assigned / sm.requested * 100)) : 100;
                // Same Assigned-color fix as the 'skill' branch above.
                return '<div class="cpo-tree-summary-cell" data-skill="' + cpoEsc(section.skill) + '" data-job="' + cpoEsc(section.job) + '" data-task="' + cpoEsc(section.task) + '" data-day-index="' + idx + '" style="' + (meta.textColor ? '--skill-text:' + cpoEsc(meta.textColor) + ';' : '') + 'background:linear-gradient(to right,' + (meta.assignedColor || meta.dark) + ' 0 ' + pct + '%,' + meta.light + ' ' + pct + '% 100%)"><b>' + sm.requested + 'h</b></div>';
            }
            if (section.type === 'sequence') return self.sequenceDayCellHtml(section, idx);
            return '';
        };
        s.templates.event_class = function (a, b, e) { return 'cpo-planner-event cpo-skill-' + cpoSlug(e.skill); };
        s.templates.event_bar_text = function (a, b, e) { return e.hours || ''; };

        s.init('cpo-central-tree', this.dates[0], 'centraltree');
        s.clearAll();
        this.attachTreeChipTooltip();
        this.attachTreeContextMenu();
        this.bindCentralTreeHeightSync(s);
    }

    /// <summary>
    /// Keeps applyCentralTreeHeight's wrapEl/containerEl sizing in sync with the LIVE visible row
    /// count, not just whatever was visible at the last full renderCentralTree call - covers the
    /// user clicking a single row's own native fold/unfold arrow (DHTMLX's treetimeline recomputes
    /// y_unit and fires onOptionsLoad itself for that, before this listener ever runs). Without
    /// this, collapsing rows left the wrapper's clip height (and so its scrollbar range) sized for
    /// whatever row count was visible at the last full render, producing a scrollbar whose thumb
    /// still spans the fully-expanded range and a blank gap below the now-shorter row list when
    /// scrolled down (2026-09-04 bug report).
    ///
    /// This does NOT also force a setCurrentView redraw (an earlier version of this fix did, on the
    /// theory that DHTMLX's own native onOptionsLoad redraw might read a stale container height
    /// otherwise) - profiling that version live showed the EXTRA setCurrentView call wasn't
    /// actually adding meaningful cost on top of DHTMLX's own native redraw; removing it changed
    /// nothing about correctness (no squished/misaligned rows either way - applyCentralTreeHeight
    /// alone only changes the WRAPPER's clip/scroll box, never the already-rendered rows' own
    /// layout) but avoids doing the same redraw work twice for the Expand/Collapse-all button path
    /// specifically, since setTreeOpenState below now pre-applies the height BEFORE firing
    /// onOptionsLoad, so DHTMLX's one native redraw already reads the correct height. The REAL cost
    /// of Expand/Collapse-all (profiled live at several real seconds on this WO's data, prompting
    /// the 2026-09-04 "why does this take so long, the data's already in JS" question) was never
    /// this listener at all - it was skillDaySummary/taskDaySummary/sequenceDayLines each doing an
    /// O(dayPlanningLines) scan PER RENDERED CELL, called by DHTMLX's own native redraw once per
    /// visible row x day; see treeSummaryIndex's own comment for the actual fix.
    /// </summary>
    bindCentralTreeHeightSync(s) {
        if (this._treeHeightSyncBound) return;
        this._treeHeightSyncBound = true;
        const self = this;
        s.attachEvent('onOptionsLoad', function () {
            const yUnit = s.matrix && s.matrix.centraltree && s.matrix.centraltree.y_unit_original;
            if (!yUnit) return;
            self.applyCentralTreeHeight(yUnit);
        });
    }

    /// <summary>id = cpoDayPlanningLineId: a Day Line No. alone is only unique within one Job Task.</summary>
    dplLineById(id) {
        const lines = this.db.dayPlanningLines || [];
        for (let i = 0; i < lines.length; i++) if (this.cpoDayPlanningLineId(lines[i]) === id) return lines[i];
        return null;
    }

    /// <summary>Builds a section-2-shaped tooltip "event" object out of a real Day Planning line - reference's own "dplTooltipEvent".</summary>
    dplTooltipEvent(line) {
        const i = this.dplDayIndex(line);
        const d = this.dates[i] || cpoParseDateOnly(line.requestDate);
        const start = new Date(d), end = new Date(d);
        const sParts = String(line.requestedStartTime || '07:00').split(':').map(Number);
        const eParts = String(line.requestedEndTime || '15:00').split(':').map(Number);
        start.setHours(sParts[0] || 0, sParts[1] || 0, 0, 0);
        end.setHours(eParts[0] || 0, eParts[1] || 0, 0, 0);
        return {
            start_date: start, end_date: end, skill: line.requestedSkill, job: line.job, task: line.task, description: line.description,
            // 'projectName'/'taskName' (2026-09-11 AL addition to CPO_BuildDayPlanningLineObj, same
            // field-naming convention as this codeunit's own ReqAssign_BuildDayTaskLineObj) - the
            // parent Job's/Job Task's own Description, for eventTooltipHtml's Job/Task table.
            jobDescription: line.projectName || '', taskDescription: line.taskName || '',
            sequenceNo: line.sequenceNo || '', lineNo: line.sequenceLineNo, assignedResource: line.assignedResourceNo || '',
            assignedTime: (line.assignedStartTime && line.assignedEndTime) ? (line.assignedStartTime + '\u2013' + line.assignedEndTime) : '\u2014',
            requestedHours: Number(line.requestedHours) || 0, assignedHours: Number(line.assignedHours) || 0, hours: Number(line.requestedHours) || 0, kind: 'dayplanning',
            assigned: !!line.assignedDate, planStatus: line.planStatus || '', requestedIdleMinutes: line.requestedIdleMinutes, assignedIdleMinutes: line.assignedIdleMinutes
        };
    }

    /// <summary>
    /// Group tooltip for section 4's skill / job-task summary cells (.cpo-tree-summary-cell) - lists
    /// every Day Planning line behind the cell (same other-WO exclusion as treeSummaryIndex), grouped
    /// per Job/Task, with Assigned resource/time vs Request time/hours per line.
    /// </summary>
    groupTooltipHtml(cell) {
        const idx = Number(cell.dataset.dayIndex);
        const skill = cell.dataset.masterSkill || cell.dataset.skill;
        const job = cell.dataset.masterSkill ? null : cell.dataset.job;
        const task = cell.dataset.masterSkill ? null : cell.dataset.task;
        // Pre-indexed (treeSummaryIndex already excludes the current WO) - no full scan per hover.
        const lines = (this.treeSummaryIndex().linesBySkillDay[skill + '|' + idx] || []).filter((l) =>
            job == null || (l.job === job && l.task === task));
        return this.groupTooltipHtmlFromLines(lines, skill, idx);
    }

    /// <summary>Renders the group tooltip body for an already-selected set of Day Planning lines (shared with the Dashboard tile, which loads them on demand).</summary>
    groupTooltipHtmlFromLines(lines, skill, idx) {
        if (!lines.length) return '';
        lines.sort(function (a, b) {
            return String(a.job).localeCompare(String(b.job)) || String(a.task).localeCompare(String(b.task)) ||
                (a.assignedResourceNo ? 1 : 0) - (b.assignedResourceNo ? 1 : 0) ||
                String(a.requestedStartTime).localeCompare(String(b.requestedStartTime));
        });
        let requested = 0, assigned = 0;
        const groups = [];
        let cur = null;
        lines.forEach(function (l) {
            const req = Number(l.requestedHours) || 0;
            requested += req; assigned += Math.min(req, Number(l.assignedHours) || 0);
            if (!cur || cur.job !== l.job || cur.task !== l.task) groups.push(cur = { job: l.job, task: l.task, name: l.taskName || l.projectName || '', lines: [] });
            cur.lines.push(l);
        });
        const missing = '-';
        const hhmm = function (t) { const p = String(t).split(':'); return p[0].padStart(2, '0') + ':' + (p[1] || '00').padStart(2, '0'); };
        const d = this.dates[idx];
        const dateText = d ? d.toLocaleDateString('en-GB', { weekday: 'long', day: '2-digit', month: 'short', year: 'numeric' }) : '';
        return '<div class="standard-tooltip-head">' +
            '<div class="standard-tooltip-title">' + cpoEsc(skill) + '</div>' +
            '<div class="standard-tooltip-detail">' + cpoEsc(dateText) + '</div>' +
            '</div>' +
            '<div class="cpo-group-tip-totals">Requested <b>' + cpoHoursText(requested) + '</b>' +
            '<span>Assigned <b>' + cpoHoursText(assigned) + '</b></span>' +
            '<span class="standard-tooltip-different">Not assigned ' + cpoHoursText(Math.max(0, requested - assigned)) + '</span></div>' +
            groups.map(function (g) {
                return '<div class="cpo-group-tip-block">' +
                    '<div class="standard-tooltip-context-title">' + cpoEsc(g.job) + ' / ' + cpoEsc(g.task) + (g.name ? ' — ' + cpoEsc(g.name) : '') + '</div>' +
                    '<table class="standard-tooltip-table cpo-group-tip-table"><thead>' +
                    '<tr><th colspan="2">Assigned</th><th colspan="2">Request</th></tr>' +
                    '<tr><th>Resource</th><th>Start/end</th><th>Start/end</th><th>Hours</th></tr>' +
                    '</thead><tbody>' +
                    g.lines.map(function (l) {
                        const hasRes = !!l.assignedResourceNo;
                        const assTime = (l.assignedStartTime && l.assignedEndTime) ? cpoEsc(hhmm(l.assignedStartTime) + ' - ' + hhmm(l.assignedEndTime)) : missing;
                        const reqTime = (l.requestedStartTime && l.requestedEndTime) ? cpoEsc(hhmm(l.requestedStartTime) + ' - ' + hhmm(l.requestedEndTime)) : missing;
                        return '<tr><td>' + (hasRes ? cpoEsc(l.assignedResourceName || l.assignedResourceNo) : missing) + '</td><td>' + assTime + '</td><td>' + reqTime + '</td>' +
                            '<td class="' + (hasRes ? '' : 'standard-tooltip-different') + '">' + cpoHoursText(l.requestedHours) + '</td></tr>';
                    }).join('') +
                    '</tbody></table></div>';
            }).join('');
    }

    /// <summary>Statistic-style group tooltip (counts and hour totals instead of the per-line list) - used by the Role Center Workload Pressure tile.</summary>
    groupTooltipStatsHtmlFromLines(lines, skill, idx) {
        if (!lines.length) return '';
        let requested = 0, assigned = 0;
        const resources = new Set(), tasks = new Set(), jobs = new Set();
        lines.forEach(function (l) {
            const req = Number(l.requestedHours) || 0;
            requested += req; assigned += Math.min(req, Number(l.assignedHours) || 0);
            if (l.assignedResourceNo) resources.add(l.assignedResourceNo);
            jobs.add(l.job);
            tasks.add(l.job + '|' + l.task);
        });
        const d = this.dates[idx];
        const dateText = d ? d.toLocaleDateString('en-GB', { day: '2-digit', month: 'short', year: 'numeric' }) : '';
        let no = 0;
        const row = function (label, value) { return '<tr><td>' + (++no) + '</td><td>' + label + '</td><td style="text-align:right">' + value + '</td></tr>'; };
        return '<div class="standard-tooltip-head" style="border-top:1px solid currentColor;border-bottom:1px solid currentColor;padding:4px 0;margin-bottom:6px">' +
            '<div class="standard-tooltip-title">Skill: ' + cpoEsc(skill) + '</div>' +
            '<div class="standard-tooltip-detail">Date: ' + cpoEsc(dateText) + '</div></div>' +
            '<table class="standard-tooltip-table"><thead><tr><th>No.</th><th>Statistic</th><th style="text-align:right">Number</th></tr></thead><tbody>' +
            row('Number of Jobs', jobs.size) +
            row('Number of Task', tasks.size) +
            row('Assigned Hours', (Math.round(assigned * 10) / 10) + 'h') +
            row('Requested Hours', (Math.round(requested * 10) / 10) + 'h') +
            row('Number of Day Planning', lines.length) +
            row('Number of Resources', resources.size) +
            '</tbody></table>';
    }

    /// <summary>
    /// Tooltip for section 4's Job/Task row label (.cpo-tree-detail-label) - every other-WO Day
    /// Planning line of that Job/Task (all skills) on the selected day: today when inside the
    /// visible window, else the window's first day.
    /// </summary>
    jobTaskTooltipHtml(job, task) {
        let idx = this.dayIndex(new Date());
        if (idx < 0 || idx >= this.dates.length) idx = 0;
        const lines = (this.treeSummaryIndex().linesByJobTaskDay[job + '|' + task + '|' + idx] || []).slice();
        const d = this.dates[idx];
        const dateText = d ? d.toLocaleDateString('en-GB', { weekday: 'long', day: '2-digit', month: 'short', year: 'numeric' }) : '';
        const head = '<div class="standard-tooltip-head">' +
            '<div class="standard-tooltip-title">' + cpoEsc(job) + '</div>' +
            '<div class="standard-tooltip-detail">Selected day: ' + cpoEsc(dateText) + '</div>' +
            '</div>';
        if (!lines.length) return head + '<div class="cpo-group-tip-totals">No Day Planning lines on this day.</div>';
        lines.sort(function (a, b) {
            return String(a.requestedSkill).localeCompare(String(b.requestedSkill)) ||
                String(a.requestedStartTime).localeCompare(String(b.requestedStartTime));
        });
        const self = this;
        const hhmm = function (t) { const p = String(t).split(':'); return p[0].padStart(2, '0') + ':' + (p[1] || '00').padStart(2, '0'); };
        return head +
            '<table class="standard-tooltip-table cpo-group-tip-table"><thead>' +
            '<tr><th></th><th colspan="2">Assigned</th><th colspan="2">Request</th></tr>' +
            '<tr><th>Skill</th><th>Resource No.</th><th>Start/end</th><th>Start/end</th><th>Hours</th></tr>' +
            '</thead><tbody>' +
            lines.map(function (l) {
                const hasRes = !!l.assignedResourceNo;
                const meta = self.skillMeta(l.requestedSkill);
                const assTime = (l.assignedStartTime && l.assignedEndTime) ? cpoEsc(hhmm(l.assignedStartTime) + ' - ' + hhmm(l.assignedEndTime)) : '-';
                const reqTime = (l.requestedStartTime && l.requestedEndTime) ? cpoEsc(hhmm(l.requestedStartTime) + ' - ' + hhmm(l.requestedEndTime)) : '-';
                return '<tr><td style="color:' + cpoEsc(meta.dark) + ';font-weight:700">' + cpoEsc(l.requestedSkill) + '</td>' +
                    '<td>' + (hasRes ? cpoEsc(l.assignedResourceName || l.assignedResourceNo) : '-') + '</td><td>' + assTime + '</td><td>' + reqTime + '</td>' +
                    '<td class="' + (hasRes ? '' : 'standard-tooltip-different') + '">' + cpoHoursText(l.requestedHours) + '</td></tr>';
            }).join('') +
            '</tbody></table>';
    }

    /// <summary>
    /// Reference's shared-tooltip technique for section 4's chips (own mouseover/mouseout/click
    /// handlers on ".cpo-tree-chip", reusing the SAME #cpo-event-tip element/eventTooltipHtml
    /// section 2 already uses) - bound ONCE per centralTreeScheduler instance (idempotent guard,
    /// since renderCentralTree can re-run on every applyPlanningData call but the host div itself is
    /// only ever created once in buildLayout). Chip click raises OnSequenceChipClick (page 50722's
    /// still-stubbed trigger).
    /// </summary>
    attachTreeChipTooltip() {
        if (this._treeChipTooltipBound) return;
        this._treeChipTooltipBound = true;
        const tip = document.getElementById('cpo-event-tip');
        const host = document.getElementById('cpo-central-tree');
        if (!tip || !host) return;
        const self = this;
        // Perf: the tooltip HTML (filter + sort of ALL Day Planning lines) used to be rebuilt on every
        // mousemove pixel, so sliding across cells queued up seconds of work and the tooltip lagged
        // far behind the cursor. Now: rebuild only when the hovered element changes, memoise per
        // element key, and coalesce moves to one per animation frame.
        let lastTarget = null, lastHasTip = false, pending = null, raf = 0, cacheLines = null;
        const cache = new Map();
        const place = function (cx, cy) {
            let x = cx + 12, y = cy + 12;
            const r = tip.getBoundingClientRect();
            if (x + r.width > window.innerWidth - 8) x = cx - r.width - 12;
            if (y + r.height > window.innerHeight - 8) y = cy - r.height - 12;
            tip.style.left = x + 'px'; tip.style.top = y + 'px';
        };
        const process = function () {
            raf = 0;
            const e = pending; pending = null;
            if (!e) return;
            const chip = e.target.closest('.cpo-tree-chip');
            const summary = chip ? null : e.target.closest('.cpo-tree-summary-cell');
            const jobLabel = (chip || summary) ? null : e.target.closest('.cpo-tree-detail-label');
            const target = chip || summary || jobLabel;
            if (target && target === lastTarget) {
                if (lastHasTip) place(e.clientX, e.clientY);
                return;
            }
            lastTarget = target;
            let html = '';
            if (target) {
                if (cacheLines !== self.db.dayPlanningLines) { cache.clear(); cacheLines = self.db.dayPlanningLines; }
                const d = target.dataset;
                const key = chip ? 'c|' + d.lineId
                    : summary ? 's|' + d.dayIndex + '|' + (d.masterSkill || '') + '|' + (d.skill || '') + '|' + (d.job || '') + '|' + (d.task || '')
                    : 'j|' + d.job + '|' + d.task;
                html = cache.get(key);
                if (html === undefined) {
                    if (chip) {
                        const line = self.dplLineById(d.lineId);
                        html = line ? self.eventTooltipHtml(self.dplTooltipEvent(line)) : '';
                    } else if (summary) {
                        html = self.groupTooltipHtml(summary);
                    } else {
                        html = self.jobTaskTooltipHtml(d.job, d.task);
                    }
                    cache.set(key, html);
                }
            }
            lastHasTip = !!html;
            if (!html) { tip.style.display = 'none'; return; }
            tip.classList.remove('cpo-sequence-summary-tip');
            tip.classList.toggle('cpo-group-tip', !chip);
            tip.innerHTML = html;
            tip.style.display = 'block';
            place(e.clientX, e.clientY);
        };
        host.addEventListener('mousemove', function (e) {
            pending = e;
            if (!raf) raf = requestAnimationFrame(process);
        });
        host.addEventListener('mouseleave', function () {
            pending = null; lastTarget = null; lastHasTip = false;
            tip.style.display = 'none';
        });
        host.addEventListener('click', function (e) {
            const chip = e.target.closest('.cpo-tree-chip');
            if (!chip) return;
            const line = self.dplLineById(chip.dataset.lineId);
            if (!line) return;
            e.preventDefault(); e.stopPropagation();
            if (typeof Microsoft !== 'undefined') {
                // Same show/hide-around-the-invoke treatment as openCapacityLookup above (see its
                // own comment on why hiding right after a fire-and-forget invoke is correct here) -
                // unlike that one, this trigger has no dedicated JS-callable "result arrived" hook
                // of its own to hide from instead, so this stays the one and only hide point even
                // once OnSequenceChipClick is wired to its real "open Day Plannings" behavior.
                self.showLoading();
                Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('OnSequenceChipClick', [JSON.stringify({ lineId: line.id, job: line.job, task: line.task, skill: line.requestedSkill, sequenceNo: line.sequenceNo })]);
                self.hideLoading();
            }
        });
    }

    /// <summary>
    /// Composite Day Planning line id, "&lt;Job No.&gt;|&lt;Job Task No.&gt;|&lt;Day Line No.&gt;" -
    /// the SAME format/parser (codeunit 50604's ReqAssign_ParseId) request_assignment's own "Open
    /// Card" context-menu item already uses; CPO_OpenDayPlanningCard delegates straight to
    /// ReqAssign_OpenDayPlanningCard, so this file builds the identical string rather than
    /// inventing a second id convention. `line` is whatever dplLineById(...) resolves a chip's
    /// data-line-id to - it already carries `job`/`task` (CPO_BuildDayPlanningLineObj's own 'job'/
    /// 'task' fields) and `id` (that line's real Day Line No.).
    /// </summary>
    cpoDayPlanningLineId(line) {
        return [line.job, line.task, line.id].map(function (v) { return v == null ? '' : v; }).join('|');
    }

    /// Hides every hover tooltip while the right-click context menu is open: hides them when the
    /// menu is requested (capture-phase contextmenu) and swallows mousemove (capture-phase) while
    /// the menu is visible so the tooltip handlers can't re-show them on top of the menu. Bound once.
    bindTipsHiddenWhileMenuOpen() {
        if (this._tipsHiddenBound) return;
        this._tipsHiddenBound = true;
        const hideTips = function () {
            ['cpo-event-tip', 'cpo-daily-summary-tip'].forEach(function (id) {
                const t = document.getElementById(id);
                if (t) t.style.display = 'none';
            });
        };
        document.addEventListener('contextmenu', hideTips, true);
        // Suppress the browser's default context menu everywhere in the add-in; the custom menu
        // handlers still run (they only need their own preventDefault for stopPropagation flow).
        document.addEventListener('contextmenu', function (e) { e.preventDefault(); }, true);
        // Element (bar / cell / chip) the open menu was requested on; hovering a different one closes the menu.
        const anchorSel = '.cpo-tree-summary-cell, .cpo-dash-skill-cell, .cpo-tree-chip, .cpo-daily-chart-col, .dhx_cal_event';
        const self = this;
        let anchor = null;
        document.addEventListener('contextmenu', function (e) {
            anchor = e.target.closest(anchorSel) || e.target;
        }, true);
        document.addEventListener('mousemove', function (e) {
            const menu = document.getElementById('cpo-tree-context-menu');
            if (!menu || menu.hidden) return;
            if (menu.contains(e.target)) return;
            if ((e.target.closest(anchorSel) || e.target) !== anchor) { self.hideTreeContextMenu(); return; }
            hideTips();
            e.stopPropagation();
        }, true);
    }

    hideTreeContextMenu() {
        this.bindTipsHiddenWhileMenuOpen();
        const menu = document.getElementById('cpo-tree-context-menu');
        if (!menu) return;
        menu.hidden = true;
        menu.innerHTML = '';
    }

    addTreeContextMenuItem(menu, caption, action) {
        const button = document.createElement('button');
        button.type = 'button';
        button.textContent = caption;
        button.addEventListener('click', function (e) {
            e.stopPropagation();
            menu.hidden = true;
            menu.innerHTML = '';
            action();
        });
        menu.appendChild(button);
    }

    /// <summary>
    /// Section 4's right-click "Open Day Planning(s)" context menu - ADDITIVE alongside
    /// attachTreeChipTooltip's pre-existing left-click chip handler (OnSequenceChipClick, untouched
    /// by this feature), same "fixed-position button list, positioned at the click point, clamped
    /// to viewport bounds" pattern as src/dhx/request_assignment/wrapper.js's own
    /// slotContextMenu/showSlotContextMenu (this repo's own established context-menu convention -
    /// #cpo-tree-context-menu here plays the same role as that file's #slotContextMenu).
    ///
    /// Rule (explicit spec): a right-clicked SUMMARY cell (.cpo-tree-summary-cell - the skill-row/
    /// detail-row aggregate rendered by centraltree_cell_value's 'skill'/'detail' branches, always
    /// presented as a "sum" regardless of how many real lines actually compose it) opens a FILTERED
    /// LIST (page 50630 "Day Plannings", via OnOpenDayPlanningList/CPO_OpenDayPlanningList); a
    /// right-clicked single CHIP (.cpo-tree-chip - sequenceDayCellHtml renders exactly one chip PER
    /// real Day Planning line, never merged/summed) opens that ONE line's CARD directly
    /// (OnOpenDayPlanningCard/CPO_OpenDayPlanningCard).
    /// </summary>
    /// <summary>
    /// Caption for attachTreeContextMenu's single menu item - overridable so a subclass (e.g.
    /// CapacityPlanningDashboard) can present the same underlying action under different wording
    /// without duplicating attachTreeContextMenu itself. Page 50722's own Section 4 keeps this
    /// default text unchanged.
    /// </summary>
    treeContextMenuCaption() {
        return 'Open Day Planning(s)';
    }

    /// <summary>
    /// Hook for extra summary-cell menu items after the default one - no-op here (page 50722
    /// unchanged); CapacityPlanningDashboard overrides it to add "Task Scheduler".
    /// </summary>
    addExtraTreeContextMenuItems(menu, payload) {
    }

    attachTreeContextMenu() {
        if (this._treeContextMenuBound) return;
        this._treeContextMenuBound = true;
        this.bindTipsHiddenWhileMenuOpen();
        const host = document.getElementById('cpo-central-tree');
        const menu = document.getElementById('cpo-tree-context-menu');
        if (!host || !menu) return;
        const self = this;

        host.addEventListener('contextmenu', function (e) {
            const chip = e.target.closest('.cpo-tree-chip');
            const summaryCell = chip ? null : e.target.closest('.cpo-tree-summary-cell');
            if (!chip && !summaryCell) return;
            e.preventDefault();
            e.stopPropagation();
            self.hideTreeContextMenu();
            menu.innerHTML = '';

            if (chip) {
                const line = self.dplLineById(chip.dataset.lineId);
                if (!line) return;
                self.addTreeContextMenuItem(menu, self.treeContextMenuCaption(), function () {
                    if (typeof Microsoft === 'undefined') return;
                    self.showLoading();
                    Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('OnOpenDayPlanningCard', [self.cpoDayPlanningLineId(line)]);
                    self.hideLoading();
                });
            } else {
                const idx = parseInt(summaryCell.dataset.dayIndex, 10);
                const date = self.dates[idx];
                if (!date) return;
                // Skill-row summary cells carry data-master-skill (no data-skill); detail-row
                // summary cells carry data-skill/data-job/data-task - see centraltree_cell_value's
                // own 'skill'/'detail' branches above.
                const payload = {
                    skill: summaryCell.dataset.masterSkill !== undefined ? summaryCell.dataset.masterSkill : (summaryCell.dataset.skill || ''),
                    job: summaryCell.dataset.job || '',
                    task: summaryCell.dataset.task || '',
                    date: cpoFormatDateOnly(date)
                };
                self.addTreeContextMenuItem(menu, self.treeContextMenuCaption(), function () {
                    if (typeof Microsoft === 'undefined') return;
                    self.showLoading();
                    Microsoft.Dynamics.NAV.InvokeExtensibilityMethod('OnOpenDayPlanningList', [JSON.stringify(payload)]);
                    self.hideLoading();
                });
                self.addExtraTreeContextMenuItems(menu, payload);
            }

            if (!menu.children.length) return;
            menu.hidden = false;
            const menuRect = menu.getBoundingClientRect();
            const maxLeft = Math.max(4, window.innerWidth - menuRect.width - 4);
            const maxTop = Math.max(4, window.innerHeight - menuRect.height - 4);
            menu.style.left = Math.min(e.clientX, maxLeft) + 'px';
            menu.style.top = Math.min(e.clientY, maxTop) + 'px';
        });

        document.addEventListener('click', function (e) {
            if (!menu.hidden && !menu.contains(e.target)) self.hideTreeContextMenu();
        });
        document.addEventListener('scroll', function () { self.hideTreeContextMenu(); }, true);
    }

    /// <summary>Section 4's container height, proportional to its INITIAL visible row count - unchanged from before this pivot.</summary>
    applyCentralTreeHeight(yUnit) {
        // Two different elements get two different heights (see buildLayout's own comment on why):
        // the WRAPPER (#cpo-central-tree-wrap) is what visually clips/scrolls, clamped to
        // MIN/MAX_TREE_HEIGHT; the actual DHTMLX render target (#cpo-central-tree, inside it) gets
        // its full NATURAL/unclamped height so DHTMLX renders every row at its real dy (32px)
        // instead of squeezing all rows to fit a small container - DHTMLX fits row height to
        // whatever clientHeight its OWN init-target element reports, regardless of dy/
        // section_autoheight config (confirmed live), so that element must never be clamped.
        const wrapEl = document.getElementById('cpo-central-tree-wrap');
        const containerEl = document.getElementById('cpo-central-tree');
        if (!wrapEl || !containerEl) return;
        let count = 0;
        const walk = function (nodes) {
            (nodes || []).forEach(function (n) {
                count++;
                if (Array.isArray(n.children) && n.children.length && n.open !== false) walk(n.children);
            });
        };
        walk(yUnit);
        // +SCALE_HEIGHT for section 4's own now-visible date-header row (see renderCentralScheduler's
        // scale_height) - without this, the row list's own rows would get squeezed/clipped to make
        // room for the header inside a container sized for rows alone.
        const computedHeight = (Math.max(1, count) * CapacityPlanningOverview.ROW_HEIGHT) + CapacityPlanningOverview.SCHEDULER_HEIGHT_PADDING + CapacityPlanningOverview.SCALE_HEIGHT;
        const finalHeight = Math.max(CapacityPlanningOverview.MIN_TREE_HEIGHT, Math.min(CapacityPlanningOverview.MAX_TREE_HEIGHT, computedHeight));
        wrapEl.style.height = finalHeight + 'px';
        containerEl.style.height = Math.max(computedHeight, finalHeight) + 'px';
    }

    /// <summary>
    /// Ports wrapper.js's own ToggleCollapseExpandAllSections technique verbatim - unchanged from
    /// before this pivot. applyCentralTreeHeight is called HERE, before firing onOptionsLoad
    /// (2026-09-04) - not left to bindCentralTreeHeightSync's own onOptionsLoad listener to fix up
    /// afterward - so DHTMLX's own native onOptionsLoad handler (which does the real row redraw,
    /// and runs BEFORE any listener attached via attachEvent) already reads the corrected container
    /// height on its one and only pass; see bindCentralTreeHeightSync's own comment for why this
    /// (avoiding one redundant redraw) turned out NOT to be where Expand/Collapse-all's real
    /// multi-second cost was coming from - kept anyway since it's a free, correct micro-saving.
    /// </summary>
    setTreeOpenState(skillOpen, detailOpen) {
        const s = this.centralTreeScheduler;
        if (!s || !s.matrix || !s.matrix.centraltree || !s.matrix.centraltree.y_unit_original) return;
        s.matrix.centraltree.y_unit_original.forEach(function (skillNode) {
            if (Array.isArray(skillNode.children)) {
                skillNode.open = skillOpen;
                skillNode.children.forEach(function (detailNode) {
                    if (Array.isArray(detailNode.children)) detailNode.open = detailOpen;
                });
            }
        });
        s.matrix.centraltree.y_unit = s._getArrayToDisplay(s.matrix.centraltree.y_unit_original);
        this.applyCentralTreeHeight(s.matrix.centraltree.y_unit_original);
        s.callEvent('onOptionsLoad', []);
    }

    bindHierarchyButtons() {
        const self = this;
        const expandAll = document.getElementById('cpo-expand-all');
        const expandToTask = document.getElementById('cpo-expand-to-task');
        const collapseAll = document.getElementById('cpo-collapse-all');
        if (expandAll) expandAll.onclick = function () { self.runBusy(function () { self.setTreeOpenState(true, true); }); };
        if (expandToTask) expandToTask.onclick = function () { self.runBusy(function () { self.setTreeOpenState(true, false); }); };
        if (collapseAll) collapseAll.onclick = function () { self.runBusy(function () { self.setTreeOpenState(false, false); }); };
    }

    // ================================================================================
    // Scroll-sync - ports the reference's liveHorizontalOwners/syncHorizontalScroll idea
    // (DHTMLXtempv112-app.js ~L908-952): scrolling any one of sections 1/2/4's own real Scheduler
    // timeline data wrappers, or section 3's own scroll container, moves all the others together.
    // Deliberately NOT porting the reference's separate always-visible proxy "#sharedScroll" bar -
    // that exists in the reference because ITS section 4 host can end up narrower than its content
    // in its own layout; this add-in's four sections already share real native horizontal scroll
    // containers of their own, so directly syncing those together (without an extra proxy bar) is
    // the simpler equivalent here.
    // ================================================================================

    /// Shared bar position -> section scroll position. _barPad (px, default 0) is extra room on both ends of the
    /// shared bar (floating mode with a selection: the scrollbar carry can move slots past the window edge).
    barToOwner(barLeft) {
        return Math.max(0, barLeft - (this._barPad || 0));
    }
    getScrollOwner(hostId) {
        const el = document.getElementById(hostId);
        return el ? el.querySelector('.dhx_timeline_data_wrapper.dhx_timeline_scrollable_data') : null;
    }
    liveHorizontalOwners() {
        return [
            this.getScrollOwner('cpo-wo-summary'),
            this.getScrollOwner('cpo-wo-scheduler'),
            this.getScrollOwner('cpo-central-tree'),
            document.getElementById('cpo-daily-chart-scroll')
        ].filter(Boolean);
    }
    bindScrollSync() {
        const self = this;
        const bar = document.getElementById('cpo-shared-scroll');
        const owners = this.liveHorizontalOwners();

        owners.forEach(function (owner) {
            if (!owner || owner.dataset.cpoSharedBound === '1') return;
            owner.dataset.cpoSharedBound = '1';
            owner.addEventListener('scroll', function () {
                self._pendingScrollOwner = owner;
                self.scheduleScrollSync();
            }, { passive: true });
        });

        this.refreshSharedScrollbar(bar, owners);
    }

    /// <summary>
    /// Coalesces scroll-sync work to at most once per animation frame (2026-09-04) - a fast native
    /// drag of the shared scrollbar (or any one owner's own native scrollbar) can fire many 'scroll'
    /// events in quick succession, and each one previously wrote scrollLeft synchronously to all 3
    /// OTHER owners immediately - sections 1/2/4 are DHTMLX-managed (a scrollLeft write can trigger
    /// real internal reflow, unlike section 3's plain div), so a burst of events could out-pace the
    /// browser's ability to keep all four in lockstep, producing a visibly torn/ghosted frame where
    /// some sections had caught up to the new scroll position and others hadn't yet (user-reported,
    /// screenshot evidence, mid-drag only - never reproducible at rest, matching this diagnosis).
    /// Reading scrollLeft fresh INSIDE the rAF callback (not at event-fire time) is what makes this
    /// coalesce correctly - many events collapse into one sync of wherever the source owner actually
    /// ended up by the time the browser is ready to paint, instead of replaying every intermediate
    /// position.
    /// </summary>
    scheduleScrollSync() {
        const self = this;
        if (self._scrollSyncRAF) return;
        self._scrollSyncRAF = requestAnimationFrame(function () {
            self._scrollSyncRAF = null;
            const owner = self._pendingScrollOwner;
            if (self._scrollLock || !owner) return;
            self._scrollLock = true;
            const bar = document.getElementById('cpo-shared-scroll');
            self.liveHorizontalOwners().forEach(function (o) {
                if (o !== owner && Math.abs(o.scrollLeft - owner.scrollLeft) > 0.5) o.scrollLeft = owner.scrollLeft;
            });
            if (bar && Math.abs(self.barToOwner(bar.scrollLeft) - owner.scrollLeft) > 0.5) bar.scrollLeft = owner.scrollLeft + (self._barPad || 0);
            self._scrollLock = false;
        });
    }

    /// <summary>
    /// Ports the reference's #sharedScroll/refreshSharedScrollbar (DHTMLXtempv112-app.js
    /// ~L925-1009 / DHTMLXtempv112.html .shared-scroll CSS): a single, always-reachable proxy
    /// scrollbar pinned to the bottom of the whole component, driving sections 1/2/3/4's own
    /// native horizontal scroll together - matches the reference's own visible control exactly
    /// (the user asked specifically where this bar was after the initial port omitted it in favor
    /// of syncing the sections' own native scrollbars directly). The native scrollbars stay
    /// functional but hidden (see style.css) - this bar is the only one the user sees/drags, same
    /// as the reference. `cpo-shared-scroll-inner`'s width is set to the widest owner's own
    /// scrollWidth so the bar's thumb size/proportions are correct; re-run every render pass
    /// (day count / row count can change between Work Orders or after Days-to-show changes).
    /// </summary>
    refreshSharedScrollbar(bar, owners) {
        bar = bar || document.getElementById('cpo-shared-scroll');
        owners = owners || this.liveHorizontalOwners();
        const inner = document.getElementById('cpo-shared-scroll-inner');
        if (!bar || !inner || owners.length === 0) return;

        const maxScrollWidth = Math.max.apply(null, owners.map(function (o) { return o.scrollWidth || 0; }));
        inner.style.width = (maxScrollWidth + 2 * (this._barPad || 0)) + 'px';

        const self = this;
        if (bar.dataset.cpoSharedBound !== '1') {
            bar.dataset.cpoSharedBound = '1';
            bar.addEventListener('scroll', function () {
                self._sharedBarActive = true;
                clearTimeout(self._sharedBarReleaseTimer);

                // rAF-coalesced (2026-09-04, same reasoning as scheduleScrollSync above) - this IS
                // the bar the user actually drags with the mouse (native scrollbars on the 4 owners
                // themselves are hidden, per this method's own doc comment), so a fast drag fires
                // this handler the most out of any scroll listener in the file - the exact case that
                // produced the user-reported torn/ghosted frame mid-drag.
                if (!self._sharedBarSyncRAF) {
                    self._sharedBarSyncRAF = requestAnimationFrame(function () {
                        self._sharedBarSyncRAF = null;
                        if (self._scrollLock) return;
                        self._scrollLock = true;
                        self.liveHorizontalOwners().forEach(function (owner) {
                            const ownerMax = Math.max(0, owner.scrollWidth - owner.clientWidth);
                            owner.scrollLeft = Math.min(self.barToOwner(bar.scrollLeft), ownerMax);
                        });
                        self._scrollLock = false;
                    });
                }

                self._sharedBarReleaseTimer = setTimeout(function () { self._sharedBarActive = false; }, 140);
            }, { passive: true });
        }

        // Keep the bar's own position in sync with whatever the owners already show (e.g. right
        // after a re-render whose content width changed) without fighting an in-progress bar drag.
        if (!self._sharedBarActive && owners[0] && Math.abs(self.barToOwner(bar.scrollLeft) - owners[0].scrollLeft) > 0.5) {
            bar.scrollLeft = owners[0].scrollLeft + (self._barPad || 0);
        }
    }

    // ================================================================================
    // Deferred - unchanged from before this pivot (out of scope for the max-flow-engine rewrite).
    // ================================================================================

    applyColors(json) {
        // Tooltip background/font colour only, for now - the rest of this placeholder's original
        // scope (bar/segment colours) is still deferred to a later step. Sourced from codeunit
        // 50609 "Visual Default Settings"'s GetTooltipBackgroundColor/GetTooltipFontColor via
        // page 50722's ControlReady -> SetColors -> here. Applied to document.documentElement
        // (rather than this.containerId's own root) because .cpo-event-tip/.cpo-daily-summary-tip
        // are appended to body-level markup in buildLayout, not nested under a scoped root - a
        // custom property set there is guaranteed to inherit regardless of where dhtmlx/this
        // component later (re)parents the tooltip divs. Guarded per-key so a blank/absent value
        // leaves the CSS var() fallback (#fff/#101828 in style.css, matching this setting's own
        // #FFFFFF/#000000 built-in defaults) in effect instead of clobbering it.
        if (!json) return;
        var root = document.documentElement;
        if (json.tooltipBg) root.style.setProperty('--cpo-tooltip-bg', json.tooltipBg);
        if (json.tooltipFont) root.style.setProperty('--cpo-tooltip-font', json.tooltipFont);
        // Weekend / holiday tint from "Daily Optimizer Setup" + Base Calendar (same source as the Gantt)
        if (json.weekendColor) root.style.setProperty('--cpo-weekend-color', json.weekendColor);
        if (json.holidayColor) root.style.setProperty('--cpo-holiday-color', json.holidayColor);
        if (Array.isArray(json.holidays)) {
            cpoHolidays = {};
            json.holidays.forEach(function (h) { if (h && h.date) cpoHolidays[h.date] = h.description || 'Holiday'; });
        }
    }

    showCapacityModal(json) {
        // no-op placeholder - capacity lookup modal comes in a later step. hideLoading() is a
        // no-op if openCapacityLookup's own already fired (today's stub, same call stack) - kept
        // here so this becomes the real hide point with no further change once
        // OnRequestCapacityLookup/LoadCapacityLookup deliver a result asynchronously instead.
        this.hideLoading();
    }
}

// Shared layout geometry constants - ONE set, used identically by all four sections, matching
// the reference's own literal values (DHTMLXtempv112-app.js: dx:360, column_width:92, confirmed
// IDENTICAL across all three of its createTimelineView calls - workordersummary line 223,
// workorder line 273, central line 468). An earlier pass wrongly introduced a separate, wider
// TREE_LABEL_WIDTH for section 4 based on a misreading of a screenshot; the reference has no such
// distinction - kept as an alias below so nothing else needs to change.
CapacityPlanningOverview.ROW_LABEL_WIDTH = 360;
CapacityPlanningOverview.COLUMN_WIDTH = 92;
CapacityPlanningOverview.TREE_LABEL_WIDTH = CapacityPlanningOverview.ROW_LABEL_WIDTH;
CapacityPlanningOverview.SCALE_HEIGHT = 36;
CapacityPlanningOverview.CALC_ROW_HEIGHT = 34;
CapacityPlanningOverview.ROW_HEIGHT = 32;
CapacityPlanningOverview.SCHEDULER_HEIGHT_PADDING = 8;
CapacityPlanningOverview.MIN_SCHEDULER_HEIGHT = 90;
CapacityPlanningOverview.MAX_SCHEDULER_HEIGHT = 400;
CapacityPlanningOverview.MIN_TREE_HEIGHT = 120;
CapacityPlanningOverview.MAX_TREE_HEIGHT = 420;
